-- Lunchly database tests (pgTAP). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- -----------------------------------------------------------------------------
-- Helpers
-- -----------------------------------------------------------------------------
create schema tests;
grant usage on schema tests to authenticated;

-- Act as a signed-in user (or reset to postgres with null).
create function tests.login(p_uid uuid) returns void language plpgsql as $$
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
grant execute on all functions in schema tests to authenticated;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'alice@test'),
  ('00000000-0000-0000-0000-00000000000b', 'bob@test'),
  ('00000000-0000-0000-0000-00000000000c', 'cem@test'),
  ('00000000-0000-0000-0000-00000000000d', 'dila@test'),   -- member of group B only
  ('00000000-0000-0000-0000-00000000000e', 'eve@test');    -- no profile

-- Short aliases
create function tests.a() returns uuid language sql immutable as $$ select '00000000-0000-0000-0000-00000000000a'::uuid $$;
create function tests.b() returns uuid language sql immutable as $$ select '00000000-0000-0000-0000-00000000000b'::uuid $$;
create function tests.c() returns uuid language sql immutable as $$ select '00000000-0000-0000-0000-00000000000c'::uuid $$;
create function tests.d() returns uuid language sql immutable as $$ select '00000000-0000-0000-0000-00000000000d'::uuid $$;
create function tests.e() returns uuid language sql immutable as $$ select '00000000-0000-0000-0000-00000000000e'::uuid $$;
grant execute on all functions in schema tests to authenticated;

-- -----------------------------------------------------------------------------
-- Profiles & groups
-- -----------------------------------------------------------------------------
select tests.login(tests.e());
select throws_like($$ select public.create_group('No profile') $$, '%profile_required%',
  'creating a group requires a profile');

select tests.login(tests.a());
select lives_ok($$ select public.upsert_my_profile('Alice') $$, 'Alice sets up profile');
select lives_ok($$ select public.create_group('Ofis A') $$, 'Alice creates group A');
select tests.login(null);

create table tests.g as
  select (select id from public.groups where name = 'Ofis A') as a_id,
         (select invite_code from public.groups where name = 'Ofis A') as a_code;
grant select on tests.g to authenticated;

select is((select role from public.group_members where user_id = tests.a()), 'admin',
  'creator is admin');
select matches((select a_code from tests.g), '^[A-HJ-KM-NP-Z2-9]{10}$',
  'invite code is 10 unambiguous chars');

select tests.login(tests.b());
select lives_ok($$ select public.upsert_my_profile('Bob', 'en') $$, 'Bob sets up profile');
select throws_like($$ select public.join_group('WRONGCODE1') $$, '%invalid_invite_code%',
  'wrong invite code rejected');
select lives_ok(format($$ select public.join_group('%s') $$,
  lower(substr((select a_code from tests.g), 1, 5)) || '-' || substr((select a_code from tests.g), 6)),
  'join is case/dash-insensitive');
select lives_ok(format($$ select public.join_group('%s') $$, (select a_code from tests.g)),
  'joining twice is idempotent');

-- Avatar color
select is((select avatar_color from public.profiles where id = tests.b()), 'terracotta',
  'avatar color defaults to terracotta');
select lives_ok($$ select public.upsert_my_profile('Bob', null, 'blue') $$, 'Bob picks blue');
select is((select avatar_color || '/' || locale from public.profiles where id = tests.b()), 'blue/en',
  'setting the color keeps the locale');
select lives_ok($$ select public.upsert_my_profile('Bobby') $$, 'Bob renames without a color');
select is((select avatar_color from public.profiles where id = tests.b()), 'blue',
  'omitting the color keeps it');
select throws_ok($$ select public.upsert_my_profile('Bob', null, '#FF0000') $$, '23514', null,
  'unknown avatar color rejected');

select tests.login(tests.c());
select public.upsert_my_profile('Cem');
select public.join_group((select a_code from tests.g));

-- Dila creates group B with a place and a poll later
select tests.login(tests.d());
select public.upsert_my_profile('Dila');
select public.create_group('Ofis B');
select tests.login(null);

alter table tests.g add column b_id uuid;
update tests.g set b_id = (select id from public.groups where name = 'Ofis B');

