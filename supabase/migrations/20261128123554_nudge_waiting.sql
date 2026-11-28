-- =============================================================================
-- Nudge the waiting members (F-27)
--
-- In the "Kimler var?" sheet an admin can press "Bekleyenleri dürt": one push,
-- naming the admin, to every member who hasn't voted in step 1 and isn't
-- marked away today (the admin who pressed it is left out).
--   * admins only
--   * once per poll, whichever admin presses it (polls.nudged_at / nudged_by)
--   * only while the poll is open, in its last 10 minutes; when the poll lasts
--     10 minutes or less, in its last 5 minutes
--   * recipients follow the existing "vote reminder" toggle (notify_vote_nudge)
--
-- The push goes through the usual outbox (private.push_jobs, kind
-- 'admin_nudge'); nudge_waiting wakes the sender right away instead of waiting
-- for the next pg_cron tick. Recipients are worked out when the job is claimed.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Who nudged, and when (readable by members like the rest of polls)
-- -----------------------------------------------------------------------------
alter table public.polls
  add column nudged_at timestamptz,
  add column nudged_by uuid references public.profiles (id) on delete set null;

create index polls_nudged_by_idx on public.polls (nudged_by) where nudged_by is not null;

-- -----------------------------------------------------------------------------
-- 2. The window: last 10 minutes, or last 5 when the poll lasts 10 minutes or less
-- -----------------------------------------------------------------------------
create function private.nudge_window_start(p_opens_at timestamptz, p_closes_at timestamptz)
returns timestamptz
language sql
immutable
set search_path = ''
as $$
  select p_closes_at - case when p_closes_at - p_opens_at <= interval '10 minutes'
                            then interval '5 minutes'
                            else interval '10 minutes' end;
$$;

revoke execute on function private.nudge_window_start(timestamptz, timestamptz) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 3. The RPC
-- -----------------------------------------------------------------------------
-- Returns how many members were waiting (and so are nudged, if they have the
-- vote reminder on and a device).
-- Errors: poll_not_found (also for non-members), not_an_admin, poll_closed,
-- poll_not_open_yet, nudge_not_yet, nudge_already_sent, nobody_waiting.
create function public.nudge_waiting(p_poll_id bigint)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid     uuid := (select auth.uid());
  v_poll    public.polls;
  v_waiting int;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or not exists (
    select 1 from public.group_members
    where group_id = v_poll.group_id and user_id = v_uid
  ) then
    raise exception 'poll_not_found';
  end if;
  perform private.require_group_member(v_poll.group_id, true);

  if v_poll.status <> 'open' or now() >= v_poll.closes_at then
    raise exception 'poll_closed';
  end if;
  if now() < v_poll.opens_at then
    raise exception 'poll_not_open_yet';
  end if;
  if v_poll.nudged_at is not null then
    raise exception 'nudge_already_sent';
  end if;
  if now() < private.nudge_window_start(v_poll.opens_at, v_poll.closes_at) then
    raise exception 'nudge_not_yet';
  end if;

  select count(*) into v_waiting
  from public.group_members gm
  where gm.group_id = v_poll.group_id
    and gm.user_id <> v_uid
    and not exists (select 1 from public.absences a
                    where a.group_id = gm.group_id and a.user_id = gm.user_id
                      and a.absent_on = v_poll.poll_date)
    and not exists (select 1 from public.step1_votes v
                    where v.poll_id = v_poll.id and v.user_id = gm.user_id);
  if v_waiting = 0 then
    raise exception 'nobody_waiting';
  end if;

  update public.polls set nudged_at = now(), nudged_by = v_uid where id = v_poll.id;
  insert into private.push_jobs (poll_id, kind) values (v_poll.id, 'admin_nudge')
  on conflict (poll_id, kind) where user_id is null do nothing;
  perform private.call_edge_function('push');

  return v_waiting;
end;
$$;

revoke execute on function public.nudge_waiting(bigint) from public, anon;
grant execute on function public.nudge_waiting(bigint) to authenticated;

-- -----------------------------------------------------------------------------
-- 4. Push: the new kind, its recipients and the admin's name
-- -----------------------------------------------------------------------------
alter table private.push_jobs drop constraint push_jobs_kind_check;
alter table private.push_jobs add constraint push_jobs_kind_check
  check (kind in ('poll_open', 'menu_reminder', 'vote_nudge', 'result', 'rating',
                  'car_driver', 'car_seated', 'car_reseat', 'car_new_driver', 'car_cafeteria',
                  'admin_nudge'));

-- As in 20261128081249_car_seats.sql, plus 'nudged_by_name' and the
-- admin_nudge recipients: like vote_nudge, minus the admin who nudged.
create or replace function public.claim_push_jobs()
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
    'drive_minutes', pl.drive_minutes,
    'travel_mode', pl.travel_mode,
    'going', (select count(*) from public.step1_votes v
              where v.poll_id = p.id and v.choice = p.outcome),
    'closes_local', to_char(p.closes_at at time zone g.timezone, 'HH24:MI'),
    'nudge_minutes', g.vote_nudge_minutes,
    'fallback', p.fallback,
    'fallback_place_name', fp.name,
    'fallback_going', p.fallback_going,
    'fallback_seats', p.fallback_seats,
    'payload', coalesce(j.payload, '{}'::jsonb),
    'nudged_by_name', nb.display_name,
    'recipients', coalesce(case
      when j.user_id is not null then (
        select jsonb_agg(jsonb_build_object(
          'token', t.token, 'platform', t.platform, 'locale', pr.locale))
        from public.profiles pr
        join public.device_tokens t on t.user_id = pr.id
        join public.group_members gm on gm.user_id = pr.id and gm.group_id = g.id
        where pr.id = j.user_id and pr.notify_result)
      else (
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
                when 'admin_nudge'   then pr.notify_vote_nudge
                when 'result'        then pr.notify_result
                when 'rating'        then pr.notify_rating
                when 'car_cafeteria' then pr.notify_result
              end
          and not exists (select 1 from public.absences a
                          where a.group_id = g.id and a.user_id = gm.user_id
                            and a.absent_on = p.poll_date)
          and (j.kind not in ('vote_nudge', 'admin_nudge') or not exists (
                select 1 from public.step1_votes v
                where v.poll_id = p.id and v.user_id = gm.user_id))
          and (j.kind <> 'admin_nudge' or gm.user_id is distinct from p.nudged_by)
          and (j.kind <> 'rating' or not (
                exists (select 1 from public.lunch_ratings r
                        where r.poll_id = p.id and r.user_id = gm.user_id)
                or exists (select 1 from private.lunch_feedback f
                           where f.poll_id = p.id and f.user_id = gm.user_id)))
          -- Drivers get "Bugün arabayı sen alıyorsun" instead.
          and (j.kind <> 'result' or not exists (
                select 1 from public.poll_drivers d
                where d.poll_id = p.id and d.user_id = gm.user_id)))
    end, '[]'::jsonb)
  ) order by j.id), '[]'::jsonb)
  into v_result
  from private.push_jobs j
  join public.polls p on p.id = j.poll_id
  join public.groups g on g.id = p.group_id
  left join public.places pl on pl.id = p.winner_place_id
  left join public.places fp on fp.id = p.fallback_place_id
  left join public.profiles nb on nb.id = p.nudged_by
  where j.id = any (coalesce(v_ids, '{}'));

  return v_result;
end;
$$;

revoke execute on function public.claim_push_jobs() from public, anon, authenticated;
grant execute on function public.claim_push_jobs() to service_role;
