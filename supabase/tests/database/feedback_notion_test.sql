-- Copying feedback to Notion: the queue, claims, and the trash on delete.
-- Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000f201', 'kaan@test'),
  ('00000000-0000-0000-0000-00000000f202', 'lale@test');
insert into profiles (id, display_name, locale) values
  ('00000000-0000-0000-0000-00000000f201', 'Kaan', 'tr'),
  ('00000000-0000-0000-0000-00000000f202', 'Lale', 'tr');
insert into groups (id, name, invite_code) values
  ('00000000-0000-0000-0000-0000000000f3', 'Notion grubu', 'NOTIONAAAA');

insert into private.app_feedback (id, user_id, group_id, kind, message, context) overriding system value values
  (9101, '00000000-0000-0000-0000-00000000f201', '00000000-0000-0000-0000-0000000000f3', 'bug', 'Kart geri dönüyor',
   '{"app_version": "1.0.3", "build": "14", "platform": "android"}'),
  (9102, '00000000-0000-0000-0000-00000000f201', null, 'idea', 'Hava durumu büyük olsun', '{}'),
  (9103, '00000000-0000-0000-0000-00000000f202', null, 'other', 'Merhaba', '{}');

-- -----------------------------------------------------------------------------
-- Claims
-- -----------------------------------------------------------------------------
select is((select jsonb_path_query_array(claim_feedback_for_notion(2), '$[*].id')), '[9101, 9102]'::jsonb,
  'claims the oldest rows first, up to the limit');
select row_eq($$ select r->>'author', r->>'group_name', r->'context'->>'app_version'
                 from jsonb_array_elements(claim_feedback_for_notion(10)) r $$,
  row('Lale'::text, null::text, null::text)::record,
  'claimed rows are not handed out again for 5 minutes');

select finish_feedback_notion(9101, 'page-9101');
select finish_feedback_notion(9102, null, 'notion 503');
update private.app_feedback set notion_claimed_at = now() - interval '6 minutes' where id = 9103;

select is((select jsonb_path_query_array(claim_feedback_for_notion(10), '$[*].id')), '[9102, 9103]'::jsonb,
  'a failed row and a stale claim come back; a copied row does not');
select row_eq($$ select notion_page_id, notion_attempts, notion_error from private.app_feedback where id = 9102 $$,
  row(null::text, 1, 'notion 503'::text)::record, 'the failure is counted');

update private.app_feedback set notion_attempts = 5, notion_claimed_at = null where id = 9102;
update private.app_feedback set notion_claimed_at = null where id = 9103;
select is((select jsonb_path_query_array(claim_feedback_for_notion(10), '$[*].id')), '[9103]'::jsonb,
  'gives up after 5 tries');

-- -----------------------------------------------------------------------------
-- Trash: deleting the account queues its Notion pages
-- -----------------------------------------------------------------------------
delete from profiles where id = '00000000-0000-0000-0000-00000000f201';
select is((select count(*)::int from private.app_feedback where user_id = '00000000-0000-0000-0000-00000000f201'), 0,
  'feedback goes with the account');
select is(notion_trash_queue(), array['page-9101'], 'and its copied Notion page is queued for the trash');

select finish_notion_trash('page-9101', 'notion 500');
select is((select attempts from private.notion_trash where page_id = 'page-9101'), 1, 'a failed trash try is counted');
select finish_notion_trash('page-9101');
select is(notion_trash_queue(), '{}'::text[], 'and forgotten once done');

-- -----------------------------------------------------------------------------
-- Only the service role
-- -----------------------------------------------------------------------------
select ok(not has_function_privilege('authenticated', 'public.claim_feedback_for_notion(int)', 'execute'),
  'users cannot claim feedback');
select ok(not has_function_privilege('authenticated', 'public.finish_feedback_notion(bigint, text, text)', 'execute'),
  'or mark it copied');
select ok(not has_function_privilege('anon', 'public.notion_trash_queue(int)', 'execute'), 'or read the trash queue');
select ok(has_function_privilege('service_role', 'public.claim_feedback_for_notion(int)', 'execute'),
  'the function can');

select * from finish();
rollback;
