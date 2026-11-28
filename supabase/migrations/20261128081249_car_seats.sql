-- Cars & seats (F-35, from TestFlight feedback 2026-11-27).
--
-- When the winner is a place the group drives to, closing picks who brings a
-- car and people pick a seat in one of the cars, like airline check-in.
--
-- * Car info is global, on profiles: car_seats (seats including the driver,
--   null = no car) and no_car_on (the one day the car isn't there).
-- * Going = everyone who approved a place in step 2 (poll_goers); taking a
--   seat also means going, "Gelmiyorum" sets going = false.
-- * Drivers (poll_drivers) are going members with a car that day, longest
--   since they last drove for this group first, then fewest drives, then
--   random, until the seats cover everyone going. The rule that decided is
--   kept; `only_cars` when every car was needed (no choice; the app shows no
--   reason then).
-- * Not enough seats -> the result is cafeteria (polls.fallback =
--   'not_enough_cars'), at close or later when a driver drops out and nobody
--   can replace them.
-- * Seats (poll_car_seats) are written only through take_seat / leave_seat /
--   depart. The driver's own seat (seat 0) isn't stored.
-- * Per-person pushes go through private.push_jobs with a user_id.

-- -----------------------------------------------------------------------------
-- 1. Columns
-- -----------------------------------------------------------------------------
alter table public.profiles
  add column car_seats smallint check (car_seats between 2 and 9),
  add column no_car_on date;

comment on column public.profiles.car_seats is
  'Seats in the user''s car including the driver; null = no car (F-35).';
comment on column public.profiles.no_car_on is
  'The day the user has no car with them ("Bugün arabam yok"); only that day counts.';

-- Off by default, for existing and new groups: shipped builds (up to 7) have
-- no way to enter a car, so every drive-to winner would fall back to
-- cafeteria. Admins turn it on in group settings › Ulaşım. Once builds with
-- the car screens are the minimum, a later migration can make new groups
-- start on.
alter table public.groups
  add column car_seats_enabled boolean not null default false;

comment on column public.groups.car_seats_enabled is
  'Pick drivers and seats on days the group drives (F-35). Off: no cars, no not-enough-cars fallback.';

alter table public.polls
  add column fallback text check (fallback in ('not_enough_cars')),
  add column fallback_place_id bigint references public.places (id) on delete set null,
  add column fallback_going smallint,
  add column fallback_seats smallint,
  add column departed_at timestamptz,
  add column departed_by uuid references public.profiles (id) on delete set null;

comment on column public.polls.fallback is
  'Why a decided outside lunch became cafeteria: not_enough_cars (F-35).';
comment on column public.polls.fallback_place_id is
  'The place that won before the fallback.';

create index polls_fallback_place_id_idx on public.polls (fallback_place_id);
create index polls_departed_by_idx on public.polls (departed_by);

-- -----------------------------------------------------------------------------
-- 2. Tables
-- -----------------------------------------------------------------------------
create table public.poll_goers (
  poll_id  bigint not null references public.polls (id) on delete cascade,
  user_id  uuid not null references public.profiles (id) on delete cascade,
  going    boolean not null default true,
  primary key (poll_id, user_id)
);

comment on table public.poll_goers is
  'Who goes to a driven-to place: approvers at close, plus anyone who takes a seat (F-35).';

create index poll_goers_user_id_idx on public.poll_goers (user_id);

create table public.poll_drivers (
  poll_id     bigint not null references public.polls (id) on delete cascade,
  user_id     uuid not null references public.profiles (id) on delete cascade,
  seats       smallint not null check (seats between 2 and 9),
  pick_order  smallint not null,
  rule        text not null check (rule in ('last_drove', 'fewest_drives', 'random', 'only_cars')),
  picked_at   timestamptz not null default now(),
  primary key (poll_id, user_id)
);

comment on table public.poll_drivers is
  'Who brings a car (F-35). Rows left at the end of the day count as a drive.';

create index poll_drivers_user_id_idx on public.poll_drivers (user_id);

create table public.poll_car_seats (
  poll_id     bigint not null,
  driver_id   uuid not null,
  seat_no     smallint not null check (seat_no >= 1),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  auto        boolean not null default false,
  created_at  timestamptz not null default now(),
  primary key (poll_id, driver_id, seat_no),
  unique (poll_id, user_id),
  foreign key (poll_id, driver_id)
    references public.poll_drivers (poll_id, user_id) on delete cascade
);

comment on table public.poll_car_seats is
  'Passenger seats (seat 1 = front; the driver''s seat 0 isn''t stored). auto = placed by "Yola çıkıyoruz".';

create index poll_car_seats_user_id_idx on public.poll_car_seats (user_id);

alter table public.poll_goers enable row level security;
alter table public.poll_drivers enable row level security;
alter table public.poll_car_seats enable row level security;

revoke all on public.poll_goers, public.poll_drivers, public.poll_car_seats from anon;
revoke insert, update, delete on public.poll_goers, public.poll_drivers, public.poll_car_seats
  from authenticated;

create policy "members read poll goers" on public.poll_goers
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));
create policy "members read poll drivers" on public.poll_drivers
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));
create policy "members read car seats" on public.poll_car_seats
  for select to authenticated
  using (poll_id in (select p.id from public.polls p where p.group_id in (select private.my_group_ids())));

