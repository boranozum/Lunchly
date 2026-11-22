-- In-app account deletion: delete_my_account(). Run with: supabase test db
--
-- Ada deletes her account. She shares "Shared" with Bora (also admin) and Cem,
-- and is alone in "Solo". Eda is the only admin of "Blocked" (with Fuat), so
-- she can't go yet. The auth user itself is removed afterwards by the
-- delete-account Edge Function, not here.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000e001', 'ada@test'),
  ('00000000-0000-0000-0000-00000000e002', 'bora@test'),
  ('00000000-0000-0000-0000-00000000e003', 'cem@test'),
  ('00000000-0000-0000-0000-00000000e004', 'eda@test'),
  ('00000000-0000-0000-0000-00000000e005', 'fuat@test');
insert into profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000e001', 'Ada'),
  ('00000000-0000-0000-0000-00000000e002', 'Bora'),
  ('00000000-0000-0000-0000-00000000e003', 'Cem'),
  ('00000000-0000-0000-0000-00000000e004', 'Eda'),
  ('00000000-0000-0000-0000-00000000e005', 'Fuat');

insert into groups (id, name, invite_code, created_by) values
  ('00000000-0000-0000-0000-0000000000e1', 'Shared', 'ACCSHARED1', '00000000-0000-0000-0000-00000000e001'),
  ('00000000-0000-0000-0000-0000000000e2', 'Solo', 'ACCSOLOAAA', '00000000-0000-0000-0000-00000000e001'),
  ('00000000-0000-0000-0000-0000000000e3', 'Blocked', 'ACCBLOCKED', '00000000-0000-0000-0000-00000000e004'),
  ('00000000-0000-0000-0000-0000000000e4', 'Eda solo', 'ACCEDASOLO', '00000000-0000-0000-0000-00000000e004');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-00000000e001', 'admin'),
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-00000000e002', 'admin'),
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-00000000e003', 'member'),
  ('00000000-0000-0000-0000-0000000000e2', '00000000-0000-0000-0000-00000000e001', 'admin'),
  ('00000000-0000-0000-0000-0000000000e3', '00000000-0000-0000-0000-00000000e004', 'admin'),
  ('00000000-0000-0000-0000-0000000000e3', '00000000-0000-0000-0000-00000000e005', 'member'),
  ('00000000-0000-0000-0000-0000000000e4', '00000000-0000-0000-0000-00000000e004', 'admin');

-- Shared history Ada took part in: a closed poll (outside, won by the place
-- she added and proposed, closed by her) and today's open poll.
insert into places (id, group_id, name, created_by) overriding system value values
  (1101, '00000000-0000-0000-0000-0000000000e1', 'Köfteci', '00000000-0000-0000-0000-00000000e001'),
  (1102, '00000000-0000-0000-0000-0000000000e1', 'Dürüm', null),
  (1103, '00000000-0000-0000-0000-0000000000e2', 'Solo place', '00000000-0000-0000-0000-00000000e001');
insert into polls (id, group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id, closed_by, closed_at, close_reason)
overriding system value values
  (1001, '00000000-0000-0000-0000-0000000000e1', current_date - 1, now() - interval '1 day', now() - interval '23 hours',
   'closed', 'outside', 1101, '00000000-0000-0000-0000-00000000e001', now() - interval '23 hours', 'forced'),
  (1002, '00000000-0000-0000-0000-0000000000e1', current_date, now() - interval '1 hour', now() + interval '1 hour',
   'open', null, null, null, null, null);
insert into poll_candidates (poll_id, place_id, source, proposed_by, vetoed_by, vetoed_at) values
  (1001, 1101, 'proposal', '00000000-0000-0000-0000-00000000e001', null, null),
  (1001, 1102, 'favourite', null, '00000000-0000-0000-0000-00000000e001', now() - interval '1 day'),
  (1002, 1101, 'favourite', null, null, null),
  (1002, 1102, 'favourite', null, null, null);
insert into step1_votes (poll_id, user_id, choice) values
  (1001, '00000000-0000-0000-0000-00000000e001', 'outside'),
  (1001, '00000000-0000-0000-0000-00000000e002', 'outside'),
  (1002, '00000000-0000-0000-0000-00000000e001', 'outside'),
  (1002, '00000000-0000-0000-0000-00000000e002', 'cafeteria');
