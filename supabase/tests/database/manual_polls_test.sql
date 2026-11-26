-- Manual polls: auto_polls setting, open_poll, cancel_poll. Run with: supabase test db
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

-- now() is fixed for the transaction. Use a timezone where it is not close to
-- midnight, so "in an hour" is still today.
create temp table t as
  select tz, (now() at time zone tz)::date as today, (now() at time zone tz)::time as at
  from (select case when extract(hour from now() at time zone 'UTC') between 1 and 20
                    then 'UTC' else 'Etc/GMT+6' end as tz) x;
grant select on t to authenticated;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f001', 'ada@test'),
  ('00000000-0000-0000-0000-00000000f002', 'mel@test'),
  ('00000000-0000-0000-0000-00000000f003', 'out@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000f001', 'Ada'),
  ('00000000-0000-0000-0000-00000000f002', 'Mel'),
  ('00000000-0000-0000-0000-00000000f003', 'Out');

-- M: automatic polls off, window open right now (must not matter).
-- A: automatic polls on (for the push comparison and the scheduler).
-- F: a group for the future-start poll.
-- S: a group for the "app picks" poll.
insert into public.groups (id, name, invite_code, timezone, workdays, poll_open_time, menu_reminder_time,
                           poll_close_time, rating_prompt_time, auto_polls)
select id::uuid, n, code, t.tz, '{1,2,3,4,5,6,7}', t.at - interval '1 minute', t.at - interval '1 minute',
       t.at + interval '1 hour', t.at - interval '1 minute', auto
from t, (values
  ('00000000-0000-0000-0000-0000000002a1', 'Manual M', 'MANUALMMMM', false),
  ('00000000-0000-0000-0000-0000000002b1', 'Auto A',   'MANUALAAAA', true),
  ('00000000-0000-0000-0000-0000000002c1', 'Future F', 'MANUALFFFF', false),
  ('00000000-0000-0000-0000-0000000002d1', 'Shortl S', 'MANUALSSSS', false)
) v(id, n, code, auto);

insert into public.group_members (group_id, user_id, role)
select g, u::uuid, r
from (values ('00000000-0000-0000-0000-0000000002a1'::uuid), ('00000000-0000-0000-0000-0000000002b1'),
             ('00000000-0000-0000-0000-0000000002c1'), ('00000000-0000-0000-0000-0000000002d1')) gs(g),
     (values ('00000000-0000-0000-0000-00000000f001', 'admin'),
             ('00000000-0000-0000-0000-00000000f002', 'member')) us(u, r);

-- Places in M: 9501 is a long walk, so bad weather would normally drop it.
insert into public.places (id, group_id, name, walk_minutes, is_archived)
overriding system value values
  (9501, '00000000-0000-0000-0000-0000000002a1', 'Far Walk', 12, false),
  (9502, '00000000-0000-0000-0000-0000000002a1', 'Near',      3, false),
  (9503, '00000000-0000-0000-0000-0000000002a1', 'Third',     4, false),
  (9504, '00000000-0000-0000-0000-0000000002a1', 'Archived',  4, true),
  (9505, '00000000-0000-0000-0000-0000000002b1', 'Other grp', 4, false),
  (9601, '00000000-0000-0000-0000-0000000002c1', 'F one',     4, false),
  (9602, '00000000-0000-0000-0000-0000000002c1', 'F two',     4, false),
  (9603, '00000000-0000-0000-0000-0000000002c1', 'F three',   4, false),
  (9701, '00000000-0000-0000-0000-0000000002d1', 'S one',     4, false),
  (9702, '00000000-0000-0000-0000-0000000002d1', 'S two',     4, false),
  (9703, '00000000-0000-0000-0000-0000000002d1', 'S three',   4, false);

-- -----------------------------------------------------------------------------
-- Access
-- -----------------------------------------------------------------------------
select ok(not has_function_privilege('anon', 'public.open_poll(uuid, timestamptz, timestamptz, bigint[])', 'execute'),
  'anon cannot open a poll');
select ok(has_function_privilege('authenticated', 'public.open_poll(uuid, timestamptz, timestamptz, bigint[])', 'execute'),
  'authenticated can call open_poll');
select ok(not has_function_privilege('anon', 'public.cancel_poll(bigint)', 'execute'), 'anon cannot cancel');
select ok(not has_function_privilege('anon', 'public.set_auto_polls(uuid, boolean)', 'execute'), 'anon cannot change the setting');
select ok(not has_function_privilege('anon',
  'public.create_group(text, smallint[], time, time, time, double precision, double precision, boolean)', 'execute'),
  'anon cannot create groups');

