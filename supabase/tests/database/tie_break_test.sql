-- Step 2 tie-breaks at closing: score -> least recently visited -> higher
-- average rating -> super-like -> random, and polls.tie_break records which
-- rule decided. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f001', 'tb1@test'),
  ('00000000-0000-0000-0000-00000000f002', 'tb2@test'),
  ('00000000-0000-0000-0000-00000000f003', 'tb3@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000f001', 'One'),
  ('00000000-0000-0000-0000-00000000f002', 'Two'),
  ('00000000-0000-0000-0000-00000000f003', 'Three');

-- "g" is the group under test; "h" only hosts a past lunch so two places can
-- share a last-visit date (one group has a single winner per day).
insert into public.groups (id, name, invite_code) values
  ('00000000-0000-0000-0000-0000000000f1', 'g', 'TIEBREAKGG'),
  ('00000000-0000-0000-0000-0000000000f2', 'h', 'TIEBREAKHH');
insert into public.group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000f001', 'admin'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000f002', 'member'),
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000f003', 'member');

-- 971-975 have past lunches; 976-991 have never won. Each scenario's winner
-- counts as visited from then on, so every scenario uses its own places.
insert into public.places (id, group_id, name)
overriding system value
select 970 + n, '00000000-0000-0000-0000-0000000000f1', 'P' || n
from generate_series(1, 21) n;

-- Past lunches: 971 on 2029-01-10, 972 on 2029-01-01, 973 and 974 both on
-- 2029-01-05 (973 rated up, 974 rated down), 975 on 2029-01-20.
insert into public.polls (group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id)
values
  ('00000000-0000-0000-0000-0000000000f1', '2029-01-10', '2029-01-10 07:30Z', '2029-01-10 08:45Z', 'closed', 'outside', 971),
  ('00000000-0000-0000-0000-0000000000f1', '2029-01-01', '2029-01-01 07:30Z', '2029-01-01 08:45Z', 'closed', 'outside', 972),
  ('00000000-0000-0000-0000-0000000000f1', '2029-01-05', '2029-01-05 07:30Z', '2029-01-05 08:45Z', 'closed', 'outside', 973),
  ('00000000-0000-0000-0000-0000000000f2', '2029-01-05', '2029-01-05 07:30Z', '2029-01-05 08:45Z', 'closed', 'outside', 974),
  ('00000000-0000-0000-0000-0000000000f1', '2029-01-20', '2029-01-20 07:30Z', '2029-01-20 08:45Z', 'closed', 'outside', 975);
insert into public.lunch_ratings (poll_id, user_id, rating)
select p.id, '00000000-0000-0000-0000-00000000f001', case p.winner_place_id when 973 then 1 else -1 end
from public.polls p where p.winner_place_id in (973, 974);

-- An open poll on p_day with everyone voting outside and the given places on
-- the list. Returns its id.
create function pg_temp.poll(p_day date, p_places bigint[]) returns bigint
language plpgsql as $$
declare v_id bigint;
begin
  insert into public.polls (group_id, poll_date, opens_at, closes_at)
  values ('00000000-0000-0000-0000-0000000000f1', p_day, p_day + time '07:30', p_day + time '08:45')
  returning id into v_id;
  insert into public.step1_votes (poll_id, user_id, choice)
  select v_id, id, 'outside' from public.profiles where id::text like '%f00_';
  insert into public.poll_candidates (poll_id, place_id, source)
  select v_id, unnest(p_places), 'rotation';
  return v_id;
end $$;

-- User n (1-3) approves a place, as a super-like if p_super.
create function pg_temp.approve(p_poll bigint, p_place bigint, p_user int, p_super boolean default false)
returns void language sql as $$
  insert into public.approvals (poll_id, place_id, user_id, is_super)
  values (p_poll, p_place, ('00000000-0000-0000-0000-00000000f00' || p_user)::uuid, p_super)
$$;

create function pg_temp.result(p_poll bigint) returns table (winner bigint, tie_break text)
language plpgsql as $$
begin
  perform private.close_poll(p_poll, 'deadline', null);
  return query select p.winner_place_id, p.tie_break from public.polls p where p.id = p_poll;
end $$;

create temp table s (id bigint);
insert into s values (null);

-- -----------------------------------------------------------------------------
-- No tie
-- -----------------------------------------------------------------------------
update s set id = pg_temp.poll('2030-01-01', '{976,977}');
select pg_temp.approve((select id from s), 976, 1);
select pg_temp.approve((select id from s), 976, 2);
select pg_temp.approve((select id from s), 977, 3);
select results_eq($$ select * from pg_temp.result((select id from s)) $$,
  $$ values (976::bigint, null::text) $$,
  'higher score wins; no tie-break recorded');

