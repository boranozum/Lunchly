-- Places (F-41–F-43): who can read, add, edit, archive. Run with: supabase test db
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

-- Pia and Mert share a group; Oya is in another group.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f001', 'pia@test'),
  ('00000000-0000-0000-0000-00000000f002', 'mert@test'),
  ('00000000-0000-0000-0000-00000000f003', 'oya@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000f001', 'Pia'),
  ('00000000-0000-0000-0000-00000000f002', 'Mert'),
  ('00000000-0000-0000-0000-00000000f003', 'Oya');
insert into public.groups (id, name, invite_code) values
  ('00000000-0000-0000-0000-0000000000a1', 'Places A', 'PLACESAAAA'),
  ('00000000-0000-0000-0000-0000000000b1', 'Places B', 'PLACESBBBB');
insert into public.group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000f001', 'admin'),
  ('00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-00000000f002', 'member'),
  ('00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-00000000f003', 'admin');

-- -----------------------------------------------------------------------------
-- Adding
-- -----------------------------------------------------------------------------
select pg_temp.login('00000000-0000-0000-0000-00000000f002');
select lives_ok($$
  insert into public.places (group_id, name, cuisine, walk_minutes, price_level, tags, google_place_id, notes, created_by)
  values ('00000000-0000-0000-0000-0000000000a1', 'Köfteci Arif', 'Köfte', 8, 2, '{fast,takeaway}', 'g-arif',
          'Cuma günleri kalabalık.', '00000000-0000-0000-0000-00000000f002') $$,
  'a member adds a place');
select throws_like($$
  insert into public.places (group_id, name, created_by)
  values ('00000000-0000-0000-0000-0000000000b1', 'Sneaky', '00000000-0000-0000-0000-00000000f002') $$,
  '%row-level security%', 'cannot add to a group you are not in');
select throws_like($$
  insert into public.places (group_id, name, tags, created_by)
  values ('00000000-0000-0000-0000-0000000000a1', 'Bad tag', '{spicy}', '00000000-0000-0000-0000-00000000f002') $$,
  '%places_tags_known%', 'unknown tags are rejected');
select throws_like($$
  insert into public.places (group_id, name, notes, created_by)
  values ('00000000-0000-0000-0000-0000000000a1', 'Long note', repeat('x', 301), '00000000-0000-0000-0000-00000000f002') $$,
  '%places_notes_length%', 'notes are at most 300 characters');
select throws_like($$
  insert into public.places (group_id, name, google_place_id, created_by)
  values ('00000000-0000-0000-0000-0000000000a1', 'Arif again', 'g-arif', '00000000-0000-0000-0000-00000000f002') $$,
  '%places_group_google_place_id_key%', 'the same Google place cannot be added twice to a group');

-- Another group can add the same Google place.
select pg_temp.login('00000000-0000-0000-0000-00000000f003');
select lives_ok($$
  insert into public.places (group_id, name, google_place_id, created_by)
  values ('00000000-0000-0000-0000-0000000000b1', 'Köfteci Arif', 'g-arif', '00000000-0000-0000-0000-00000000f003') $$,
  'another group can add the same Google place');

-- -----------------------------------------------------------------------------
-- Reading
-- -----------------------------------------------------------------------------
select is((select count(*) from public.places), 1::bigint, 'Oya sees only her group''s places');
select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select is((select count(*) from public.places), 1::bigint, 'Pia sees only her group''s places');

-- -----------------------------------------------------------------------------
-- Editing and archiving (any member, F-43)
-- -----------------------------------------------------------------------------
select lives_ok($$ update public.places set walk_minutes = 9, notes = 'Erken çıkın.' where google_place_id = 'g-arif' $$,
  'another member edits the place');
select is((select walk_minutes || ' ' || notes from public.places where google_place_id = 'g-arif'),
  '9 Erken çıkın.', 'the edit is saved');
select lives_ok($$ update public.places set is_archived = true where google_place_id = 'g-arif' $$,
  'a member archives a place');
select throws_like($$ update public.places set created_by = null $$,
  '%permission denied%', 'created_by cannot be changed');

select pg_temp.login('00000000-0000-0000-0000-00000000f003');
update public.places set name = 'Hijacked'
where group_id = '00000000-0000-0000-0000-0000000000a1';
select pg_temp.login(null);
select is((select name from public.places
           where group_id = '00000000-0000-0000-0000-0000000000a1' and google_place_id = 'g-arif'),
  'Köfteci Arif', 'a non-member''s update changes nothing');

select pg_temp.login('00000000-0000-0000-0000-00000000f001');
select throws_like($$ delete from public.places $$, '%permission denied%',
  'places are archived, never deleted');

select * from finish();
rollback;
