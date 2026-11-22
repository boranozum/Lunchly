-- Step 2: automatic shortlist (F-40) and absences. Run with: supabase test db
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

-- now() is fixed for the transaction; pick a timezone away from midnight.
create temp table t as
  select tz, (now() at time zone tz)::date as today, (now() at time zone tz)::time as at
  from (select case when extract(hour from now() at time zone 'UTC') between 1 and 21
                    then 'UTC' else 'Etc/GMT+6' end as tz) x;
grant select on t to authenticated;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000e001', 'sena@test'),
  ('00000000-0000-0000-0000-00000000e002', 'umut@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000e001', 'Sena'),
  ('00000000-0000-0000-0000-00000000e002', 'Umut');

-- "main" opens now with the default slots (2 favourites, 2 rotation,
-- 1 discovery); "tiny" has only two places; "later" opens in an hour.
insert into public.groups (id, name, invite_code, timezone, workdays, poll_open_time, menu_reminder_time, poll_close_time)
select id::uuid, n, code, t.tz, '{1,2,3,4,5,6,7}', t.at + o, t.at + o, t.at + c
from t, (values
  ('00000000-0000-0000-0000-0000000000c1', 'main',  'STEPTWOMAI', interval '-1 minute', interval '1 hour'),
  ('00000000-0000-0000-0000-0000000000c2', 'tiny',  'STEPTWOTIN', interval '-1 minute', interval '1 hour'),
  ('00000000-0000-0000-0000-0000000000c3', 'later', 'STEPTWOLAT', interval '1 hour', interval '2 hours')
) v(id, n, code, o, c);
insert into public.group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000e001', 'admin'),
  ('00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000e002', 'member');

insert into public.places (id, group_id, name, walk_minutes, is_archived)
overriding system value values
  (901, '00000000-0000-0000-0000-0000000000c1', 'Loved',       6,    false),
  (902, '00000000-0000-0000-0000-0000000000c1', 'Liked',       8,    false),
  (903, '00000000-0000-0000-0000-0000000000c1', 'Old',         10,   false),
  (904, '00000000-0000-0000-0000-0000000000c1', 'Older',       4,    false),
  (905, '00000000-0000-0000-0000-0000000000c1', 'Recent',      3,    false),
  (906, '00000000-0000-0000-0000-0000000000c1', 'Yesterday',   3,    false),
  (907, '00000000-0000-0000-0000-0000000000c1', 'Far',         30,   false),
  (908, '00000000-0000-0000-0000-0000000000c1', 'Archived',    3,    true),
  (909, '00000000-0000-0000-0000-0000000000c1', 'New',         5,    false),
  (910, '00000000-0000-0000-0000-0000000000c1', 'New, no walk', null, false),
  (921, '00000000-0000-0000-0000-0000000000c2', 'Tiny one',    5,    false),
  (922, '00000000-0000-0000-0000-0000000000c2', 'Tiny two',    5,    false);
-- Far is a 30-minute walk, so it is driven to; 25 minutes by car is too far.
update public.places set drive_minutes = 25 where id = 907;

-- Past outings: place, days ago, ratings.
insert into public.polls (group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id)
select '00000000-0000-0000-0000-0000000000c1', t.today - d, now() - interval '2 hours', now() - interval '1 hour',
       'closed', 'outside', p
from t, (values (901, 20), (902, 5), (903, 30), (904, 40), (905, 3), (906, 1)) v(p, d);
insert into public.lunch_ratings (poll_id, user_id, rating)
select p.id, u, r
from public.polls p, (values
  (901, '00000000-0000-0000-0000-00000000e001'::uuid, 1),
  (901, '00000000-0000-0000-0000-00000000e002'::uuid, 1),
  (902, '00000000-0000-0000-0000-00000000e001'::uuid, 1),
  (902, '00000000-0000-0000-0000-00000000e002'::uuid, -1)
) v(place, u, r)
where p.winner_place_id = v.place;

create function pg_temp.today_poll(p_group uuid) returns bigint language sql as $$
  select p.id from public.polls p, t where p.group_id = p_group and p.poll_date = t.today