-- Avatar photos: storage folder rules and set_my_avatar
select tests.login(tests.b());
select lives_ok(format($$ insert into storage.objects (bucket_id, name) values ('avatars', '%s/p1.jpg') $$, tests.b()),
  'Bob uploads into his own avatar folder');
select throws_ok(format($$ insert into storage.objects (bucket_id, name) values ('avatars', '%s/p1.jpg') $$, tests.a()),
  '42501', null, 'Bob cannot upload into Alice''s folder');
select lives_ok(format($$ select public.set_my_avatar('%s/p1.jpg') $$, tests.b()), 'Bob sets his avatar');
select is((select avatar_url from public.profiles where id = tests.b()), tests.b()::text || '/p1.jpg',
  'avatar path stored on the profile');
select throws_like(format($$ select public.set_my_avatar('%s/p1.jpg') $$, tests.a()), '%invalid_avatar_path%',
  'cannot point at someone else''s file');
select throws_like($$ select public.set_my_avatar('../etc/passwd.jpg') $$, '%invalid_avatar_path%',
  'path traversal rejected');
select throws_like(format($$ select public.set_my_avatar('%s/missing.jpg') $$, tests.b()), '%avatar_not_found%',
  'file must exist');
select tests.login(tests.a());
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name like tests.b()::text || '/%'), 1,
  'group-mate can read Bob''s photo');
select tests.login(tests.d());
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name like tests.b()::text || '/%'), 0,
  'other groups cannot read Bob''s photo');
select tests.login(tests.b());
select lives_ok($$ select public.set_my_avatar(null) $$, 'Bob removes his avatar');
select is((select avatar_url from public.profiles where id = tests.b()), null, 'avatar cleared');
select tests.login(tests.e());
select throws_like($$ select public.set_my_avatar(null) $$, '%profile_required%',
  'setting an avatar requires a profile');
select tests.login(null);

-- Isolation: Alice sees only her group and group-mates
select tests.login(tests.a());
select is((select count(*)::int from public.groups), 1, 'Alice sees only her group');
select is((select count(*)::int from public.profiles), 3, 'Alice sees herself + 2 group-mates');
select is((select count(*)::int from public.profiles where id = tests.d()), 0,
  'Alice cannot see Dila (other group)');
select throws_like($$ insert into public.group_members (group_id, user_id) values ((select b_id from tests.g), tests.a()) $$,
  '%permission denied%', 'cannot add yourself to a group directly');
select throws_like($$ update public.groups set invite_code = 'AAAAAAAAAA' $$,
  '%permission denied%', 'invite code cannot be edited directly');
select lives_ok($$ update public.groups set poll_close_time = '12:00' where id = (select a_id from tests.g) $$,
  'admin can edit group settings');

select tests.login(tests.b());
select results_eq($$ update public.groups set name = 'Hacked' returning id $$, $$ select null::uuid where false $$,
  'member cannot edit group settings (RLS filters the row)');
select throws_like($$ select public.regenerate_invite_code((select a_id from tests.g)) $$, '%not_an_admin%',
  'member cannot regenerate invite code');
select throws_like($$ select public.delete_group((select a_id from tests.g)) $$, '%not_an_admin%',
  'member cannot delete group');

-- -----------------------------------------------------------------------------
-- Fixtures: places & polls (as postgres)
-- -----------------------------------------------------------------------------
select tests.login(null);
create table tests.ids (k text primary key, v bigint);
grant select on tests.ids to authenticated;

with p as (
  insert into public.places (group_id, name)
  values ((select a_id from tests.g), 'Kebapci'), ((select a_id from tests.g), 'Pideci'),
         ((select a_id from tests.g), 'Salad Bar'), ((select a_id from tests.g), 'Burger')
  returning id, name
)
insert into tests.ids select name, id from p;
with x as (
  insert into public.places (group_id, name) values ((select b_id from tests.g), 'B Lokanta') returning id
)
insert into tests.ids select 'B-place', id from x;

