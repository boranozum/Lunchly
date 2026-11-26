-- Push notifications (F-70 – F-74). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- Ana (admin, voted), Bora (hasn't voted), Cem (absent today), Dila (turned
-- off results and nudges). Everyone has one Android device.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000e001', 'ana@test'),
  ('00000000-0000-0000-0000-00000000e002', 'bora@test'),
  ('00000000-0000-0000-0000-00000000e003', 'cem@test'),
  ('00000000-0000-0000-0000-00000000e004', 'dila@test'),
  ('00000000-0000-0000-0000-00000000e009', 'stranger@test');
insert into profiles (id, display_name, locale) values
  ('00000000-0000-0000-0000-00000000e001', 'Ana', 'tr'),
  ('00000000-0000-0000-0000-00000000e002', 'Bora', 'en'),
  ('00000000-0000-0000-0000-00000000e003', 'Cem', 'tr'),
  ('00000000-0000-0000-0000-00000000e004', 'Dila', 'tr'),
  ('00000000-0000-0000-0000-00000000e009', 'Stranger', 'tr');
update profiles set notify_result = false, notify_vote_nudge = false
where id = '00000000-0000-0000-0000-00000000e004';

-- Reminder time two minutes ago (UTC group), so it is due now.
insert into groups (id, name, invite_code, timezone, poll_open_time, menu_reminder_time, poll_close_time, vote_nudge_minutes)
values ('00000000-0000-0000-0000-0000000000e1', 'Push', 'PUSHAAAAAA', 'UTC', '00:00',
        ((now() at time zone 'UTC') - interval '2 minutes')::time, '23:59', 10);
insert into group_members (group_id, user_id, role)
select '00000000-0000-0000-0000-0000000000e1', id, case when email = 'ana@test' then 'admin' else 'member' end
from auth.users where email in ('ana@test', 'bora@test', 'cem@test', 'dila@test');

insert into device_tokens (token, user_id, platform)
select 'tok-' || p.display_name, p.id, 'android' from profiles p where p.id::text like '%e00_';

insert into polls (id, group_id, poll_date, opens_at, closes_at) overriding system value
values (900, '00000000-0000-0000-0000-0000000000e1',
        ((now() at time zone 'UTC') - interval '2 minutes')::date,
        now() - interval '10 minutes', now() + interval '1 hour');
insert into absences (group_id, user_id, absent_on)
values ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-00000000e003',
        ((now() at time zone 'UTC') - interval '2 minutes')::date);
insert into step1_votes (poll_id, user_id, choice)
values (900, '00000000-0000-0000-0000-00000000e001', 'outside');

-- -----------------------------------------------------------------------------
-- Queueing
-- -----------------------------------------------------------------------------
select is(private.queue_push_jobs(), 2, 'poll opened and menu reminder are due');
select is(private.queue_push_jobs(), 0, 'each is queued once');
select is(
  (select array_agg(kind order by kind) from private.push_jobs where poll_id = 900),
  '{menu_reminder,poll_open}'::text[], 'the two due kinds');

-- -----------------------------------------------------------------------------
-- Claiming: recipients and data
-- -----------------------------------------------------------------------------
create temp table claim as select claim_push_jobs() as j;
select is(jsonb_array_length((select j from claim)), 2, 'both jobs claimed');
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token')
   from claim, jsonb_array_elements(j) job, jsonb_array_elements(job -> 'recipients') r
   where job ->> 'kind' = 'poll_open'),
  '{tok-Ana,tok-Bora,tok-Dila}'::text[], 'poll opened: everyone except who is absent');
select is(
  (select r ->> 'locale' from claim, jsonb_array_elements(j) job, jsonb_array_elements(job -> 'recipients') r
   where job ->> 'kind' = 'poll_open' and r ->> 'token' = 'tok-Bora'),
  'en', 'each recipient has their language');
select is(
  (select job ->> 'group_name' from claim, jsonb_array_elements(j) job where job ->> 'kind' = 'poll_open'),
  'Push', 'group name included');
select is(jsonb_array_length(claim_push_jobs()), 0, 'claimed jobs are not handed out twice');

select finish_push_jobs(
  (select array_agg(id) from private.push_jobs where poll_id = 900), '{tok-Ana}');
select is((select count(*)::int from private.push_jobs where poll_id = 900 and sent_at is null), 0,
  'finished jobs are marked sent');
select ok(not exists (select 1 from device_tokens where token = 'tok-Ana'), 'dead tokens are removed');
insert into device_tokens (token, user_id, platform)
values ('tok-Ana', '00000000-0000-0000-0000-00000000e001', 'android');

-- A menu stops the reminder.
delete from private.push_jobs where poll_id = 900;
insert into menus (group_id, menu_date)
values ('00000000-0000-0000-0000-0000000000e1', ((now() at time zone 'UTC') - interval '2 minutes')::date);
select private.queue_push_jobs();
select ok(not exists (select 1 from private.push_jobs where poll_id = 900 and kind = 'menu_reminder'),
  'no menu reminder once a menu is up');