$$;
create function pg_temp.sources(p_group uuid) returns text[] language sql as $$
  select coalesce(array_agg(c.place_id || ':' || c.source order by c.place_id), '{}')
  from public.poll_candidates c where c.poll_id = pg_temp.today_poll(p_group)
$$;

-- -----------------------------------------------------------------------------
-- Shortlist generation
-- -----------------------------------------------------------------------------
select is(private.open_due_polls(), 2, 'two polls open');
select is(pg_temp.today_poll('00000000-0000-0000-0000-0000000000c3'), null, 'not yet open: no poll');

select is(
  (select array_agg(place_id order by place_id) from public.poll_candidates
   where poll_id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1') and source <> 'discovery'),
  '{901,902,903,904}'::bigint[],
  'favourites by 👍 share, rotation by longest since the last visit');
select is(
  (pg_temp.sources('00000000-0000-0000-0000-0000000000c1'))[1:4],
  '{901:favourite,902:favourite,903:rotation,904:rotation}', 'slot labels');
select ok(
  (select place_id in (909, 910) from public.poll_candidates
   where poll_id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1') and source = 'discovery'),
  'discovery: a place nobody has been to');
select is(
  (select count(*)::int from public.poll_candidates
   where poll_id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1')),
  5, 'five places by default');
select is(
  (select count(*)::int from public.poll_candidates
   where poll_id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1')
     and place_id in (905, 906, 907, 908)),
  0, 'not: visited recently, won yesterday, too far, archived');

select is(pg_temp.sources('00000000-0000-0000-0000-0000000000c2'),
  '{921:discovery,922:discovery}', 'a small list: every eligible place');
select is(private.generate_shortlist(pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1')), 0,
  'running it again adds nothing');

-- A slot that can't be filled is filled from the rest (Recent: visited 3 days ago).
delete from public.poll_candidates
where poll_id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1') and source = 'discovery';
update public.places set is_archived = true where id in (909, 910);
select is(private.generate_shortlist(pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1')), 1,
  'missing slot refilled');
select ok(
  (select source = 'rotation' from public.poll_candidates
   where poll_id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1') and place_id = 905),
  'with the next best place');

-- Bad weather uses the shorter walking limit (default 5 min).
update public.polls set is_bad_weather = true where id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1');
select is(
  (select array_agg(place_id order by place_id)
   from private.shortlist_pool(pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1'))),
  '{904,905}'::bigint[], 'bad weather: only places within 5 minutes');
update public.polls set is_bad_weather = false where id = pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1');

select is(
  (select count(*)::int from information_schema.role_routine_grants
   where routine_schema = 'private'
     and routine_name in ('generate_shortlist', 'shortlist_pool')
     and grantee in ('anon', 'authenticated', 'PUBLIC')),
  0, 'shortlist functions are not client-callable');

-- -----------------------------------------------------------------------------
-- Absences and Step 2
-- -----------------------------------------------------------------------------
create temp table ids as select pg_temp.today_poll('00000000-0000-0000-0000-0000000000c1') as poll_id;
grant select on ids to authenticated;

select pg_temp.login('00000000-0000-0000-0000-00000000e002');
select set_approval((select poll_id from ids), 902, true);
select set_super_like((select poll_id from ids), 901);
select is(
  (select count(*)::int from public.approvals
   where poll_id = (select poll_id from ids) and user_id = '00000000-0000-0000-0000-00000000e002'),
  2, 'Umut approves two places, one with a super-like');

insert into public.absences (group_id, user_id, absent_on)
select '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-00000000e002', today from t;
select is(
  (select count(*)::int from public.approvals
   where poll_id = (select poll_id from ids) and user_id = '00000000-0000-0000-0000-00000000e002'),
  0, 'marking yourself out withdraws Step 2 approvals and the super-like');

select set_approval((select poll_id from ids), 903, true);
select is(
  (select count(*)::int from public.absences
   where user_id = '00000000-0000-0000-0000-00000000e002'),
  0, 'approving a place means you are joining again');

-- The super-like came back: it can be used again today.
select lives_ok(
  $$ select set_super_like((select poll_id from ids), 903) $$,
  'the withdrawn super-like can be used again');

select pg_temp.login(null);
select * from finish();
rollback;
