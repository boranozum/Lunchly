-- Holiday import (F-93) and weather (F-60, F-61). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- -----------------------------------------------------------------------------
-- Holidays
-- -----------------------------------------------------------------------------
select is(
  import_holidays('[
    {"date": "2031-01-01", "name_tr": "Yılbaşı", "name_en": "New Year''s Day"},
    {"date": "2031-05-01", "name_tr": "İşçi Bayramı", "name_en": "Labour Day"}
  ]'::jsonb),
  2, 'imports new holidays');
select is(
  import_holidays('[
    {"date": "2031-01-01", "name_tr": "Yılbaşı", "name_en": "New Year''s Day"},
    {"date": "2031-05-01", "name_tr": "Emek ve Dayanışma Günü", "name_en": "Labour Day"}
  ]'::jsonb),
  1, 'running it again only changes renamed days');
select is(
  (select name_tr from holidays where holiday_date = '2031-05-01'),
  'Emek ve Dayanışma Günü', 'name updated');

-- -----------------------------------------------------------------------------
-- Weather: bad weather narrows the shortlist to short walks
-- -----------------------------------------------------------------------------
insert into auth.users (id, email) values ('00000000-0000-0000-0000-00000000d001', 'wally@test');
insert into profiles (id, display_name) values ('00000000-0000-0000-0000-00000000d001', 'Wally');
insert into groups (id, name, invite_code, timezone, poll_open_time, menu_reminder_time, poll_close_time)
values ('00000000-0000-0000-0000-0000000000d1', 'Weather', 'WEATHERAAA', 'UTC', '00:00', '00:00', '23:59');
insert into group_members (group_id, user_id, role)
values ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d001', 'admin');

-- Five far places (12 min), two near ones (3 min).
insert into places (id, group_id, name, walk_minutes) overriding system value
select 800 + n, '00000000-0000-0000-0000-0000000000d1', 'Far ' || n, 12 from generate_series(1, 5) n;
insert into places (id, group_id, name, walk_minutes) overriding system value values
  (811, '00000000-0000-0000-0000-0000000000d1', 'Near 1', 3),
  (812, '00000000-0000-0000-0000-0000000000d1', 'Near 2', 3);

insert into polls (id, group_id, poll_date, opens_at, closes_at) overriding system value
values (880, '00000000-0000-0000-0000-0000000000d1', current_date, now() - interval '1 minute', now() + interval '1 hour');
-- A shortlist of the far places only; Wally approved one of them.
insert into poll_candidates (poll_id, place_id, source)
select 880, 800 + n, 'rotation' from generate_series(1, 5) n;
insert into approvals (poll_id, place_id, user_id) values (880, 801, '00000000-0000-0000-0000-00000000d001');

select apply_weather(880, '{"noon": {"temp": 14}}', false);
select is((select weather -> 'noon' ->> 'temp' from polls where id = 880), '14', 'weather stored');
select is((select count(*)::int from poll_candidates where poll_id = 880), 5, 'fine weather: list unchanged');

select apply_weather(880, '{"noon": {"temp": 2}}', true);
select ok((select is_bad_weather from polls where id = 880), 'bad weather flagged');
select is(
  (select array_agg(place_id order by place_id) from poll_candidates where poll_id = 880),
  '{801,811,812}'::bigint[],
  'bad weather: far places leave (except one someone approved), near ones fill in');

select apply_weather(880, '{"noon": {"temp": 3}}', true);
select is((select count(*)::int from poll_candidates where poll_id = 880), 3, 'staying bad changes nothing');

update polls set status = 'closed', outcome = 'no_decision' where id = 880;
select apply_weather(880, '{"noon": {"temp": 20}}', false);
select ok((select is_bad_weather from polls where id = 880), 'a closed poll is left alone');

-- -----------------------------------------------------------------------------
-- Scheduling and privileges
-- -----------------------------------------------------------------------------
select is(private.call_edge_function('weather'), null::bigint,
  'without the Vault secrets the jobs do nothing');
select is(
  (select count(*)::int from cron.job where jobname in ('lunchly-holidays', 'lunchly-weather')),
  2, 'both jobs are scheduled');

select ok(not has_function_privilege('authenticated', 'public.import_holidays(jsonb)', 'execute'),
  'members cannot import holidays');
select ok(not has_function_privilege('authenticated', 'public.apply_weather(bigint, jsonb, boolean)', 'execute'),
  'members cannot set the weather');
select ok(not has_function_privilege('anon', 'public.apply_weather(bigint, jsonb, boolean)', 'execute'),
  'anon cannot set the weather');
select ok(has_function_privilege('service_role', 'public.apply_weather(bigint, jsonb, boolean)', 'execute'),
  'the service role can');

select * from finish();
rollback;
