-- Menu reading quota (F-51). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f001', 'reader@test'),
  ('00000000-0000-0000-0000-00000000f002', 'outsider@test');
insert into profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000f001', 'Reader'),
  ('00000000-0000-0000-0000-00000000f002', 'Outsider');
insert into groups (id, name, invite_code)
values ('00000000-0000-0000-0000-0000000000f1', 'Menu', 'MENUAAAAAA');
insert into group_members (group_id, user_id, role)
values ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000f001', 'admin');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000f002", "role": "authenticated"}';
select throws_like($$ select start_menu_read('00000000-0000-0000-0000-0000000000f1') $$,
  '%not_a_member%', 'non-members cannot read menus for a group');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000f001", "role": "authenticated"}';
select lives_ok($$ select start_menu_read('00000000-0000-0000-0000-0000000000f1') from generate_series(1, 20) $$,
  'a member can read 20 menus a day');
select throws_ok($$ select start_menu_read('00000000-0000-0000-0000-0000000000f1') $$,
  'menu_read_limit', 'the 21st is refused');
reset role;

update private.menu_reads set created_at = now() - interval '25 hours';
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000f001", "role": "authenticated"}';
select lives_ok($$ select start_menu_read('00000000-0000-0000-0000-0000000000f1') $$,
  'the limit resets after a day');
reset role;

select ok(not has_function_privilege('anon', 'public.start_menu_read(uuid)', 'execute'), 'anon cannot');
select ok(not has_table_privilege('authenticated', 'private.menu_reads', 'select'), 'the log is private');

select * from finish();
rollback;