-- Monday 2026-11-16 and Friday 2026-11-20 (same ISO week) for group A; one poll for group B
with p as (
  insert into public.polls (group_id, poll_date, opens_at, closes_at) values
    ((select a_id from tests.g), '2026-11-16', now() - interval '5 days', now() + interval '1 hour'),
    ((select a_id from tests.g), '2026-11-20', now() - interval '1 hour', now() + interval '1 hour'),
    ((select b_id from tests.g), '2026-11-20', now() - interval '1 hour', now() + interval '1 hour')
  returning id, group_id, poll_date
)
insert into tests.ids
select case when group_id = (select a_id from tests.g) then 'A-' || poll_date else 'B-' || poll_date end, id from p;

insert into public.poll_candidates (poll_id, place_id, source)
select i.v, pl.id, 'rotation'
from tests.ids i join public.polls po on po.id = i.v join public.places pl on pl.group_id = po.group_id
where i.k like 'A-2026%' or i.k like 'B-2026%';

-- Cross-group access
select tests.login(tests.a());
select is((select count(*)::int from public.polls), 2, 'Alice sees only group A polls');
select is((select count(*)::int from public.poll_candidates), 8, 'Alice sees only group A candidates');
select throws_like($$ select public.cast_step1_vote((select v from tests.ids where k = 'B-2026-11-20'), 'outside') $$,
  '%poll_not_found%', 'cannot vote in another group''s poll');
select throws_like($$ select public.propose_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'B-place')) $$,
  '%place_not_found%', 'cannot propose another group''s place');
select throws_like($$ insert into public.step1_votes values ((select v from tests.ids where k = 'A-2026-11-20'), tests.a(), 'outside') $$,
  '%permission denied%', 'votes cannot be written directly');

-- -----------------------------------------------------------------------------
-- Voting rules (group A)
-- -----------------------------------------------------------------------------
-- Monday: Alice super-likes Kebapci, votes outside, admin force-closes
select lives_ok($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-11-16'), (select v from tests.ids where k = 'Kebapci')) $$,
  'Alice super-likes on Monday');
select lives_ok($$ select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-16'), 'outside') $$,
  'Alice votes outside on Monday');
select lives_ok($$ select public.force_close_poll((select v from tests.ids where k = 'A-2026-11-16')) $$,
  'admin force-closes Monday');
select results_eq($$ select outcome, winner_place_id, close_reason from public.polls where id = (select v from tests.ids where k = 'A-2026-11-16') $$,
  $$ select 'outside'::text, (select v from tests.ids where k = 'Kebapci'), 'forced'::text $$,
  'Monday: outside, Kebapci, forced');

-- Friday
select throws_like($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Pideci')) $$,
  '%super_like_used_this_week%', 'second super-like in the same week blocked');
select lives_ok($$ select public.veto_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Burger')) $$,
  'Alice vetoes Burger');
select throws_like($$ select public.veto_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Salad Bar')) $$,
  '%veto_used_this_week%', 'second veto blocked');
