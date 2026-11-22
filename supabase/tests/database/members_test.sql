-- Member admin (F-94): leaving or being removed drops your votes in the open
-- poll, but not in closed ones. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000d001', 'ada@test'),
  ('00000000-0000-0000-0000-00000000d002', 'bora@test'),
  ('00000000-0000-0000-0000-00000000d003', 'cem@test');
insert into profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000d001', 'Ada'),
  ('00000000-0000-0000-0000-00000000d002', 'Bora'),
  ('00000000-0000-0000-0000-00000000d003', 'Cem');
insert into groups (id, name, invite_code)
values ('00000000-0000-0000-0000-0000000000d1', 'Members', 'MEMBERSAAA');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d001', 'admin'),
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d002', 'member'),
  ('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d003', 'member');

insert into places (id, group_id, name) overriding system value
values (951, '00000000-0000-0000-0000-0000000000d1', 'Köşe');

insert into polls (id, group_id, poll_date, opens_at, closes_at, status, outcome)
overriding system value values
  (961, '00000000-0000-0000-0000-0000000000d1', current_date - 1, now() - interval '1 day', now() - interval '23 hours', 'closed', 'cafeteria'),
  (962, '00000000-0000-0000-0000-0000000000d1', current_date, now() - interval '1 hour', now() + interval '1 hour', 'open', null);
insert into poll_candidates (poll_id, place_id, source) values
  (961, 951, 'favourite'), (962, 951, 'favourite');

insert into step1_votes (poll_id, user_id, choice)
select p, u, 'outside'
from (values (961), (962)) ps(p),
     (values ('00000000-0000-0000-0000-00000000d002'::uuid), ('00000000-0000-0000-0000-00000000d003'::uuid)) us(u);
insert into approvals (poll_id, place_id, user_id, is_super)
select p, 951, u, true
from (values (961), (962)) ps(p),
     (values ('00000000-0000-0000-0000-00000000d002'::uuid), ('00000000-0000-0000-0000-00000000d003'::uuid)) us(u);

-- Ada (admin) removes Bora.
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000d001", "role": "authenticated"}';
select lives_ok($$ select remove_member('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d002') $$,
  'an admin removes a member');
reset role;

select is((select count(*)::int from step1_votes where user_id = '00000000-0000-0000-0000-00000000d002' and poll_id = 962), 0,
  'the removed member''s vote in the open poll is gone');
select is((select count(*)::int from approvals where user_id = '00000000-0000-0000-0000-00000000d002' and poll_id = 962), 0,
  'and their approvals and super-like');
select is((select count(*)::int from step1_votes where user_id = '00000000-0000-0000-0000-00000000d002' and poll_id = 961), 1,
  'the closed poll keeps their vote');
select is((select count(*)::int from approvals where user_id = '00000000-0000-0000-0000-00000000d002' and poll_id = 961), 1,
  'and their approval');
select is((select count(*)::int from step1_votes where poll_id = 962), 1, 'others'' votes stay');

-- Cem leaves on his own.
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000d003", "role": "authenticated"}';
select lives_ok($$ select leave_group('00000000-0000-0000-0000-0000000000d1') $$, 'a member leaves');
reset role;
select is((select count(*)::int from step1_votes where poll_id = 962), 0, 'leaving drops the open-poll vote too');
select is((select count(*)::int from approvals where poll_id = 962), 0, 'and the approvals');
select is((select count(*)::int from step1_votes where poll_id = 961), 2, 'history stays');

-- Role changes: Ada can't demote herself as the only admin.
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000d001", "role": "authenticated"}';
select throws_like($$ select set_member_role('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d001', 'member') $$,
  '%last_admin%', 'the last admin can''t step down');
select throws_like($$ select remove_member('00000000-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-00000000d003') $$,
  '%member_not_found%', 'removing someone who already left');
reset role;

select ok(not has_function_privilege('authenticated', 'private.drop_open_poll_votes()', 'execute'),
  'the trigger function is not callable');

select * from finish();
rollback;
