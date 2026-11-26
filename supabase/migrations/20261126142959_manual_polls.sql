-- =============================================================================
-- Manual polls: pause automatic polls and open a poll by hand
--
-- TestFlight feedback: a group that only meets on some days wants no poll on
-- the other days, and wants to open one by hand when it does meet.
--
-- * groups.auto_polls (default true). When false, the scheduler never opens a
--   poll for the group. create_group takes it too; with it off, the schedule
--   arguments are ignored and the defaults are stored.
-- * open_poll: an admin opens today's poll by hand, on any day (the app warns
--   on holidays and days off), in any group. It may start now or later today
--   and closes at a chosen time before midnight, at least 5 minutes after it
--   starts. One poll per group per day still holds: a hand-opened poll before
--   the scheduled time takes that day's slot.
-- * Places: either the usual shortlist (p_place_ids null) or the admin's own
--   picks (2-20 places, source 'manual'). Picks are never topped up, never
--   dropped for bad weather, and yesterday's winner may be picked. Members can
--   still propose a place once the poll is open.
-- * A poll with a future start exists with status 'open' but rejects votes,
--   proposals, vetoes and force-close with poll_not_open_yet until opens_at.
--   cancel_poll deletes it before it starts.
-- * Push: poll_open goes out at opens_at to everyone, the opener included.
--   No menu reminder for hand-opened polls. The vote nudge is skipped when it
--   would fall within 5 minutes of the start. The rating prompt for a
--   hand-opened poll comes at the group's time or 90 minutes after closing,
--   whichever is later.
-- * Weather is requested as soon as a poll is opened by hand, instead of
--   waiting up to 5 minutes for the weather job.
--
-- New error codes: invalid_poll_times, invalid_place_picks, poll_exists,
-- poll_not_open_yet, poll_already_open.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. Columns
-- -----------------------------------------------------------------------------
alter table public.groups
  add column auto_polls boolean not null default true;

comment on column public.groups.auto_polls is
  'When false the scheduler opens no polls; admins open them by hand with open_poll.';

alter table public.polls
  add column is_manual boolean not null default false,
  add column opened_by uuid references public.profiles (id) on delete set null;

create index polls_opened_by_idx on public.polls (opened_by) where opened_by is not null;

comment on column public.polls.is_manual is 'Opened by hand with open_poll rather than by the scheduler.';
comment on column public.polls.opened_by is 'The admin who opened the poll by hand.';

alter table public.poll_candidates
  drop constraint poll_candidates_source_check,
  add constraint poll_candidates_source_check
    check (source in ('favourite', 'rotation', 'discovery', 'proposal', 'manual'));

-- -----------------------------------------------------------------------------
-- 2. Not open yet: the shared locks used by every vote/proposal RPC
-- -----------------------------------------------------------------------------
create or replace function private.lock_open_poll(p_poll_id bigint)
returns public.polls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'open' or now() >= v_poll.closes_at then
    raise exception 'poll_closed';
  end if;
  if now() < v_poll.opens_at then
    raise exception 'poll_not_open_yet';
  end if;
  return v_poll;
end;
$$;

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
  delete from public.absences
  where group_id = v_poll.group_id and user_id = v_uid and absent_on = v_poll.poll_date;
  return v_poll;
end;
$$;

