-- Themed lunch days (F-45): cuisine keys, which day is shown when, and the
-- theme's place on the shortlist. Run with: supabase test db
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

-- Opens a poll on any date, the way the scheduler does.
create function pg_temp.open_on(p_group uuid, p_date date) returns bigint language plpgsql as $$
declare v_id bigint;
begin
  insert into public.polls (group_id, poll_date, opens_at, closes_at)
  values (p_group, p_date, now() - interval '1 minute', now() + interval '1 hour')
  returning id into v_id;
  perform private.generate_shortlist(v_id);
  return v_id;
end $$;

create function pg_temp.theme(p_poll bigint) returns text language sql as $$
  select td.slug from public.polls p join public.theme_days td on td.id = p.theme_day_id where p.id = p_poll;
$$;
create function pg_temp.theme_place(p_poll bigint) returns text language sql as $$
  select pl.name from public.poll_candidates c join public.places pl on pl.id = c.place_id
  where c.poll_id = p_poll and c.source = 'theme';
$$;

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000d101', 'ada@test'),
  ('00000000-0000-0000-0000-00000000d102', 'mel@test'),
  ('00000000-0000-0000-0000-00000000d103', 'out@test');
insert into public.profiles (id, display_name) values
  ('00000000-0000-0000-0000-00000000d101', 'Ada'),
  ('00000000-0000-0000-0000-00000000d102', 'Mel'),
  ('00000000-0000-0000-0000-00000000d103', 'Out');

create function pg_temp.g(n int) returns uuid language sql immutable as $$
  select ('00000000-0000-0000-0000-0000000d00' || lpad(n::text, 2, '0'))::uuid;
$$;

-- 1 Main (Mon-Fri)   2 no Sivas place   3 polls by hand   4 six-day week
-- 5 Main's office neighbour, for imports   6 opens today
insert into public.groups (id, name, invite_code, workdays, auto_polls)
select pg_temp.g(n), 'Group ' || n, 'THEMETEST' || n, w::smallint[], auto
from (values (1, '{1,2,3,4,5}', true), (2, '{1,2,3,4,5}', true), (3, '{1,2,3,4,5}', false),
             (4, '{1,2,3,4,5,6}', true), (5, '{1,2,3,4,5}', true), (6, '{1,2,3,4,5,6,7}', false)) v(n, w, auto);
insert into public.group_members (group_id, user_id, role)
select pg_temp.g(n), u::uuid, r
from generate_series(1, 6) n,
     (values ('00000000-0000-0000-0000-00000000d101', 'admin'),
             ('00000000-0000-0000-0000-00000000d102', 'member')) m(u, r);

delete from public.holidays;
insert into public.holidays (holiday_date, name_tr, name_en) values
  ('2027-03-12', 'Ramazan Bayramı', 'Ramadan Feast'),
  ('2027-10-29', 'Cumhuriyet Bayramı', 'Republic Day');