select lives_ok($$ select public.set_approval((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Burger'), true) $$,
  'a vetoed place can still be approved');
select throws_like($$ select public.propose_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Kebapci')) $$,
  '%already_on_shortlist%', 'cannot propose a place already on the shortlist');
select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-20'), 'outside');
select public.set_approval((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Pideci'), true);

select tests.login(tests.b());
select lives_ok($$ select public.veto_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Salad Bar')) $$,
  'Bob vetoes Salad Bar');
select throws_like($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Pideci')) $$,
  '%veto_used_today%', 'no super-like on a day you vetoed');
select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-20'), 'outside');
select public.set_approval((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Kebapci'), true);

select tests.login(tests.c());
select lives_ok($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Kebapci')) $$,
  'Cem super-likes Kebapci');
select throws_like($$ select public.veto_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Pideci')) $$,
  '%super_like_used_today%', 'no veto on a day you super-liked');
select lives_ok($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Pideci')) $$,
  'moving a super-like is free');
select public.set_super_like((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Kebapci'));
select throws_like($$ select public.veto_place((select v from tests.ids where k = 'A-2026-11-20'), (select v from tests.ids where k = 'Kebapci')) $$,
  '%super_like_used_today%', 'veto still blocked after moving super-like');
select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-20'), 'cafeteria');
select throws_like($$ select public.force_close_poll((select v from tests.ids where k = 'A-2026-11-20')) $$,
  '%not_an_admin%', 'member cannot force-close');

-- Deadline close: outside 2:1; Kebapci = Bob 1 + Cem 2 = 3 beats Pideci = Alice 1 + Cem 1 = 2
-- (Burger = Alice 1 - 2 = -1, Salad Bar = -2)
select tests.login(null);
select is(private.close_due_polls(), 0, 'nothing due before deadline');
update public.polls set closes_at = now() - interval '1 second' where id = (select v from tests.ids where k = 'A-2026-11-20');
select is(private.close_due_polls(), 1, 'one poll closed at deadline');
select results_eq($$ select outcome, winner_place_id, close_reason from public.polls where id = (select v from tests.ids where k = 'A-2026-11-20') $$,
  $$ select 'outside'::text, (select v from tests.ids where k = 'Kebapci'), 'deadline'::text $$,
  'Friday: outside, Kebapci, deadline');

select tests.login(tests.a());
select throws_like($$ select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-20'), 'cafeteria') $$,
  '%poll_closed%', 'cannot vote after close');
select lives_ok($$ select public.rate_lunch((select v from tests.ids where k = 'A-2026-11-20'), 1) $$,
  'can rate a decided lunch');

-- No early close: the poll stays open after everyone in group A voted, and
-- closes only at its deadline (or by an admin). Dila (group B) must not count.
select tests.login(null);
with x as (
  insert into public.polls (group_id, poll_date, opens_at, closes_at)
  values ((select a_id from tests.g), '2026-11-23', now() - interval '1 hour', now() + interval '1 hour') returning id
)
insert into tests.ids select 'A-2026-11-23', id from x;
select tests.login(tests.a()); select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-23'), 'cafeteria');
select tests.login(tests.b()); select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-23'), 'cafeteria');
select tests.login(null);
select is((select status from public.polls where id = (select v from tests.ids where k = 'A-2026-11-23')), 'open',
  'still open while Cem has not voted');
select tests.login(tests.c()); select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-23'), 'outside');
select tests.login(null);
select is((select status from public.polls where id = (select v from tests.ids where k = 'A-2026-11-23')), 'open',
  'poll stays open after everyone voted');
select private.close_poll((select v from tests.ids where k = 'A-2026-11-23'), 'deadline', null);
select results_eq($$ select status, outcome, close_reason from public.polls where id = (select v from tests.ids where k = 'A-2026-11-23') $$,
  $$ select 'closed'::text, 'cafeteria'::text, 'deadline'::text $$,
  'closes at the deadline with the cafeteria majority');

-- Absences are per group
with x as (
  insert into public.polls (group_id, poll_date, opens_at, closes_at)
  values ((select a_id from tests.g), '2026-11-24', now() - interval '1 hour', now() + interval '1 hour') returning id
)
insert into tests.ids select 'A-2026-11-24', id from x;
select tests.login(tests.c());
select lives_ok($$ insert into public.absences (group_id, user_id, absent_on) values ((select a_id from tests.g), tests.c(), '2026-11-24') $$,
  'Cem marks himself absent in group A');
select throws_like($$ insert into public.absences (group_id, user_id, absent_on) values ((select b_id from tests.g), tests.c(), '2026-11-24') $$,
  '%row-level security%', 'cannot mark absence in a group you are not in');
select tests.login(tests.a()); select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-24'), 'cafeteria');
select tests.login(tests.b()); select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-11-24'), 'cafeteria');
select tests.login(null);
select is((select status from public.polls where id = (select v from tests.ids where k = 'A-2026-11-24')), 'open',
  'still open when every available member voted');

-- No-decision refund
with x as (
  insert into public.polls (group_id, poll_date, opens_at, closes_at) values
    ((select a_id from tests.g), '2026-11-30', now() - interval '1 hour', now() + interval '1 hour'),
    ((select a_id from tests.g), '2026-12-01', now() - interval '1 hour', now() + interval '1 hour')
  returning id, 'A-' || poll_date as k
)
insert into tests.ids select k, id from x;
insert into public.poll_candidates (poll_id, place_id, source)
select i.v, pl.id, 'rotation' from tests.ids i cross join public.places pl
where i.k in ('A-2026-11-30', 'A-2026-12-01') and pl.group_id = (select a_id from tests.g);
select tests.login(tests.a());
select public.set_super_like((select v from tests.ids where k = 'A-2026-11-30'), (select v from tests.ids where k = 'Kebapci'));
-- A super-like now implies an Outside vote; drop it to recreate a
-- no_decision day with a super-like (possible before that rule).
select tests.login(null);
delete from public.step1_votes where poll_id = (select v from tests.ids where k = 'A-2026-11-30');
select tests.login(tests.a());
select public.force_close_poll((select v from tests.ids where k = 'A-2026-11-30'));
select is((select outcome from public.polls where id = (select v from tests.ids where k = 'A-2026-11-30')), 'no_decision',
  'no votes means no_decision');
select lives_ok($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-12-01'), (select v from tests.ids where k = 'Pideci')) $$,
  'super-like refunded after a no_decision day');

-- Veto penalty (F-24): a veto is -2, the place stays with its approvals,
-- vetoes stack, and any place can be vetoed, even the only one.
select tests.login(null);
with x as (
  insert into public.polls (group_id, poll_date, opens_at, closes_at) values
    ((select a_id from tests.g), '2026-12-07', now() - interval '1 hour', now() + interval '1 hour'),
    ((select a_id from tests.g), '2026-12-08', now() - interval '1 hour', now() + interval '1 hour')
  returning id, 'A-' || poll_date as k
)
insert into tests.ids select k, id from x;
insert into public.poll_candidates (poll_id, place_id, source)
select i.v, pl.id, 'rotation' from tests.ids i cross join public.places pl
where i.k = 'A-2026-12-07' and pl.group_id = (select a_id from tests.g);
insert into public.poll_candidates (poll_id, place_id, source)
values ((select v from tests.ids where k = 'A-2026-12-08'), (select v from tests.ids where k = 'Burger'), 'manual');

-- Monday: Kebapci = Alice 2 + Cem 1 - Bob's veto 2 = 1; Pideci = Alice 1 + Bob 1 = 2
select tests.login(tests.a());
select public.set_super_like((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Kebapci'));
select public.set_approval((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Pideci'), true);
select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-12-07'), 'outside');
select tests.login(tests.c());
select public.set_approval((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Kebapci'), true);
select tests.login(tests.b());
select lives_ok($$ select public.veto_place((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Kebapci')) $$,
  'Bob vetoes the super-liked Kebapci');
select throws_like($$ select public.veto_place((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Pideci')) $$,
  '%veto_used_this_week%', 'one veto per day');
select is((select count(*)::int from public.approvals
           where poll_id = (select v from tests.ids where k = 'A-2026-12-07')
             and place_id = (select v from tests.ids where k = 'Kebapci')), 2,
  'veto keeps the approvals and super-like on the place');
select ok(exists (select 1 from public.poll_candidates
                  where poll_id = (select v from tests.ids where k = 'A-2026-12-07')
                    and place_id = (select v from tests.ids where k = 'Kebapci')
                    and vetoed_at is null and vetoed_by is null),
  'vetoed place stays on the shortlist; the old columns are not written');
select results_eq($$ select place_id, user_id from public.vetoes where poll_id = (select v from tests.ids where k = 'A-2026-12-07') $$,
  $$ select (select v from tests.ids where k = 'Kebapci'), tests.b() $$,
  'members read the veto');
select throws_like($$ insert into public.vetoes (poll_id, place_id, user_id)
                      values ((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Pideci'), tests.b()) $$,
  '%permission denied%', 'vetoes are written only through veto_place');
select public.set_approval((select v from tests.ids where k = 'A-2026-12-07'), (select v from tests.ids where k = 'Pideci'), true);
select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-12-07'), 'outside');
select tests.login(tests.d());
select is((select count(*)::int from public.vetoes), 0, 'other groups cannot see the veto');
select tests.login(tests.a());
select public.force_close_poll((select v from tests.ids where k = 'A-2026-12-07'));
select results_eq($$ select outcome, winner_place_id, tie_break from public.polls where id = (select v from tests.ids where k = 'A-2026-12-07') $$,
  $$ select 'outside'::text, (select v from tests.ids where k = 'Pideci'), null::text $$,
  'Pideci (2) beats the vetoed Kebapci (3 - 2 = 1)');

-- Tuesday, one place: Alice and Cem both veto Burger (-4), Bob approves (+1).
-- Bob's veto is spent for the week; Alice super-liked on Monday, not today.
select tests.login(tests.a());
select lives_ok($$ select public.veto_place((select v from tests.ids where k = 'A-2026-12-08'), (select v from tests.ids where k = 'Burger')) $$,
  'the only place on the shortlist can be vetoed');
select throws_like($$ select public.set_super_like((select v from tests.ids where k = 'A-2026-12-08'), (select v from tests.ids where k = 'Burger')) $$,
  '%veto_used_today%', 'no super-like on a day you vetoed');
select tests.login(tests.c());
select lives_ok($$ select public.veto_place((select v from tests.ids where k = 'A-2026-12-08'), (select v from tests.ids where k = 'Burger')) $$,
  'a second member can veto the same place');
select tests.login(tests.b());
select throws_like($$ select public.veto_place((select v from tests.ids where k = 'A-2026-12-08'), (select v from tests.ids where k = 'Burger')) $$,
  '%veto_used_this_week%', 'the weekly limit still applies');
select public.set_approval((select v from tests.ids where k = 'A-2026-12-08'), (select v from tests.ids where k = 'Burger'), true);
select public.cast_step1_vote((select v from tests.ids where k = 'A-2026-12-08'), 'outside');
select is((select count(*)::int from public.vetoes where poll_id = (select v from tests.ids where k = 'A-2026-12-08')), 2,
  'vetoes stack');
select tests.login(tests.a());
select public.force_close_poll((select v from tests.ids where k = 'A-2026-12-08'));
select results_eq($$ select outcome, winner_place_id from public.polls where id = (select v from tests.ids where k = 'A-2026-12-08') $$,
  $$ select 'outside'::text, (select v from tests.ids where k = 'Burger') $$,
  'a negative score (1 - 4 = -3) still wins; no cafeteria fallback');

-- -----------------------------------------------------------------------------
-- Menus
-- -----------------------------------------------------------------------------
select tests.login(tests.b());
select lives_ok(format($$ select public.publish_menu('%s', '2026-11-20', array['%s/x.jpg'],
  '[{"category":"soup","name_tr":"Mercimek","name_en":"Lentil soup"},{"category":"main","name_tr":"İskender"}]') $$,
  (select a_id from tests.g), (select a_id from tests.g)), 'member publishes menu');
select lives_ok(format($$ select public.publish_menu('%s', '2026-11-20', null, '[{"category":"main","name_tr":"Mantı","name_en":" "}]') $$,
  (select a_id from tests.g)), 're-publishing replaces the menu');
select results_eq($$ select i.name_tr, i.name_en from public.menu_items i $$,
  $$ values ('Mantı'::text, null::text) $$, 'only the replacement items remain, blank EN becomes null');
select is((select image_paths from public.menus where menu_date = '2026-11-20'), '{}'::text[],
  'replacing without screenshots clears them');
select throws_like(format($$ select public.publish_menu('%s', '2026-11-21', array['%s/x.jpg'], '[{"category":"main","name_tr":"x"}]') $$,
  (select a_id from tests.g), (select b_id from tests.g)), '%invalid_image_path%', 'image must be under the group folder');
select throws_like(format($$ select public.publish_menu('%s', '2026-11-21', array['%s/x.jpg', '%s/y.jpg'], '[{"category":"main","name_tr":"x"}]') $$,
  (select a_id from tests.g), (select a_id from tests.g), (select b_id from tests.g)), '%invalid_image_path%',
  'every image must be under the group folder');
select throws_like(format($$ select public.publish_menu('%s', '2026-11-21', array['%s/../x.jpg'], '[{"category":"main","name_tr":"x"}]') $$,
  (select a_id from tests.g), (select a_id from tests.g)), '%invalid_image_path%', 'no path traversal');
select throws_like(format($$ select public.publish_menu('%s', '2026-11-21', array['%1$s/1.jpg','%1$s/2.jpg','%1$s/3.jpg','%1$s/4.jpg','%1$s/5.jpg'],
  '[{"category":"main","name_tr":"x"}]') $$, (select a_id from tests.g)), '%too_many_images%', 'at most 4 screenshots');
select throws_like(format($$ select public.publish_menu('%s', '2026-11-21', null, '[{"category":"main","name_tr":"x"}]', 'merge') $$,
  (select a_id from tests.g)), '%invalid_menu_mode%', 'unknown modes are refused');
select throws_like(format($$ select public.publish_menu('%s', '2026-11-21', null, '[{"category":"main","name_tr":"x"}]') $$,
  (select b_id from tests.g)), '%not_a_member%', 'cannot publish a menu for another group');

-- Adding to today's menu (the cafeteria's second story)
select lives_ok(format($$ select public.publish_menu('%1$s', '2026-11-22', array['%1$s/a.jpg', '%1$s/b.jpg'],
  '[{"category":"soup","name_tr":"Ezogelin çorbası"},{"category":"main","name_tr":"Tavuk sote"},{"category":"side","name_tr":"Bulgur pilavı"}]', 'add') $$,
  (select a_id from tests.g)), 'adding with no menu yet publishes it');
select is((select count(*)::int from public.menu_items i join public.menus m on m.id = i.menu_id where m.menu_date = '2026-11-22'), 3,
  'first add creates the menu');
select tests.login(tests.a());
select lives_ok(format($$ select public.publish_menu('%1$s', '2026-11-22', array['%1$s/c.jpg', '%1$s/d.jpg', '%1$s/e.jpg'],
  '[{"category":"dessert","name_tr":"Sütlaç","name_en":"Rice pudding"},{"category":"side","name_tr":"  bulgur   PİLAVI "},{"category":"soup","name_tr":"Tarhana"},{"category":"dessert","name_tr":"sütlaç"}]',
  'add') $$, (select a_id from tests.g)), 'a second member adds the dessert story');
select results_eq($$ select i.category, i.name_tr, i.name_en from public.menu_items i join public.menus m on m.id = i.menu_id
                     where m.menu_date = '2026-11-22' order by i.position $$,
  $$ values ('soup'::text, 'Ezogelin çorbası'::text, null::text), ('soup', 'Tarhana', null), ('main', 'Tavuk sote', null),
            ('side', 'Bulgur pilavı', null), ('dessert', 'Sütlaç', 'Rice pudding') $$,
  'new dishes are added once, repeats skipped, the menu ordered by category');
select is((select image_paths from public.menus where menu_date = '2026-11-22'),
  array[(select a_id from tests.g) || '/b.jpg', (select a_id from tests.g) || '/c.jpg',
        (select a_id from tests.g) || '/d.jpg', (select a_id from tests.g) || '/e.jpg'],
  'screenshots are appended, keeping the newest 4');
select is((select published_by from public.menus where menu_date = '2026-11-22'), tests.a(), 'the last publisher is shown');
select lives_ok(format($$ select public.publish_menu('%s', '2026-11-22', null, '[{"category":"main","name_tr":"Mantı"}]', 'replace') $$,
  (select a_id from tests.g)), 'replace still replaces');
select is((select count(*)::int from public.menu_items i join public.menus m on m.id = i.menu_id where m.menu_date = '2026-11-22'), 1,
  'replace drops the earlier dishes');
select ok(not has_function_privilege('anon', 'public.publish_menu(uuid, date, text[], jsonb, text)', 'execute'), 'anon cannot publish');

-- -----------------------------------------------------------------------------
-- Roles, leaving, deleting
-- -----------------------------------------------------------------------------
select tests.login(tests.a());
select throws_like($$ select public.leave_group((select a_id from tests.g)) $$, '%last_admin%',
  'last admin cannot leave while others remain');
select throws_like($$ select public.set_member_role((select a_id from tests.g), tests.a(), 'member') $$, '%last_admin%',
  'last admin cannot demote themselves');
select throws_like($$ select public.remove_member((select a_id from tests.g), tests.a()) $$, '%use_leave_group%',
  'admin removes self via leave_group only');
select lives_ok($$ select public.set_member_role((select a_id from tests.g), tests.b(), 'admin') $$, 'Alice promotes Bob');
select lives_ok($$ select public.leave_group((select a_id from tests.g)) $$, 'Alice can leave once Bob is admin');
select is((select count(*)::int from public.groups), 0, 'Alice no longer sees group A');

select tests.login(tests.b());
select lives_ok($$ select public.remove_member((select a_id from tests.g), tests.c()) $$, 'Bob removes Cem');
select tests.login(tests.c());
select is((select count(*)::int from public.polls), 0, 'removed member sees no polls');

select tests.login(tests.d());
select lives_ok($$ select public.leave_group((select b_id from tests.g)) $$, 'last member leaves group B');
select tests.login(null);
select is((select count(*)::int from public.groups where id = (select b_id from tests.g)), 0,
  'group deleted when its last member leaves');

-- -----------------------------------------------------------------------------
-- Creating a group with a poll schedule (onboarding frame 30)
-- -----------------------------------------------------------------------------
select tests.login(tests.e());
select public.upsert_my_profile('Eve');
select lives_ok($$ select public.create_group('Ofis E', '{3,1,1,6}', '09:00', '09:00', '09:30') $$,
  'create a group with a custom schedule');
select is(
  (select format('%s %s %s %s', workdays, poll_open_time, menu_reminder_time, poll_close_time)
   from public.groups where name = 'Ofis E'),
  '{1,3,6} 09:00:00 09:00:00 09:30:00',
  'schedule is stored; work days sorted and de-duplicated');
select is(
  (select format('%s %s %s %s', workdays, poll_open_time, menu_reminder_time, poll_close_time)
   from public.create_group('Ofis E2')),
  '{1,2,3,4,5} 10:30:00 10:45:00 11:45:00',
  'name-only call keeps the default schedule');
select throws_like($$ select public.create_group('X', '{}') $$, '%invalid_schedule%',
  'at least one work day is required');
select throws_like($$ select public.create_group('X', '{0,8}') $$, '%invalid_schedule%',
  'work days must be ISO weekdays');
select throws_like($$ select public.create_group('X', '{1}', '12:00', '12:30', '11:45') $$, '%invalid_schedule%',
  'poll must open before it closes');
select throws_like($$ select public.create_group('X', '{1}', '10:30', '11:45', '11:45') $$, '%invalid_schedule%',
  'menu reminder must be before the close');
select throws_like($$ select public.create_group('X', '{1}', '10:30', '10:00', '11:45') $$, '%invalid_schedule%',
  'menu reminder cannot be before the open');
select is((select count(*)::int from public.group_members where user_id = tests.e()), 2,
  'rejected schedules create no group');

-- Office location (onboarding frame 29)
select is(
  (select format('%s %s', office_lat, office_lng)
   from public.create_group('Ofis E3', p_office_lat => 39.9208, p_office_lng => 32.8541)),
  '39.9208 32.8541',
  'office location is stored');
select is(
  (select office_lat is null and office_lng is null from public.groups where name = 'Ofis E2'),
  true,
  'a group can still be created without a location');
select throws_like($$ select public.create_group('X', p_office_lat => 39.9) $$, '%invalid_location%',
  'latitude without longitude is rejected');
select throws_like($$ select public.create_group('X', p_office_lng => 32.8) $$, '%invalid_location%',
  'longitude without latitude is rejected');
select throws_like($$ select public.create_group('X', p_office_lat => 91, p_office_lng => 32.8) $$, '%invalid_location%',
  'latitude must be within ±90');
select throws_like($$ select public.create_group('X', p_office_lat => 39.9, p_office_lng => -181) $$, '%invalid_location%',
  'longitude must be within ±180');
select throws_like($$ select public.create_group('X', p_office_lat => 'NaN', p_office_lng => 32.8) $$, '%invalid_location%',
  'NaN is rejected');
select is((select count(*)::int from public.group_members where user_id = tests.e()), 3,
  'rejected locations create no group');
select tests.login(null);

select tests.login(tests.b());
select lives_ok($$ select public.delete_group((select a_id from tests.g)) $$, 'admin deletes group A');
select tests.login(null);
-- The place FKs are deferred; force the commit-time check now (the test rolls back).
select lives_ok($$ set constraints all immediate $$, 'deferred FK checks pass after group deletes');
select is((select count(*)::int from public.places), 0, 'deleting groups cascades to places');

select * from finish();
rollback;
