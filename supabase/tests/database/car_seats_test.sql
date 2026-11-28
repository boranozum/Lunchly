-- Cars & seats (F-35): picking drivers at close, the not-enough-cars
-- fallback, seats, "Yola çıkıyoruz", a driver dropping out, pushes and group
-- isolation. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

create function pg_temp.login(p_uid uuid) returns void language plpgsql as $$
begin
  if p_uid is null then
    reset role;
    perform set_config('request.jwt.claims', '', true);
  else
    perform set_config('request.jwt.claims',
      json_build_object('sub', p_uid, 'role', 'authenticated')::text, true);
    set local role authenticated;
  end if;
end $$;

create function pg_temp.u(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-00000000c00' || n)::uuid
$$;
grant execute on function pg_temp.u(int) to authenticated;

-- u1..u8 in group cc1 (u1 admin), u9 in group cc2.
insert into auth.users (id, email)
select pg_temp.u(n), 'car' || n || '@test' from generate_series(1, 9) n;
insert into public.profiles (id, display_name)
select pg_temp.u(n), (array['Ayşe','Burak','Can','Deniz','Emre','Fatma','Gül','Hakan','İpek'])[n]
from generate_series(1, 9) n;

-- Cars are off by default; this group's admin has turned them on.
insert into public.groups (id, name, invite_code, car_seats_enabled) values
  ('00000000-0000-0000-0000-0000000000c1', 'cars', 'CARSEATSGG', true),
  ('00000000-0000-0000-0000-0000000000c2', 'other', 'CARSEATSHH', true);
insert into public.group_members (group_id, user_id, role)
select '00000000-0000-0000-0000-0000000000c1', pg_temp.u(n),
       case when n = 1 then 'admin' else 'member' end
from generate_series(1, 8) n;
insert into public.group_members (group_id, user_id, role)
values ('00000000-0000-0000-0000-0000000000c2', pg_temp.u(9), 'admin');

insert into public.places (id, group_id, name, drive_minutes, fixed_travel_mode)
overriding system value values
  (801, '00000000-0000-0000-0000-0000000000c1', 'Kebapçı', 12, 'drive'),
  (802, '00000000-0000-0000-0000-0000000000c1', 'Köşe', null, 'walk');

-- A poll on p_day where everyone votes outside, p_place is the only
-- candidate and users p_goers approve it. Returns its id.
create function pg_temp.poll(p_day date, p_goers int[], p_place bigint default 801)
returns bigint language plpgsql as $$
declare v_id bigint;
begin
  insert into public.polls (group_id, poll_date, opens_at, closes_at)
  values ('00000000-0000-0000-0000-0000000000c1', p_day, p_day + time '07:30', p_day + time '08:45')
  returning id into v_id;
  insert into public.step1_votes (poll_id, user_id, choice)
  select v_id, pg_temp.u(n), 'outside' from unnest(p_goers) n;
  insert into public.poll_candidates (poll_id, place_id, source)
  values (v_id, p_place, 'rotation');
  insert into public.approvals (poll_id, place_id, user_id, is_super)
  select v_id, p_place, pg_temp.u(n), false from unnest(p_goers) n;
  return v_id;
end $$;

create function pg_temp.drivers(p_poll bigint) returns table (who text, rule text)
language sql as $$
  select pr.display_name, d.rule
  from public.poll_drivers d join public.profiles pr on pr.id = d.user_id
  where d.poll_id = p_poll order by d.pick_order
$$;

-- A past outside lunch on p_day driven by p_drivers.
create function pg_temp.drove(p_day date, p_drivers int[]) returns void
language plpgsql as $$
declare v_id bigint;
begin
  insert into public.polls (group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id)
  values ('00000000-0000-0000-0000-0000000000c1', p_day, p_day + time '07:30',
          p_day + time '08:45', 'closed', 'outside', 801)
  returning id into v_id;
  insert into public.poll_drivers (poll_id, user_id, seats, pick_order, rule)
  select v_id, pg_temp.u(n), 4, row_number() over (), 'random' from unnest(p_drivers) n;
end $$;

create temp table s (name text primary key, id bigint);
grant select on s to authenticated;

-- -----------------------------------------------------------------------------
-- Car info
-- -----------------------------------------------------------------------------
select pg_temp.login(pg_temp.u(1));
select throws_ok($$ select set_car(3::smallint) $$, 'invalid_car_seats', 'car seats must be 2, 4, 5 or 7');
select lives_ok($$ select set_car(4::smallint) $$, 'a user sets their car');
select pg_temp.login(pg_temp.u(2));
select set_car(5::smallint);
select pg_temp.login(pg_temp.u(3));
select set_car(4::smallint);
select pg_temp.login(null);
select is((select car_seats from profiles where id = pg_temp.u(1)), 4::smallint, 'car saved on the profile');

update public.profiles set car_seats = 5 where id in (pg_temp.u(4), pg_temp.u(5));

select is((select travel_mode from public.places where id = 801), 'drive', 'test place is driven to');

-- -----------------------------------------------------------------------------
-- Driver order: never drove, then longest since, then fewest drives
-- -----------------------------------------------------------------------------
select pg_temp.drove('2030-12-20', '{2}');
select pg_temp.drove('2031-01-01', '{1}');

-- Goers 1-5; cars: 1 (4), 2 (5), 3 (4), 4 (5), 5 (5). 4 and 5 drove in the
-- fewest-drives scenario below only (2031-01-02 < 2031-01-06), so they count
-- as having driven on 2031-01-02.
select pg_temp.drove('2030-11-01', '{4}');
select pg_temp.drove('2031-01-02', '{4,5}');

-- Fewest drives (before 2031-01-06's history matters): goers 4-7 on
-- 2031-01-03, both cars last drove 2031-01-02, 5 has fewer drives.
insert into s values ('fewest', pg_temp.poll('2031-01-03', '{4,5,6,7}'));
select private.close_poll((select id from s where name = 'fewest'), 'deadline', null);
select results_eq($$ select * from pg_temp.drivers((select id from s where name = 'fewest')) $$,
  $$ values ('Emre'::text, 'fewest_drives'::text) $$,
  'same last drive: fewer drives goes first');

-- Main day: goers 1-5 (5 people). 3 never drove (4 seats) -> not enough;
-- then 2 (2030-12-20, 5 seats) -> 9 seats. 1 (2031-01-01) is left out.
insert into s values ('main', pg_temp.poll('2031-01-06', '{1,2,3,6,7}'));
select private.close_poll((select id from s where name = 'main'), 'deadline', null);
select results_eq($$ select * from pg_temp.drivers((select id from s where name = 'main')) $$,
  $$ values ('Can'::text, 'last_drove'::text), ('Burak', 'last_drove') $$,
  'never drove first, then longest since; until the seats cover everyone');
select is((select count(*)::int from poll_goers where poll_id = (select id from s where name = 'main') and going),
  5, 'approvers are going');
select is((select outcome from polls where id = (select id from s where name = 'main')), 'outside',
  'enough seats: still outside');
select results_eq(
  $$ select user_id, payload ->> 'rule', payload ->> 'days' from private.push_jobs
     where poll_id = (select id from s where name = 'main') and kind = 'car_driver' order by user_id $$,
  $$ values (pg_temp.u(2), 'last_drove', '17'), (pg_temp.u(3), 'last_drove', null) $$,
  'each driver gets a push with the reason');

-- -----------------------------------------------------------------------------
-- Only cars: nobody else could drive
-- -----------------------------------------------------------------------------
insert into s values ('only', pg_temp.poll('2031-01-07', '{1,6,7}'));
select private.close_poll((select id from s where name = 'only'), 'deadline', null);
select results_eq($$ select * from pg_temp.drivers((select id from s where name = 'only')) $$,
  $$ values ('Ayşe'::text, 'only_cars'::text) $$,
  'every car needed: only_cars');

-- "No car today" takes a car out of the pick.
update public.profiles set no_car_on = '2031-01-08' where id = pg_temp.u(1);
insert into s values ('nocar', pg_temp.poll('2031-01-08', '{1,3,6}'));
select private.close_poll((select id from s where name = 'nocar'), 'deadline', null);
select results_eq($$ select * from pg_temp.drivers((select id from s where name = 'nocar')) $$,
  $$ values ('Can'::text, 'only_cars'::text) $$,
  'a car marked away for the day is skipped');
update public.profiles set no_car_on = null where id = pg_temp.u(1);

-- -----------------------------------------------------------------------------
-- Not enough cars -> cafeteria
-- -----------------------------------------------------------------------------
insert into s values ('short', pg_temp.poll('2031-01-09', '{1,6,7,8,2}'));
update public.profiles set no_car_on = '2031-01-09' where id = pg_temp.u(2);
select private.close_poll((select id from s where name = 'short'), 'deadline', null);
select results_eq(
  $$ select outcome, fallback, winner_place_id, fallback_place_id, fallback_going, fallback_seats
     from polls where id = (select id from s where name = 'short') $$,
  $$ values ('cafeteria'::text, 'not_enough_cars'::text, null::bigint, 801::bigint, 5::smallint, 4::smallint) $$,
  'seats short of the people going: cafeteria, with the numbers');
select is((select count(*)::int from poll_drivers where poll_id = (select id from s where name = 'short')),
  0, 'no drivers after the fallback');
select is((select count(*)::int from poll_goers where poll_id = (select id from s where name = 'short')),
  0, 'no goers after the fallback');
update public.profiles set no_car_on = null where id = pg_temp.u(2);

-- Zero cars at all.
insert into s values ('zero', pg_temp.poll('2031-01-10', '{6,7}'));
select private.close_poll((select id from s where name = 'zero'), 'deadline', null);
select is((select fallback from polls where id = (select id from s where name = 'zero')),
  'not_enough_cars', 'no cars at all: cafeteria');

-- -----------------------------------------------------------------------------
-- Not a driving day / setting off
-- -----------------------------------------------------------------------------
insert into s values ('walk', pg_temp.poll('2031-01-13', '{6,7}', 802));
select private.close_poll((select id from s where name = 'walk'), 'deadline', null);
select results_eq(
  $$ select outcome, fallback, winner_place_id from polls where id = (select id from s where name = 'walk') $$,
  $$ values ('outside'::text, null::text, 802::bigint) $$,
  'walking place: no cars');

select col_default_is('public', 'groups', 'car_seats_enabled', 'false',
  'cars start off for every group; an admin turns them on');

select pg_temp.login(pg_temp.u(2));
select throws_ok($$ select set_car_seats_enabled('00000000-0000-0000-0000-0000000000c1', false) $$,
  'not_an_admin', 'only admins change the setting');
select pg_temp.login(pg_temp.u(1));
select lives_ok($$ select set_car_seats_enabled('00000000-0000-0000-0000-0000000000c1', false) $$,
  'admin turns cars off');
select pg_temp.login(null);
insert into s values ('off', pg_temp.poll('2031-01-14', '{6,7}'));
select private.close_poll((select id from s where name = 'off'), 'deadline', null);
select results_eq(
  $$ select outcome, fallback, winner_place_id from polls where id = (select id from s where name = 'off') $$,
  $$ values ('outside'::text, null::text, 801::bigint) $$,
  'cars off: the place stays, no fallback');
update public.groups set car_seats_enabled = true where id = '00000000-0000-0000-0000-0000000000c1';

-- -----------------------------------------------------------------------------
-- Seats on the main day: Can (4 seats: 1-3), Burak (5 seats: 1-4)
-- -----------------------------------------------------------------------------
select pg_temp.login(pg_temp.u(1));
select lives_ok($$ select take_seat((select id from s where name = 'main'), pg_temp.u(3), 1::smallint) $$,
  'a passenger takes a seat');
select pg_temp.login(pg_temp.u(6));
select throws_ok($$ select take_seat((select id from s where name = 'main'), pg_temp.u(3), 1::smallint) $$,
  'seat_taken', 'a taken seat can''t be taken');
select throws_ok($$ select take_seat((select id from s where name = 'main'), pg_temp.u(3), 4::smallint) $$,
  'seat_not_found', 'a 4-seat car has passenger seats 1-3');
select throws_ok($$ select take_seat((select id from s where name = 'main'), pg_temp.u(7), 1::smallint) $$,
  'seat_not_found', 'not a driver');
select pg_temp.login(pg_temp.u(2));
select throws_ok($$ select take_seat((select id from s where name = 'main'), pg_temp.u(3), 2::smallint) $$,
  'already_driving', 'a driver can''t be a passenger');
select pg_temp.login(pg_temp.u(1));
select take_seat((select id from s where name = 'main'), pg_temp.u(2), 2::smallint);
select results_eq(
  $$ select driver_id, seat_no from poll_car_seats where poll_id = (select id from s where name = 'main') $$,
  $$ values (pg_temp.u(2), 2::smallint) $$,
  'taking another seat moves you');

-- Someone who didn't approve takes a seat: they're going now.
select pg_temp.login(pg_temp.u(8));
select take_seat((select id from s where name = 'main'), pg_temp.u(3), 2::smallint);
select is((select going from poll_goers where poll_id = (select id from s where name = 'main') and user_id = pg_temp.u(8)),
  true, 'taking a seat means going');
select lives_ok($$ select set_going((select id from s where name = 'main'), false) $$, '"Gelmiyorum"');
select results_eq(
  $$ select (select going from poll_goers where poll_id = (select id from s where name = 'main') and user_id = pg_temp.u(8)),
            (select count(*)::int from poll_car_seats where poll_id = (select id from s where name = 'main') and user_id = pg_temp.u(8)) $$,
  $$ values (false, 0) $$,
  'not going frees the seat');

-- Outsiders and closed-but-not-driving polls.
select pg_temp.login(pg_temp.u(9));
select throws_ok($$ select take_seat((select id from s where name = 'main'), pg_temp.u(3), 3::smallint) $$,
  'poll_not_found', 'another group''s poll is not found');
select is((select count(*)::int from poll_drivers), 0, 'other groups don''t see drivers');
select is((select count(*)::int from poll_car_seats), 0, 'other groups don''t see seats');
select pg_temp.login(pg_temp.u(6));
select throws_ok($$ select take_seat((select id from s where name = 'walk'), pg_temp.u(3), 1::smallint) $$,
  'poll_not_drive', 'no seats on a walking day');
select is((select count(*)::int from poll_drivers where poll_id = (select id from s where name = 'main')),
  2, 'members see the drivers');

select pg_temp.login(pg_temp.u(6));
select throws_ok($$ insert into poll_car_seats (poll_id, driver_id, seat_no, user_id)
                   values ((select id from s where name = 'main'), pg_temp.u(3), 3, pg_temp.u(6)) $$,
  '42501', null, 'seats are written only through the RPCs');

-- -----------------------------------------------------------------------------
-- "Yola çıkıyoruz"
-- -----------------------------------------------------------------------------
select throws_ok($$ select depart((select id from s where name = 'main')) $$,
  'not_driving', 'only a driver or an admin departs');
select pg_temp.login(pg_temp.u(3));
select is(depart((select id from s where name = 'main')), 2, 'the two without a seat are placed');
select pg_temp.login(null);
select results_eq(
  $$ select pr.display_name, s.driver_id, s.seat_no, s.auto
     from poll_car_seats s join profiles pr on pr.id = s.user_id
     where s.poll_id = (select id from s where name = 'main') order by s.driver_id, s.seat_no $$,
  $$ values ('Ayşe'::text, pg_temp.u(2), 2::smallint, false),
            ('Fatma', pg_temp.u(3), 1::smallint, true),
            ('Gül', pg_temp.u(3), 2::smallint, true) $$,
  'first car first, front to back; picked seats stay');
select is((select count(*)::int from private.push_jobs
           where poll_id = (select id from s where name = 'main') and kind = 'car_seated'),
  2, 'each placed person gets a push');
select ok((select departed_at is not null and departed_by = pg_temp.u(3) from polls where id = (select id from s where name = 'main')),
  'departure is recorded');

-- -----------------------------------------------------------------------------
-- Driver drops out
-- -----------------------------------------------------------------------------
-- Burak drops: Can's 4 seats < 5 going; Ayşe (car 4) is the only one left.
select pg_temp.login(pg_temp.u(6));
select throws_ok($$ select drop_car((select id from s where name = 'main')) $$, 'not_driving',
  'only a driver can drop their car');
select pg_temp.login(pg_temp.u(2));
select lives_ok($$ select drop_car((select id from s where name = 'main')) $$, '"Bugün alamam"');
select pg_temp.login(null);
select results_eq($$ select * from pg_temp.drivers((select id from s where name = 'main')) $$,
  $$ values ('Can'::text, 'last_drove'::text), ('Ayşe', 'only_cars') $$,
  'the next candidate is picked');
select is((select no_car_on from profiles where id = pg_temp.u(2)), '2031-01-06'::date,
  'dropping marks the car away for the day');
select results_eq(
  $$ select kind, user_id from private.push_jobs
     where poll_id = (select id from s where name = 'main') and kind in ('car_reseat', 'car_new_driver') $$,
  $$ values ('car_new_driver'::text, pg_temp.u(1)) $$,
  'the new driver hears it; their old seat push is skipped');

-- Ayşe drops too: nobody left -> cafeteria for everyone.
select pg_temp.login(pg_temp.u(1));
select drop_car((select id from s where name = 'main'));
select pg_temp.login(null);
select results_eq(
  $$ select outcome, fallback, fallback_place_id from polls where id = (select id from s where name = 'main') $$,
  $$ values ('cafeteria'::text, 'not_enough_cars'::text, 801::bigint) $$,
  'no replacement: the day turns into cafeteria');
select is((select count(*)::int from private.push_jobs
           where poll_id = (select id from s where name = 'main') and kind = 'car_cafeteria' and user_id is null),
  1, 'everyone hears about it');

-- set_no_car_today while driving takes the car out too.
select pg_temp.login(pg_temp.u(1));
select throws_ok($$ select set_no_car_today('2031-01-07', true) $$, 'invalid_date',
  'only around today');
select pg_temp.login(null);

-- -----------------------------------------------------------------------------
-- Pushes: car jobs go to one person; drivers skip the plain result
-- -----------------------------------------------------------------------------
insert into device_tokens (token, user_id, platform)
select 'tok-' || n, pg_temp.u(n), 'android' from generate_series(1, 8) n;
update private.push_jobs set sent_at = now();
update public.polls set closed_at = now() where id = (select id from s where name = 'only');
select private.queue_push_jobs();
select private.queue_car_push((select id from s where name = 'only'), pg_temp.u(1), 'car_driver',
  '{"rule":"only_cars"}');
create temp table claimed as select job from jsonb_array_elements(claim_push_jobs()) job;
select results_eq(
  $$ select r ->> 'token' from claimed, jsonb_array_elements(job -> 'recipients') r
     where job ->> 'kind' = 'car_driver' $$,
  $$ values ('tok-1'::text) $$,
  'a car push goes only to its person');
select ok(not exists (
    select 1 from claimed, jsonb_array_elements(job -> 'recipients') r
    where job ->> 'kind' = 'result' and r ->> 'token' = 'tok-1'
      and (job ->> 'poll_id')::bigint = (select id from s where name = 'only')),
  'the driver doesn''t get the plain result push');
select ok(exists (
    select 1 from claimed, jsonb_array_elements(job -> 'recipients') r
    where job ->> 'kind' = 'result' and r ->> 'token' = 'tok-6'
      and (job ->> 'poll_id')::bigint = (select id from s where name = 'only')),
  'passengers get the result push');
select is((select job -> 'payload' ->> 'rule' from claimed where job ->> 'kind' = 'car_driver'),
  'only_cars', 'the payload reaches the push function');

select * from finish();
rollback;