-- Vote nudge: only who hasn't voted (and kept nudges on).
update polls set closes_at = now() + interval '8 minutes' where id = 900;
select private.queue_push_jobs();
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token')
   from jsonb_array_elements(claim_push_jobs()) job, jsonb_array_elements(job -> 'recipients') r
   where job ->> 'kind' = 'vote_nudge'),
  '{tok-Bora}'::text[], 'nudge goes to who has not voted');

-- Result: the decision and the place.
insert into places (id, group_id, name, walk_minutes) overriding system value
values (950, '00000000-0000-0000-0000-0000000000e1', 'Usta Dürüm', 6);
update polls set status = 'closed', outcome = 'outside', winner_place_id = 950,
  closed_at = now(), close_reason = 'deadline' where id = 900;
select private.queue_push_jobs();
create temp table res as
  select job from jsonb_array_elements(claim_push_jobs()) job where job ->> 'kind' = 'result';
select is((select job ->> 'place_name' from res), 'Usta Dürüm', 'result names the place');
select is((select (job ->> 'walk_minutes')::int from res), 6, 'with the walk');
select is((select job ->> 'travel_mode' from res), 'walk', 'and that it is walked to');
select is((select (job ->> 'going')::int from res), 1, 'and how many voted for it');
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token') from res, jsonb_array_elements(job -> 'recipients') r),
  '{tok-Ana,tok-Bora}'::text[], 'result: not to who turned results off or is absent');

-- Stale moments are never queued.
insert into polls (id, group_id, poll_date, opens_at, closes_at) overriding system value
values (901, '00000000-0000-0000-0000-0000000000e1', '2020-01-01',
        now() - interval '2 hours', now() + interval '2 hours');
update groups set menu_reminder_time = '00:00' where id = '00000000-0000-0000-0000-0000000000e1';
select private.queue_push_jobs();
select ok(not exists (select 1 from private.push_jobs where poll_id = 901),
  'a poll opened two hours ago gets no "poll opened" now');

-- Old unsent jobs expire instead of going out late.
insert into private.push_jobs (poll_id, kind, created_at) values (901, 'poll_open', now() - interval '1 hour');
select claim_push_jobs();
select ok((select sent_at is not null and claimed_at is null from private.push_jobs where poll_id = 901),
  'a job waiting over 30 minutes is dropped');

-- -----------------------------------------------------------------------------
-- Device tokens
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e002", "role": "authenticated"}';
select lives_ok($$ select register_device_token('tok-shared', 'android') $$, 'register a token');
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e001", "role": "authenticated"}';
select lives_ok($$ select register_device_token('tok-shared', 'android') $$, 'same device, other account');
select throws_ok($$ select register_device_token('tok-x', 'windows') $$, 'invalid_device_token');
reset role;
select is((select user_id from device_tokens where token = 'tok-shared'),
  '00000000-0000-0000-0000-00000000e001'::uuid, 'the token moved to the account now using the device');

-- FIDs (no colon) replace the device's old FCM registration token "<FID>:...".
insert into device_tokens (token, user_id, platform) values
  ('fid_A1:APA91b-old', '00000000-0000-0000-0000-00000000e002', 'android'),
  ('fid_A12:APA91b-other', '00000000-0000-0000-0000-00000000e002', 'android'),
  ('fidXA1:APA91b-like', '00000000-0000-0000-0000-00000000e002', 'android');
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e002", "role": "authenticated"}';
select lives_ok($$ select register_device_token('fid_A1', 'android') $$, 'register an FID');
reset role;
select ok(exists (select 1 from device_tokens where token = 'fid_A1'), 'the FID is stored');
select ok(not exists (select 1 from device_tokens where token = 'fid_A1:APA91b-old'),
  'the old token of the same device is removed');
select is((select count(*)::int from device_tokens where token in ('fid_A12:APA91b-other', 'fidXA1:APA91b-like')), 2,
  'other devices'' tokens stay, "_" is not a wildcard');
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e002", "role": "authenticated"}';
select lives_ok($$ select register_device_token('fid_B2:APA91b-token', 'android') $$, 'a full token removes nothing');
reset role;
select ok(exists (select 1 from device_tokens where token = 'fid_A1'), 'registering a token keeps FIDs');

select ok(not has_function_privilege('authenticated', 'public.claim_push_jobs()', 'execute'),
  'members cannot claim pushes');
select ok(not has_function_privilege('authenticated', 'public.finish_push_jobs(bigint[], text[])', 'execute'),
  'members cannot finish pushes');
select ok(not has_function_privilege('anon', 'public.register_device_token(text, text)', 'execute'),
  'anon cannot register tokens');
select is((select count(*)::int from cron.job where jobname = 'lunchly-push'), 1, 'push job scheduled');

select * from finish();
rollback;
