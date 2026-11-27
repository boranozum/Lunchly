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
-- 894 an earlier visit to Usta Dürüm rated 5★.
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
insert into lunch_ratings (poll_id, user_id, stars) values (894, '00000000-0000-0000-0000-00000000b802', 5);
insert into absences (group_id, user_id, absent_on)
values ('00000000-0000-0000-0000-0000000000b8', '00000000-0000-0000-0000-00000000b803',
        ((now() at time zone 'UTC') - interval '2 minutes')::date);

-- -----------------------------------------------------------------------------
-- Rating
-- -----------------------------------------------------------------------------
set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b801", "role": "authenticated"}';

select throws_ok($$ insert into lunch_ratings (poll_id, user_id, stars) values (891, '00000000-0000-0000-0000-00000000b801', 5) $$,
  '42501', null, 'ratings cannot be written directly');

select row_eq($$ select (s->>'rateable')::bool, s->>'place_name', s->'my_stars', (s->>'going')::int,
                        (s->>'place_count')::int, (s->>'place_avg')::numeric, (s->>'stars_count')::int, s->'stars_avg'
                 from lunch_rating_summary(891) s $$,
  row(true, 'Usta Dürüm'::text, 'null'::jsonb, 2, 1, 5.00::numeric, 0, 'null'::jsonb)::record,
  'summary before anyone rated today');

select is((rate_lunch_stars(891, 4))->>'my_stars', '4', '4★');
select row_eq($$ select (s->>'stars_count')::int, (s->>'stars_avg')::numeric, s->'stars_dist',
                        (s->>'place_count')::int, (s->>'place_avg')::numeric
                 from lunch_rating_summary(891) s $$,
  row(1, 4.00::numeric, '[0, 0, 0, 1, 0]'::jsonb, 2, 4.50::numeric)::record, 'counted for the day and the place');

select is((rate_lunch_stars(891, 2, array['slow', 'price', 'slow'], '  Çok bekledik  '))->'reasons',
  '{"slow": 1, "price": 1}'::jsonb, '2★ with reasons (duplicates dropped)');
select is((lunch_rating_summary(891))->'notes', '["Çok bekledik"]'::jsonb, 'the note, trimmed');
select is((select stars from lunch_ratings where poll_id = 891 and user_id = '00000000-0000-0000-0000-00000000b801'),
  2::smallint, 'changed to 2★');
select is((rate_lunch_stars(891, 3, array['taste']))->'reasons', '{"taste": 1}'::jsonb, 'reasons go with 3★ too');
select is((rate_lunch_stars(891, 2, array['parking']))->'reasons', '{"parking": 1}'::jsonb, 'not enough parking is a reason');
select is((rate_lunch_stars(891, 4, array['taste'], 'note'))->'reasons', '{}'::jsonb, 'but not with 4★');
select is((lunch_rating_summary(891))->'notes', '[]'::jsonb, 'nor a note');

select is((rate_lunch_stars(891, 0))->>'my_stars', '0', 'didn''t go');
select is((select count(*)::int from lunch_ratings where poll_id = 891), 0, 'didn''t go is not a rating');
select is((rate_lunch_stars(891, null))->'my_stars', 'null'::jsonb, 'answer taken back');

select throws_like($$ select rate_lunch_stars(892, 5) $$, '%poll_not_rateable%', 'cafeteria days are not rated');
select throws_like($$ select rate_lunch_stars(893, 5) $$, '%poll_not_rateable%', 'open polls are not rated');
select throws_like($$ select rate_lunch_stars(891, 6) $$, '%invalid_rating%', 'only 0–5');
select throws_like($$ select rate_lunch_stars(891, -1) $$, '%invalid_rating%', 'no negative stars');
select throws_like($$ select rate_lunch_stars(891, 1, array['loud']) $$, '%invalid_reason%', 'only known reasons');
select throws_like($$ select rate_lunch_stars(891, 1, '{}', repeat('a', 281)) $$, '%note_too_long%', 'notes are short');

-- Builds ≤ 6: rate_lunch(±1) stores 5★ / 1★; the summary keeps the old fields.
select is((rate_lunch(891, 1))->>'my_rating', '1', 'legacy 👍');
select is((select stars from lunch_ratings where poll_id = 891 and user_id = '00000000-0000-0000-0000-00000000b801'),
  5::smallint, 'stored as 5★');
select row_eq($$ select (s->>'ups')::int, (s->>'downs')::int, (s->>'place_ups')::int from lunch_rating_summary(891) s $$,
  row(1, 0, 2)::record, 'legacy counts for the day and the place');
select is((rate_lunch(891, -1, array['slow'], 'Soğuk'))->'reasons', '{"slow": 1}'::jsonb, 'legacy 👎 keeps reasons');
select is((select stars from lunch_ratings where poll_id = 891 and user_id = '00000000-0000-0000-0000-00000000b801'),
  1::smallint, 'stored as 1★');
select is((select rating from lunch_ratings where poll_id = 891 and user_id = '00000000-0000-0000-0000-00000000b801'),
  -1::smallint, 'the legacy rating column reads 👎');
select is((rate_lunch(891, 1, array['slow'], 'x'))->'reasons', '{}'::jsonb, 'legacy reasons go with a 👍');
select throws_like($$ select rate_lunch(891, 2) $$, '%invalid_rating%', 'legacy only takes -1, 0, 1');
select is((rate_lunch_stars(891, 3))->>'my_rating', '1', 'a 3★ reads as 👍 to old builds');
select is((select rating from lunch_ratings where poll_id = 891 and user_id = '00000000-0000-0000-0000-00000000b801'),
  0::smallint, 'and 0 in the legacy column');
select rate_lunch_stars(891, null);

-- Fuat 1★ with a note; Ece sees the note but not who wrote it.
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b802", "role": "authenticated"}';
select rate_lunch_stars(891, 1, array['taste'], 'Soğuktu');
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b801", "role": "authenticated"}';
select is((lunch_rating_summary(891))->'notes', '["Soğuktu"]'::jsonb, 'notes are shared without names');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000b809", "role": "authenticated"}';
select throws_like($$ select rate_lunch_stars(891, 5) $$, '%poll_not_found%', 'non-members cannot rate');
select throws_like($$ select lunch_rating_summary(891) $$, '%poll_not_found%', 'or read the summary');
reset role;

select ok(not has_function_privilege('anon', 'public.rate_lunch_stars(bigint, int, text[], text)', 'execute'), 'anon cannot rate');
select ok(not has_function_privilege('anon', 'public.rate_lunch(bigint, int, text[], text)', 'execute'), 'or use the legacy rate');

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
