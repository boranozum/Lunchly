-- Post-lunch rating (F-81). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

-- Ece, Fuat, Gül (absent today), Halil (rating push off); Stranger is in no group.
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000b801', 'ece@test'),
  ('00000000-0000-0000-0000-00000000b802', 'fuat@test'),
  ('00000000-0000-0000-0000-00000000b803', 'gul@test'),
  ('00000000-0000-0000-0000-00000000b804', 'halil@test'),
  ('00000000-0000-0000-0000-00000000b809', 'stranger@test');
insert into profiles (id, display_name, locale) values
  ('00000000-0000-0000-0000-00000000b801', 'Ece', 'tr'),
  ('00000000-0000-0000-0000-00000000b802', 'Fuat', 'en'),
  ('00000000-0000-0000-0000-00000000b803', 'Gül', 'tr'),
  ('00000000-0000-0000-0000-00000000b804', 'Halil', 'tr'),
  ('00000000-0000-0000-0000-00000000b809', 'Stranger', 'tr');
update profiles set notify_rating = false where id = '00000000-0000-0000-0000-00000000b804';

-- Rating time two minutes ago (UTC group), so the push is due now.
insert into groups (id, name, invite_code, timezone, rating_prompt_time)
values ('00000000-0000-0000-0000-0000000000b8', 'Rate', 'RATEAAAAAA', 'UTC',
        ((now() at time zone 'UTC') - interval '2 minutes')::time);
insert into group_members (group_id, user_id, role)
select '00000000-0000-0000-0000-0000000000b8', id, case when email = 'ece@test' then 'admin' else 'member' end
from auth.users where email in ('ece@test', 'fuat@test', 'gul@test', 'halil@test');
insert into device_tokens (token, user_id, platform)
select 'tok-' || p.display_name, p.id, 'android' from profiles p where p.id::text like '%b80_';

insert into places (id, group_id, name) overriding system value values
  (881, '00000000-0000-0000-0000-0000000000b8', 'Usta Dürüm');

-- 891 today outside at Usta Dürüm; 892 a cafeteria day; 893 still open;
-- 894 an earlier visit to Usta Dürüm with one 👍.
insert into polls (id, group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id)
overriding system value values
  (891, '00000000-0000-0000-0000-0000000000b8', ((now() at time zone 'UTC') - interval '2 minutes')::date,
   now() - interval '4 hours', now() - interval '3 hours', 'closed', 'outside', 881),
  (892, '00000000-0000-0000-0000-0000000000b8', current_date - 1, now() - interval '28 hours', now() - interval '27 hours', 'closed', 'cafeteria', null),
  (893, '00000000-0000-0000-0000-0000000000b8', current_date + 1, now(), now() + interval '1 hour', 'open', null, null),
  (894, '00000000-0000-0000-0000-0000000000b8', current_date - 7, now() - interval '7 days', now() - interval '7 days' + interval '1 hour', 'closed', 'outside', 881);
insert into step1_votes (poll_id, user_id, choice) values
  (891, '00000000-0000-0000-0000-00000000b801', 'outside'),
  (891, '00000000-0000-0000-0000-00000000b802', 'outside'),
  (891, '00000000-0000-0000-0000-00000000b804', 'cafeteria');
insert into lunch_ratings (poll_id, user_id, rating) values (894, '00000000-0000-0000-0000-00000000b802', 1);
insert into absences (group_id, user_id, absent_on)
values ('00000000-0000-0000-0000-0000000000b8', '00000000-0000-0000-0000-00000000b803',
        ((now() at time zone 'UTC') - interval '2 minutes')::date);

-- -----------------------------------------------------------------------------
-- Rating
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b801", "role": "authenticated"}';

select throws_ok($$ insert into lunch_ratings (poll_id, user_id, rating) values (891, '00000000-0000-0000-0000-00000000b801', 1) $$,
  '42501', null, 'ratings cannot be written directly');

select row_eq($$ select (s->>'rateable')::bool, s->>'place_name', s->'my_rating', (s->>'going')::int, (s->>'place_ups')::int
                 from lunch_rating_summary(891) s $$,
  row(true, 'Usta Dürüm'::text, 'null'::jsonb, 2, 1)::record, 'summary before anyone rated today');

select is((rate_lunch(891, 1))->>'my_rating', '1', '👍');
select row_eq($$ select (s->>'ups')::int, (s->>'downs')::int, (s->>'place_ups')::int from lunch_rating_summary(891) s $$,
  row(1, 0, 2)::record, 'counted for the day and the place');

select is((rate_lunch(891, -1, array['slow', 'price', 'slow'], '  Çok bekledik  '))->'reasons',
  '{"slow": 1, "price": 1}'::jsonb, '👎 with reasons (duplicates dropped)');
select is((lunch_rating_summary(891))->'notes', '["Çok bekledik"]'::jsonb, 'the note, trimmed');
select is((select rating from lunch_ratings where poll_id = 891 and user_id = '00000000-0000-0000-0000-00000000b801'),
  -1::smallint, 'changed to 👎');

select is((rate_lunch(891, 1))->'reasons', '{}'::jsonb, 'reasons go with a 👍');
select is((rate_lunch(891, 0))->>'my_rating', '0', 'didn''t go');
select is((select count(*)::int from lunch_ratings where poll_id = 891), 0, 'didn''t go is not a rating');
select is((rate_lunch(891, null))->'my_rating', 'null'::jsonb, 'answer taken back');

select throws_like($$ select rate_lunch(892, 1) $$, '%poll_not_rateable%', 'cafeteria days are not rated');
select throws_like($$ select rate_lunch(893, 1) $$, '%poll_not_rateable%', 'open polls are not rated');
select throws_like($$ select rate_lunch(891, 2) $$, '%invalid_rating%', 'only -1, 0, 1');
select throws_like($$ select rate_lunch(891, -1, array['loud']) $$, '%invalid_reason%', 'only known reasons');
select throws_like($$ select rate_lunch(891, -1, '{}', repeat('a', 281)) $$, '%note_too_long%', 'notes are short');

-- Fuat 👎 with a note; Ece sees the note but not who wrote it.
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b802", "role": "authenticated"}';
select rate_lunch(891, -1, array['taste'], 'Soğuktu');
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b801", "role": "authenticated"}';
select is((lunch_rating_summary(891))->'notes', '["Soğuktu"]'::jsonb, 'notes are shared without names');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b809", "role": "authenticated"}';
select throws_like($$ select rate_lunch(891, 1) $$, '%poll_not_found%', 'non-members cannot rate');
select throws_like($$ select lunch_rating_summary(891) $$, '%poll_not_found%', 'or read the summary');
reset role;

select ok(not has_function_privilege('anon', 'public.rate_lunch(bigint, int, text[], text)', 'execute'), 'anon cannot rate');

-- -----------------------------------------------------------------------------
-- Push
-- -----------------------------------------------------------------------------
delete from private.push_jobs;
select private.queue_push_jobs();
select is((select array_agg(poll_id) from private.push_jobs where kind = 'rating'), array[891]::bigint[],
  'a rating push for today''s outside day only');

create temp table claim as select claim_push_jobs() as j;
-- Fuat already rated, Gül is away, Halil turned it off: only Ece.
select is((select jsonb_path_query_array(e, '$.recipients[*].token') from claim, jsonb_array_elements(j) e
           where e->>'kind' = 'rating'),
  '["tok-Ece"]'::jsonb, 'sent to members who haven''t answered');

select * from finish();
rollback;
