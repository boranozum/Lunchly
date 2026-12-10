-- Approving or super-liking a place without a Step 1 vote counts as an
-- Outside vote; an existing vote stays, a veto adds none, and taking the
-- approval back keeps the vote. Run with: supabase test db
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

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000a1001', 'ai1@test'),
  ('00000000-0000-0000-0000-0000000a1002', 'ai2@test'),
  ('00000000-0000-0000-0000-0000000a1003', 'ai3@test'),
  ('00000000-0000-0000-0000-0000000a1004', 'ai4@test'),
  ('00000000-0000-0000-0000-0000000a1005', 'ai5@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-0000000a1001', 'Approver'),
  ('00000000-0000-0000-0000-0000000a1002', 'Cafeteria'),
  ('00000000-0000-0000-0000-0000000a1003', 'Vetoer'),
  ('00000000-0000-0000-0000-0000000a1004', 'Superliker'),
  ('00000000-0000-0000-0000-0000000a1005', 'Absent');

insert into public.groups (id, name, invite_code) values
  ('00000000-0000-0000-0000-0000000a10c1', 'g', 'IMPLYOUTGG');
insert into public.group_members (group_id, user_id, role)
select '00000000-0000-0000-0000-0000000a10c1', id, 'member'
from public.profiles where id::text like '%a100_';

insert into public.places (id, group_id, name)
overriding system value values
  (961, '00000000-0000-0000-0000-0000000a10c1', 'A'),
  (962, '00000000-0000-0000-0000-0000000a10c1', 'B');

insert into public.polls (id, group_id, poll_date, opens_at, closes_at)
overriding system value values
  (9601, '00000000-0000-0000-0000-0000000a10c1', current_date, now() - interval '1 minute', now() + interval '1 hour');
insert into public.poll_candidates (poll_id, place_id, source) values
  (9601, 961, 'rotation'), (9601, 962, 'rotation');

insert into public.step1_votes (poll_id, user_id, choice) values
  (9601, '00000000-0000-0000-0000-0000000a1002', 'cafeteria');
insert into public.absences (group_id, user_id, absent_on) values
  ('00000000-0000-0000-0000-0000000a10c1', '00000000-0000-0000-0000-0000000a1005', current_date);

create function pg_temp.vote(p_user text) returns text language sql as $$
  select choice from public.step1_votes
  where poll_id = 9601 and user_id = ('00000000-0000-0000-0000-0000000a100' || p_user)::uuid
$$;
grant execute on function pg_temp.vote(text) to authenticated;

-- No Step 1 vote + approval -> Outside
select pg_temp.login('00000000-0000-0000-0000-0000000a1001');
select lives_ok($$ select public.set_approval(9601, 961, true) $$, 'approve without a Step 1 vote');
select is(pg_temp.vote('1'), 'outside', 'approval counts as an Outside vote');

-- Taking the approval back keeps the vote
select lives_ok($$ select public.set_approval(9601, 961, false) $$, 'un-approve');
select is(pg_temp.vote('1'), 'outside', 'removing the approval keeps the Outside vote');

-- Switching to Cafeteria afterwards sticks through further approvals
select public.cast_step1_vote(9601, 'cafeteria');
select public.set_approval(9601, 962, true);
select is(pg_temp.vote('1'), 'cafeteria', 'a later approval does not undo a switch to Cafeteria');

-- An existing Cafeteria vote is not changed
select pg_temp.login('00000000-0000-0000-0000-0000000a1002');
select public.set_approval(9601, 961, true);
select is(pg_temp.vote('2'), 'cafeteria', 'approval keeps an existing Cafeteria vote');

-- A veto adds no vote
select pg_temp.login('00000000-0000-0000-0000-0000000a1003');
select lives_ok($$ select public.veto_place(9601, 962) $$, 'veto without a Step 1 vote');
select is(pg_temp.vote('3'), null, 'a veto does not count as an Outside vote');

-- A super-like on its own counts too
select pg_temp.login('00000000-0000-0000-0000-0000000a1004');
select lives_ok($$ select public.set_super_like(9601, 961) $$, 'super-like without a Step 1 vote');
select is(pg_temp.vote('4'), 'outside', 'super-like counts as an Outside vote');

-- Approving while marked out means joining, as with a Step 1 vote
select pg_temp.login('00000000-0000-0000-0000-0000000a1005');
select public.set_approval(9601, 961, true);
select pg_temp.login(null);
select is(pg_temp.vote('5'), 'outside', 'absent member approving gets an Outside vote');
select ok(not exists (
  select 1 from public.absences
  where user_id = '00000000-0000-0000-0000-0000000a1005' and absent_on = current_date
), 'the implied vote clears the absence');

-- Closing: Approver + Cafeteria vote cafeteria (1 switched), Superliker and
-- Absent vote outside -> outside 2 vs cafeteria 2 -> fair weather -> outside.
select private.close_poll(9601, 'deadline', null);
select is((select outcome from public.polls where id = 9601), 'outside',
  'implied votes count when the poll closes');

select * from finish();
rollback;