-- -----------------------------------------------------------------------------
-- 1. Guessing the cuisine
-- -----------------------------------------------------------------------------
select is(private.guess_cuisine_keys(n, c), k::text[], 'guess: ' || n || coalesce(' / ' || c, ''))
from (values
  ('Antepli Cevat Usta',         'Restoran',            '{antep}'),
  ('GAZİANTEP SOFRASI',          null,                  '{antep}'),
  ('Eskisehir Cibörek Evi',      null,                  '{eskisehir}'),
  ('Çiğ Börekçi Nur',            null,                  '{eskisehir}'),
  ('Koç Cağ Kebap',              'Restoran',            '{erzurum}'),
  ('Şanlıurfalı Kebapçı Bekir',  null,                  '{urfa}'),
  ('Öz Mersin Tantuni',          null,                  '{mersin}'),
  ('Meşhur Tepsi Mantıcı',       null,                  '{kayseri}'),
  ('Van Gölü Kahvaltı Evi',      null,                  '{van}'),
  ('Meşhur Ülgerler ASPAVA',     'Döner',               '{ankara}'),
  ('Rizeli Dayı',                null,                  '{karadeniz}'),
  ('Karslı Kaz Evi',             null,                  '{kars}'),
  ('Quick China',                'Çin Restoranı',       '{chinese}'),
  ('ÇİN LOKANTASI',              null,                  '{chinese}'),
  ('100 Burger-Maidan',          'Hamburgerci',         '{burger}'),
  ('Fish&Fish',                  'Deniz Ürünleri Restoranı', '{fish}'),
  ('Ege',                        'Deniz mahsülleri restoranı', '{fish}'),
  ('Tiflisi | Gürcistan Mutfağı', null,                 '{georgian}'),
  ('Napoli',                     'İtalyan Restoranı',   '{italian}'),
  ('Trattoria Roma',             'Pizza',               '{italian,pizza}'),
  ('Kebapçı',                    'Italian Restaurant',  '{italian}'),
  -- restaurants known by name
  ('Düveroğlu Bilkent',          'Restoran',            '{antep}'),
  ('Köfteci Yusuf',              'Restoran',            '{bursa}'),
  ('Cennetkuşu Çukurambar',      'Türk restoranı',      '{urfa}'),
  ('Big Baker Tepe Prime',       'Restoran',            '{burger}'),
  ('Çatı Açık Büfe - ODTÜ',      'Restoran',            '{home_cooking}'),
  ('Korelee Velux',              'Restaurant',          '{korean}'),
  -- looks like a cuisine, but isn't
  ('Peçenek Döner Eskişehir Yolu', 'Restoran',          '{}'),
  ('Urfa Kebap Eskişehir Yolu',  null,                  '{urfa}'),
  ('Hippo French Tacos',         null,                  '{}'),
  ('Balıkesir Tostu',            null,                  '{}'),
  ('Karşıyaka Cafe',             null,                  '{}'),
  ('Romantik Kafe',              null,                  '{}'),
  ('Mantık Kafe',                null,                  '{}'),
  ('Cin Ali Köfte',              null,                  '{}'),
  ('Köfteci Ramiz',              null,                  '{}'),
  ('Cennetkuşu Çiçekçilik',      null,                  '{}'),
  ('Çınar Lokantası',            null,                  '{}'),
  ('Ankara Sofrası',             'Türk Restoranı',      '{}'),
  ('Vanilya Pastanesi',          'Kahvaltı',            '{}'),
  ('Hacı Usta',                  null,                  '{}')
) v(n, c, k);
select is(private.guess_cuisine_keys('İskenderun Döner', null), '{hatay}', 'İskenderun is Hatay, not iskender');
select is(private.guess_cuisine_keys(normalize('Çiğ Börek', NFD), null), '{eskisehir}', 'decomposed letters read the same');
select is(cardinality(private.guess_cuisine_keys('Adana Urfa Antep Bursa Hatay', null)), 3, 'at most three guesses');

-- -----------------------------------------------------------------------------
-- 2. The keys on a place
-- -----------------------------------------------------------------------------
insert into public.places (id, group_id, name, cuisine, walk_minutes) overriding system value values
  (8001, pg_temp.g(5), 'Adana Ocakbaşı', 'Kebap', 5),
  (8002, pg_temp.g(5), 'Hacı Usta',      null,    5),
  (8003, pg_temp.g(5), 'Bursa Kebap',    null,    5);

select pg_temp.login('00000000-0000-0000-0000-00000000d102');
select results_eq('select cuisine_keys, cuisine_keys_edited from places where id = 8001',
  $$values ('{adana}'::text[], false)$$, 'a new place is guessed');
update places set name = 'Antep Ocakbaşı' where id = 8001;
select is((select cuisine_keys from places where id = 8001), '{antep}', 'a new name is guessed again');
update places set name = 'Antep Ocakbaşı 2', cuisine_keys = '{antep}' where id = 8001;
select is((select cuisine_keys_edited from places where id = 8001), false, 'saving the same keys is not an edit');
update places set cuisine_keys = '{sivas,pizza,sivas}' where id = 8002;
select results_eq('select cuisine_keys, cuisine_keys_edited from places where id = 8002',
  $$values ('{sivas,pizza}'::text[], true)$$, 'a member sets the keys; duplicates go');
