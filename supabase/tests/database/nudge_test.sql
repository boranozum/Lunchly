-- Nudge the waiting members (F-27): nudge_waiting. Run with: supabase test db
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

-- Ana and Eda are admins, neither has voted. Bora hasn't voted, Cem is away
-- today, Dila voted, Fuat hasn't voted but turned vote reminders off.
-- Stranger is in another group. Everyone has one Android device.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f001', 'ana@test'),
  ('00000000-0000-0000-0000-00000000f002', 'bora@test'),
  ('00000000-0000-0000-0000-00000000f003', 'cem@test'),
  ('00000000-0000-0000-0000-00000000f004', 'dila@test'),
  ('00000000-0000-0000-0000-00000000f005', 'eda@test'),
  ('00000000-0000-0000-0000-00000000f006', 'fuat@test'),
  ('00000000-0000-0000-0000-00000000f009', 'stranger@test');
insert into profiles (id, display_name, locale) values
  ('00000000-0000-0000-0000-00000000f001', 'Ana', 'tr'),
  ('00000000-0000-0000-0000-00000000f002', 'Bora', 'en'),
  ('00000000-0000-0000-0000-00000000f003', 'Cem', 'tr'),
  ('00000000-0000-0000-0000-00000000f004', 'Dila', 'tr'),
  ('00000000-0000-0000-0000-00000000f005', 'Eda', 'tr'),
  ('00000000-0000-0000-0000-00000000f006', 'Fuat', 'tr'),
  ('00000000-0000-0000-0000-00000000f009', 'Stranger', 'tr');
update profiles set notify_vote_nudge = false where id = '00000000-0000-0000-0000-00000000f006';

insert into groups (id, name, invite_code, timezone) values
  ('00000000-0000-0000-0000-0000000000f1', 'Dürt', 'DURTAAAAAA', 'UTC'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other', 'DURTBBBBBB', 'UTC');
insert into group_members (group_id, user_id, role)
select '00000000-0000-0000-0000-0000000000f1', id,
       case when email in ('ana@test', 'eda@test') then 'admin' else 'member' end
from auth.users where email in ('ana@test', 'bora@test', 'cem@test', 'dila@test', 'eda@test', 'fuat@test');
insert into group_members (group_id, user_id, role)
values ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-00000000f009', 'admin');

insert into device_tokens (token, user_id, platform)
select 'tok-' || p.display_name, p.id, 'android' from profiles p where p.id::text like '%f00_';

-- An hour-long poll with 30 minutes left: before the window.
insert into polls (id, group_id, poll_date, opens_at, closes_at) overriding system value
values (910, '00000000-0000-0000-0000-0000000000f1', (now() at time zone 'UTC')::date,
        now() - interval '30 minutes', now() + interval '30 minutes');
insert into absences (group_id, user_id, absent_on)
values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000f003',
        (now() at time zone 'UTC')::date);
insert into step1_votes (poll_id, user_id, choice)
values (910, '00000000-0000-0000-0000-00000000f004', 'outside');

-- -----------------------------------------------------------------------------
-- Who may nudge, and when
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-00000000f009');
select throws_ok($$ select public.nudge_waiting(910) $$, 'poll_not_found',
  'a non-member gets poll_not_found');
select throws_ok($$ select public.nudge_waiting(999999) $$, 'poll_not_found',
  'an unknown poll gets poll_not_found');

select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select throws_ok($$ select public.nudge_waiting(910) $$, 'not_an_admin', 'members cannot nudge');

select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.nudge_waiting(910) $$, 'nudge_not_yet',
  'not before the last 10 minutes');

select pg_temp.login(null);
update polls set opens_at = now() + interval '5 minutes', closes_at = now() + interval '8 minutes' where id = 910;
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.nudge_waiting(910) $$, 'poll_not_open_yet', 'not before the poll opens');

