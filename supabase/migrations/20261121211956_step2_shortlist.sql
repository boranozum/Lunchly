-- =============================================================================
-- Step 2: automatic shortlist (F-40) and absences
--
-- * When a poll opens, private.generate_shortlist fills poll_candidates from
--   the group's curated places, using the group's slot counts:
--     favourites  highest 👍 ratio after past visits, else approval share
--     rotation    not visited in the last rotation_window_days
--     discovery   curated places nobody has been to yet
--   If a slot can't be filled, the rest of the eligible places fill it, so a
--   small list still gives a full shortlist.
--   Filters: not archived, walking time ≤ the group's max (bad-weather max on
--   bad-weather days; unknown walking time is allowed), not yesterday's winner.
--   Divergences from the spec: this runs in the database rather than an Edge
--   Function, "discovery" uses never-visited curated places instead of a live
--   Google Places query, and opening hours aren't checked (not stored).
-- * Marking yourself out also withdraws your Step 2 approvals and super-like,
--   like it already does for Step 1. A veto stays (it changed the list for
--   everyone).
-- * Any Step 2 action (approve, super-like, veto, propose) means you're joining
--   today, so it clears your absence, as a Step 1 vote already does.
-- =============================================================================

-- Eligible places for a poll, with the history the slots are chosen by.
create function private.shortlist_pool(p_poll_id bigint)
returns table (place_id bigint, last_visit date, fav_score numeric)
language sql
stable
security definer
set search_path = ''
as $$
  with poll as (
    select p.id, p.group_id, p.poll_date,
           case when p.is_bad_weather then g.bad_weather_max_walk_minutes
                else g.max_walk_minutes end as max_walk
    from public.polls p
    join public.groups g on g.id = p.group_id
    where p.id = p_poll_id
  )
  select pl.id,
         (select max(v.poll_date) from public.polls v
          where v.winner_place_id = pl.id and v.status = 'closed' and v.id <> poll.id),
         coalesce(
           -- 👍 share of post-lunch ratings after visits here
           (select avg((r.rating + 1) / 2.0)
            from public.lunch_ratings r
            join public.polls v on v.id = r.poll_id
            where v.winner_place_id = pl.id),
           -- share of Step 2 voters who approved it when it was on the list
           (select sum(x.approved)::numeric / nullif(sum(x.voters), 0)
            from (
              select (select count(*) from public.approvals a
                      where a.poll_id = c.poll_id and a.place_id = c.place_id) as approved,
                     (select count(distinct a.user_id) from public.approvals a
                      where a.poll_id = c.poll_id) as voters
              from public.poll_candidates c
              join public.polls v on v.id = c.poll_id
              where c.place_id = pl.id
                and c.vetoed_at is null
                and v.status = 'closed'
                and v.outcome <> 'no_decision'
            ) x)
         )
  from poll
  join public.places pl on pl.group_id = poll.group_id
  where not pl.is_archived
    and (pl.walk_minutes is null or pl.walk_minutes <= poll.max_walk)
    and not exists (
      select 1 from public.polls y
      where y.group_id = poll.group_id
        and y.poll_date = poll.poll_date - 1
        and y.winner_place_id = pl.id
    );
$$;

-- Fills a poll's shortlist. Safe to call again: existing entries stay and
-- only missing slots are filled. Returns the number of places added.
create function private.generate_shortlist(p_poll_id bigint)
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

-- Opening a poll now also generates its shortlist.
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
    where extract(isodow from l.local_date)::smallint = any (g.workdays)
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

-- Taking a Step 2 action (or any vote) means you're joining today.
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
  delete from public.absences
  where group_id = v_poll.group_id and user_id = v_uid and absent_on = v_poll.poll_date;
  return v_poll;
end;
$$;

-- Marking yourself out withdraws your Step 1 vote and your Step 2 approvals
-- (the super-like with them, so it isn't spent). A veto you made stays.
create or replace function private.absence_withdraws_vote()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from public.step1_votes v
  using public.polls p
  where p.group_id = new.group_id
    and p.poll_date = new.absent_on
    and p.status = 'open'
    and v.poll_id = p.id
    and v.user_id = new.user_id;

  delete from public.approvals a
  using public.polls p
  where p.group_id = new.group_id
    and p.poll_date = new.absent_on
    and p.status = 'open'
    and a.poll_id = p.id
    and a.user_id = new.user_id;
  return null;
end;
$$;

-- Not client-callable.
revoke execute on function private.shortlist_pool(bigint) from public, anon, authenticated;
revoke execute on function private.generate_shortlist(bigint) from public, anon, authenticated;
revoke execute on function private.open_due_polls() from public, anon, authenticated;
revoke execute on function private.lock_member_open_poll(bigint) from public, anon, authenticated;
revoke execute on function private.absence_withdraws_vote() from public, anon, authenticated;

-- Polls already open today get their shortlist now.
select private.generate_shortlist(id) from public.polls where status = 'open';
