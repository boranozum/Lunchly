-- =============================================================================
-- Travel modes: walk to near places, drive to far ones (F-40, F-41, F-42)
--
-- Every place now has a walking and a driving time. A place is walked to
-- when its walk takes at most the group's walking limit
-- (groups.max_walk_minutes, 15 by default) and driven to otherwise. Members
-- can pin a place to one mode (fixed_travel_mode), e.g. walk somewhere a bit
-- farther because parking there is hopeless.
--
-- places.travel_mode holds the mode that applies, kept up to date by
-- triggers, so the app, the shortlist and push texts all read the same value.
--
-- Shortlist (F-40):
--   * walking places are always eligible on normal days (the walking limit
--     already decided they are close enough), and only up to the bad-weather
--     walking limit on bad days;
--   * driving places are eligible up to groups.max_drive_minutes, whatever
--     the weather;
--   * places without any travel time stay eligible, as before.
--
-- update_travel_settings: admins set both limits. Error codes: not_an_admin,
-- invalid_travel_settings.
-- =============================================================================

alter table public.places
  add column drive_minutes     smallint check (drive_minutes between 0 and 120),
  add column fixed_travel_mode text check (fixed_travel_mode in ('walk', 'drive')),
  add column travel_mode       text check (travel_mode in ('walk', 'drive'));

comment on column public.places.walk_minutes is
  'Walking time from the office, in minutes.';
comment on column public.places.drive_minutes is
  'Driving time from the office around lunchtime, in minutes.';
comment on column public.places.fixed_travel_mode is
  'Set by members to always walk or always drive; null decides by the walking limit.';
comment on column public.places.travel_mode is
  'The mode that applies (maintained by triggers); null when no travel time is known.';

alter table public.groups
  add column max_drive_minutes smallint not null default 15
    check (max_drive_minutes between 1 and 120);

comment on column public.groups.max_walk_minutes is
  'Places up to this many minutes on foot are walked to; farther ones are driven to.';
comment on column public.groups.max_drive_minutes is
  'Places driven to make the shortlist only up to this many minutes by car.';

-- -----------------------------------------------------------------------------
-- The mode rule
-- -----------------------------------------------------------------------------
create function private.travel_mode(
  p_walk        smallint,
  p_drive       smallint,
  p_fixed       text,
  p_walk_limit  smallint
)
returns text
language sql
immutable
set search_path = ''
as $$
  select coalesce(
    p_fixed,
    case
      when p_walk is not null then
        case when p_walk <= p_walk_limit then 'walk' else 'drive' end
      when p_drive is not null then 'drive'
    end
  );
$$;

create function private.set_place_travel_mode()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  new.travel_mode := private.travel_mode(
    new.walk_minutes, new.drive_minutes, new.fixed_travel_mode,
    (select g.max_walk_minutes from public.groups g where g.id = new.group_id)
  );
  return new;
end;
$$;

create trigger places_set_travel_mode
  before insert or update of walk_minutes, drive_minutes, fixed_travel_mode, group_id, travel_mode
  on public.places
  for each row execute function private.set_place_travel_mode();

create function private.refresh_group_travel_modes()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.places p
  set travel_mode = private.travel_mode(
        p.walk_minutes, p.drive_minutes, p.fixed_travel_mode, new.max_walk_minutes)
  where p.group_id = new.id
    and p.travel_mode is distinct from private.travel_mode(
        p.walk_minutes, p.drive_minutes, p.fixed_travel_mode, new.max_walk_minutes);
  return null;
end;
$$;

create trigger groups_refresh_travel_modes
  after update of max_walk_minutes on public.groups
  for each row
  when (old.max_walk_minutes is distinct from new.max_walk_minutes)
  execute function private.refresh_group_travel_modes();

revoke execute on function private.travel_mode(smallint, smallint, text, smallint) from public, anon, authenticated;
revoke execute on function private.set_place_travel_mode() from public, anon, authenticated;
revoke execute on function private.refresh_group_travel_modes() from public, anon, authenticated;

-- Existing places (the trigger computes the mode).
update public.places set travel_mode = null;

-- -----------------------------------------------------------------------------
-- Privileges: members set times and the pinned mode, never travel_mode itself
-- (an insert may name it, but the trigger overwrites it).
-- -----------------------------------------------------------------------------
grant update (drive_minutes, fixed_travel_mode) on public.places to authenticated;
grant update (max_drive_minutes) on public.groups to authenticated;

-- -----------------------------------------------------------------------------
-- Travel settings (admins)
-- -----------------------------------------------------------------------------
create function public.update_travel_settings(
  p_group_id   uuid,
  p_max_walk   int,
  p_max_drive  int
)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_group_member(p_group_id, true);

  if p_max_walk is null or p_max_drive is null
     or p_max_walk not between 1 and 120
     or p_max_drive not between 1 and 120 then
    raise exception 'invalid_travel_settings';
  end if;

  update public.groups
  set max_walk_minutes  = p_max_walk,
      max_drive_minutes = p_max_drive
  where id = p_group_id;
end;
$$;

revoke execute on function public.update_travel_settings(uuid, int, int) from public, anon;
grant execute on function public.update_travel_settings(uuid, int, int) to authenticated;

-- -----------------------------------------------------------------------------
-- Shortlist pool: eligibility by travel mode
-- -----------------------------------------------------------------------------
create or replace function private.shortlist_pool(p_poll_id bigint)
returns table (place_id bigint, last_visit date, fav_score numeric)
language sql
stable
security definer
set search_path = ''
as $$
  with poll as (
    select p.id, p.group_id, p.poll_date, p.is_bad_weather,
           g.bad_weather_max_walk_minutes as max_walk_bad,
           g.max_drive_minutes as max_drive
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
    and case pl.travel_mode
          when 'walk' then
            not poll.is_bad_weather
            or pl.walk_minutes is null
            or pl.walk_minutes <= poll.max_walk_bad
          when 'drive' then
            pl.drive_minutes is null or pl.drive_minutes <= poll.max_drive
          else true
        end
    and not exists (
      select 1 from public.polls y
      where y.group_id = poll.group_id
        and y.poll_date = poll.poll_date - 1
        and y.winner_place_id = pl.id
    );
$$;

revoke execute on function private.shortlist_pool(bigint) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- Weather: only walking places are too far on a bad day
-- -----------------------------------------------------------------------------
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
      and c.source <> 'proposal'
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

revoke execute on function public.apply_weather(bigint, jsonb, boolean) from public, anon, authenticated;
grant execute on function public.apply_weather(bigint, jsonb, boolean) to service_role;

-- -----------------------------------------------------------------------------
-- Push jobs: the result text says how you get there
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
              when 'rating'        then pr.notify_rating
            end
        and not exists (select 1 from public.absences a
                        where a.group_id = g.id and a.user_id = gm.user_id
                          and a.absent_on = p.poll_date)
        and (j.kind <> 'vote_nudge' or not exists (
              select 1 from public.step1_votes v
              where v.poll_id = p.id and v.user_id = gm.user_id))
        and (j.kind <> 'rating' or not (
              exists (select 1 from public.lunch_ratings r
                      where r.poll_id = p.id and r.user_id = gm.user_id)
              or exists (select 1 from private.lunch_feedback f
                         where f.poll_id = p.id and f.user_id = gm.user_id)))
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

revoke execute on function public.claim_push_jobs() from public, anon, authenticated;
grant execute on function public.claim_push_jobs() to service_role;
