-- Import places from another group (F-44). Run with: supabase test db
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

-- Pia is in A (target), B (same office as A) and D (2 km away).
-- Oya is only in C.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000e001', 'pia@test'),
  ('00000000-0000-0000-0000-00000000e002', 'oya@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000e001', 'Pia'),
  ('00000000-0000-0000-0000-00000000e002', 'Oya');
insert into public.groups (id, name, invite_code, office_lat, office_lng) values
  ('00000000-0000-0000-0000-0000000001a1', 'Import A', 'IMPORTAAAA', 39.9200, 32.8500),
  ('00000000-0000-0000-0000-0000000001b1', 'Import B', 'IMPORTBBBB', 39.9205, 32.8505),
  ('00000000-0000-0000-0000-0000000001c1', 'Import C', 'IMPORTCCCC', 39.9200, 32.8500),
  ('00000000-0000-0000-0000-0000000001d1', 'Import D', 'IMPORTDDDD', 39.9380, 32.8600);
insert into public.group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000001a1', '00000000-0000-0000-0000-00000000e001', 'admin'),
  ('00000000-0000-0000-0000-0000000001b1', '00000000-0000-0000-0000-00000000e001', 'member'),
  ('00000000-0000-0000-0000-0000000001d1', '00000000-0000-0000-0000-00000000e001', 'member'),
  ('00000000-0000-0000-0000-0000000001c1', '00000000-0000-0000-0000-00000000e002', 'admin');

-- Target A already has two active places and one archived.
insert into public.places (id, group_id, name, google_place_id, is_archived)
overriding system value values
  (9101, '00000000-0000-0000-0000-0000000001a1', 'Usta Dürüm', 'g-usta', false),
  (9102, '00000000-0000-0000-0000-0000000001a1', 'Lokanta Bereket', null, false),
  (9103, '00000000-0000-0000-0000-0000000001a1', 'Pide Fırını', 'g-pide', true);

-- B (same office)
insert into public.places (id, group_id, name, cuisine, walk_minutes, drive_minutes, fixed_travel_mode,
                           price_level, tags, google_place_id, lat, lng, notes, is_archived)
overriding system value values
  (9201, '00000000-0000-0000-0000-0000000001b1', 'Köfteci Arif', 'Köfte', 8, 3, 'walk', 2, '{fast,takeaway}',
         'g-arif', 39.9230, 32.8540, 'B''s private note', false),
  (9202, '00000000-0000-0000-0000-0000000001b1', 'Dönerci Mahir', 'Döner', 10, null, null, 1, '{}',
         null, null, null, null, false),
  (9203, '00000000-0000-0000-0000-0000000001b1', 'Usta Dürüm (B)', null, 6, null, null, null, '{}',
         'g-usta', null, null, null, false),
  (9204, '00000000-0000-0000-0000-0000000001b1', '  lokanta BEREKET ', null, 4, null, null, null, '{}',
         null, null, null, null, false),
  (9205, '00000000-0000-0000-0000-0000000001b1', 'Pide Fırını', null, 11, null, null, null, '{}',
         'g-pide', null, null, null, false),
  (9206, '00000000-0000-0000-0000-0000000001b1', 'Old Place', null, null, null, null, null, '{}',
         null, null, null, null, true),
  (9207, '00000000-0000-0000-0000-0000000001b1', 'Balıkçı Hasan', null, 12, null, null, null, '{}',
         'g-balik', null, null, null, false);

-- D (far office)
insert into public.places (id, group_id, name, walk_minutes, drive_minutes, fixed_travel_mode,
                           google_place_id, lat, lng)
overriding system value values
  (9401, '00000000-0000-0000-0000-0000000001d1', 'Green Bowl', 5, 2, 'drive', 'g-green', 39.9390, 32.8610),
  (9402, '00000000-0000-0000-0000-0000000001d1', 'Balıkçı Hasan', 3, 2, null, 'g-balik', 39.9381, 32.8601);

-- C (Pia isn't a member)
insert into public.places (id, group_id, name)
overriding system value values
  (9301, '00000000-0000-0000-0000-0000000001c1', 'Hidden');

-- -----------------------------------------------------------------------------
-- Access
-- -----------------------------------------------------------------------------
select ok(not has_function_privilege('anon', 'public.import_places(uuid, bigint[])', 'execute'),
  'anon cannot import');
select ok(has_function_privilege('authenticated', 'public.import_places(uuid, bigint[])', 'execute'),
  'authenticated can import');
select ok(not has_function_privilege('authenticated',
  'private.distance_m(double precision, double precision, double precision, double precision)', 'execute'),
  'distance helper is private');

select pg_temp.login('00000000-0000-0000-0000-00000000e002');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1', '{9201}') $$,
  'not_a_member', 'a non-member cannot import into the group');