insert into approvals (poll_id, place_id, user_id, is_super) values
  (1001, 1101, '00000000-0000-0000-0000-00000000e001', true),
  (1001, 1101, '00000000-0000-0000-0000-00000000e002', false),
  (1002, 1101, '00000000-0000-0000-0000-00000000e001', true);
insert into lunch_ratings (poll_id, user_id, rating) values
  (1001, '00000000-0000-0000-0000-00000000e001', 1),
  (1001, '00000000-0000-0000-0000-00000000e002', -1);
insert into private.lunch_feedback (poll_id, user_id, reasons) values
  (1001, '00000000-0000-0000-0000-00000000e001', '{slow}');
insert into absences (group_id, user_id, absent_on) values
  ('00000000-0000-0000-0000-0000000000e1', '00000000-0000-0000-0000-00000000e001', current_date + 1);
insert into device_tokens (token, user_id, platform) values
  ('tok-ada', '00000000-0000-0000-0000-00000000e001', 'android'),
  ('tok-bora', '00000000-0000-0000-0000-00000000e002', 'android');
insert into menus (id, group_id, menu_date, published_by) overriding system value values
  (1201, '00000000-0000-0000-0000-0000000000e1', current_date, '00000000-0000-0000-0000-00000000e001');
insert into menu_items (menu_id, category, name_tr) values (1201, 'soup', 'Mercimek çorbası');
insert into private.menu_reads (user_id, group_id) values
  ('00000000-0000-0000-0000-00000000e001', '00000000-0000-0000-0000-0000000000e1');

-- -----------------------------------------------------------------------------
-- Access
-- -----------------------------------------------------------------------------
select ok(has_function_privilege('authenticated', 'public.delete_my_account()', 'execute'),
  'signed-in users can call delete_my_account');
select ok(not has_function_privilege('anon', 'public.delete_my_account()', 'execute'),
  'anon can''t');
select hasnt_function('public', 'delete_my_account', array['uuid'],
  'there is no variant that takes someone else''s id');

set local role anon;
select throws_ok($$ select delete_my_account() $$, '42501', null, 'anon is refused');
reset role;

set local role authenticated;
set local request.jwt.claims = '{"role": "authenticated"}';
select throws_ok($$ select delete_my_account() $$, '42501', 'not_authenticated',
  'a token without a user is refused');
reset role;

-- -----------------------------------------------------------------------------
-- The only admin with others left is blocked, and nothing changes
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e004", "role": "authenticated"}';
select throws_ok($$ select delete_my_account() $$, 'P0001', 'last_admin',
  'the only admin of a group with others can''t delete the account');
reset role;

-- The error's DETAIL lists the groups to hand over (read as the owner here;
-- auth.uid() only looks at the claims).
create temp table blocked_detail (detail text);
do $$
declare
  v_detail text;
begin
  perform set_config('request.jwt.claims',
    '{"sub": "00000000-0000-0000-0000-00000000e004", "role": "authenticated"}', true);
  begin
    perform public.delete_my_account();
  exception when others then
    get stacked diagnostics v_detail = pg_exception_detail;
  end;
  insert into blocked_detail values (v_detail);
end;
$$;
select is((select detail from blocked_detail), '00000000-0000-0000-0000-0000000000e3',
  'the error names the group that needs a new admin (not her solo group)');

select ok(exists (select 1 from profiles where id = '00000000-0000-0000-0000-00000000e004'),
  'a blocked deletion keeps the profile');
select ok(exists (select 1 from groups where id = '00000000-0000-0000-0000-0000000000e4'),
  'and her solo group');
select is((select count(*)::int from group_members where user_id = '00000000-0000-0000-0000-00000000e004'), 2,
  'and her memberships');

-- -----------------------------------------------------------------------------
-- Ada deletes her account
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e001", "role": "authenticated"}';
select lives_ok($$ select delete_my_account() $$, 'Ada deletes her account (Bora is still an admin)');
reset role;

