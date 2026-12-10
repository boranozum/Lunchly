-- Away by default ("Genelde katılmıyorum"): is_away, joining by voting or
-- day_joins, absences vs joins, set_away_by_default, nudge and push recipients.
-- Run with: supabase test db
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

-- Ana: admin, normal member. Wally: watcher who stays out. Vera: watcher who
-- votes. Jale: watcher who joins with day_joins. Ozan: normal member, away
-- today. Wally is also in group 2, where he is not a watcher.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000ab001', 'ana@test'),
  ('00000000-0000-0000-0000-0000000ab002', 'wally@test'),
  ('00000000-0000-0000-0000-0000000ab003', 'vera@test'),
  ('00000000-0000-0000-0000-0000000ab004', 'jale@test'),
  ('00000000-0000-0000-0000-0000000ab005', 'ozan@test'),
  ('00000000-0000-0000-0000-0000000ab009', 'stranger@test');
insert into public.profiles (id, display_name, locale) values
  ('00000000-0000-0000-0000-0000000ab001', 'Ana', 'tr'),
  ('00000000-0000-0000-0000-0000000ab002', 'Wally', 'tr'),
  ('00000000-0000-0000-0000-0000000ab003', 'Vera', 'tr'),
  ('00000000-0000-0000-0000-0000000ab004', 'Jale', 'tr'),
  ('00000000-0000-0000-0000-0000000ab005', 'Ozan', 'tr'),
  ('00000000-0000-0000-0000-0000000ab009', 'Stranger', 'tr');

insert into public.groups (id, name, invite_code, timezone) values
  ('00000000-0000-0000-0000-0000000abc01', 'One', 'AWAYDEFAAA', 'UTC'),
  ('00000000-0000-0000-0000-0000000abc02', 'Two', 'AWAYDEFBBB', 'UTC');
insert into public.group_members (group_id, user_id, role)
select '00000000-0000-0000-0000-0000000abc01', id,
       case when id = '00000000-0000-0000-0000-0000000ab001' then 'admin' else 'member' end
from public.profiles where id::text like '%ab00_' and id <> '00000000-0000-0000-0000-0000000ab009';
insert into public.group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000abc02', '00000000-0000-0000-0000-0000000ab002', 'admin'),
  ('00000000-0000-0000-0000-0000000abc02', '00000000-0000-0000-0000-0000000ab009', 'member');

insert into public.device_tokens (token, user_id, platform)
select 'tok-' || p.display_name, p.id, 'android' from public.profiles p where p.id::text like '%ab00_';

insert into public.places (id, group_id, name)
overriding system value values (9701, '00000000-0000-0000-0000-0000000abc01', 'A');
insert into public.polls (id, group_id, poll_date, opens_at, closes_at)
overriding system value values
  (9711, '00000000-0000-0000-0000-0000000abc01', (now() at time zone 'UTC')::date,
   now() - interval '55 minutes', now() + interval '5 minutes'),
  (9712, '00000000-0000-0000-0000-0000000abc02', (now() at time zone 'UTC')::date,
   now() - interval '55 minutes', now() + interval '5 minutes');
insert into public.poll_candidates (poll_id, place_id, source) values (9711, 9701, 'rotation');
insert into public.absences (group_id, user_id, absent_on) values
  ('00000000-0000-0000-0000-0000000abc01', '00000000-0000-0000-0000-0000000ab005',
   (now() at time zone 'UTC')::date);

create function pg_temp.away(p_user text, p_group text default '1') returns boolean language sql as $$
  select private.is_away(('00000000-0000-0000-0000-0000000abc0' || p_group)::uuid,
                         ('00000000-0000-0000-0000-0000000ab00' || p_user)::uuid,
                         (now() at time zone 'UTC')::date)
$$;

-- -----------------------------------------------------------------------------
-- Defaults and the setting
-- -----------------------------------------------------------------------------
select is(pg_temp.away('1'), false, 'a normal member is not away');
select is(pg_temp.away('5'), true, 'an absence makes you away');

select pg_temp.login('00000000-0000-0000-0000-0000000ab009');
select throws_ok($$ select public.set_away_by_default('00000000-0000-0000-0000-0000000abc01', true) $$,
  'not_a_member', 'non-members cannot set it');

select pg_temp.login('00000000-0000-0000-0000-0000000ab002');
select lives_ok($$ select public.set_away_by_default('00000000-0000-0000-0000-0000000abc01', true) $$,
  'Wally turns it on in group 1');
select pg_temp.login('00000000-0000-0000-0000-0000000ab003');
select public.set_away_by_default('00000000-0000-0000-0000-0000000abc01', true);
select pg_temp.login('00000000-0000-0000-0000-0000000ab004');
select public.set_away_by_default('00000000-0000-0000-0000-0000000abc01', true);
select pg_temp.login(null);

select is(pg_temp.away('2'), true, 'a watcher is away by default');
select is(pg_temp.away('2', '2'), false, 'only in that group');
select is((select away_by_default from group_members
           where group_id = '00000000-0000-0000-0000-0000000abc01'
             and user_id = '00000000-0000-0000-0000-0000000ab001'), false,
  'the setting changes nobody else');

select pg_temp.login('00000000-0000-0000-0000-0000000ab002');
select throws_ok($$ update group_members set away_by_default = false
                    where user_id = '00000000-0000-0000-0000-0000000ab002' $$, '42501', null,
  'members cannot write group_members directly');
select pg_temp.login(null);