update places set name = 'Adanalı Hacı Usta', cuisine = 'Çin' where id = 8002;
select is((select cuisine_keys from places where id = 8002), '{sivas,pizza}', 'never guessed again after an edit');
update places set cuisine_keys = '{}' where id = 8003;
update places set name = 'Bursa Kebap Evi' where id = 8003;
select results_eq('select cuisine_keys, cuisine_keys_edited from places where id = 8003',
  $$values ('{}'::text[], true)$$, 'a removed guess doesn''t come back');
select throws_ok($$update places set cuisine_keys = '{adana,antep,urfa,van}' where id = 8001$$, '23514', null, 'four keys are refused');
select throws_ok($$update places set cuisine_keys = '{konya}' where id = 8001$$, '23514', null, 'an unknown key is refused');
select throws_ok($$update places set cuisine_keys_edited = false where id = 8002$$, '42501', null, 'the flag can''t be reset by a client');
insert into places (group_id, name, created_by, cuisine_keys)
values (pg_temp.g(5), 'Urfa Evi', '00000000-0000-0000-0000-00000000d102', '{home_cooking}');
select results_eq($$select cuisine_keys, cuisine_keys_edited from places where name = 'Urfa Evi'$$,
  $$values ('{home_cooking}'::text[], true)$$, 'keys picked while adding a place win over the guess');

-- Import: a person's choice comes along, also "none"; a guess is made again.
select lives_ok($$select import_places(pg_temp.g(6), array[8001, 8002, 8003])$$, 'import');
select results_eq(
  $$select name, cuisine_keys, cuisine_keys_edited from places where group_id = pg_temp.g(6) order by name$$,
  $$values ('Adanalı Hacı Usta', '{sivas,pizza}'::text[], true), ('Antep Ocakbaşı 2', '{antep}', false), ('Bursa Kebap Evi', '{}', true)$$,
  'imported places keep edited keys');

-- -----------------------------------------------------------------------------
-- 3. The list of days
-- -----------------------------------------------------------------------------
select is((select count(*)::int from theme_days), 37, '37 theme days, readable when signed in');
select throws_ok($$delete from theme_days$$, '42501', null, 'members can''t change the days');
select pg_temp.login(null);
select ok(not has_table_privilege('anon', 'public.theme_days', 'select'), 'anon can''t read the days');
select ok(not has_table_privilege('authenticated', 'public.theme_days', 'insert'), 'nor can members add days');
select is_empty($$select title_tr from theme_days where title_tr ~* '\mbugün\M'$$, 'titles never say "Bugün"');
select is(
  (select array_agg(distinct m[1] order by m[1])
   from pg_constraint c, regexp_matches(pg_get_constraintdef(c.oid), '''([a-z_]+)''', 'g') m
   where c.conname = 'places_cuisine_keys_known'),
  (select array_agg(distinct cuisine_key order by cuisine_key) from theme_days where cuisine_key is not null),
  'every cuisine a place can have is used by a day');

