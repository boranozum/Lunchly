-- =============================================================================
-- Daily poll schedule (F-10)
-- A pg_cron job runs every minute: it closes polls past their deadline, then
-- opens today's poll for every group whose open time has come. Each group's
-- times, workdays and timezone come from its `groups` row. Public holidays
-- (shared `holidays` table) are skipped unless the group un-skipped them;
-- groups can also add skip days of their own (`group_holiday_overrides`).
-- =============================================================================

-- True when the group has no poll on this (local) date because of a holiday.
create function private.is_skip_day(p_group_id uuid, p_date date)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select coalesce(
    (select o.is_skipped from public.group_holiday_overrides o
     where o.group_id = p_group_id and o.holiday_date = p_date),
    exists (select 1 from public.holidays h where h.holiday_date = p_date)
  );
$$;

-- Opens today's poll for each group inside its poll window. Idempotent: a
-- group never gets a second poll for the same date, even if one was closed
-- early. A group created mid-window gets its poll on the next run.
create function private.open_due_polls()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  insert into public.polls (group_id, poll_date, opens_at, closes_at)
  select g.id,
         l.local_date,
         (l.local_date + g.poll_open_time) at time zone g.timezone,
         (l.local_date + g.poll_close_time) at time zone g.timezone
  from public.groups g
  cross join lateral (select now() at time zone g.timezone as local_ts) n
  cross join lateral (
    select n.local_ts::date as local_date, n.local_ts::time as local_time
  ) l
  where extract(isodow from l.local_date)::smallint = any (g.workdays)
    and l.local_time >= g.poll_open_time
    and l.local_time < g.poll_close_time
    and not private.is_skip_day(g.id, l.local_date)
  on conflict (group_id, poll_date) do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- One tick of the schedule: close first, so a poll is never open past its
-- deadline, then open.
create function private.run_poll_schedule()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.close_due_polls();
  perform private.open_due_polls();
end;
$$;

-- Not client-callable.
revoke execute on function private.is_skip_day(uuid, date) from public, anon, authenticated;
revoke execute on function private.open_due_polls() from public, anon, authenticated;
revoke execute on function private.run_poll_schedule() from public, anon, authenticated;
revoke execute on function private.close_due_polls() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- pg_cron: every minute
-- -----------------------------------------------------------------------------
create extension if not exists pg_cron with schema pg_catalog;
grant usage on schema cron to postgres;

select cron.schedule(
  'lunchly-poll-schedule',
  '* * * * *',
  $$ select private.run_poll_schedule() $$
);

-- -----------------------------------------------------------------------------
-- Marking yourself out of today's lunch (F-05) withdraws your Step 1 vote, so
-- it no longer counts. Absent members are also left out of the early-close
-- quorum, so dropping out can complete it.
-- -----------------------------------------------------------------------------
create function private.absence_withdraws_vote()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll_id bigint;
begin
  select id into v_poll_id from public.polls
  where group_id = new.group_id and poll_date = new.absent_on and status = 'open'
  for update;
  if v_poll_id is null then
    return null;
  end if;

  delete from public.step1_votes where poll_id = v_poll_id and user_id = new.user_id;
  perform private.try_early_close(v_poll_id);
  return null;
end;
$$;

revoke execute on function private.absence_withdraws_vote() from public, anon, authenticated;

create trigger absences_withdraw_vote
  after insert on public.absences
  for each row execute function private.absence_withdraws_vote();

-- -----------------------------------------------------------------------------
-- Realtime: the poll screen also shows who is out today
-- -----------------------------------------------------------------------------
alter publication supabase_realtime add table public.absences;