select pg_temp.login('00000000-0000-0000-0000-00000000e001');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1', '{9301}') $$,
  'place_not_found', 'places of a group you are not in are not found');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1', '{9206}') $$,
  'place_not_found', 'archived source places are not found');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1', '{9101}') $$,
  'place_not_found', 'places of the target group itself are not found');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1', '{9201,999999}') $$,
  'place_not_found', 'a missing id fails the whole import');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1', '{}') $$,
  'invalid_import', 'an empty list is rejected');
select throws_ok($$ select public.import_places('00000000-0000-0000-0000-0000000001a1',
                     array(select generate_series(1, 101)::bigint)) $$,
  'invalid_import', 'more than 100 ids are rejected');
select is((select count(*)::int from public.places where group_id = '00000000-0000-0000-0000-0000000001a1'), 3,
  'failed imports add nothing');

-- -----------------------------------------------------------------------------
-- Same office: copy, skip, restore
-- -----------------------------------------------------------------------------
create temp table r as
  select public.import_places('00000000-0000-0000-0000-0000000001a1', '{9201,9202,9203,9204,9205}') as res;

select is(jsonb_array_length((select res->'imported' from r)), 2, 'two places imported');
select is((select res->'restored' from r), '[9103]'::jsonb, 'the archived match is restored');
select is((select (res->>'skipped')::int from r), 2, 'matches by Google id and by name are skipped');

select results_eq($$
  select name, cuisine, walk_minutes, drive_minutes, fixed_travel_mode, travel_mode, price_level, tags,
         google_place_id, lat, lng, notes, is_archived, created_by
  from public.places
  where group_id = '00000000-0000-0000-0000-0000000001a1' and name = 'Köfteci Arif' $$,
  $$ values ('Köfteci Arif', 'Köfte', 8::smallint, 3::smallint, 'walk', 'walk', 2::smallint,
             '{fast,takeaway}'::text[], 'g-arif', 39.9230::double precision, 32.8540::double precision,
             null::text, false, '00000000-0000-0000-0000-00000000e001'::uuid) $$,
  'fields and travel times are copied from a group at the same office, notes are not');
select is((select walk_minutes from public.places
           where group_id = '00000000-0000-0000-0000-0000000001a1' and name = 'Dönerci Mahir'),
  10::smallint, 'a place without coordinates keeps its time at the same office');
select is((select count(*)::int from public.places
           where group_id = '00000000-0000-0000-0000-0000000001a1' and google_place_id = 'g-pide'), 1,
  'the restored place is not duplicated');
select is((select is_archived from public.places where id = 9103), false, 'restored place is active again');
select is((select name from public.places where id = 9101), 'Usta Dürüm', 'skipped matches are left unchanged');

-- Again: everything now matches an active place.
select is(public.import_places('00000000-0000-0000-0000-0000000001a1', '{9201,9202,9203,9204,9205}'),
  '{"imported": [], "restored": [], "skipped": 5}'::jsonb, 'importing twice adds nothing');

-- -----------------------------------------------------------------------------
-- Far office: times are left for the app to recalculate
-- -----------------------------------------------------------------------------
select is(jsonb_array_length(public.import_places('00000000-0000-0000-0000-0000000001a1', '{9401}')->'imported'), 1,
  'a place from a far group is imported');
select results_eq($$
  select walk_minutes, drive_minutes, fixed_travel_mode, travel_mode, lat, lng
  from public.places
  where group_id = '00000000-0000-0000-0000-0000000001a1' and google_place_id = 'g-green' $$,
  $$ values (null::smallint, null::smallint, null::text, null::text, 39.9390::double precision, 32.8610::double precision) $$,
  'times and the pinned mode are not copied from a far office; coordinates are');

-- -----------------------------------------------------------------------------
-- The same restaurant picked from two groups
-- -----------------------------------------------------------------------------
select is(public.import_places('00000000-0000-0000-0000-0000000001a1', '{9207,9402}')->'skipped', '1'::jsonb,
  'the second copy of the same place is skipped');
select is((select count(*)::int from public.places
           where group_id = '00000000-0000-0000-0000-0000000001a1' and google_place_id = 'g-balik'), 1,
  'it is imported once');
select is((select walk_minutes from public.places
           where group_id = '00000000-0000-0000-0000-0000000001a1' and google_place_id = 'g-balik'),
  12::smallint, 'the lowest id wins (from the same-office group here)');

-- Source groups are untouched.
select is((select count(*)::int from public.places where group_id = '00000000-0000-0000-0000-0000000001b1'), 7,
  'source places stay where they are');

select * from finish();
rollback;