-- A 10-minute poll: the window is the last 5 minutes.
select pg_temp.login(null);
update polls set opens_at = now() - interval '4 minutes', closes_at = now() + interval '6 minutes' where id = 910;
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.nudge_waiting(910) $$, 'nudge_not_yet',
  'a poll of 10 minutes or less: not before its last 5 minutes');
select pg_temp.login(null);
select is(private.nudge_window_start(now(), now() + interval '11 minutes'), now() + interval '1 minute',
  'a poll longer than 10 minutes: window is the last 10 minutes');
select is(private.nudge_window_start(now(), now() + interval '10 minutes'), now() + interval '5 minutes',
  'a 10-minute poll: window is the last 5 minutes');

select pg_temp.login(null);
update polls set status = 'closed', outcome = 'no_decision', closed_at = now(), close_reason = 'forced',
  opens_at = now() - interval '1 hour', closes_at = now() + interval '5 minutes' where id = 910;
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.nudge_waiting(910) $$, 'poll_closed', 'not once the poll is closed');

select pg_temp.login(null);
update polls set status = 'open', outcome = null, closed_at = null, close_reason = null,
  opens_at = now() - interval '55 minutes', closes_at = now() + interval '5 minutes' where id = 910;

-- -----------------------------------------------------------------------------
-- Nudging
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select is(public.nudge_waiting(910), 3, 'counts who is waiting: Bora, Eda and Fuat (not me, Cem or Dila)');
select pg_temp.login(null);
select is((select nudged_by from polls where id = 910), '00000000-0000-0000-0000-00000000f001'::uuid,
  'records who nudged');
select ok((select nudged_at from polls where id = 910) is not null, 'and when');
select is((select count(*)::int from private.push_jobs where poll_id = 910 and kind = 'admin_nudge'), 1,
  'queues one push job');

select pg_temp.login('00000000-0000-0000-0000-00000000f005');
select throws_ok($$ select public.nudge_waiting(910) $$, 'nudge_already_sent',
  'once per poll, whichever admin presses it');
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.nudge_waiting(910) $$, 'nudge_already_sent', 'not twice by the same admin');

-- Members can see the nudge on the poll.
select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select is((select nudged_by from polls where id = 910), '00000000-0000-0000-0000-00000000f001'::uuid,
  'members can read who nudged');
select pg_temp.login(null);

-- -----------------------------------------------------------------------------
-- The push
-- -----------------------------------------------------------------------------
create temp table nudge as
  select job from jsonb_array_elements(claim_push_jobs()) job where job ->> 'kind' = 'admin_nudge';
select is((select job ->> 'nudged_by_name' from nudge), 'Ana', 'the push names the admin');
select is((select job ->> 'closes_local' from nudge),
  to_char((now() + interval '5 minutes') at time zone 'UTC', 'HH24:MI'), 'and the closing time');
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token') from nudge, jsonb_array_elements(job -> 'recipients') r),
  '{tok-Bora,tok-Eda}'::text[],
  'to who has not voted, is not away, keeps vote reminders on, and is not the admin who nudged');

-- Nobody left to nudge.
insert into polls (id, group_id, poll_date, opens_at, closes_at) overriding system value
values (911, '00000000-0000-0000-0000-0000000000f2', (now() at time zone 'UTC')::date,
        now() - interval '55 minutes', now() + interval '5 minutes');
select pg_temp.login('00000000-0000-0000-0000-00000000f009');
select throws_ok($$ select public.nudge_waiting(911) $$, 'nobody_waiting',
  'nobody waiting except the admin: nothing to send');
select pg_temp.login(null);
select ok((select nudged_at from polls where id = 911) is null, 'a refused nudge is not used up');

-- Direct writes stay closed.
select pg_temp.login('00000000-0000-0000-0000-00000000f005');
select throws_ok($$ update polls set nudged_at = null, nudged_by = null where id = 910 $$, '42501', null,
  'admins cannot reset the nudge directly');
select pg_temp.login(null);
select ok((select nudged_at from polls where id = 910) is not null, 'the nudge stays used');

select * from finish();
rollback;