-- -----------------------------------------------------------------------------
-- Joining
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-0000000ab003');
select lives_ok($$ select public.set_approval(9711, 9701, true) $$, 'Vera approves a place');
select pg_temp.login(null);
select is(pg_temp.away('3'), false, 'a vote makes a watcher join for the day');
select is((select count(*)::int from day_joins where user_id = '00000000-0000-0000-0000-0000000ab003'), 1,
  'recorded as a day join');
select pg_temp.login('00000000-0000-0000-0000-0000000ab003');
select public.set_approval(9711, 9701, false);
select pg_temp.login(null);
select is(pg_temp.away('3'), false, 'taking the approval back keeps the join');

select pg_temp.login('00000000-0000-0000-0000-0000000ab004');
select lives_ok($$ insert into day_joins (group_id, user_id, joined_on)
                   values ('00000000-0000-0000-0000-0000000abc01', '00000000-0000-0000-0000-0000000ab004',
                           (now() at time zone 'UTC')::date) $$,
  'Jale joins today without voting');
select throws_ok($$ insert into day_joins (group_id, user_id, joined_on)
                    values ('00000000-0000-0000-0000-0000000abc01', '00000000-0000-0000-0000-0000000ab003',
                            (now() at time zone 'UTC')::date + 1) $$, '42501', null,
  'members cannot add joins for others');
select throws_ok($$ insert into day_joins (group_id, user_id, joined_on)
                    values ('00000000-0000-0000-0000-0000000abc02', '00000000-0000-0000-0000-0000000ab004',
                            (now() at time zone 'UTC')::date) $$, '42501', null,
  'nor in a group they are not in');
select pg_temp.login(null);
select is(pg_temp.away('4'), false, 'a day join makes a watcher present');

-- An absence and a join replace each other.
select pg_temp.login('00000000-0000-0000-0000-0000000ab004');
insert into absences (group_id, user_id, absent_on)
values ('00000000-0000-0000-0000-0000000abc01', '00000000-0000-0000-0000-0000000ab004',
        (now() at time zone 'UTC')::date);
select pg_temp.login(null);
select is(pg_temp.away('4'), true, 'an absence wins: the join is gone');
select is((select count(*)::int from day_joins where user_id = '00000000-0000-0000-0000-0000000ab004'), 0,
  'the absence deleted the join');
select pg_temp.login('00000000-0000-0000-0000-0000000ab004');
insert into day_joins (group_id, user_id, joined_on)
values ('00000000-0000-0000-0000-0000000abc01', '00000000-0000-0000-0000-0000000ab004',
        (now() at time zone 'UTC')::date);
select pg_temp.login(null);
select is((select count(*)::int from absences where user_id = '00000000-0000-0000-0000-0000000ab004'), 0,
  'joining again deletes the absence');
select is(pg_temp.away('4'), false, 'and makes her present');

-- A vote by a normal member adds no join.
select pg_temp.login('00000000-0000-0000-0000-0000000ab001');
select public.cast_step1_vote(9711, 'outside');
select pg_temp.login(null);
select is((select count(*)::int from day_joins where user_id = '00000000-0000-0000-0000-0000000ab001'), 0,
  'normal members get no join rows');

-- Turning it on after voting keeps you in; turning it off drops the joins.
select pg_temp.login('00000000-0000-0000-0000-0000000ab001');
select public.set_away_by_default('00000000-0000-0000-0000-0000000abc01', true);
select pg_temp.login(null);
select is(pg_temp.away('1'), false, 'turned on after voting: still in today');
select pg_temp.login('00000000-0000-0000-0000-0000000ab001');
select public.set_away_by_default('00000000-0000-0000-0000-0000000abc01', false);
select pg_temp.login(null);
select is((select count(*)::int from day_joins where user_id = '00000000-0000-0000-0000-0000000ab001'), 0,
  'turning it off drops the joins');
select is(pg_temp.away('1'), false, 'and you are a normal member again');

-- -----------------------------------------------------------------------------
-- Nudge and push
-- -----------------------------------------------------------------------------
-- Waiting: Jale (joined, not voted). Not: Ana (admin), Wally (watcher),
-- Vera (voted), Ozan (away).
select pg_temp.login('00000000-0000-0000-0000-0000000ab001');
select is(public.nudge_waiting(9711), 1, 'watchers who have not joined are not waiting');
select pg_temp.login(null);

create temp table nudge as
  select job from jsonb_array_elements(claim_push_jobs()) job where job ->> 'kind' = 'admin_nudge';
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token') from nudge, jsonb_array_elements(job -> 'recipients') r),
  '{tok-Jale}'::text[], 'the nudge skips watchers');

insert into private.push_jobs (poll_id, kind) values (9711, 'poll_open'), (9711, 'result');
create temp table jobs as select job from jsonb_array_elements(claim_push_jobs()) job;
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token')
   from jobs, jsonb_array_elements(job -> 'recipients') r where job ->> 'kind' = 'poll_open'),
  '{tok-Ana,tok-Jale,tok-Vera}'::text[], 'poll open: not to watchers who have not joined, nor the absent');
select is(
  (select array_agg(r ->> 'token' order by r ->> 'token')
   from jobs, jsonb_array_elements(job -> 'recipients') r where job ->> 'kind' = 'result'),
  '{tok-Ana,tok-Jale,tok-Vera,tok-Wally}'::text[], 'result: watchers still get it, the absent do not');

-- Leaving the group removes the joins.
delete from group_members
where group_id = '00000000-0000-0000-0000-0000000abc01' and user_id = '00000000-0000-0000-0000-0000000ab004';
select is((select count(*)::int from day_joins where user_id = '00000000-0000-0000-0000-0000000ab004'), 0,
  'leaving the group deletes your joins');

select * from finish();
rollback;
