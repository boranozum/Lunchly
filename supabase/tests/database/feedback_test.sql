-- In-app feedback. Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- İlker is in group FB, Jale in another group; Nobody has no profile.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f101', 'ilker@test'),
  ('00000000-0000-0000-0000-00000000f102', 'jale@test'),
  ('00000000-0000-0000-0000-00000000f109', 'nobody@test');
insert into profiles (id, display_name, locale) values
  ('00000000-0000-0000-0000-00000000f101', 'İlker', 'tr'),
  ('00000000-0000-0000-0000-00000000f102', 'Jale', 'en');
insert into groups (id, name, invite_code) values
  ('00000000-0000-0000-0000-0000000000f1', 'FB', 'FEEDBACKAA'),
  ('00000000-0000-0000-0000-0000000000f2', 'Other', 'FEEDBACKBB');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000f1', '00000000-0000-0000-0000-00000000f101', 'admin'),
  ('00000000-0000-0000-0000-0000000000f2', '00000000-0000-0000-0000-00000000f102', 'admin');

-- Screenshots "uploaded" by İlker and Jale.
insert into storage.objects (bucket_id, name, owner) values
  ('feedback', '00000000-0000-0000-0000-00000000f101/shot1.png', '00000000-0000-0000-0000-00000000f101'),
  ('feedback', '00000000-0000-0000-0000-00000000f102/shot2.png', '00000000-0000-0000-0000-00000000f102');

select is((select public from storage.buckets where id = 'feedback'), false, 'the screenshot bucket is private');

-- -----------------------------------------------------------------------------
-- Sending
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000f101", "role": "authenticated"}';

select ok(submit_feedback('bug', '  Oy verince kart geri dönüyor  ',
  '00000000-0000-0000-0000-0000000000f1',
  '00000000-0000-0000-0000-00000000f101/shot1.png',
  '{"app_version": "1.0.3", "build": "14", "platform": "android", "os_version": "15",
    "device": "Pixel 8", "locale": "tr", "secret": "dropped"}') > 0, 'a bug with a screenshot');
select ok(submit_feedback('idea', 'Hava durumu daha büyük olsun') > 0, 'an idea, no group or screenshot');

select throws_like($$ select submit_feedback('praise', 'Süper') $$, '%invalid_feedback_kind%', 'only known kinds');
select throws_like($$ select submit_feedback('bug', '   ') $$, '%feedback_empty%', 'not empty');
select throws_like($$ select submit_feedback('bug', repeat('a', 2001)) $$, '%feedback_too_long%', 'at most 2000 characters');
select throws_like($$ select submit_feedback('bug', 'x', '00000000-0000-0000-0000-0000000000f2') $$,
  '%group_not_found%', 'only one of my groups');
select throws_like($$ select submit_feedback('bug', 'x', null, '00000000-0000-0000-0000-00000000f102/shot2.png') $$,
  '%invalid_screenshot_path%', 'not someone else''s screenshot');
select throws_like($$ select submit_feedback('bug', 'x', null, '00000000-0000-0000-0000-00000000f101/missing.png') $$,
  '%screenshot_not_found%', 'the screenshot must be uploaded first');

select throws_ok($$ select * from private.app_feedback $$, '42501', null, 'users cannot read feedback');
select throws_ok($$ insert into private.app_feedback (user_id, kind, message)
                    values ('00000000-0000-0000-0000-00000000f101', 'bug', 'x') $$,
  '42501', null, 'or write it directly');
select is((select count(*)::int from storage.objects where bucket_id = 'feedback'), 0,
  'screenshots cannot be read back');

-- Rate limit: 20 a day (2 sent above).
select submit_feedback('other', 'n' || i) from generate_series(1, 18) i;
select throws_like($$ select submit_feedback('other', 'one too many') $$, '%feedback_rate_limited%', '20 a day');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000f109", "role": "authenticated"}';
select throws_like($$ select submit_feedback('bug', 'x') $$, '%profile_required%', 'a profile is needed');
reset role;

select ok(not has_function_privilege('anon', 'public.submit_feedback(text, text, uuid, text, jsonb)', 'execute'),
  'anon cannot send feedback');

-- -----------------------------------------------------------------------------
-- What was stored
-- -----------------------------------------------------------------------------
select row_eq($$ select kind, message, status, context from private.app_feedback where kind = 'bug' $$,
  row('bug'::text, 'Oy verince kart geri dönüyor'::text, 'new'::text,
      '{"app_version": "1.0.3", "build": "14", "platform": "android", "os_version": "15",
        "device": "Pixel 8", "locale": "tr"}'::jsonb)::record,
  'trimmed message, known context keys only');
select row_eq($$ select author, group_name, version, device from private.app_feedback_inbox where kind = 'bug' $$,
  row('İlker'::text, 'FB'::text, '1.0.3 (14)'::text, 'Pixel 8'::text)::record, 'the inbox view names author and group');

delete from groups where id = '00000000-0000-0000-0000-0000000000f1';
select is((select count(*)::int from private.app_feedback where group_id is null), 20, 'feedback outlives its group');
delete from profiles where id = '00000000-0000-0000-0000-00000000f101';
select is((select count(*)::int from private.app_feedback), 0, 'and goes with the account');

select * from finish();
rollback;