-- 2027 for a Monday-Friday group, as listed in docs/theme-days.md.
select results_eq(
  $$select x.shown_on, coalesce(td.cuisine_key, td.place_tag)
    from private.group_theme_days(pg_temp.g(1), '2027-01-01', '2027-12-31') x
    join theme_days td on td.id = x.theme_day_id
    where extract(isodow from x.shown_on) < 6 order by 1, 2$$,
  $$values
    ('2027-01-04'::date, 'mersin'), ('2027-01-05', 'adana'), ('2027-01-18', 'pizza'), ('2027-01-26', 'indian'),
    ('2027-02-24', 'karadeniz'), ('2027-04-02', 'van'), ('2027-04-12', 'urfa'), ('2027-04-13', 'thai'),
    ('2027-05-05', 'mexican'), ('2027-05-21', 'home_cooking'), ('2027-05-26', 'georgian'), ('2027-05-28', 'burger'),
    ('2027-06-02', 'italian'), ('2027-06-18', 'japanese'), ('2027-07-14', 'french'), ('2027-07-23', 'erzurum'), ('2027-07-23', 'hatay'),
    ('2027-08-27', 'afyon'), ('2027-09-01', 'fish'), ('2027-09-02', 'eskisehir'), ('2027-09-03', 'sivas'),
    ('2027-09-09', 'izmir'), ('2027-09-10', 'bursa'), ('2027-10-01', 'vegetarian-friendly'), ('2027-10-08', 'korean'),
    ('2027-10-13', 'ankara'), ('2027-10-25', 'italian'), ('2027-11-12', 'tekirdag'), ('2027-11-22', 'lebanese'),
    ('2027-11-25', 'edirne'), ('2027-12-13', 'home_cooking'), ('2027-12-20', 'kayseri'), ('2027-12-24', 'antep'),
    ('2027-12-27', 'ankara')$$,
  '2027 matches the draft: weekends move, public holidays are skipped');

create function pg_temp.shown(p_slug text, p_group int, p_from date, p_to date) returns date[] language sql as $$
  select coalesce(array_agg(x.shown_on order by x.shown_on), '{}')
  from private.group_theme_days(pg_temp.g(p_group), p_from, p_to) x
  join public.theme_days td on td.id = x.theme_day_id where td.slug = p_slug;
$$;
select is(pg_temp.shown('sivas-kongresi', 4, '2027-08-30', '2027-09-12'), '{2027-09-04}', 'a group that polls on Saturday sees it on the day');
-- The real Saturday is there for a poll opened by hand on that day.
select is(pg_temp.shown('balik-sezonu', 1, '2029-08-27', '2029-09-09'), '{2029-09-01,2029-09-03}', 'a season that starts on Saturday moves to Monday, not Friday');
select is(pg_temp.shown('sivas-kongresi', 1, '2027-08-30', '2027-09-12'), '{2027-09-03,2027-09-04}', 'other Saturdays move to Friday');
select is(pg_temp.shown('cin-yeni-yili', 1, '2028-01-01', '2028-02-28'), '{2028-01-26}', 'a day that moves uses its dates');
insert into theme_days (slug, month, day, cuisine_key, title_tr, title_en) values
  ('test-10-kasim', 11, 10, 'adana', 'Test', 'Test'), ('test-6-subat', 2, 7, 'adana', 'Test', 'Test');
select is(pg_temp.shown('test-10-kasim', 1, '2027-11-08', '2027-11-14'), '{}', 'nothing on 10 Kasım');
select is(pg_temp.shown('test-6-subat', 1, '2026-02-02', '2026-02-06'), '{}', 'nothing moves onto 6 Şubat');
delete from theme_days where slug like 'test-%';

-- -----------------------------------------------------------------------------
-- 4. The theme's place on the shortlist
-- -----------------------------------------------------------------------------
insert into public.places (id, group_id, name, walk_minutes, drive_minutes, tags) overriding system value
select 8100 + i, pg_temp.g(g), 'Filler ' || i, 5, null, '{}'::text[]
from (select 1 as g, i from generate_series(1, 7) i union all select 2, i from generate_series(11, 17) i
      union all select 3, i from generate_series(21, 27) i) f;
insert into public.places (id, group_id, name, walk_minutes, drive_minutes, tags) overriding system value values
  (8201, pg_temp.g(1), 'Sivas Sofrası',    5,    null, '{}'),
  (8202, pg_temp.g(1), 'Dalga Balık',      5,    null, '{}'),
  (8203, pg_temp.g(1), 'Adana Bir',        5,    null, '{}'),
  (8204, pg_temp.g(1), 'Adana İki',        5,    null, '{}'),
  (8205, pg_temp.g(1), 'Yeşil Masa',       5,    null, '{vegetarian-friendly}'),
  (8206, pg_temp.g(1), 'Hatay Uzak',       90,   40,   '{}'),
  (8207, pg_temp.g(1), 'Trabzon Uzun Yol', 12,   null, '{}'),
  (8208, pg_temp.g(1), 'Rize Yakın',       4,    null, '{}'),
  (8301, pg_temp.g(2), 'Dalga Balık',      5,    null, '{}'),
  (8302, pg_temp.g(2), 'Porsuk Çibörek',   5,    null, '{}'),
  (8303, pg_temp.g(2), 'Sivas Uzak',       90,   40,   '{}'),
  (8401, pg_temp.g(3), 'Sivas Sofrası',    5,    null, '{}'),
  (8402, pg_temp.g(3), 'Dalga Balık',      5,    null, '{}');

