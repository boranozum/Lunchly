-- Daily poll schedule (F-10): opening, holidays, closing. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- now() is fixed for the whole transaction. Put the groups in a timezone where
-- it is not close to midnight, so "a minute ago" and "in an hour" are today.
create temp table t as
  select tz, (now() at time zone tz)::date as today, (now() at time zone tz)::time as at
  from (select case when extract(hour from now() at time zone 'UTC') between 1 and 21
                    then 'UTC' else 'Etc/GMT+6' end as tz) x;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'sched-admin@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000000a1', 'Admin');

-- Five groups, all open every day of the week unless noted:
--   due:      window started a minute ago      → opens
--   early:    window starts in an hour         → nothing yet
--   late:     window ended a minute ago        → nothing
--   offday:   today is not a workday           → nothing
--   holiday:  today is a public holiday        → nothing
--   unskip:   holiday, but the group un-skipped it → opens
--   extra:    group added its own skip day     → nothing
insert into public.groups (name, invite_code, timezone, workdays, poll_open_time, menu_reminder_time, poll_close_time)
select n, code, t.tz, wd,
       t.at + open_off, t.at + open_off, t.at + close_off
from t, (values
  ('due',     'TESTDUE001', '{1,2,3,4,5,6,7}'::smallint[], interval '-1 minute', interval '1 hour'),
  ('early',   'TESTEARLY1', '{1,2,3,4,5,6,7}', interval '1 hour', interval '2 hours'),
  ('late',    'TESTLATE01', '{1,2,3,4,5,6,7}', interval '-1 hour', interval '-1 minute'),
  ('offday',  'TESTOFFDAY', '{1,2,3,4,5,6,7}', interval '-1 minute', interval '1 hour'),
  ('holiday', 'TESTHOLID1', '{1,2,3,4,5,6,7}', interval '-1 minute', interval '1 hour'),
  ('unskip',  'TESTUNSKIP', '{1,2,3,4,5,6,7}', interval '-1 minute', interval '1 hour'),
  ('extra',   'TESTEXTRA1', '{1,2,3,4,5,6,7}', interval '-1 minute', interval '1 hour')
) v(n, code, wd, open_off, close_off);

-- "offday": every day except today.
update public.groups
set workdays = array(select d::smallint from generate_series(1, 7) d
                     where d <> extract(isodow from (select today from t)))
where name = 'offday';

insert into public.holidays (holiday_date, name_tr, name_en)
select today, 'Test Bayramı', 'Test Holiday' from t
on conflict (holiday_date) do nothing;
-- The shared holiday applies to every group, so give the groups that should
-- open an explicit un-skip.
insert into public.group_holiday_overrides (group_id, holiday_date, is_skipped)
select g.id, t.today, g.name = 'extra'
from public.groups g, t
where g.name in ('due', 'early', 'late', 'offday', 'unskip', 'extra');

create function pg_temp.poll_count(p_name text) returns bigint language sql as $$
  select count(*) from public.polls p join public.groups g on g.id = p.group_id
  where g.name = p_name
$$;

-- -----------------------------------------------------------------------------
-- Opening
-- -----------------------------------------------------------------------------
select is(private.open_due_polls(), 2, 'opens polls for "due" and "unskip" only');
select is(pg_temp.poll_count('due'), 1::bigint, 'due group has a poll');
select is(pg_temp.poll_count('unskip'), 1::bigint, 'un-skipped holiday opens');
select is(pg_temp.poll_count('early'), 0::bigint, 'not before the open time');
select is(pg_temp.poll_count('late'), 0::bigint, 'not after the close time');
select is(pg_temp.poll_count('offday'), 0::bigint, 'not on a day off');
select is(pg_temp.poll_count('holiday'), 0::bigint, 'not on a public holiday');
select is(pg_temp.poll_count('extra'), 0::bigint, 'not on a group''s own skip day');

select is(
  (select p.poll_date = t.today
      and p.status = 'open'
      and p.opens_at = (t.today + g.poll_open_time) at time zone g.timezone
      and p.closes_at = (t.today + g.poll_close_time) at time zone g.timezone
   from public.polls p join public.groups g on g.id = p.group_id, t
   where g.name = 'due'),
  true,
  'poll has the local date and the group''s open/close times');

select is(private.open_due_polls(), 0, 'running again opens nothing new');

-- A poll closed early is not reopened.
update public.polls set status = 'closed', outcome = 'no_decision', closed_at = now(), close_reason = 'forced'
where group_id = (select id from public.groups where name = 'due');
select is(private.open_due_polls(), 0, 'a poll closed early is not reopened');

