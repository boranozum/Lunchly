-- History (F-80). Run with: supabase test db
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;

select * from no_plan();

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000a701', 'hale@test'),
  ('00000000-0000-0000-0000-00000000a702', 'ilker@test'),
  ('00000000-0000-0000-0000-00000000a703', 'outsider@test');
insert into profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000a701', 'Hale'),
  ('00000000-0000-0000-0000-00000000a702', 'İlker'),
  ('00000000-0000-0000-0000-00000000a703', 'Outsider');
insert into groups (id, name, invite_code)
values ('00000000-0000-0000-0000-0000000000a7', 'History', 'HISTORYAAA');
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-00000000a701', 'admin'),
  ('00000000-0000-0000-0000-0000000000a7', '00000000-0000-0000-0000-00000000a702', 'member');

insert into places (id, group_id, name) overriding system value
values (971, '00000000-0000-0000-0000-0000000000a7', 'Dürüm');

-- 4 days ago outside (Hale's super-like won, rated), 3 cafeteria, 2 fallback
-- (outside won, nothing to pick), 1 no decision, today still open.
insert into polls (id, group_id, poll_date, opens_at, closes_at, status, outcome, winner_place_id, is_bad_weather)
overriding system value values
  (981, '00000000-0000-0000-0000-0000000000a7', current_date - 4, now() - interval '2 hours', now() - interval '1 hour', 'closed', 'outside', 971, false),
  (982, '00000000-0000-0000-0000-0000000000a7', current_date - 3, now() - interval '2 hours', now() - interval '1 hour', 'closed', 'cafeteria', null, true),
  (983, '00000000-0000-0000-0000-0000000000a7', current_date - 2, now() - interval '2 hours', now() - interval '1 hour', 'closed', 'cafeteria', null, false),
  (984, '00000000-0000-0000-0000-0000000000a7', current_date - 1, now() - interval '2 hours', now() - interval '1 hour', 'closed', 'no_decision', null, false),
  (985, '00000000-0000-0000-0000-0000000000a7', current_date,     now(), now() + interval '1 hour', 'open', null, null, false);
insert into poll_candidates (poll_id, place_id, source) values (981, 971, 'favourite');

insert into step1_votes (poll_id, user_id, choice) values
  (981, '00000000-0000-0000-0000-00000000a701', 'outside'),
  (981, '00000000-0000-0000-0000-00000000a702', 'outside'),
  (982, '00000000-0000-0000-0000-00000000a701', 'outside'),
  (982, '00000000-0000-0000-0000-00000000a702', 'cafeteria'),
  (983, '00000000-0000-0000-0000-00000000a701', 'outside'),
  (985, '00000000-0000-0000-0000-00000000a701', 'outside');
insert into approvals (poll_id, place_id, user_id, is_super) values
  (981, 971, '00000000-0000-0000-0000-00000000a701', true),
  (981, 971, '00000000-0000-0000-0000-00000000a702', false);
insert into lunch_ratings (poll_id, user_id, stars) values
  (981, '00000000-0000-0000-0000-00000000a701', 5),
  (981, '00000000-0000-0000-0000-00000000a702', 1);

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a701", "role": "authenticated"}';

select is((select count(*)::int from group_history('00000000-0000-0000-0000-0000000000a7')), 4,
  'closed polls only; today''s open poll is left out');
select is((select array_agg(poll_id) from group_history('00000000-0000-0000-0000-0000000000a7')),
  array[984, 983, 982, 981]::bigint[], 'newest first');

select row_eq($$ select outcome, winner_name, outside_votes, cafeteria_votes, my_super_won, rating_ups, rating_downs, is_fallback
                 from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 981 $$,
  row('outside'::text, 'Dürüm'::text, 2, 0, true, 1, 1, false)::record, 'an outside day: winner, votes, my super-like, ratings');
select row_eq($$ select rating_count, rating_avg from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 981 $$,
  row(2, 3.00::numeric)::record, 'star count and average for the day');
select is((select rating_avg from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 982), null::numeric,
  'no average when nobody rated');
select is((select is_fallback from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 982), false,
  'a 1–1 tie on a bad-weather day is a real cafeteria win');
select is((select is_fallback from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 983), true,
  'outside won but nothing to pick: fallback');
select is((select is_fallback from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 984), false,
  'no decision is not a fallback');

select is((select array_agg(poll_id) from group_history('00000000-0000-0000-0000-0000000000a7', current_date - 2, 1)),
  array[982]::bigint[], 'pages with p_before and p_limit');

select is((select count(*)::int from group_history('00000000-0000-0000-0000-0000000000a7') where skip_kind is not null), 0,
  'no holiday rows without holidays');

-- Holiday rows: a second group, started 20 days ago, polls every day of the
-- week except the weekday of current_date - 6.
reset role;
insert into groups (id, name, invite_code, created_at, workdays)
values ('00000000-0000-0000-0000-0000000000b7', 'Holidays', 'HOLIDAYSBB', now() - interval '20 days',
        (select array_agg(d order by d) from generate_series(1, 7) d
         where d <> extract(isodow from current_date - 6))::smallint[]);
insert into group_members (group_id, user_id, role) values
  ('00000000-0000-0000-0000-0000000000b7', '00000000-0000-0000-0000-00000000a701', 'admin');
insert into holidays (holiday_date, name_tr, name_en) values
  (current_date - 30, 'Önce', 'Before'),          -- before the group started
  (current_date - 10, 'Bayram', 'Festival'),      -- a holiday row
  (current_date - 9,  'Açık', 'Open'),            -- un-skipped by the group
  (current_date - 7,  'Anketli', 'Polled'),       -- a poll was held anyway
  (current_date - 6,  'Hafta', 'Off day'),        -- not one of the group's workdays
  (current_date + 3,  'Sonra', 'Later');          -- still ahead
insert into group_holiday_overrides (group_id, holiday_date, is_skipped, note) values
  ('00000000-0000-0000-0000-0000000000b7', current_date - 9, false, null),
  ('00000000-0000-0000-0000-0000000000b7', current_date - 8, true, 'Taşınma');
insert into polls (id, group_id, poll_date, opens_at, closes_at, status, outcome)
overriding system value values
  (986, '00000000-0000-0000-0000-0000000000b7', current_date - 7, now() - interval '2 hours', now() - interval '1 hour', 'closed', 'no_decision');

set local role authenticated;
set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a701", "role": "authenticated"}';

select results_eq(
  $$ select poll_date, poll_id, skip_kind, skip_name_tr, skip_name_en
     from group_history('00000000-0000-0000-0000-0000000000b7') $$,
  $$ values (current_date - 7,  986::bigint, null::text, null::text, null::text),
            (current_date - 8,  null, 'closed', 'Taşınma', 'Taşınma'),
            (current_date - 10, null, 'holiday', 'Bayram', 'Festival') $$,
  'skip days mixed in newest first; un-skipped, polled, non-workday, earlier and later days left out');
select is((select array_agg(poll_date) from group_history('00000000-0000-0000-0000-0000000000b7', current_date - 8, 1)),
  array[current_date - 10], 'holiday rows page with p_before and p_limit');
select is((select count(*)::int from group_history('00000000-0000-0000-0000-0000000000a7') where skip_kind is not null), 0,
  'another group''s closed days stay out');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a702", "role": "authenticated"}';
select is((select my_super_won from group_history('00000000-0000-0000-0000-0000000000a7') where poll_id = 981), false,
  'my_super_won is per user');

set local request.jwt.claims = '{"sub": "00000000-0000-0000-0000-00000000a703", "role": "authenticated"}';
select throws_like($$ select * from group_history('00000000-0000-0000-0000-0000000000a7') $$,
  '%not_a_member%', 'non-members get nothing');
reset role;

select ok(not has_function_privilege('anon', 'public.group_history(uuid, date, int)', 'execute'), 'anon cannot');

select * from finish();
rollback;