alter publication supabase_realtime add table public.poll_goers;
alter publication supabase_realtime add table public.poll_drivers;
alter publication supabase_realtime add table public.poll_car_seats;

-- -----------------------------------------------------------------------------
-- 3. Push jobs for one person
-- -----------------------------------------------------------------------------
alter table private.push_jobs
  add column user_id uuid references public.profiles (id) on delete cascade,
  add column payload jsonb;

alter table private.push_jobs drop constraint push_jobs_kind_check;
alter table private.push_jobs add constraint push_jobs_kind_check
  check (kind in ('poll_open', 'menu_reminder', 'vote_nudge', 'result', 'rating',
                  'car_driver', 'car_seated', 'car_reseat', 'car_new_driver', 'car_cafeteria'));

-- One job per poll and kind for the group-wide ones; a person can get several.
alter table private.push_jobs drop constraint push_jobs_poll_id_kind_key;
create unique index push_jobs_poll_kind_key on private.push_jobs (poll_id, kind)
  where user_id is null;
create index push_jobs_user_id_idx on private.push_jobs (user_id);

create function private.queue_car_push(p_poll_id bigint, p_user_id uuid, p_kind text, p_payload jsonb default '{}')
returns void
language sql
security definer
set search_path = ''
as $$
  insert into private.push_jobs (poll_id, kind, user_id, payload)
  values (p_poll_id, p_kind, p_user_id, p_payload);
$$;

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
  on conflict (poll_id, kind) where user_id is null do nothing;

  get diagnostics v_count = row_count;
  return v_count;
end;
$$;

revoke execute on function private.queue_car_push(bigint, uuid, text, jsonb) from public, anon, authenticated;
revoke execute on function private.queue_push_jobs() from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 4. Picking drivers
-- -----------------------------------------------------------------------------

-- Going members with a car that day who aren't driving yet, with how long
-- since they last drove for this group and how often.
create function private.driver_candidates(p_poll_id bigint)
returns table (user_id uuid, seats smallint, last_drove date, drives int)
language sql
stable
security definer
set search_path = ''
as $$
  select g.user_id, pr.car_seats, h.last_drove, coalesce(h.drives, 0)::int
  from public.poll_goers g
  join public.polls p on p.id = g.poll_id
  join public.profiles pr on pr.id = g.user_id
  left join lateral (
    select max(op.poll_date) as last_drove, count(*) as drives
    from public.poll_drivers d
    join public.polls op on op.id = d.poll_id
    where d.user_id = g.user_id
      and op.group_id = p.group_id
      and op.poll_date < p.poll_date
      and op.outcome = 'outside'
  ) h on true
  where g.poll_id = p_poll_id
    and g.going
    and pr.car_seats is not null
    and pr.no_car_on is distinct from p.poll_date
    and not exists (select 1 from public.poll_drivers d
                    where d.poll_id = p_poll_id and d.user_id = g.user_id);
