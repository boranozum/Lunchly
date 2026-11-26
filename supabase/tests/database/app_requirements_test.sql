-- App requirements: minimum and latest build per platform. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

update private.app_requirements
set min_build = 5, latest_build = 7, update_url = 'https://example.test/ios'
where platform = 'ios';

-- anon (before sign-in) can ask
set local role anon;
select results_eq(
  $$ select min_build, latest_build, update_url from public.app_requirements('ios') $$,
  $$ values (5, 7, 'https://example.test/ios') $$,
  'anon reads the iOS row'
);
select is(
  (select count(*)::int from public.app_requirements('android')),
  1,
  'anon reads the Android row'
);
select is_empty(
  $$ select * from public.app_requirements('windows') $$,
  'an unknown platform returns nothing'
);
select throws_ok(
  $$ select * from private.app_requirements $$,
  '42501',
  null,
  'anon cannot read the table directly'
);
reset role;

-- signed-in users can ask too, but can't write
select set_config('request.jwt.claims',
  json_build_object('sub', gen_random_uuid(), 'role', 'authenticated')::text, true);
set local role authenticated;
select is(
  (select min_build from public.app_requirements('ios')),
  5,
  'authenticated reads the iOS row'
);
select throws_ok(
  $$ update private.app_requirements set min_build = 1 $$,
  '42501',
  null,
  'authenticated cannot change the table'
);
reset role;

-- checks
select throws_ok(
  $$ insert into private.app_requirements (platform, update_url) values ('web', 'x') $$,
  '23514',
  null,
  'only ios and android'
);
select throws_ok(
  $$ update private.app_requirements set min_build = 0 where platform = 'ios' $$,
  '23514',
  null,
  'min_build is at least 1'
);

select * from finish();
rollback;