-- -----------------------------------------------------------------------------
-- The scheduler skips groups without automatic polls
-- -----------------------------------------------------------------------------
select is(private.open_due_polls(), 1, 'only the automatic group gets a scheduled poll');
select is((select count(*)::int from public.polls where group_id = '00000000-0000-0000-0000-0000000002a1'), 0,
  'no automatic poll in a group with auto_polls off');
select is((select is_manual from public.polls where group_id = '00000000-0000-0000-0000-0000000002b1'), false,
  'scheduled polls are not manual');

-- -----------------------------------------------------------------------------
-- set_auto_polls
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select throws_ok($$ select public.set_auto_polls('00000000-0000-0000-0000-0000000002a1', true) $$,
  'not_an_admin', 'members cannot change the setting');
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select is((public.set_auto_polls('00000000-0000-0000-0000-0000000002a1', true)).auto_polls, true, 'admin turns it on');
select is((public.set_auto_polls('00000000-0000-0000-0000-0000000002a1', false)).auto_polls, false, 'and off again');

-- -----------------------------------------------------------------------------
-- create_group
-- -----------------------------------------------------------------------------
select is((public.create_group('Default on')).auto_polls, true, 'groups have automatic polls by default');
select results_eq($$
  select auto_polls, workdays, poll_open_time, menu_reminder_time, poll_close_time
  from public.create_group('Manual only', '{}', '12:00', '09:00', '08:00', null, null, false) $$,
  $$ values (false, '{1,2,3,4,5}'::smallint[], '10:30'::time, '10:45'::time, '11:45'::time) $$,
  'with automatic polls off the schedule is ignored and the defaults are stored');
select throws_ok($$ select public.create_group('Bad', '{}', '12:00', '09:00', '08:00', null, null, true) $$,
  'invalid_schedule', 'with automatic polls on the schedule is still checked');

-- -----------------------------------------------------------------------------
-- open_poll: checks
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes') $$,
  'not_an_admin', 'members cannot open a poll');
select pg_temp.login('00000000-0000-0000-0000-00000000f003');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes') $$,
  'not_an_admin', 'outsiders cannot open a poll');

select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '4 minutes') $$,
  'invalid_poll_times', 'a poll lasts at least 5 minutes');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', null) $$,
  'invalid_poll_times', 'a closing time is required');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1',
                     ((select today from t) + 1 + time '00:05') at time zone (select tz from t)) $$,
  'invalid_poll_times', 'the poll closes before midnight');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1',
                     ((select today from t) + 1 + time '10:00') at time zone (select tz from t),
                     ((select today from t) + 1 + time '09:00') at time zone (select tz from t)) $$,
  'invalid_poll_times', 'only today''s poll can be opened');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes',
                     null, '{9501}') $$,
  'invalid_place_picks', 'at least two places');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes',
                     null, '{9501,9501}') $$,
  'invalid_place_picks', 'the same place twice counts once');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes',
                     null, '{9501,9504}') $$,
  'place_not_found', 'archived places cannot be picked');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes',
                     null, '{9501,9505}') $$,
  'place_not_found', 'places of another group cannot be picked');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002b1', now() + interval '10 minutes') $$,
  'poll_exists', 'one poll per day: the scheduled poll is already there');
select is((select count(*)::int from public.polls where group_id = '00000000-0000-0000-0000-0000000002a1'), 0,
  'failed attempts open nothing');

-- -----------------------------------------------------------------------------
-- open_poll: now, with the admin's picks
-- -----------------------------------------------------------------------------
create temp table m as
  select * from public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes',
                                 now() - interval '30 seconds', '{9501,9502}');

select results_eq($$
  select status, is_manual, opened_by, poll_date = (select today from t), opens_at = now(),
         closes_at = now() + interval '10 minutes'
  from m $$,
  $$ values ('open', true, '00000000-0000-0000-0000-00000000f001'::uuid, true, true, true) $$,
  'the poll is open now, marked manual, with its opener and closing time');
select results_eq($$ select place_id, source from public.poll_candidates
                    where poll_id = (select id from m) order by place_id $$,
  $$ values (9501::bigint, 'manual'), (9502::bigint, 'manual') $$,
  'the picks are the whole list');
select throws_ok($$ select public.open_poll('00000000-0000-0000-0000-0000000002a1', now() + interval '10 minutes') $$,
  'poll_exists', 'a second poll on the same day is refused');