create temp table p (k text primary key, id bigint);

-- One theme a week: Friday's Sivas (priority 1) beats Wednesday's fish.
insert into p values ('wed', pg_temp.open_on(pg_temp.g(1), '2027-09-01'));
select is(pg_temp.theme((select id from p where k = 'wed')), null, 'no theme on Wednesday: a better day comes on Friday');
select is((select count(*)::int from poll_candidates where poll_id = (select id from p where k = 'wed')), 5, '...and the usual shortlist');
insert into p values ('fri', pg_temp.open_on(pg_temp.g(1), '2027-09-03'));
select is(pg_temp.theme((select id from p where k = 'fri')), 'sivas-kongresi', 'Friday has the theme of Saturday');
select is(pg_temp.theme_place((select id from p where k = 'fri')), 'Sivas Sofrası', '...with the matching place');
select is((select count(*)::int from poll_candidates where poll_id = (select id from p where k = 'fri')), 6, '...on top of the usual five');
insert into p values ('sat', pg_temp.open_on(pg_temp.g(1), '2027-09-04'));
select is(pg_temp.theme((select id from p where k = 'sat')), null, 'a second poll that week has no theme');

-- Without a Sivas place in reach, the earlier of two equal days wins.
insert into p values ('g2wed', pg_temp.open_on(pg_temp.g(2), '2027-09-01'));
select is(pg_temp.theme((select id from p where k = 'g2wed')), 'balik-sezonu', 'a Sivas place out of reach doesn''t hold back Wednesday');
insert into p values ('g2thu', pg_temp.open_on(pg_temp.g(2), '2027-09-02'));
select is(pg_temp.theme((select id from p where k = 'g2thu')), null, 'only one theme that week');

-- Polls by hand: nobody knows whether Friday gets one.
insert into p values ('g3wed', pg_temp.open_on(pg_temp.g(3), '2027-09-01'));
select is(pg_temp.theme((select id from p where k = 'g3wed')), 'balik-sezonu', 'without automatic polls, today''s theme is used');

-- No match, no theme.
insert into p values ('nomatch', pg_temp.open_on(pg_temp.g(1), '2027-07-14'));
select is(pg_temp.theme((select id from p where k = 'nomatch')), null, 'no French place: no theme');
insert into p values ('far', pg_temp.open_on(pg_temp.g(1), '2027-07-23'));
select is(pg_temp.theme((select id from p where k = 'far')), null, 'too far to drive: no theme');

-- Two themes on one day: the one the group has a place for, Hatay before Erzurum.
insert into public.places (id, group_id, name, walk_minutes) overriding system value values
  (8209, pg_temp.g(1), 'Palandöken Cağ Kebap', 5);
delete from public.polls where id = (select id from p where k = 'far');
insert into p values ('erzurum', pg_temp.open_on(pg_temp.g(1), '2027-07-23'));
select is(pg_temp.theme_place((select id from p where k = 'erzurum')), 'Palandöken Cağ Kebap', 'Hatay out of reach: Erzurum Kongresi takes the day');
delete from public.polls where id = (select id from p where k = 'erzurum');
insert into public.places (id, group_id, name, walk_minutes) overriding system value values
  (8210, pg_temp.g(1), 'Hatay Yakın', 5);
insert into p values ('hatay', pg_temp.open_on(pg_temp.g(1), '2027-07-23'));
select is(pg_temp.theme((select id from p where k = 'hatay')), 'hatay-katilis', 'a group with both gets Hatay');