create or replace function public.force_close_poll(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls;
  v_uid   uuid;
begin
  select * into v_poll from public.polls where id = p_poll_id;
  if not found then
    raise exception 'poll_not_found';
  end if;
  v_uid := private.require_group_member(v_poll.group_id, true);
  if v_poll.status = 'open' and now() < v_poll.opens_at then
    raise exception 'poll_not_open_yet';
  end if;
  perform private.close_poll(p_poll_id, 'forced', v_uid);
end;
$$;

-- -----------------------------------------------------------------------------
-- 3. Scheduler and shortlist
-- -----------------------------------------------------------------------------
create or replace function private.open_due_polls()
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_ids  bigint[];
  v_id   bigint;
begin
  with ins as (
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
    where g.auto_polls
      and extract(isodow from l.local_date)::smallint = any (g.workdays)
      and l.local_time >= g.poll_open_time
      and l.local_time < g.poll_close_time
      and not private.is_skip_day(g.id, l.local_date)
    on conflict (group_id, poll_date) do nothing
    returning id
  )
  select array_agg(id) into v_ids from ins;

  foreach v_id in array coalesce(v_ids, '{}') loop
    perform private.generate_shortlist(v_id);
  end loop;

  return coalesce(array_length(v_ids, 1), 0);
end;
$$;

-- The admin's picks are the whole list: no automatic slots are added.
create or replace function private.generate_shortlist(p_poll_id bigint)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll    public.polls;
  v_group   public.groups;
  v_target  int;
  v_auto    int;
  v_added   int := 0;
  v_n       int;
begin
  select * into v_poll from public.polls where id = p_poll_id;
  if not found or v_poll.status <> 'open' then
    return 0;
  end if;
  if exists (select 1 from public.poll_candidates
             where poll_id = p_poll_id and source = 'manual') then
    return 0;
  end if;
  select * into v_group from public.groups where id = v_poll.group_id;

  v_target := v_group.shortlist_favourites + v_group.shortlist_rotation + v_group.shortlist_discovery;
  select count(*) into v_auto from public.poll_candidates
  where poll_id = p_poll_id and source <> 'proposal';
  if v_auto >= v_target then
    return 0;
  end if;

  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id, 'favourite'
  from private.shortlist_pool(p_poll_id) s
  where s.fav_score is not null
    and not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by s.fav_score desc, random()
  limit greatest(v_group.shortlist_favourites - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source = 'favourite'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id, 'rotation'
  from private.shortlist_pool(p_poll_id) s
  where s.last_visit is not null
    and s.last_visit < v_poll.poll_date - v_group.rotation_window_days
    and not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by s.last_visit, random()
  limit greatest(v_group.shortlist_rotation - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source = 'rotation'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id, 'discovery'
  from private.shortlist_pool(p_poll_id) s
  where s.last_visit is null
    and not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by random()
  limit greatest(v_group.shortlist_discovery - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source = 'discovery'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  -- Slots that couldn't be filled: take the longest-unvisited of the rest.
  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id,
         case when s.last_visit is null then 'discovery' else 'rotation' end
  from private.shortlist_pool(p_poll_id) s
  where not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by s.last_visit nulls first, random()
  limit greatest(v_target - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source <> 'proposal'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  return v_added;
end;
$$;

-- Bad weather no longer drops the admin's own picks (nor proposals).
create or replace function public.apply_weather(p_poll_id bigint, p_weather jsonb, p_bad boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll   public.polls;
  v_limit  smallint;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or v_poll.status <> 'open' then
    return;
  end if;

  update public.polls
  set weather = p_weather, is_bad_weather = p_bad
  where id = p_poll_id;

  if p_bad and not v_poll.is_bad_weather then
    select bad_weather_max_walk_minutes into v_limit
    from public.groups where id = v_poll.group_id;

    delete from public.poll_candidates c
    using public.places pl
    where c.poll_id = p_poll_id
      and pl.id = c.place_id
      and c.source not in ('proposal', 'manual')
      and c.vetoed_at is null
      and pl.travel_mode = 'walk'
      and pl.walk_minutes > v_limit
      and not exists (
        select 1 from public.approvals a
        where a.poll_id = c.poll_id and a.place_id = c.place_id
      );
    perform private.generate_shortlist(p_poll_id);
  end if;
end;
$$;

-- -----------------------------------------------------------------------------
-- 4. Push jobs
-- -----------------------------------------------------------------------------
create or replace function private.queue_push_jobs()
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
             and not p.is_manual
             and not exists (select 1 from public.menus m
                             where m.group_id = p.group_id and m.menu_date = p.poll_date)
    union all
    select 'vote_nudge',
           p.closes_at - make_interval(mins => g.vote_nudge_minutes),
           p.status = 'open'
             and p.closes_at - make_interval(mins => g.vote_nudge_minutes)
                 >= p.opens_at + interval '5 minutes'
    union all
    select 'result', p.closed_at, p.status = 'closed'
    union all
    select 'rating',
           case when p.is_manual
                then greatest((p.poll_date + g.rating_prompt_time) at time zone g.timezone,
                              p.closed_at + interval '90 minutes')
                else (p.poll_date + g.rating_prompt_time) at time zone g.timezone
           end,
           p.status = 'closed' and p.outcome = 'outside' and p.winner_place_id is not null
  ) k
  where k.ok
    and k.due_at <= now()
    and k.due_at > now() - interval '15 minutes'
  on conflict (poll_id, kind) do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

-- -----------------------------------------------------------------------------
-- 5. open_poll / cancel_poll
-- -----------------------------------------------------------------------------
create function public.open_poll(
  p_group_id   uuid,
  p_closes_at  timestamptz,
  p_opens_at   timestamptz default null,
  p_place_ids  bigint[] default null
)
returns public.polls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := private.require_group_member(p_group_id, true);
  v_group  public.groups;
  v_today  date;
  v_opens  timestamptz;
  v_ids    bigint[];
  v_poll   public.polls;
begin
  -- One open_poll at a time per group.
  select * into v_group from public.groups where id = p_group_id for update;

  v_today := (now() at time zone v_group.timezone)::date;
  -- A start a moment in the past (slow request, clock skew) means now.
  v_opens := greatest(coalesce(p_opens_at, now()), now());

  if p_closes_at is null
     or (v_opens at time zone v_group.timezone)::date <> v_today
     or (p_closes_at at time zone v_group.timezone)::date <> v_today
     or p_closes_at < v_opens + interval '5 minutes' then
    raise exception 'invalid_poll_times';
  end if;

  if p_place_ids is not null then
    select coalesce(array_agg(distinct x), '{}') into v_ids
    from unnest(p_place_ids) as x
    where x is not null;

    if cardinality(v_ids) not between 2 and 20 then
      raise exception 'invalid_place_picks';
    end if;
    if (select count(*) from public.places
        where id = any (v_ids) and group_id = p_group_id and not is_archived)
       <> cardinality(v_ids) then
      raise exception 'place_not_found';
    end if;
  end if;

  if exists (select 1 from public.polls where group_id = p_group_id and poll_date = v_today) then
    raise exception 'poll_exists';
  end if;

  begin
    insert into public.polls (group_id, poll_date, opens_at, closes_at, is_manual, opened_by)
    values (p_group_id, v_today, v_opens, p_closes_at, true, v_uid)
    returning * into v_poll;
  exception when unique_violation then
    -- The scheduler opened today's poll in the meantime.
    raise exception 'poll_exists';
  end;

  if v_ids is not null then
    insert into public.poll_candidates (poll_id, place_id, source)
    select v_poll.id, x, 'manual' from unnest(v_ids) as x;
  else
    perform private.generate_shortlist(v_poll.id);
  end if;

  -- Weather now rather than at the next 5-minute run (sent after commit).
  perform private.call_edge_function('weather');

  return v_poll;
end;
$$;

comment on function public.open_poll(uuid, timestamptz, timestamptz, bigint[]) is
  'Admin opens today''s poll by hand: start now or later today, close before midnight, '
  'with the usual shortlist (p_place_ids null) or 2-20 picked places.';

revoke execute on function public.open_poll(uuid, timestamptz, timestamptz, bigint[]) from public, anon;
grant execute on function public.open_poll(uuid, timestamptz, timestamptz, bigint[]) to authenticated;

-- Deletes a poll that hasn't started yet (nobody could vote on it).
create function public.cancel_poll(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found then
    raise exception 'poll_not_found';
  end if;
  perform private.require_group_member(v_poll.group_id, true);
  if v_poll.status <> 'open' or now() >= v_poll.opens_at then
    raise exception 'poll_already_open';
  end if;
  delete from public.polls where id = p_poll_id;
end;
$$;

revoke execute on function public.cancel_poll(bigint) from public, anon;
grant execute on function public.cancel_poll(bigint) to authenticated;

-- -----------------------------------------------------------------------------
-- 6. The setting: group settings and group creation
-- -----------------------------------------------------------------------------
create function public.set_auto_polls(p_group_id uuid, p_on boolean)
returns public.groups
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_group public.groups;
begin
  perform private.require_group_member(p_group_id, true);
  update public.groups
  set auto_polls = coalesce(p_on, true)
  where id = p_group_id
  returning * into v_group;
  return v_group;
end;
$$;

revoke execute on function public.set_auto_polls(uuid, boolean) from public, anon;
grant execute on function public.set_auto_polls(uuid, boolean) to authenticated;

drop function public.create_group(text, smallint[], time, time, time, double precision, double precision);

create function public.create_group(
  p_name               text,
  p_workdays           smallint[] default '{1,2,3,4,5}',
  p_poll_open_time     time default '10:30',
  p_menu_reminder_time time default '10:45',
  p_poll_close_time    time default '11:45',
  p_office_lat         double precision default null,
  p_office_lng         double precision default null,
  p_auto_polls         boolean default true
)
returns public.groups
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := private.require_profile();
  v_auto      boolean := coalesce(p_auto_polls, true);
  v_workdays  smallint[] := '{1,2,3,4,5}';
  v_open      time := '10:30';
  v_reminder  time := '10:45';
  v_close     time := '11:45';
  v_group     public.groups;
begin
  -- Without automatic polls the schedule isn't asked for: keep the defaults,
  -- which apply if the setting is turned on later.
  if v_auto then
    -- Sorted, without duplicates; at least one ISO weekday (1 = Monday).
    select coalesce(array_agg(distinct d order by d), '{}')
    into v_workdays
    from unnest(p_workdays) as d;

    if cardinality(v_workdays) = 0
       or not v_workdays <@ '{1,2,3,4,5,6,7}'::smallint[]
       or p_poll_open_time is null
       or p_menu_reminder_time is null
       or p_poll_close_time is null
       or not (p_poll_open_time <= p_menu_reminder_time
               and p_menu_reminder_time < p_poll_close_time) then
      raise exception 'invalid_schedule';
    end if;
    v_open := p_poll_open_time;
    v_reminder := p_menu_reminder_time;
    v_close := p_poll_close_time;
  end if;

  if (p_office_lat is null) <> (p_office_lng is null)
     or p_office_lat not between -90 and 90
     -- NaN sorts above every number in Postgres, so it fails these too.
     or p_office_lng not between -180 and 180 then
    raise exception 'invalid_location';
  end if;

  perform private.lock_user(v_uid);
  if (select count(*) from public.group_members where user_id = v_uid) >= 10 then
    raise exception 'group_limit_reached';
  end if;

  insert into public.groups (
    name, invite_code, created_by,
    workdays, poll_open_time, menu_reminder_time, poll_close_time,
    office_lat, office_lng, auto_polls
  )
  values (
    trim(p_name), private.new_invite_code(), v_uid,
    v_workdays, v_open, v_reminder, v_close,
    p_office_lat, p_office_lng, v_auto
  )
  returning * into v_group;

  insert into public.group_members (group_id, user_id, role)
  values (v_group.id, v_uid, 'admin');

  return v_group;
end;
$$;

revoke execute on function public.create_group(
  text, smallint[], time, time, time, double precision, double precision, boolean
) from public, anon;
grant execute on function public.create_group(
  text, smallint[], time, time, time, double precision, double precision, boolean
) to authenticated;