-- -----------------------------------------------------------------------------
-- Least recently visited
-- -----------------------------------------------------------------------------
-- 971 (2029-01-10) vs 972 (2029-01-01): the older visit wins.
update s set id = pg_temp.poll('2030-01-02', '{971,972}');
select pg_temp.approve((select id from s), 971, 1);
select pg_temp.approve((select id from s), 972, 2);
select results_eq($$ select * from pg_temp.result((select id from s)) $$,
  $$ values (972::bigint, 'last_visit'::text) $$,
  'tie: least recently visited wins');

-- Never visited beats visited.
update s set id = pg_temp.poll('2030-01-03', '{971,980}');
select pg_temp.approve((select id from s), 971, 1);
select pg_temp.approve((select id from s), 980, 2);
select results_eq($$ select * from pg_temp.result((select id from s)) $$,
  $$ values (980::bigint, 'last_visit'::text) $$,
  'tie: a never-visited place wins over a visited one');

-- Visit order comes before a super-like: 975 has a super-like (2) but was
-- visited; 981 has two approvals (2) and never was.
update s set id = pg_temp.poll('2030-01-04', '{975,981}');
select pg_temp.approve((select id from s), 975, 1, true);
select pg_temp.approve((select id from s), 981, 2);
select pg_temp.approve((select id from s), 981, 3);
select results_eq($$ select * from pg_temp.result((select id from s)) $$,
  $$ values (981::bigint, 'last_visit'::text) $$,
  'tie: last visit decides before the super-like');

-- -----------------------------------------------------------------------------
-- Rating
-- -----------------------------------------------------------------------------
-- 973 and 974 were both last visited on 2029-01-05; 973 is rated higher.
update s set id = pg_temp.poll('2030-01-05', '{974,973}');
select pg_temp.approve((select id from s), 973, 1);
select pg_temp.approve((select id from s), 974, 2);
select results_eq($$ select * from pg_temp.result((select id from s)) $$,
  $$ values (973::bigint, 'rating'::text) $$,
  'tie on visit date: higher rating wins');

-- -----------------------------------------------------------------------------
-- Super-like
-- -----------------------------------------------------------------------------
-- 982: one super-like (2); 983: two approvals (2); neither visited.
update s set id = pg_temp.poll('2030-01-06', '{983,982}');
select pg_temp.approve((select id from s), 982, 1, true);
select pg_temp.approve((select id from s), 983, 2);
select pg_temp.approve((select id from s), 983, 3);
select results_eq($$ select * from pg_temp.result((select id from s)) $$,
  $$ values (982::bigint, 'super_like'::text) $$,
  'tie otherwise: the place with a super-like wins');

-- -----------------------------------------------------------------------------
-- Random
-- -----------------------------------------------------------------------------
-- Both super-liked.
update s set id = pg_temp.poll('2030-01-07', '{984,985}');
select pg_temp.approve((select id from s), 984, 1, true);
select pg_temp.approve((select id from s), 985, 2, true);
select results_eq(
  $$ select winner in (984, 985), tie_break from pg_temp.result((select id from s)) $$,
  $$ values (true, 'random'::text) $$,
  'tie with a super-like on each: random');

-- Neither super-liked; three-way tie.
update s set id = pg_temp.poll('2030-01-08', '{986,987,988}');
select pg_temp.approve((select id from s), 986, 1);
select pg_temp.approve((select id from s), 987, 2);
select pg_temp.approve((select id from s), 988, 3);
select results_eq(
  $$ select winner in (986, 987, 988), tie_break from pg_temp.result((select id from s)) $$,
  $$ values (true, 'random'::text) $$,
  'tie with no super-like: random');

-- Two of three tied places super-liked (by 1 and 2), the third has two
-- approvals: only the super-liked ones are drawn from.
update s set id = pg_temp.poll('2030-01-09', '{989,990,991}');
select pg_temp.approve((select id from s), 989, 1, true);
select pg_temp.approve((select id from s), 990, 2, true);
select pg_temp.approve((select id from s), 991, 3);
select pg_temp.approve((select id from s), 991, 1);
select results_eq(
  $$ select winner in (989, 990), tie_break from pg_temp.result((select id from s)) $$,
  $$ values (true, 'random'::text) $$,
  'three-way tie, two super-liked: random between those two');

-- -----------------------------------------------------------------------------
-- Not outside
-- -----------------------------------------------------------------------------
select throws_like(
  $$ insert into public.polls (group_id, poll_date, opens_at, closes_at, status, outcome, tie_break)
     values ('00000000-0000-0000-0000-0000000000f1', '2030-01-10', '2030-01-10 07:30Z',
             '2030-01-10 08:45Z', 'closed', 'cafeteria', 'random') $$,
  '%polls_tie_break_needs_winner%',
  'tie_break needs a winner');

select * from finish();
rollback;