insert into p values ('tag', pg_temp.open_on(pg_temp.g(1), '2027-10-01'));
select is(pg_temp.theme_place((select id from p where k = 'tag')), 'Yeşil Masa', 'the vegetarian day matches the tag');

-- Several matches: never visited first, then the one visited longest ago.
insert into public.polls (group_id, poll_date, closes_at, opens_at, status, outcome, winner_place_id, closed_at)
values (pg_temp.g(1), '2026-11-02', now(), now() - interval '1 hour', 'closed', 'outside', 8203, now());
insert into p values ('never', pg_temp.open_on(pg_temp.g(1), '2027-01-05'));
select is(pg_temp.theme_place((select id from p where k = 'never')), 'Adana İki', 'a place nobody has visited comes first');
delete from public.polls where id = (select id from p where k = 'never');
insert into public.polls (group_id, poll_date, closes_at, opens_at, status, outcome, winner_place_id, closed_at)
values (pg_temp.g(1), '2026-11-03', now(), now() - interval '1 hour', 'closed', 'outside', 8204, now());
insert into p values ('oldest', pg_temp.open_on(pg_temp.g(1), '2027-01-05'));
select is(pg_temp.theme_place((select id from p where k = 'oldest')), 'Adana Bir', 'then the one visited longest ago');

-- Yesterday's winner is no match.
insert into public.polls (group_id, poll_date, closes_at, opens_at, status, outcome, winner_place_id, closed_at)
values (pg_temp.g(3), '2028-08-31', now(), now() - interval '1 hour', 'closed', 'outside', 8402, now());
insert into p values ('yesterday', pg_temp.open_on(pg_temp.g(3), '2028-09-01'));
select is(pg_temp.theme((select id from p where k = 'yesterday')), null, 'yesterday''s winner is no match');

-- Bad weather: the far walk goes, the next match takes over, then the theme goes.
update public.places set is_archived = true where id = 8208;
insert into p values ('weather', pg_temp.open_on(pg_temp.g(1), '2027-02-24'));
select is(pg_temp.theme_place((select id from p where k = 'weather')), 'Trabzon Uzun Yol', 'good weather: a 12 minute walk is fine');
update public.places set is_archived = false where id = 8208;
select apply_weather((select id from p where k = 'weather'), '{}', true);
select is(pg_temp.theme_place((select id from p where k = 'weather')), 'Rize Yakın', 'bad weather: the next match takes over');
select is(pg_temp.theme((select id from p where k = 'weather')), 'trabzon-kurtulus', '...and the theme stays');
select is((select count(*)::int from poll_candidates where poll_id = (select id from p where k = 'weather')), 6, '...with the usual five');

delete from public.polls where id = (select id from p where k = 'weather');
update public.places set is_archived = true where id = 8208;
update p set id = pg_temp.open_on(pg_temp.g(1), '2027-02-24') where k = 'weather';
select apply_weather((select id from p where k = 'weather'), '{}', true);
select is(pg_temp.theme((select id from p where k = 'weather')), null, 'bad weather and no other match: the theme goes');
select is(pg_temp.theme_place((select id from p where k = 'weather')), null, '...and so does its place');

delete from public.polls where id = (select id from p where k = 'weather');
update p set id = pg_temp.open_on(pg_temp.g(1), '2027-02-24') where k = 'weather';
insert into public.approvals (poll_id, place_id, user_id)
values ((select id from p where k = 'weather'), 8207, '00000000-0000-0000-0000-00000000d102');
select apply_weather((select id from p where k = 'weather'), '{}', true);
select is(pg_temp.theme_place((select id from p where k = 'weather')), 'Trabzon Uzun Yol', 'an approved theme place stays in bad weather');

-- A theme never appears in the middle of a vote.
insert into p values ('mid', pg_temp.open_on(pg_temp.g(1), '2027-05-05'));
update public.places set cuisine_keys = '{mexican}' where id = 8101;
select apply_weather((select id from p where k = 'mid'), '{}', true);
select is(pg_temp.theme((select id from p where k = 'mid')), null, 'no theme after the poll has opened');

