-- Daily report: API usage log, the day's metrics, send-once bookkeeping.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- A day far from any real data. Turkey is UTC+3: the local day 2030-03-14
-- runs from 2030-03-13 21:00 UTC to 2030-03-14 21:00 UTC.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000d101', 'deniz@test'),
  ('00000000-0000-0000-0000-00000000d102', 'ece@test'),
  ('00000000-0000-0000-0000-00000000d103', 'fikret@test');
insert into profiles (id, display_name, created_at) values
  ('00000000-0000-0000-0000-00000000d101', 'Deniz', '2030-03-13 21:30+00'),   -- 00:30 local on the 14th
  ('00000000-0000-0000-0000-00000000d102', 'Ece',   '2030-03-14 20:59+00'),   -- 23:59 local on the 14th
  ('00000000-0000-0000-0000-00000000d103', 'Fikret', '2030-03-14 21:00+00');  -- already the 15th
insert into groups (id, name, invite_code) values
  ('00000000-0000-0000-0000-0000000000d1', 'Rapor', 'RAPORAAAAA');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d101', 'admin'),
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d102', 'member'),
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d103', 'member');
insert into places (id, group_id, name) overriding system value
values (9171, '00000000-0000-0000-0000-0000000000d1', 'Kebapçı');

insert into polls (id, group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id, is_manual, close_reason)
overriding system value values
  (9181, '00000000-0000-0000-0000-0000000000d1', '2030-03-14', '2030-03-14 07:30+00', '2030-03-14 08:45+00',
   'closed', 'outside', 9171, true, 'forced'),
  (9182, '00000000-0000-0000-0000-0000000000d1', '2030-03-13', '2030-03-13 07:30+00', '2030-03-13 08:45+00',
   'closed', 'cafeteria', null, false, 'deadline');
insert into poll_candidates (poll_id, place_id, source) values (9181, 9171, 'favourite');
insert into step1_votes (poll_id, user_id, choice) values
  (9181, '00000000-0000-0000-0000-00000000d101', 'outside'),
  (9181, '00000000-0000-0000-0000-00000000d102', 'outside'),
  (9182, '00000000-0000-0000-0000-00000000d103', 'cafeteria');
insert into approvals (poll_id, place_id, user_id, is_super) values
  (9181, 9171, '00000000-0000-0000-0000-00000000d101', true);
insert into lunch_ratings (poll_id, user_id, stars, created_at) values
  (9181, '00000000-0000-0000-0000-00000000d101', 5, '2030-03-14 10:00+00'),
  (9181, '00000000-0000-0000-0000-00000000d102', 2, '2030-03-14 10:05+00');

-- -----------------------------------------------------------------------------
-- Usage log
-- -----------------------------------------------------------------------------
select log_api_usage('gemini', 'menu_read', 1, 1200, 300, true, '00000000-0000-0000-0000-0000000000d1');
select log_api_usage('gemini', 'menu_read', 1, null, null, false, null);
select log_api_usage('google_routes', 'matrix_walk', 6, null, null, true, '00000000-0000-0000-0000-0000000000ff');
update private.api_usage set created_at = '2030-03-14 09:00+00' where created_at > now() - interval '1 minute';

select is((select group_id from private.api_usage where provider = 'google_routes'), null,
  'an unknown group id is dropped, the usage row is kept');
select throws_ok($$ select log_api_usage('openai', 'x') $$, '23514', null, 'only known providers');

-- -----------------------------------------------------------------------------
-- Metrics
-- -----------------------------------------------------------------------------
create temp table m as select daily_report_metrics('2030-03-14') j;

select is((select j->'users'->>'new' from m), '2', 'new users by the local day, both edges');
select is((select j->'polls' from m),
  '{"total": 1, "open": 0, "cafeteria": 0, "outside": 1, "no_decision": 0, "manual": 1, "forced_close": 1, "bad_weather": 0}'::jsonb,
  'only that day''s polls');
select is((select j->'votes' from m),
  '{"eligible": 3, "voters": 2, "step1": 2, "approvals": 1, "super_likes": 1, "vetoes": 0}'::jsonb,
  'votes on that day''s polls; eligible = members of groups with a poll');
select is((select j->'ratings' from m), '{"count": 2, "avg_stars": 3.50}'::jsonb, 'ratings given that day');
select is((select j->'api' from m),
  '[{"provider": "gemini", "operation": "menu_read", "calls": 2, "failed": 1, "units": 2, "input_tokens": 1200, "output_tokens": 300},
    {"provider": "google_routes", "operation": "matrix_walk", "calls": 1, "failed": 0, "units": 6, "input_tokens": null, "output_tokens": null}]'::jsonb,
  'API usage grouped by provider and operation');
select ok((select (j->'storage'->>'db_bytes')::bigint > 0 from m), 'database size');
select is((select daily_report_metrics('2030-03-12')->'api'), '[]'::jsonb, 'an empty day has no API rows');

-- -----------------------------------------------------------------------------
-- Send once
-- -----------------------------------------------------------------------------
select ok(start_daily_report('2030-03-14'), 'the first run builds the report');
select ok(not start_daily_report('2030-03-14'), 'a second run while it''s being built does not');
select finish_daily_report('2030-03-14', '{"a": 1}', 'summary', 'resend 500');
select is((select status from private.daily_reports where report_date = '2030-03-14'), 'failed', 'a failure is recorded');
select ok(start_daily_report('2030-03-14'), 'a failed report is tried again');
select finish_daily_report('2030-03-14', '{"a": 1}', 'summary');
select row_eq($$ select status, error, summary from private.daily_reports where report_date = '2030-03-14' $$,
  row('sent'::text, null::text, 'summary'::text)::record, 'sent');
select ok(not start_daily_report('2030-03-14'), 'a sent report is not sent again');
select ok(start_daily_report('2030-03-14', true), 'unless forced');

update private.api_usage set created_at = now() - interval '91 days' where provider = 'google_routes';
select finish_daily_report('2030-03-14', '{}');
select is((select count(*)::int from private.api_usage where provider = 'google_routes'), 0,
  'usage older than 90 days is dropped');

-- -----------------------------------------------------------------------------
-- Service role only
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000d101", "role": "authenticated"}';
select throws_ok($$ select daily_report_metrics('2030-03-14') $$, '42501', null, 'members can''t read the metrics');
select throws_ok($$ select log_api_usage('gemini', 'menu_read') $$, '42501', null, 'or write usage');
select throws_ok($$ select start_daily_report('2030-03-14') $$, '42501', null, 'or start a report');
reset role;

select ok((select schedule = '0 15 * * *' from cron.job where jobname = 'lunchly-daily-report'),
  'scheduled at 18:00 Turkey time');

select * from finish();
rollback;
