-- Travel modes: walk to near places, drive to far ones. Run with: supabase test db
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

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000a701', 'driver@test'),
  ('00000000-0000-0000-0000-00000000a702', 'walker@test');
insert into profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000a701', 'Driver'),
  ('00000000-0000-0000-0000-00000000a702', 'Walker');
insert into groups (id, name, invite_code, timezone, poll_open_time, menu_reminder_time, poll_close_time)
values ('00000000-0000-0000-0000-0000000000a7', 'Travel', 'TRAVELAAAA', 'UTC', '00:00', '00:00', '23:59');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-00000000a701', 'admin'),
  ('00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-00000000a702', 'member');

insert into places (id, group_id, name, walk_minutes, drive_minutes, fixed_travel_mode) overriding system value values
  (701, '00000000-0000-0000-0000-0000000000a7', 'Next door',     3,    null, null),
  (702, '00000000-0000-0000-0000-0000000000a7', 'At the limit',  15,   4,    null),
  (703, '00000000-0000-0000-0000-0000000000a7', 'Across town',   40,   9,    null),
  (704, '00000000-0000-0000-0000-0000000000a7', 'Too far',       90,   25,   null),
  (705, '00000000-0000-0000-0000-0000000000a7', 'No parking',    20,   6,    'walk'),
  (706, '00000000-0000-0000-0000-0000000000a7', 'Unknown',       null, null, null),
  (707, '00000000-0000-0000-0000-0000000000a7', 'Drive only',    null, 7,    null);

-- -----------------------------------------------------------------------------
-- The mode rule
-- -----------------------------------------------------------------------------
select results_eq(
  $$ select id, travel_mode from places where group_id = '00000000-0000-0000-0000-0000000000a7' order by id $$,
  $$ values (701::bigint, 'walk'::text), (702, 'walk'), (703, 'drive'), (704, 'drive'),
            (705, 'walk'), (706, null), (707, 'drive') $$,
  'walk up to the walking limit (15), drive beyond it; a pinned mode wins');

select pg_temp.login('00000000-0000-0000-0000-00000000a702');
select lives_ok($$ update places set fixed_travel_mode = 'drive' where id = 701 $$,
  'members can pin a mode');
select is((select travel_mode from places where id = 701), 'drive', 'pinned to drive');
select lives_ok($$ update places set fixed_travel_mode = null, walk_minutes = 17, drive_minutes = 5 where id = 701 $$,
  'members can unpin it and change the times');
select is((select travel_mode from places where id = 701), 'drive', 'beyond the limit after the change');
select throws_ok($$ update places set travel_mode = 'walk' where id = 703 $$,
  '42501', null, 'the mode itself is not writable');
select lives_ok(
  $$ insert into places (group_id, name, walk_minutes, travel_mode, created_by)
     values ('00000000-0000-0000-0000-0000000000a7', 'Sneaky', 2, 'drive', '00000000-0000-0000-0000-00000000a702') $$,
  'an insert may name a mode');
select is((select travel_mode from places where name = 'Sneaky'), 'walk', 'but the rule decides');
select throws_ok($$ update places set fixed_travel_mode = 'bike' where id = 701 $$,
  '23514', null, 'only walk or drive');
select pg_temp.login(null);
update places set walk_minutes = 3, drive_minutes = null where id = 701;
delete from places where name = 'Sneaky';
select pg_temp.login('00000000-0000-0000-0000-00000000a702');

-- -----------------------------------------------------------------------------
-- Travel settings
-- -----------------------------------------------------------------------------
select throws_like($$ select update_travel_settings('00000000-0000-0000-0000-0000000000a7', 10, 20) $$,
  '%not_an_admin%', 'members cannot change the limits');

select pg_temp.login('00000000-0000-0000-0000-00000000a701');
select throws_like($$ select update_travel_settings('00000000-0000-0000-0000-0000000000a7', 0, 20) $$,
  '%invalid_travel_settings%', 'walking limit at least 1');
select throws_like($$ select update_travel_settings('00000000-0000-0000-0000-0000000000a7', 10, 121) $$,
  '%invalid_travel_settings%', 'driving limit at most 120');
select throws_like($$ select update_travel_settings('00000000-0000-0000-0000-0000000000a7', null, 20) $$,
  '%invalid_travel_settings%', 'both required');

select lives_ok($$ select update_travel_settings('00000000-0000-0000-0000-0000000000a7', 45, 20) $$,
  'admin changes the limits');
select row_eq($$ select max_walk_minutes, max_drive_minutes from groups where id = '00000000-0000-0000-0000-0000000000a7' $$,
  row(45::smallint, 20::smallint), 'stored');
select is((select travel_mode from places where id = 703), 'walk', 'a longer walking limit: walk across town');
select lives_ok($$ select update_travel_settings('00000000-0000-0000-0000-0000000000a7', 15, 15) $$,
  'and back');
select is((select travel_mode from places where id = 703), 'drive', 'drive again');

select pg_temp.login(null);
select ok(not has_function_privilege('anon', 'public.update_travel_settings(uuid, int, int)', 'execute'),
  'anon cannot change travel settings');

-- -----------------------------------------------------------------------------
-- Shortlist eligibility
-- -----------------------------------------------------------------------------
insert into polls (id, group_id, poll_date, opens_at, closes_at) overriding system value
values (770, '00000000-0000-0000-0000-0000000000a7', current_date, now() - interval '1 minute', now() + interval '1 hour');

select is(
  (select array_agg(place_id order by place_id) from private.shortlist_pool(770)),
  '{701,702,703,705,706,707}'::bigint[],
  'normal day: every walk, drives up to 15 minutes, unknowns');

update polls set is_bad_weather = true where id = 770;
select is(
  (select array_agg(place_id order by place_id) from private.shortlist_pool(770)),
  '{701,703,706,707}'::bigint[],
  'bad day: walks up to 5 minutes, drives as before');
update polls set is_bad_weather = false where id = 770;

-- apply_weather drops far walks but keeps drives.
insert into poll_candidates (poll_id, place_id, source) values
  (770, 702, 'rotation'), (770, 703, 'rotation'), (770, 705, 'favourite');
select apply_weather(770, '{"noon": {"temp": 1}}', true);
select is(
  (select array_agg(place_id order by place_id) from poll_candidates where poll_id = 770),
  '{701,703,706,707}'::bigint[],
  'bad weather: long walks leave, the drive stays, the rest fill in');

select * from finish();
rollback;