-- Personal data is gone.
select ok(not exists (select 1 from profiles where id = '00000000-0000-0000-0000-00000000e001'), 'her profile is gone');
select is((select count(*)::int from group_members where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her memberships');
select is((select count(*)::int from step1_votes where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her Step 1 votes, open and closed');
select is((select count(*)::int from approvals where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her approvals and super-likes');
select is((select count(*)::int from lunch_ratings where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her ratings');
select is((select count(*)::int from private.lunch_feedback where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her rating feedback');
select is((select count(*)::int from absences where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her absences');
select is((select count(*)::int from device_tokens where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her push tokens');
select is((select count(*)::int from private.menu_reads where user_id = '00000000-0000-0000-0000-00000000e001'), 0, 'her menu-read quota rows');

-- Her solo group goes with her; the shared one stays.
select ok(not exists (select 1 from groups where id = '00000000-0000-0000-0000-0000000000e2'), 'the group she was alone in is deleted');
select ok(not exists (select 1 from places where id = 1103), 'with its places');
select ok(exists (select 1 from groups where id = '00000000-0000-0000-0000-0000000000e1'), 'the shared group stays');
select is((select created_by from groups where id = '00000000-0000-0000-0000-0000000000e1'), null, 'its creator is anonymised');
select is((select count(*)::int from group_members where group_id = '00000000-0000-0000-0000-0000000000e1'), 2, 'the other members stay');

-- Shared history stays, without her name on it.
select is((select (status, outcome, winner_place_id)::text from polls where id = 1001), '(closed,outside,1101)', 'the closed poll''s result stays');
select is((select closed_by from polls where id = 1001), null, 'who closed it is anonymised');
select is((select created_by from places where id = 1101), null, 'the place she added stays, anonymised');
select ok(exists (select 1 from poll_candidates where poll_id = 1001 and place_id = 1101 and proposed_by is null),
  'her proposal stays on the shortlist, anonymised');
select ok(exists (select 1 from poll_candidates where poll_id = 1001 and place_id = 1102 and vetoed_by is null and vetoed_at is not null),
  'her veto still counts, anonymised');
select is((select published_by from menus where id = 1201), null, 'the menu she published stays, anonymised');
select is((select count(*)::int from menu_items where menu_id = 1201), 1, 'with its dishes');

-- Other people's data is untouched.
select is((select count(*)::int from step1_votes where user_id = '00000000-0000-0000-0000-00000000e002'), 2, 'Bora''s votes stay');
select is((select count(*)::int from approvals where user_id = '00000000-0000-0000-0000-00000000e002'), 1, 'and his approval');
select is((select count(*)::int from lunch_ratings where user_id = '00000000-0000-0000-0000-00000000e002'), 1, 'and his rating');
select is((select count(*)::int from device_tokens where user_id = '00000000-0000-0000-0000-00000000e002'), 1, 'and his push token');

-- The auth user is left for the Edge Function (Auth admin API).
select ok(exists (select 1 from auth.users where id = '00000000-0000-0000-0000-00000000e001'),
  'the auth user is not touched in SQL');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e001", "role": "authenticated"}';
select lives_ok($$ select delete_my_account() $$, 'calling it again is harmless (retry after a failed auth delete)');
reset role;

-- -----------------------------------------------------------------------------
-- A user can only delete themselves
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e003", "role": "authenticated"}';
select lives_ok($$ select delete_my_account() $$, 'Cem deletes his account');
reset role;
select ok(not exists (select 1 from profiles where id = '00000000-0000-0000-0000-00000000e003'), 'Cem is gone');
select ok(exists (select 1 from profiles where id = '00000000-0000-0000-0000-00000000e002'), 'Bora is not');
select ok(exists (select 1 from profiles where id = '00000000-0000-0000-0000-00000000e004'), 'nor Eda');

-- Once Fuat is an admin too, Eda can go; "Blocked" stays with Fuat.
update group_members set role = 'admin'
where group_id = '00000000-0000-0000-0000-0000000000e3' and user_id = '00000000-0000-0000-0000-00000000e005';
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000e004", "role": "authenticated"}';
select lives_ok($$ select delete_my_account() $$, 'after handing over admin, Eda can delete her account');
reset role;
select ok(exists (select 1 from groups where id = '00000000-0000-0000-0000-0000000000e3'), 'the group she handed over stays');
select ok(not exists (select 1 from groups where id = '00000000-0000-0000-0000-0000000000e4'), 'her solo group is deleted');

select * from finish();
rollback;
