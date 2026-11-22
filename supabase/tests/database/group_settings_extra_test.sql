-- Holiday exceptions (F-93) and bad-weather thresholds (F-92). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000c901', 'admin@test'),
  ('00000000-0000-0000-0000-00000000c902', 'member@test');
insert into profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000c901', 'Admin'),
  ('00000000-0000-0000-0000-00000000c902', 'Member');
insert into groups (id, name, invite_code, timezone)
values ('00000000-0000-0000-0000-0000000000c9', 'Settings', 'SETTINGSAA', 'UTC');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000c9', '00000000-0000-0000-0000-00000000c901', 'admin'),
  ('00000000-0000-0000-0000-0000000000c9', '00000000-0000-0000-0000-00000000c902', 'member');
insert into holidays (holiday_date, name_tr, name_en)
values (current_date + 10, 'Test Bayramı', 'Test Day')
on conflict (holiday_date) do nothing;

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000c901", "role": "authenticated"}';

select lives_ok($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date + 10, false) $$,
  'admin opens the poll on a holiday');
select lives_ok($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date + 3, true, '  Ofis taşınması ') $$,
  'admin adds a closed day');
select results_eq($$ select holiday_date, is_skipped, note from group_holiday_overrides
                     where group_id = '00000000-0000-0000-0000-0000000000c9' order by holiday_date $$,
  $$ values (current_date + 3, true, 'Ofis taşınması'::text), (current_date + 10, false, null::text) $$,
  'both stored, note trimmed');
select lives_ok($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date + 3, null) $$,
  'an exception can be taken back');
select is((select count(*)::int from group_holiday_overrides where group_id = '00000000-0000-0000-0000-0000000000c9'), 1,
  'one left');

select throws_like($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date - 1, true) $$,
  '%date_in_past%', 'not in the past');
select throws_like($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date + 4, false) $$,
  '%not_a_holiday%', 'only imported holidays can be opened');
select throws_like($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date + 4, true, repeat('a', 81)) $$,
  '%invalid_note%', 'short notes');

select lives_ok($$ select update_weather_settings('00000000-0000-0000-0000-0000000000c9', 3, 33, 0.5, 8) $$,
  'admin sets the thresholds');
reset role;
select row_eq($$ select bad_weather_feels_like_min, bad_weather_feels_like_max, bad_weather_precip_mm_h, bad_weather_max_walk_minutes
                 from groups where id = '00000000-0000-0000-0000-0000000000c9' $$,
  row(3.0::numeric(4,1), 33.0::numeric(4,1), 0.5::numeric(4,1), 8::smallint)::record, 'saved');
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000c901", "role": "authenticated"}';
select throws_like($$ select update_weather_settings('00000000-0000-0000-0000-0000000000c9', 20, 18, 1, 5) $$,
  '%invalid_weather_settings%', 'min below max');
select throws_like($$ select update_weather_settings('00000000-0000-0000-0000-0000000000c9', 5, 35, 0, 5) $$,
  '%invalid_weather_settings%', 'some rain needed');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000c902", "role": "authenticated"}';
select throws_like($$ select set_holiday_override('00000000-0000-0000-0000-0000000000c9', current_date + 3, true) $$,
  '%not_an_admin%', 'members cannot add exceptions');
select throws_like($$ select update_weather_settings('00000000-0000-0000-0000-0000000000c9', 5, 35, 1, 5) $$,
  '%not_an_admin%', 'or change thresholds');
reset role;

select ok(not has_function_privilege('anon', 'public.set_holiday_override(uuid, date, boolean, text)', 'execute'), 'anon cannot');

select * from finish();
rollback;