-- -----------------------------------------------------------------------------
-- Closing via the schedule tick
-- -----------------------------------------------------------------------------
-- Move the "unskip" poll's deadline into the past.
update public.polls set closes_at = now() - interval '1 second', opens_at = now() - interval '1 hour'
where group_id = (select id from public.groups where name = 'unskip');
select lives_ok($$ select private.run_poll_schedule() $$, 'schedule tick runs');
select is(
  (select status || '/' || outcome || '/' || close_reason from public.polls
   where group_id = (select id from public.groups where name = 'unskip')),
  'closed/no_decision/deadline',
  'tick closes a poll past its deadline (no votes → no_decision)');

-- -----------------------------------------------------------------------------
-- Dropping out withdraws your vote
-- -----------------------------------------------------------------------------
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
  ('00000000-0000-0000-0000-0000000000b1', 'sched-b@test'),
  ('00000000-0000-0000-0000-0000000000c1', 'sched-c@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000000b1', 'B'),
  ('00000000-0000-0000-0000-0000000000c1', 'C');
insert into public.groups (name, invite_code, timezone, workdays, poll_open_time, menu_reminder_time, poll_close_time)
select 'vote', 'TESTVOTE01', t.tz, '{1,2,3,4,5,6,7}', t.at - interval '1 minute', t.at - interval '1 minute', t.at + interval '1 hour'
from t;
insert into public.group_members (group_id, user_id, role)
select g.id, u.id, 'member'
from public.groups g,
     (values ('00000000-0000-0000-0000-0000000000a1'::uuid), ('00000000-0000-0000-0000-0000000000b1'),
             ('00000000-0000-0000-0000-0000000000c1')) u(id)
where g.name = 'vote';
insert into public.group_holiday_overrides (group_id, holiday_date, is_skipped)
select g.id, t.today, false from public.groups g, t where g.name = 'vote';
select is(private.open_due_polls(), 1, 'opens the "vote" group''s poll');

create temp table vp as
  select p.id, g.id as group_id, p.poll_date from public.polls p join public.groups g on g.id = p.group_id
  where g.name = 'vote';
grant select on vp, t to authenticated;

-- A votes cafeteria, C votes outside, B has not voted yet.
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok(format($$ select public.cast_step1_vote(%s, 'cafeteria') $$, (select id from vp)),
  'A votes cafeteria');
select pg_temp.login('00000000-0000-0000-0000-0000000000c1');
select lives_ok(format($$ select public.cast_step1_vote(%s, 'outside') $$, (select id from vp)),
  'C votes outside');

-- C drops out: their vote is withdrawn.
select lives_ok(
  $$ insert into public.absences (group_id, user_id, absent_on)
     select group_id, '00000000-0000-0000-0000-0000000000c1', poll_date from vp $$,
  'C marks themselves out');
select pg_temp.login(null);
select is((select count(*) from public.step1_votes where poll_id = (select id from vp)), 1::bigint,
  'C''s vote is withdrawn');
select is((select status from public.polls where id = (select id from vp)), 'open',
  'still open while B has not voted');

-- B drops out too: everyone left (A) has voted, but the poll stays open
-- until its deadline.
select pg_temp.login('00000000-0000-0000-0000-0000000000b1');
select lives_ok(
  $$ insert into public.absences (group_id, user_id, absent_on)
     select group_id, '00000000-0000-0000-0000-0000000000b1', poll_date from vp $$,
  'B marks themselves out');
select pg_temp.login(null);
select is((select status from public.polls where id = (select id from vp)), 'open',
  'no early close when everyone left has voted');

-- A changes their mind; the poll is still open for that.
select pg_temp.login('00000000-0000-0000-0000-0000000000a1');
select lives_ok(format($$ select public.cast_step1_vote(%s, 'outside') $$, (select id from vp)),
  'A can still change their vote');
select pg_temp.login(null);
select ok(not exists (select 1 from pg_proc where proname = 'try_early_close'),
  'early-close function is gone');

-- -----------------------------------------------------------------------------
-- Cron job and privileges
-- -----------------------------------------------------------------------------
select is(
  (select schedule || ' ' || command from cron.job where jobname = 'lunchly-poll-schedule'),
  '* * * * *  select private.run_poll_schedule() ',
  'cron runs the schedule every minute');

select ok(not has_function_privilege('authenticated', 'private.open_due_polls()', 'execute'),
  'clients cannot open polls');
select ok(not has_function_privilege('authenticated', 'private.run_poll_schedule()', 'execute'),
  'clients cannot run the schedule');

select ok(
  exists (select 1 from pg_publication_tables
          where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'absences'),
  'absences are published to Realtime');

select * from finish();
rollback;