reset role;
select is(private.generate_shortlist((select id from m)), 0, 'picks are not topped up');
select public.apply_weather((select id from m), '{}', true);
select is((select count(*)::int from public.poll_candidates where poll_id = (select id from m)), 2,
  'bad weather keeps the picked long walk');

-- Voting works as usual, and opening did not vote for the opener.
select is((select count(*)::int from public.step1_votes where poll_id = (select id from m)), 0,
  'opening the poll is not a vote');
select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select lives_ok($$ select public.cast_step1_vote((select id from m), 'outside') $$, 'members can vote right away');
select lives_ok($$ select public.propose_place((select id from m), 9503) $$, 'and propose a place');

-- -----------------------------------------------------------------------------
-- Push jobs for a short hand-opened poll
-- -----------------------------------------------------------------------------
reset role;
select private.queue_push_jobs();
select is((select array_agg(kind order by kind) from private.push_jobs where poll_id = (select id from m)),
  '{poll_open}'::text[], 'poll opened is sent; no menu reminder and no nudge at the start of a 10-minute poll');
select ok(exists (select 1 from private.push_jobs j join public.polls p on p.id = j.poll_id
                  where p.group_id = '00000000-0000-0000-0000-0000000002b1' and j.kind = 'menu_reminder'),
  'scheduled polls still get the menu reminder');

-- Rating prompt: the group's time has passed, but a hand-opened poll waits
-- until 90 minutes after closing.
update public.polls
set status = 'closed', outcome = 'outside', winner_place_id = 9502, closed_at = now() - interval '1 minute',
    close_reason = 'forced'
where id = (select id from m);
update public.polls
set status = 'closed', outcome = 'outside', winner_place_id = 9505, closed_at = now() - interval '1 minute',
    close_reason = 'forced'
where group_id = '00000000-0000-0000-0000-0000000002b1';
select private.queue_push_jobs();
select ok(not exists (select 1 from private.push_jobs where poll_id = (select id from m) and kind = 'rating'),
  'no rating prompt right after a hand-opened poll closes');
select ok(exists (select 1 from private.push_jobs j join public.polls p on p.id = j.poll_id
                  where p.group_id = '00000000-0000-0000-0000-0000000002b1' and j.kind = 'rating'),
  'scheduled polls keep the group''s rating time');

-- -----------------------------------------------------------------------------
-- A poll that starts later
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
create temp table f as
  select * from public.open_poll('00000000-0000-0000-0000-0000000002c1', now() + interval '60 minutes',
                                 now() + interval '30 minutes', '{9601,9602}');
grant select on f to authenticated;
select is((select opens_at from f), now() + interval '30 minutes', 'the start time is kept');

select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select throws_ok($$ select public.cast_step1_vote((select id from f), 'outside') $$,
  'poll_not_open_yet', 'no votes before the start');
select throws_ok($$ select public.set_approval((select id from f), 9601, true) $$,
  'poll_not_open_yet', 'no approvals before the start');
select throws_ok($$ select public.propose_place((select id from f), 9603) $$,
  'poll_not_open_yet', 'no proposals before the start');
select throws_ok($$ select public.cancel_poll((select id from f)) $$,
  'not_an_admin', 'members cannot cancel');

reset role;
select private.queue_push_jobs();
select ok(not exists (select 1 from private.push_jobs where poll_id = (select id from f)),
  'nothing is sent before the start');

select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_ok($$ select public.force_close_poll((select id from f)) $$,
  'poll_not_open_yet', 'a poll that has not started cannot be force-closed');
select lives_ok($$ select public.cancel_poll((select id from f)) $$, 'the admin cancels it');
select is((select count(*)::int from public.polls where group_id = '00000000-0000-0000-0000-0000000002c1'), 0,
  'the cancelled poll is gone, so the day is free again');
select throws_ok($$ select public.cancel_poll((select id from m)) $$,
  'poll_already_open', 'a poll that has started cannot be cancelled');

-- -----------------------------------------------------------------------------
-- The app picks: the usual shortlist
-- -----------------------------------------------------------------------------
create temp table s as
  select * from public.open_poll('00000000-0000-0000-0000-0000000002d1', now() + interval '15 minutes');
reset role;
select is((select count(*)::int from public.poll_candidates where poll_id = (select id from s)), 3,
  'without picks the shortlist is generated from the group''s places');
select ok(not exists (select 1 from public.poll_candidates where poll_id = (select id from s) and source = 'manual'),
  'generated candidates are not marked manual');

select * from finish();
rollback;