-- Removing a day keeps the poll.
delete from public.theme_days where slug = 'sivas-kongresi';
select is((select theme_day_id from public.polls where id = (select id from p where k = 'fri')), null, 'a removed day is cleared from polls');

-- -----------------------------------------------------------------------------
-- 5. The setting, and polls opened by hand
-- -----------------------------------------------------------------------------
select ok((select bool_and(themes_enabled) from public.groups where id in (pg_temp.g(1), pg_temp.g(6))), 'themes are on by default');
select pg_temp.login('00000000-0000-0000-0000-00000000d102');
select throws_ok($$select set_themes_enabled(pg_temp.g(1), false)$$, '42501', 'not_an_admin', 'members can''t turn themes off');
select pg_temp.login('00000000-0000-0000-0000-00000000d103');
select throws_ok($$select set_themes_enabled(pg_temp.g(1), false)$$, '42501', 'not_an_admin', 'nor can outsiders');
select pg_temp.login('00000000-0000-0000-0000-00000000d101');
select lives_ok($$select set_themes_enabled(pg_temp.g(1), false)$$, 'an admin turns themes off');
select pg_temp.login(null);
select ok(not has_function_privilege('anon', 'public.set_themes_enabled(uuid, boolean)', 'execute'), 'anon can''t call it');
insert into p values ('off', pg_temp.open_on(pg_temp.g(1), '2027-08-27'));
update public.places set cuisine_keys = '{afyon}' where id = 8102;
delete from public.polls where id = (select id from p where k = 'off');
update p set id = pg_temp.open_on(pg_temp.g(1), '2027-08-27') where k = 'off';
select is(pg_temp.theme((select id from p where k = 'off')), null, 'no theme while it is off');
delete from public.polls where id = (select id from p where k = 'off');
update public.groups set themes_enabled = true where id = pg_temp.g(1);
update p set id = pg_temp.open_on(pg_temp.g(1), '2027-08-27') where k = 'off';
select is(pg_temp.theme((select id from p where k = 'off')), 'afyon-kurtulus', '...and it is back when turned on');

-- open_poll works on today, so today gets a day (except on the three days
-- without themes). A timezone away from midnight, as now() is fixed.
create temp table t as
  select tz, (now() at time zone tz)::date as today,
         to_char(now() at time zone tz, 'MM-DD') in ('02-06', '03-18', '11-10') as solemn
  from (select case when extract(hour from now() at time zone 'UTC') between 1 and 20
                    then 'UTC' else 'Etc/GMT+6' end as tz) x;
delete from public.theme_days;
insert into public.theme_days (slug, month, day, cuisine_key, priority, title_tr, title_en)
select 'today', extract(month from today), extract(day from today), 'antep', 1, 'Test', 'Test' from t;
update public.groups set timezone = (select tz from t) where id = pg_temp.g(6);
insert into public.group_holiday_overrides (group_id, holiday_date, is_skipped)
select pg_temp.g(6), today, false from t;

select pg_temp.login('00000000-0000-0000-0000-00000000d101');
select lives_ok($$select open_poll(pg_temp.g(6), now() + interval '1 hour', null,
  (select array_agg(id) from places where group_id = pg_temp.g(6)))$$, 'an admin picks today''s places');
select pg_temp.login(null);
select is((select theme_day_id from public.polls where group_id = pg_temp.g(6)), null, 'hand-picked places: no theme');
delete from public.polls where group_id = pg_temp.g(6);
select pg_temp.login('00000000-0000-0000-0000-00000000d101');
select lives_ok($$select open_poll(pg_temp.g(6), now() + interval '1 hour')$$, 'an admin opens a poll with the usual shortlist');
select pg_temp.login(null);
select is(
  (select pg_temp.theme_place(id) from public.polls where group_id = pg_temp.g(6)),
  (select case when not solemn then 'Antep Ocakbaşı 2' end from t),
  'the usual shortlist gets the theme');

select * from finish();
rollback;
