-- Group settings (update_group_settings). Run with: supabase test db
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
  ('00000000-0000-0000-0000-0000000005a1', 'settings-admin@test'),
  ('00000000-0000-0000-0000-0000000005b1', 'settings-member@test'),
  ('00000000-0000-0000-0000-0000000005c1', 'settings-outsider@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000005a1', 'Admin'),
  ('00000000-0000-0000-0000-0000000005b1', 'Member'),
  ('00000000-0000-0000-0000-0000000005c1', 'Outsider');

insert into public.groups (id, name, invite_code)
values ('00000000-0000-0000-0000-00000000a5a5', 'Ofis', 'TESTSETTN1');
insert into public.group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-00000000a5a5', '00000000-0000-0000-0000-0000000005a1', 'admin'),
  ('00000000-0000-0000-0000-00000000a5a5', '00000000-0000-0000-0000-0000000005b1', 'member');

-- A valid call, shared by the checks below with one argument changed.
create function pg_temp.save(
  p_name text default '  Yeni Ad  ',
  p_workdays smallint[] default '{5,1,3,3}',
  p_open time default '11:00',
  p_reminder time default '11:15',
  p_close time default '12:30',
  p_lat double precision default 39.92,
  p_lng double precision default 32.85
) returns public.groups language sql as $$
  select public.update_group_settings(
    '00000000-0000-0000-0000-00000000a5a5', p_name, p_workdays,
    p_open, p_reminder, p_close, p_lat, p_lng)
$$;
grant execute on all functions in schema pg_temp to authenticated;

-- -----------------------------------------------------------------------------
-- Who may call it
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-0000000005b1');
select throws_like($$ select pg_temp.save() $$, '%not_an_admin%', 'members cannot change settings');

select pg_temp.login('00000000-0000-0000-0000-0000000005c1');
select throws_like($$ select pg_temp.save() $$, '%not_an_admin%', 'outsiders cannot change settings');

-- -----------------------------------------------------------------------------
-- Saving
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-0000000005a1');
select lives_ok($$ select pg_temp.save() $$, 'admin saves settings');
select pg_temp.login(null);

select results_eq(
  $$ select name, workdays, poll_open_time, menu_reminder_time, poll_close_time, office_lat, office_lng
     from public.groups where id = '00000000-0000-0000-0000-00000000a5a5' $$,
  $$ values ('Yeni Ad'::text, '{1,3,5}'::smallint[], '11:00'::time, '11:15'::time, '12:30'::time,
             39.92::double precision, 32.85::double precision) $$,
  'name trimmed, workdays sorted without duplicates, times and office saved');

select is(
  (select invite_code from public.groups where id = '00000000-0000-0000-0000-00000000a5a5'),
  'TESTSETTN1',
  'invite code untouched');

-- Clearing the office is allowed (both coordinates null).
select pg_temp.login('00000000-0000-0000-0000-0000000005a1');
select lives_ok($$ select pg_temp.save(p_lat => null, p_lng => null) $$, 'office can be cleared');

-- -----------------------------------------------------------------------------
-- Validation
-- -----------------------------------------------------------------------------
select throws_like($$ select pg_temp.save(p_name => '   ') $$, '%invalid_group_name%', 'blank name rejected');
select throws_like($$ select pg_temp.save(p_name => repeat('x', 61)) $$, '%invalid_group_name%', 'name over 60 characters rejected');
select throws_like($$ select pg_temp.save(p_name => null) $$, '%invalid_group_name%', 'null name rejected');

select throws_like($$ select pg_temp.save(p_workdays => '{}') $$, '%invalid_schedule%', 'no workdays rejected');
select throws_like($$ select pg_temp.save(p_workdays => '{0,1}') $$, '%invalid_schedule%', 'weekday 0 rejected');
select throws_like($$ select pg_temp.save(p_workdays => '{8}') $$, '%invalid_schedule%', 'weekday 8 rejected');
select throws_like($$ select pg_temp.save(p_open => '12:00', p_reminder => '12:00', p_close => '12:00') $$,
  '%invalid_schedule%', 'close must be after the reminder');
select throws_like($$ select pg_temp.save(p_open => '11:30', p_reminder => '11:15') $$,
  '%invalid_schedule%', 'reminder cannot be before the open time');
select throws_like($$ select pg_temp.save(p_close => null) $$, '%invalid_schedule%', 'times are required');

select throws_like($$ select pg_temp.save(p_lng => null) $$, '%invalid_location%', 'half a location rejected');
select throws_like($$ select pg_temp.save(p_lat => 91) $$, '%invalid_location%', 'latitude out of range rejected');
select throws_like($$ select pg_temp.save(p_lng => 'NaN'::double precision) $$, '%invalid_location%', 'NaN rejected');

-- A failed call changes nothing.
select pg_temp.login(null);
select is(
  (select name from public.groups where id = '00000000-0000-0000-0000-00000000a5a5'),
  'Yeni Ad',
  'rejected calls leave the group as it was');

-- -----------------------------------------------------------------------------
-- An open poll keeps its times
-- -----------------------------------------------------------------------------
insert into public.polls (group_id, poll_date, opens_at, closes_at)
values ('00000000-0000-0000-0000-00000000a5a5', current_date, now() - interval '10 minutes', now() + interval '1 hour');
create temp table before_poll as
  select opens_at, closes_at from public.polls where group_id = '00000000-0000-0000-0000-00000000a5a5';

select pg_temp.login('00000000-0000-0000-0000-0000000005a1');
select lives_ok($$ select pg_temp.save(p_open => '09:00', p_reminder => '09:00', p_close => '09:30') $$,
  'admin changes times while a poll is open');
select pg_temp.login(null);
select results_eq(
  $$ select opens_at, closes_at from public.polls where group_id = '00000000-0000-0000-0000-00000000a5a5' $$,
  $$ select opens_at, closes_at from before_poll $$,
  'today''s open poll keeps its times');

-- -----------------------------------------------------------------------------
-- Privileges
-- -----------------------------------------------------------------------------
select ok(not has_function_privilege('anon',
  'public.update_group_settings(uuid, text, smallint[], time, time, time, double precision, double precision)', 'execute'),
  'anon cannot call it');
select ok(has_function_privilege('authenticated',
  'public.update_group_settings(uuid, text, smallint[], time, time, time, double precision, double precision)', 'execute'),
  'signed-in users can call it');

select * from finish();
rollback;