$$;

-- Picks drivers until the seats cover everyone going. Returns false, picking
-- nobody, when even every car available isn't enough.
create function private.fill_cars(p_poll_id bigint)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_going   int;
  v_seats   int;
  v_order   int;
  v_ids     uuid[];
  v_cap     smallint[];
  v_last    date[];
  v_drives  int[];
  v_n       int;
  v_k       int := 0;
  v_rule    text;
begin
  select count(*) into v_going
  from public.poll_goers where poll_id = p_poll_id and going;
  select coalesce(sum(seats), 0), coalesce(max(pick_order), 0)
  into v_seats, v_order
  from public.poll_drivers where poll_id = p_poll_id;
  if v_seats >= v_going then
    return true;
  end if;

  -- The random part of the order is drawn once, here.
  select array_agg(s.user_id order by s.rn), array_agg(s.seats order by s.rn),
         array_agg(s.last_drove order by s.rn), array_agg(s.drives order by s.rn)
  into v_ids, v_cap, v_last, v_drives
  from (
    select c.*, row_number() over (order by c.last_drove asc nulls first, c.drives, random()) as rn
    from private.driver_candidates(p_poll_id) c
  ) s;
  v_n := coalesce(cardinality(v_ids), 0);

  while v_seats < v_going and v_k < v_n loop
    v_k := v_k + 1;
    v_seats := v_seats + v_cap[v_k];
  end loop;
  if v_seats < v_going then
    return false;
  end if;

  -- Each pick is explained against the first one left out.
  for i in 1 .. v_k loop
    v_rule := case
      when v_k = v_n then 'only_cars'
      when v_last[i] is distinct from v_last[v_k + 1] then 'last_drove'
      when v_drives[i] <> v_drives[v_k + 1] then 'fewest_drives'
      else 'random'
    end;
    insert into public.poll_drivers (poll_id, user_id, seats, pick_order, rule)
    values (p_poll_id, v_ids[i], v_cap[i], v_order + i, v_rule);
  end loop;
  return true;
end;
$$;

