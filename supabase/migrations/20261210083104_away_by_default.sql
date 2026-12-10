-- =============================================================================
-- Away by default ("Genelde katılmıyorum", watcher mode)
--
-- A member can be away by default in one of their groups. They are then
-- counted as away every day, like an absence, unless they join that day:
-- by voting (any poll action) or by "Bugün katılıyorum", which adds a
-- day_joins row. An absence for the day still wins over a join.
--
-- * group_members.away_by_default: per membership, set with
--   set_away_by_default.
-- * public.day_joins: "I'm in today" for watchers. It is a table of its own,
--   not a status on absences, because shipped builds read any absences row as
--   away. Old builds show watchers as waiting; the server-side checks are
--   right either way.
-- * private.is_away(): the one definition of away, used by nudge_waiting and
--   claim_push_jobs. Watchers still get the result push.
-- * An absence and a join for the same day replace each other (triggers).
-- =============================================================================

alter table public.group_members
  add column away_by_default boolean not null default false;

create table public.day_joins (
  group_id   uuid not null,
  user_id    uuid not null,
  joined_on  date not null,
  primary key (group_id, user_id, joined_on),
  foreign key (group_id, user_id)
    references public.group_members (group_id, user_id) on delete cascade
);
create index day_joins_user_id_idx on public.day_joins (user_id);

alter table public.day_joins enable row level security;
create policy "members read day joins" on public.day_joins
  for select to authenticated using (group_id in (select private.my_group_ids()));
create policy "members add own day joins" on public.day_joins
  for insert to authenticated
  with check (user_id = (select auth.uid()) and group_id in (select private.my_group_ids()));
create policy "members remove own day joins" on public.day_joins
  for delete to authenticated using (user_id = (select auth.uid()));
revoke update on public.day_joins from authenticated;
revoke all on public.day_joins from anon;

alter publication supabase_realtime add table public.day_joins;

-- -----------------------------------------------------------------------------
-- The definition of away
-- -----------------------------------------------------------------------------
create function private.is_away(p_group_id uuid, p_user_id uuid, p_day date)
returns boolean
language sql
stable
set search_path = ''
as $$
  select exists (
           select 1 from public.absences a
           where a.group_id = p_group_id and a.user_id = p_user_id and a.absent_on = p_day)
      or (exists (
            select 1 from public.group_members gm
            where gm.group_id = p_group_id and gm.user_id = p_user_id and gm.away_by_default)
          and not exists (
            select 1 from public.day_joins j
            where j.group_id = p_group_id and j.user_id = p_user_id and j.joined_on = p_day));
$$;
revoke execute on function private.is_away(uuid, uuid, date) from public, anon, authenticated;

-- Joining for a day: clears the absence and, for a watcher, records the join.
create function private.mark_joining(p_group_id uuid, p_user_id uuid, p_day date)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.absences
  where group_id = p_group_id and user_id = p_user_id and absent_on = p_day;
  if exists (select 1 from public.group_members
             where group_id = p_group_id and user_id = p_user_id and away_by_default) then
    insert into public.day_joins (group_id, user_id, joined_on)
    values (p_group_id, p_user_id, p_day)
    on conflict do nothing;
  end if;
end;
$$;
revoke execute on function private.mark_joining(uuid, uuid, date) from public, anon, authenticated;

-- An absence and a join for the same day replace each other.
create function private.absence_clears_join()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.day_joins
  where group_id = new.group_id and user_id = new.user_id and joined_on = new.absent_on;
  return null;
end;
$$;
revoke execute on function private.absence_clears_join() from public, anon, authenticated;
create trigger absences_clear_join
  after insert on public.absences
  for each row execute function private.absence_clears_join();

create function private.join_clears_absence()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.absences
  where group_id = new.group_id and user_id = new.user_id and absent_on = new.joined_on;
  return null;
end;
$$;
revoke execute on function private.join_clears_absence() from public, anon, authenticated;
create trigger day_joins_clear_absence
  after insert on public.day_joins
  for each row execute function private.join_clears_absence();

-- -----------------------------------------------------------------------------
-- Every poll action means joining (cast_step1_vote, set_approval,
-- set_super_like, veto_place and propose_place all go through this).
-- As in 20261126142959_manual_polls.sql, with mark_joining.
-- -----------------------------------------------------------------------------
create or replace function private.lock_member_open_poll(p_poll_id bigint)
returns public.polls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls;
  v_uid  uuid := (select auth.uid());
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or not exists (
    select 1 from public.group_members
    where group_id = v_poll.group_id and user_id = v_uid
  ) then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'open' or now() >= v_poll.closes_at then
    raise exception 'poll_closed';
  end if;
  if now() < v_poll.opens_at then
    raise exception 'poll_not_open_yet';
  end if;
  perform private.mark_joining(v_poll.group_id, v_uid, v_poll.poll_date);
  return v_poll;
end;
$$;

-- -----------------------------------------------------------------------------
-- The RPC
-- -----------------------------------------------------------------------------
-- Turning it on while you've already voted in an open poll keeps you in for
-- that day. Turning it off drops your joins: they mean nothing without it.
-- Errors: not_authenticated, not_a_member.
create function public.set_away_by_default(p_group_id uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_group_member(p_group_id);
begin
  update public.group_members
  set away_by_default = p_on
  where group_id = p_group_id and user_id = v_uid;

  if p_on then
    insert into public.day_joins (group_id, user_id, joined_on)
    select p.group_id, v_uid, p.poll_date
    from public.polls p
    where p.group_id = p_group_id
      and p.status = 'open'
      and (exists (select 1 from public.step1_votes v where v.poll_id = p.id and v.user_id = v_uid)
           or exists (select 1 from public.approvals a where a.poll_id = p.id and a.user_id = v_uid))
    on conflict do nothing;
  else
    delete from public.day_joins where group_id = p_group_id and user_id = v_uid;
  end if;
end;
$$;
revoke execute on function public.set_away_by_default(uuid, boolean) from public, anon;
grant execute on function public.set_away_by_default(uuid, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- Nudge: watchers who haven't joined aren't waiting.
-- As in 20261128123554_nudge_waiting.sql, with is_away.
-- -----------------------------------------------------------------------------
create or replace function public.nudge_waiting(p_poll_id bigint)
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
    and not private.is_away(gm.group_id, gm.user_id, v_poll.poll_date)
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

-- -----------------------------------------------------------------------------
-- Push recipients: is_away for every group-wide kind except the result
-- (and its car_cafeteria variant), which watchers still get.
-- As in 20261128123554_nudge_waiting.sql otherwise.
-- -----------------------------------------------------------------------------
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
          -- Watchers (away by default) still get the result; an absence
          -- for the day still stops it.
          and case when j.kind in ('result', 'car_cafeteria')
                then not exists (select 1 from public.absences a
                                 where a.group_id = g.id and a.user_id = gm.user_id
                                   and a.absent_on = p.poll_date)
                else not private.is_away(g.id, gm.user_id, p.poll_date)
              end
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
