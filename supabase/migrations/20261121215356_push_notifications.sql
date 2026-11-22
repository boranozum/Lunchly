-- =============================================================================
-- Push notifications (F-70 – F-74)
--
-- A pg_cron job runs every minute. It queues each notification that is due,
-- once per poll and kind, in private.push_jobs (the outbox), then calls the
-- `push` Edge Function, which sends them through FCM:
--   poll_open      the poll has opened                          (F-70)
--   menu_reminder  the group's reminder time, no menu yet       (F-71, F-54)
--   vote_nudge     N minutes before close, to who hasn't voted  (F-72)
--   result         the poll has closed                          (F-73)
--
-- A notification is queued only within 15 minutes of its moment, so turning
-- this on mid-day (or a pause in the scheduler) never sends stale ones.
-- Recipients are worked out when the function claims a job: members with that
-- notification turned on (F-74) who aren't marked absent that day.
-- =============================================================================

create table private.push_jobs (
  id          bigint generated always as identity primary key,
  poll_id     bigint not null references public.polls (id) on delete cascade,
  kind        text not null check (kind in ('poll_open', 'menu_reminder', 'vote_nudge', 'result')),
  created_at  timestamptz not null default now(),
  claimed_at  timestamptz,
  sent_at     timestamptz,
  unique (poll_id, kind)
);

create index push_jobs_pending_idx on private.push_jobs (created_at) where sent_at is null;

revoke all on private.push_jobs from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Queue what's due
-- -----------------------------------------------------------------------------
create function private.queue_push_jobs()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_count int;
begin
  insert into private.push_jobs (poll_id, kind)
  select p.id, k.kind
  from public.polls p
  join public.groups g on g.id = p.group_id
  cross join lateral (
    select 'poll_open'::text as kind, p.opens_at as due_at, p.status = 'open' as ok
    union all
    select 'menu_reminder',
           (p.poll_date + g.menu_reminder_time) at time zone g.timezone,
           p.status = 'open'
             and not exists (select 1 from public.menus m
                             where m.group_id = p.group_id and m.menu_date = p.poll_date)
    union all
    select 'vote_nudge',
           p.closes_at - make_interval(mins => g.vote_nudge_minutes),
           p.status = 'open'
    union all
    select 'result', p.closed_at, p.status = 'closed'
  ) k
  where k.ok
    and k.due_at <= now()
    and k.due_at > now() - interval '15 minutes'
  on conflict (poll_id, kind) do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- One tick: queue, then wake the sender if anything is waiting. Sent jobs
-- are kept a week for debugging.
create function private.run_push()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.queue_push_jobs();
  delete from private.push_jobs where created_at < now() - interval '7 days';
  if exists (select 1 from private.push_jobs where sent_at is null) then
    perform private.call_edge_function('push');
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- Sender RPCs (service role only)
-- -----------------------------------------------------------------------------
-- Claims the waiting jobs and returns them with everything the sender needs:
-- [{ id, kind, poll_id, group_id, group_name, outcome, place_name,
--    walk_minutes, going, closes_local, nudge_minutes,
--    recipients: [{ token, platform, locale }] }]
-- Jobs older than 30 minutes are dropped unsent; a job claimed but not
-- finished within 5 minutes (sender crashed) can be claimed again.
create function public.claim_push_jobs()
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ids     bigint[];
  v_result  jsonb;
begin
  update private.push_jobs
  set sent_at = now()
  where sent_at is null and created_at < now() - interval '30 minutes';

  with claimed as (
    update private.push_jobs j
    set claimed_at = now()
    where j.id in (
      select id from private.push_jobs
      where sent_at is null
        and (claimed_at is null or claimed_at < now() - interval '5 minutes')
      order by id
      for update skip locked
    )
    returning j.id
  )
  select array_agg(id) into v_ids from claimed;

  select coalesce(jsonb_agg(jsonb_build_object(
    'id', j.id,
    'kind', j.kind,
    'poll_id', p.id,
    'group_id', g.id,
    'group_name', g.name,
    'outcome', p.outcome,
    'place_name', pl.name,
    'walk_minutes', pl.walk_minutes,
    'going', (select count(*) from public.step1_votes v
              where v.poll_id = p.id and v.choice = p.outcome),
    'closes_local', to_char(p.closes_at at time zone g.timezone, 'HH24:MI'),
    'nudge_minutes', g.vote_nudge_minutes,
    'recipients', coalesce((
      select jsonb_agg(jsonb_build_object(
        'token', t.token, 'platform', t.platform, 'locale', pr.locale))
      from public.group_members gm
      join public.profiles pr on pr.id = gm.user_id
      join public.device_tokens t on t.user_id = gm.user_id
      where gm.group_id = g.id
        and case j.kind
              when 'poll_open'     then pr.notify_poll_open
              when 'menu_reminder' then pr.notify_menu_reminder
              when 'vote_nudge'    then pr.notify_vote_nudge
              when 'result'        then pr.notify_result
            end
        and not exists (select 1 from public.absences a
                        where a.group_id = g.id and a.user_id = gm.user_id
                          and a.absent_on = p.poll_date)
        and (j.kind <> 'vote_nudge' or not exists (
              select 1 from public.step1_votes v
              where v.poll_id = p.id and v.user_id = gm.user_id))
    ), '[]'::jsonb)
  ) order by j.id), '[]'::jsonb)
  into v_result
  from private.push_jobs j
  join public.polls p on p.id = j.poll_id
  join public.groups g on g.id = p.group_id
  left join public.places pl on pl.id = p.winner_place_id
  where j.id = any (coalesce(v_ids, '{}'));

  return v_result;
end;
$$;

-- Marks jobs sent and forgets tokens FCM said are no longer valid.
create function public.finish_push_jobs(p_ids bigint[], p_dead_tokens text[] default '{}')
returns void
language sql
security definer
set search_path = ''
as $$
  update private.push_jobs set sent_at = now() where id = any (p_ids);
  delete from public.device_tokens where token = any (p_dead_tokens);
$$;

-- -----------------------------------------------------------------------------
-- Device tokens (client)
-- -----------------------------------------------------------------------------
-- Saves this device's FCM token for the caller. A token belongs to one
-- device, so if another account used this device before, it moves over.
create function public.register_device_token(p_token text, p_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := (select auth.uid());
begin
  if v_uid is null or not exists (select 1 from public.profiles where id = v_uid) then
    raise exception 'profile_required';
  end if;
  if p_platform not in ('android', 'ios') or coalesce(length(p_token), 0) not between 1 and 4096 then
    raise exception 'invalid_device_token';
  end if;

  insert into public.device_tokens (token, user_id, platform)
  values (p_token, v_uid, p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id,
        platform = excluded.platform,
        updated_at = now();
end;
$$;

-- -----------------------------------------------------------------------------
-- Privileges
-- -----------------------------------------------------------------------------
revoke execute on function private.queue_push_jobs() from public, anon, authenticated;
revoke execute on function private.run_push() from public, anon, authenticated;
revoke execute on function public.claim_push_jobs() from public, anon, authenticated;
revoke execute on function public.finish_push_jobs(bigint[], text[]) from public, anon, authenticated;
grant execute on function public.claim_push_jobs() to service_role;
grant execute on function public.finish_push_jobs(bigint[], text[]) to service_role;

revoke execute on function public.register_device_token(text, text) from public, anon;
grant execute on function public.register_device_token(text, text) to authenticated;

-- -----------------------------------------------------------------------------
-- Schedule: every minute
-- -----------------------------------------------------------------------------
select cron.schedule('lunchly-push', '* * * * *', $$ select private.run_push() $$);