-- The day turns into cafeteria: not enough cars. Cars and seats go.
create function private.cars_fall_back(p_poll_id bigint, p_notify boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_going  int;
  v_seats  int;
begin
  select count(*) into v_going
  from public.poll_goers where poll_id = p_poll_id and going;
  select coalesce((select sum(seats) from public.poll_drivers where poll_id = p_poll_id), 0)
       + coalesce((select sum(seats) from private.driver_candidates(p_poll_id)), 0)
  into v_seats;

  update public.polls
  set outcome           = 'cafeteria',
      fallback          = 'not_enough_cars',
      fallback_place_id = winner_place_id,
      fallback_going    = v_going,
      fallback_seats    = v_seats,
      winner_place_id   = null
  where id = p_poll_id;

  delete from public.poll_drivers where poll_id = p_poll_id;
  delete from public.poll_goers where poll_id = p_poll_id;

  if p_notify then
    insert into private.push_jobs (poll_id, kind)
    values (p_poll_id, 'car_cafeteria')
    on conflict (poll_id, kind) where user_id is null do nothing;
  end if;
end;
$$;

-- Days since the user last drove for this group before the poll's day.
create function private.days_since_drove(p_poll_id bigint, p_user_id uuid)
returns int
language sql
stable
security definer
set search_path = ''
as $$
  select p.poll_date - max(op.poll_date)
  from public.polls p
  join public.poll_drivers d on d.user_id = p_user_id
  join public.polls op on op.id = d.poll_id
  where p.id = p_poll_id
    and op.group_id = p.group_id
    and op.poll_date < p.poll_date
    and op.outcome = 'outside'
  group by p.poll_date;
$$;

-- At close: on a driving day, who's going and who drives; or the fallback.
create function private.setup_cars(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls;
begin
  select * into v_poll from public.polls where id = p_poll_id;
  if v_poll.outcome is distinct from 'outside' or v_poll.winner_place_id is null then
    return;
  end if;
  if not exists (
    select 1
    from public.places pl
    join public.groups g on g.id = v_poll.group_id
    where pl.id = v_poll.winner_place_id
      and pl.travel_mode = 'drive'
      and g.car_seats_enabled
  ) then
    return;
  end if;

  insert into public.poll_goers (poll_id, user_id)
  select distinct a.poll_id, a.user_id
  from public.approvals a
  where a.poll_id = p_poll_id
  on conflict do nothing;
  if not found then
    return;
  end if;

  if private.fill_cars(p_poll_id) then
    insert into private.push_jobs (poll_id, kind, user_id, payload)
    select p_poll_id, 'car_driver', d.user_id,
           jsonb_build_object('rule', d.rule,
                              'days', private.days_since_drove(p_poll_id, d.user_id))
    from public.poll_drivers d
    where d.poll_id = p_poll_id;
  else
    -- The result push says why.
    perform private.cars_fall_back(p_poll_id, false);
  end if;
end;
$$;

-- A driver's car leaves: its passengers lose their seats; someone else is
-- picked if the seats fall short, or the day falls back to cafeteria.
create function private.drop_driver(p_poll_id bigint, p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_name        text;
  v_passengers  uuid[];
  v_before      uuid[];
  v_id          uuid;
begin
  select display_name into v_name from public.profiles where id = p_user_id;
  select coalesce(array_agg(user_id), '{}') into v_passengers
  from public.poll_car_seats where poll_id = p_poll_id and driver_id = p_user_id;

  delete from public.poll_drivers where poll_id = p_poll_id and user_id = p_user_id;
  if not found then
    return;
  end if;

  select coalesce(array_agg(user_id), '{}') into v_before
  from public.poll_drivers where poll_id = p_poll_id;

  if not private.fill_cars(p_poll_id) then
    perform private.cars_fall_back(p_poll_id, true);
    return;
  end if;

  foreach v_id in array v_passengers loop
    -- A passenger picked to drive hears that instead.
    continue when exists (select 1 from public.poll_drivers
                          where poll_id = p_poll_id and user_id = v_id);
    perform private.queue_car_push(p_poll_id, v_id, 'car_reseat',
                                   jsonb_build_object('driver', v_name));
  end loop;
  for v_id in
    select user_id from public.poll_drivers
    where poll_id = p_poll_id and not (user_id = any (v_before))
  loop
    perform private.queue_car_push(p_poll_id, v_id, 'car_new_driver',
                                   jsonb_build_object('driver', v_name));
  end loop;
end;
$$;

revoke execute on function private.driver_candidates(bigint) from public, anon, authenticated;
revoke execute on function private.fill_cars(bigint) from public, anon, authenticated;
revoke execute on function private.cars_fall_back(bigint, boolean) from public, anon, authenticated;
revoke execute on function private.days_since_drove(bigint, uuid) from public, anon, authenticated;
revoke execute on function private.setup_cars(bigint) from public, anon, authenticated;
revoke execute on function private.drop_driver(bigint, uuid) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 5. close_poll: cars on driving days
-- -----------------------------------------------------------------------------
create or replace function private.close_poll(p_poll_id bigint, p_reason text, p_closed_by uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll       public.polls;
  v_caf        int;
  v_out        int;
  v_outcome    text;
  v_winner     bigint;
  v_tie_break  text;
  v_row        record;
  v_first      record;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or v_poll.status <> 'open' then
    return;
  end if;

  -- Step 1: majority; tie -> bad weather ? cafeteria : outside
  select
    count(*) filter (where choice = 'cafeteria'),
    count(*) filter (where choice = 'outside')
  into v_caf, v_out
  from public.step1_votes
  where poll_id = p_poll_id;

  if v_caf + v_out = 0 then
    v_outcome := 'no_decision';
  elsif v_caf > v_out then
    v_outcome := 'cafeteria';
  elsif v_out > v_caf then
    v_outcome := 'outside';
  elsif v_poll.is_bad_weather then
    v_outcome := 'cafeteria';
  else
    v_outcome := 'outside';
  end if;

  -- Step 2: approval score (super-like = 2, each veto -2; can go below 0). The top two rows tell whether a
  -- tie-break decided, and which one.
  if v_outcome = 'outside' then
    for v_row in
      select c.place_id, s.score, s.has_super, lv.last_visit, rt.avg_rating
      from public.poll_candidates c
      cross join lateral (
        select coalesce(sum(case when a.is_super then 2 else 1 end), 0)
                 - 2 * (select count(*) from public.vetoes v
                        where v.poll_id = c.poll_id and v.place_id = c.place_id) as score,
               coalesce(bool_or(a.is_super), false) as has_super
        from public.approvals a
        where a.poll_id = c.poll_id and a.place_id = c.place_id
      ) s
      cross join lateral (
        select max(p.poll_date) as last_visit
        from public.polls p
        where p.winner_place_id = c.place_id and p.status = 'closed'
      ) lv
      cross join lateral (
        select avg(r.stars) as avg_rating
        from public.lunch_ratings r
        join public.polls p on p.id = r.poll_id
        where p.winner_place_id = c.place_id
      ) rt
      where c.poll_id = p_poll_id
      order by s.score desc,
               lv.last_visit asc nulls first,
               rt.avg_rating desc nulls last,
               s.has_super desc,
               random()
      limit 2
    loop
      if v_winner is null then
        v_winner := v_row.place_id;
        v_first := v_row;
      elsif v_row.score = v_first.score then
        v_tie_break := case
          when v_row.last_visit is distinct from v_first.last_visit then 'last_visit'
          when v_row.avg_rating is distinct from v_first.avg_rating then 'rating'
          when v_row.has_super <> v_first.has_super then 'super_like'
          else 'random'
        end;
      end if;
    end loop;

    -- Outside won but the shortlist is empty -> fall back to cafeteria
    if v_winner is null then
      v_outcome := 'cafeteria';
    end if;
  end if;

  update public.polls
  set status          = 'closed',
      outcome         = v_outcome,
      winner_place_id = v_winner,
      tie_break       = v_tie_break,
      closed_at       = now(),
      closed_by       = p_closed_by,
      close_reason    = p_reason
  where id = p_poll_id;

  -- Driving day: drivers, or cafeteria when the cars don't have the seats.
  perform private.setup_cars(p_poll_id);
end;
$$;

-- -----------------------------------------------------------------------------
-- 6. Client RPCs
-- -----------------------------------------------------------------------------

-- A closed poll the caller's group drives to today, locked.
create function private.lock_car_poll(p_poll_id bigint)
returns public.polls
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls;
begin
  select * into v_poll from public.polls where id = p_poll_id for update;
  if not found or not exists (
    select 1 from public.group_members
    where group_id = v_poll.group_id and user_id = (select auth.uid())
  ) then
    raise exception 'poll_not_found';
  end if;
  if v_poll.status <> 'closed'
     or v_poll.outcome is distinct from 'outside'
     or not exists (select 1 from public.poll_drivers where poll_id = p_poll_id) then
    raise exception 'poll_not_drive';
  end if;
  return v_poll;
end;
$$;
revoke execute on function private.lock_car_poll(bigint) from public, anon, authenticated;

-- The user's car: seats including the driver (2, 4, 5 or 7), or null for none.
create function public.set_car(p_seats smallint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid uuid := private.require_profile();
begin
  if p_seats is not null and p_seats not in (2, 4, 5, 7) then
    raise exception 'invalid_car_seats';
  end if;
  update public.profiles set car_seats = p_seats where id = v_uid;
end;
$$;
revoke execute on function public.set_car(smallint) from public, anon;
grant execute on function public.set_car(smallint) to authenticated;

-- "Bugün arabam yok" for p_date (the user's local today). Turning it on
-- while driving that day takes the car out, as drop_car does.
create function public.set_no_car_today(p_date date, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid   uuid := private.require_profile();
  v_poll  bigint;
begin
  if p_date is null or p_date not between current_date - 1 and current_date + 1 then
    raise exception 'invalid_date';
  end if;
  update public.profiles
  set no_car_on = case when p_on then p_date end
  where id = v_uid;

  if p_on then
    for v_poll in
      select p.id
      from public.poll_drivers d
      join public.polls p on p.id = d.poll_id
      where d.user_id = v_uid and p.poll_date = p_date and p.status = 'closed'
      order by p.id
    loop
      perform 1 from public.polls where id = v_poll for update;
      perform private.drop_driver(v_poll, v_uid);
    end loop;
  end if;
end;
$$;
revoke execute on function public.set_no_car_today(date, boolean) from public, anon;
grant execute on function public.set_no_car_today(date, boolean) to authenticated;

-- "Gelmiyorum" (false) or back in (true). Not going frees the seat; a driver
-- who isn't going takes the car out.
create function public.set_going(p_poll_id bigint, p_going boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll  public.polls := private.lock_car_poll(p_poll_id);
  v_uid   uuid := (select auth.uid());
begin
  insert into public.poll_goers (poll_id, user_id, going)
  values (p_poll_id, v_uid, coalesce(p_going, true))
  on conflict (poll_id, user_id) do update set going = excluded.going;

  if not coalesce(p_going, true) then
    delete from public.poll_car_seats where poll_id = p_poll_id and user_id = v_uid;
    perform private.drop_driver(p_poll_id, v_uid);
  end if;
end;
$$;
revoke execute on function public.set_going(bigint, boolean) from public, anon;
grant execute on function public.set_going(bigint, boolean) to authenticated;

-- Takes a passenger seat (or moves to it). Taking a seat means going.
create function public.take_seat(p_poll_id bigint, p_driver_id uuid, p_seat_no smallint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll   public.polls := private.lock_car_poll(p_poll_id);
  v_uid    uuid := (select auth.uid());
  v_seats  smallint;
  v_who    uuid;
begin
  select seats into v_seats
  from public.poll_drivers where poll_id = p_poll_id and user_id = p_driver_id;
  if not found or p_seat_no is null or p_seat_no < 1 or p_seat_no >= v_seats then
    raise exception 'seat_not_found';
  end if;
  if exists (select 1 from public.poll_drivers where poll_id = p_poll_id and user_id = v_uid) then
    raise exception 'already_driving';
  end if;

  select user_id into v_who
  from public.poll_car_seats
  where poll_id = p_poll_id and driver_id = p_driver_id and seat_no = p_seat_no;
  if v_who = v_uid then
    return;
  elsif v_who is not null then
    raise exception 'seat_taken';
  end if;

  delete from public.poll_car_seats where poll_id = p_poll_id and user_id = v_uid;
  insert into public.poll_car_seats (poll_id, driver_id, seat_no, user_id)
  values (p_poll_id, p_driver_id, p_seat_no, v_uid);

  insert into public.poll_goers (poll_id, user_id, going)
  values (p_poll_id, v_uid, true)
  on conflict (poll_id, user_id) do update set going = true;
end;
$$;
revoke execute on function public.take_seat(bigint, uuid, smallint) from public, anon;
grant execute on function public.take_seat(bigint, uuid, smallint) to authenticated;

create function public.leave_seat(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls := private.lock_car_poll(p_poll_id);
begin
  delete from public.poll_car_seats
  where poll_id = p_poll_id and user_id = (select auth.uid());
end;
$$;
revoke execute on function public.leave_seat(bigint) from public, anon;
grant execute on function public.leave_seat(bigint) to authenticated;

-- "Bugün alamam": the driver has no car today. They stay going.
create function public.drop_car(p_poll_id bigint)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll public.polls := private.lock_car_poll(p_poll_id);
  v_uid  uuid := (select auth.uid());
begin
  if not exists (select 1 from public.poll_drivers where poll_id = p_poll_id and user_id = v_uid) then
    raise exception 'not_driving';
  end if;
  update public.profiles set no_car_on = v_poll.poll_date where id = v_uid;
  perform private.drop_driver(p_poll_id, v_uid);
end;
$$;
revoke execute on function public.drop_car(bigint) from public, anon;
grant execute on function public.drop_car(bigint) to authenticated;

-- "Yola çıkıyoruz" (a driver or an admin): everyone going without a seat
-- goes into the empty seats, cars in pick order, front to back. Returns how
-- many were placed. Can be pressed again; picked seats never move.
create function public.depart(p_poll_id bigint)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll    public.polls := private.lock_car_poll(p_poll_id);
  v_uid     uuid := (select auth.uid());
  v_user    record;
  v_seat    record;
  v_placed  int := 0;
begin
  if not exists (select 1 from public.poll_drivers where poll_id = p_poll_id and user_id = v_uid)
     and not exists (select 1 from public.group_members
                     where group_id = v_poll.group_id and user_id = v_uid and role = 'admin') then
    raise exception 'not_driving';
  end if;

  for v_user in
    select g.user_id
    from public.poll_goers g
    join public.profiles pr on pr.id = g.user_id
    where g.poll_id = p_poll_id
      and g.going
      and not exists (select 1 from public.poll_drivers d
                      where d.poll_id = p_poll_id and d.user_id = g.user_id)
      and not exists (select 1 from public.poll_car_seats s
                      where s.poll_id = p_poll_id and s.user_id = g.user_id)
    order by pr.display_name, g.user_id
  loop
    select d.user_id as driver_id, n.seat_no, d.seats, pr.display_name as driver_name
    into v_seat
    from public.poll_drivers d
    join public.profiles pr on pr.id = d.user_id
    cross join lateral generate_series(1, d.seats - 1) as n(seat_no)
    where d.poll_id = p_poll_id
      and not exists (select 1 from public.poll_car_seats s
                      where s.poll_id = p_poll_id and s.driver_id = d.user_id
                        and s.seat_no = n.seat_no)
    order by d.pick_order, n.seat_no
    limit 1;
    exit when not found;

    insert into public.poll_car_seats (poll_id, driver_id, seat_no, user_id, auto)
    values (p_poll_id, v_seat.driver_id, v_seat.seat_no, v_user.user_id, true);
    v_placed := v_placed + 1;
    perform private.queue_car_push(p_poll_id, v_user.user_id, 'car_seated',
      jsonb_build_object(
        'driver', v_seat.driver_name,
        'seat', case when v_seat.seat_no = 1 then 'front'
                     when v_seat.seats = 7 and v_seat.seat_no <= 4 then 'middle'
                     else 'back' end));
  end loop;

  update public.polls set departed_at = now(), departed_by = v_uid where id = p_poll_id;
  return v_placed;
end;
$$;
revoke execute on function public.depart(bigint) from public, anon;
grant execute on function public.depart(bigint) to authenticated;

-- Group setting "Araba ve koltuk seçimi" (admins only).
create function public.set_car_seats_enabled(p_group_id uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_group_member(p_group_id, true);
  update public.groups set car_seats_enabled = coalesce(p_on, true) where id = p_group_id;
end;
$$;
revoke execute on function public.set_car_seats_enabled(uuid, boolean) from public, anon;
grant execute on function public.set_car_seats_enabled(uuid, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- 7. claim_push_jobs: per-person car pushes; drivers get theirs instead of
--    the plain result push; the result knows about the fallback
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
                when 'result'        then pr.notify_result
                when 'rating'        then pr.notify_rating
                when 'car_cafeteria' then pr.notify_result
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
  where j.id = any (coalesce(v_ids, '{}'));

  return v_result;
end;
$$;

revoke execute on function public.claim_push_jobs() from public, anon, authenticated;
grant execute on function public.claim_push_jobs() to service_role;
