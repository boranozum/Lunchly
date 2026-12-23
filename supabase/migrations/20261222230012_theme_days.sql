-- =============================================================================
-- Themed lunch days (F-45, docs/theme-days.md)
--
-- On picked days (e.g. Sivas Kongresi) the shortlist gets one extra place that
-- fits the day, and Bugün shows a card about it.
--
-- * theme_days: the hand-picked list, shared by all groups. A new day for a
--   cuisine the app already draws needs only a row here.
-- * places.cuisine_keys: which themes a place fits (up to 3). The database
--   guesses them from the name and `cuisine`; once a person changes them it
--   never guesses again for that place.
-- * groups.themes_enabled (default true) and set_themes_enabled.
-- * polls.theme_day_id: the theme of that poll, set when it opens. Null on a
--   day without a theme or without a matching place.
-- * poll_candidates.source 'theme': the extra place, on top of the group's
--   shortlist size and with no bonus points. Builds that don't know the value
--   show it as rotation.
--
-- Rules: Saturday moves to Friday and Sunday to Monday, unless the group polls
-- on that day; nothing on days the group skips, nor on 6 Şubat, 18 Mart and
-- 10 Kasım; at most one theme per ISO week (lowest priority number, then the
-- earlier date); no theme when an admin picks the places by hand.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- 1. The days
-- -----------------------------------------------------------------------------
create table public.theme_days (
  id                 bigint generated always as identity primary key,
  slug               text not null unique check (slug ~ '^[a-z0-9-]{1,60}$'),
  title_tr           text not null check (char_length(title_tr) between 1 and 80),
  title_en           text not null check (char_length(title_en) between 1 and 80),
  -- Every year on this day...
  month              smallint check (month between 1 and 12),
  day                smallint check (day between 1 and 31),
  -- ...or on these dates, for days that move.
  dates              date[],
  -- What a place needs: a cuisine key or a tag. The app picks its drawing by it.
  cuisine_key        text,
  place_tag          text,
  priority           smallint not null default 2 check (priority between 1 and 3),
  weekend_to_monday  boolean not null default false,
  created_at         timestamptz not null default now(),
  constraint theme_days_when check (
    (month is not null and day is not null and dates is null)
    or (month is null and day is null and cardinality(dates) > 0)
  ),
  constraint theme_days_match check (num_nonnulls(cuisine_key, place_tag) = 1),
  -- Same list as places_cuisine_keys_known.
  constraint theme_days_cuisine_key_known check (cuisine_key in (
    'adana', 'afyon', 'ankara', 'antep', 'bursa', 'edirne', 'erzurum', 'eskisehir', 'hatay',
    'izmir', 'karadeniz', 'kars', 'kayseri', 'mersin', 'sivas', 'tekirdag', 'urfa', 'van',
    'chinese', 'french', 'georgian', 'indian', 'italian', 'japanese', 'korean', 'lebanese',
    'mexican', 'thai',
    'burger', 'fish', 'home_cooking', 'pizza')),
  constraint theme_days_place_tag_known check (place_tag in (
    'fast', 'vegetarian-friendly', 'takeaway', 'cozy'))
);

comment on table public.theme_days is
  'Hand-picked themed lunch days, shared by all groups (F-45). Changed through migrations only.';
comment on column public.theme_days.title_tr is
  'Card title. Never says "Bugün": a weekend day is shown on Friday or Monday.';
comment on column public.theme_days.priority is
  '1 = main, 2 = normal, 3 = light. The lowest number wins when a week has several.';
comment on column public.theme_days.weekend_to_monday is
  'For things that start on the day: a Saturday moves to Monday, so it isn''t announced early.';

alter table public.theme_days enable row level security;
revoke all on public.theme_days from anon, authenticated;
grant select on public.theme_days to authenticated;

create policy "signed-in users read theme days" on public.theme_days
  for select to authenticated using (true);

insert into public.theme_days
  (slug, month, day, cuisine_key, priority, title_tr, title_en)
values
  ('mersin-kurtulus',       1,  3, 'mersin',       2, 'Mersin’in kurtuluş günü',                    'Mersin’s liberation day'),
  ('adana-kurtulus',        1,  5, 'adana',        1, 'Adana’nın kurtuluş günü',                    'Adana’s liberation day'),
  ('dunya-pizza-gunu',      1, 17, 'pizza',        2, 'Dünya Pizza Günü',                           'World Pizza Day'),
  ('hindistan-cumhuriyet',  1, 26, 'indian',       3, 'Hindistan Cumhuriyet Günü',                  'Republic Day of India'),
  ('trabzon-kurtulus',      2, 24, 'karadeniz',    1, 'Trabzon’un kurtuluş günü',                   'Trabzon’s liberation day'),
  ('erzurum-kurtulus',      3, 12, 'erzurum',      1, 'Erzurum’un kurtuluş günü',                   'Erzurum’s liberation day'),
  ('van-kurtulus',          4,  2, 'van',          1, 'Van’ın kurtuluş günü',                       'Van’s liberation day'),
  ('urfa-kurtulus',         4, 11, 'urfa',         1, 'Şanlıurfa’nın kurtuluş günü',                'Şanlıurfa’s liberation day'),
  ('songkran',              4, 13, 'thai',         3, 'Songkran, Tayland yeni yılı',                'Songkran, the Thai New Year'),
  ('cinco-de-mayo',         5,  5, 'mexican',      2, 'Cinco de Mayo',                              'Cinco de Mayo'),
  ('gurcistan-bagimsizlik', 5, 26, 'georgian',     3, 'Gürcistan Bağımsızlık Günü',                 'Georgian Independence Day'),
  ('dunya-hamburger-gunu',  5, 28, 'burger',       2, 'Dünya Hamburger Günü',                       'World Hamburger Day'),
  ('italya-cumhuriyet',     6,  2, 'italian',      2, 'İtalya Cumhuriyet Günü',                     'Italian Republic Day'),
  ('dunya-susi-gunu',       6, 18, 'japanese',     2, 'Dünya Suşi Günü',                            'International Sushi Day'),
  ('fransa-milli-gun',      7, 14, 'french',       3, 'Fransa Millî Günü',                          'Bastille Day'),
  ('hatay-katilis',         7, 23, 'hatay',        1, 'Hatay’ın anavatana katılış günü',            'The day Hatay joined Türkiye'),
  -- The same day as Hatay, which has no other: Hatay goes first in a group with both.
  ('erzurum-kongresi',      7, 23, 'erzurum',      2, 'Erzurum Kongresi’nin yıl dönümü',            'Anniversary of the Erzurum Congress'),
  ('afyon-kurtulus',        8, 27, 'afyon',        1, 'Afyonkarahisar’ın kurtuluş günü',            'Afyonkarahisar’s liberation day'),
  ('eskisehir-kurtulus',    9,  2, 'eskisehir',    2, 'Eskişehir’in kurtuluş günü',                 'Eskişehir’s liberation day'),
  ('sivas-kongresi',        9,  4, 'sivas',        1, 'Sivas Kongresi’nin yıl dönümü',              'Anniversary of the Sivas Congress'),
  ('izmir-kurtulus',        9,  9, 'izmir',        1, 'İzmir’in kurtuluş günü',                     'İzmir’s liberation day'),
  ('bursa-kurtulus',        9, 11, 'bursa',        2, 'Bursa’nın kurtuluş günü',                    'Bursa’s liberation day'),
  ('hangul-gunu',          10,  9, 'korean',       3, 'Kore’de Hangul Günü',                        'Hangul Day in Korea'),
  ('ankara-baskent',       10, 13, 'ankara',       1, 'Ankara’nın başkent oluşunun yıl dönümü',     'Anniversary of Ankara becoming the capital'),
  ('dunya-makarna-gunu',   10, 25, 'italian',      2, 'Dünya Makarna Günü',                         'World Pasta Day'),
  ('kars-kurtulus',        10, 30, 'kars',         1, 'Kars’ın kurtuluş günü',                      'Kars’s liberation day'),
  ('tekirdag-kurtulus',    11, 13, 'tekirdag',     1, 'Tekirdağ’ın kurtuluş günü',                  'Tekirdağ’s liberation day'),
  ('lubnan-bagimsizlik',   11, 22, 'lebanese',     3, 'Lübnan Bağımsızlık Günü',                    'Lebanese Independence Day'),
  ('edirne-kurtulus',      11, 25, 'edirne',       1, 'Edirne’nin kurtuluş günü',                   'Edirne’s liberation day'),
  ('ataturk-kayseri',      12, 19, 'kayseri',      2, 'Atatürk’ün Kayseri’ye gelişinin yıl dönümü', 'Anniversary of Atatürk’s arrival in Kayseri'),
  ('antep-kurtulus',       12, 25, 'antep',        1, 'Gaziantep’in kurtuluş günü',                 'Gaziantep’s liberation day'),
  ('ataturk-ankara',       12, 27, 'ankara',       1, 'Atatürk’ün Ankara’ya gelişinin yıl dönümü',  'Anniversary of Atatürk’s arrival in Ankara');

-- Things that start on the day.
insert into public.theme_days
  (slug, month, day, cuisine_key, priority, weekend_to_monday, title_tr, title_en)
values
  ('turk-mutfagi-haftasi',  5, 21, 'home_cooking', 2, true, 'Türk Mutfağı Haftası başladı', 'Turkish Cuisine Week has started'),
  ('balik-sezonu',          9,  1, 'fish',         2, true, 'Balık sezonu açıldı',          'Fishing season is open'),
  ('yerli-mali-haftasi',   12, 12, 'home_cooking', 3, true, 'Yerli Malı Haftası başladı',   'Local Products Week has started');

insert into public.theme_days (slug, month, day, place_tag, priority, title_tr, title_en)
values ('dunya-vejetaryen-gunu', 10, 1, 'vegetarian-friendly', 2, 'Dünya Vejetaryen Günü', 'World Vegetarian Day');

-- 2027 is left out: it falls on 6 Şubat. Add later years here.
insert into public.theme_days (slug, dates, cuisine_key, priority, title_tr, title_en)
values ('cin-yeni-yili', '{2028-01-26}', 'chinese', 3, 'Çin Yeni Yılı', 'Chinese New Year');

-- -----------------------------------------------------------------------------
-- 2. Columns
-- -----------------------------------------------------------------------------
alter table public.groups
  add column themes_enabled boolean not null default true;

comment on column public.groups.themes_enabled is
  'Themed lunch days ("Temalı günler", F-45). Set with set_themes_enabled.';

alter table public.polls
  add column theme_day_id bigint references public.theme_days (id) on delete set null;

create index polls_theme_day_id_idx on public.polls (theme_day_id) where theme_day_id is not null;

comment on column public.polls.theme_day_id is
  'The poll''s theme (F-45), set when it opens. Its place is the candidate with source ''theme''.';

alter table public.poll_candidates
  drop constraint poll_candidates_source_check,
  add constraint poll_candidates_source_check
    check (source in ('favourite', 'rotation', 'discovery', 'proposal', 'manual', 'theme'));

create unique index poll_candidates_one_theme_per_poll
  on public.poll_candidates (poll_id) where source = 'theme';

alter table public.places
  add column cuisine_keys        text[] not null default '{}',
  add column cuisine_keys_edited boolean not null default false,
  -- Same list as theme_days_cuisine_key_known.
  add constraint places_cuisine_keys_known check (cuisine_keys <@ array[
    'adana', 'afyon', 'ankara', 'antep', 'bursa', 'edirne', 'erzurum', 'eskisehir', 'hatay',
    'izmir', 'karadeniz', 'kars', 'kayseri', 'mersin', 'sivas', 'tekirdag', 'urfa', 'van',
    'chinese', 'french', 'georgian', 'indian', 'italian', 'japanese', 'korean', 'lebanese',
    'mexican', 'thai',
    'burger', 'fish', 'home_cooking', 'pizza']),
  add constraint places_cuisine_keys_max check (cardinality(cuisine_keys) <= 3);

comment on column public.places.cuisine_keys is
  'Themes this place fits ("Tema mutfağı", F-45). Guessed from name and cuisine until a person changes it.';
comment on column public.places.cuisine_keys_edited is
  'A person has set cuisine_keys, so the database no longer guesses. Kept by places_set_cuisine_keys.';

-- -----------------------------------------------------------------------------
-- 3. Guessing the cuisine from the name and the category text
-- -----------------------------------------------------------------------------
-- Works on lower-case text without Turkish letters, so "Eskisehir" and
-- "ESKİŞEHİR" read the same. \m and \M are the start and end of a word.
create function private.guess_cuisine_keys(p_name text, p_cuisine text)
returns text[]
language sql
immutable
set search_path = ''
as $$
  with folded as (
    select lower(translate(
      -- "Çin" is spelled out first: without its Ç, "Cin Ali" would be Chinese.
      regexp_replace(
        normalize(coalesce(p_name, '') || ' | ' || coalesce(p_cuisine, '')),
        '[çÇ][iİI][nN]', 'chinese', 'g'),
      'İIıŞşĞğÜüÖöÇçÂâÎîÛû',
      'iiissgguuooccaaiiuu')) as t
  ),
  cleaned as (
    -- Phrases that only look like a cuisine: streets named after a city, and
    -- "French tacos", which is fast food.
    select regexp_replace(
      regexp_replace(t,
        '\m(adana|afyon(karahisar)?|ankara|antakya|(gazi)?antep|bursa|edirne|erzurum|eskisehir|hatay|izmir|karadeniz|kars|kayseri|mersin|rize|sivas|tekirdag|trabzon|(sanli)?urfa|van) (yolu|cad|cadde|caddesi|cd|bulvari|blv|sok|sokak|sokagi|sk)\M',
        ' ', 'g'),
      '\mfrench tacos?\M', ' ', 'g') as t
    from folded
  )
  select coalesce(array_agg(m.key order by m.ord), '{}')
  from (
    select k.ord, k.key
    from cleaned c
    cross join (values
      ( 1, 'adana',        '\madana'),
      ( 2, 'afyon',        '\mafyon'),
      -- Not the city's name: too common in names of places in Ankara.
      ( 3, 'ankara',       '\maspava'),
      ( 4, 'antep',        'antep'),
      ( 5, 'bursa',        '\m(bursa|iskender(?!un|og))'),
      ( 6, 'edirne',       '\m(edirne(?!kapi)|tava ciger)'),
      ( 7, 'erzurum',      '\m(erzurum|cag keba|oltu(lu)?\M)'),
      ( 8, 'eskisehir',    '\m(eskisehir|cig? ?borek)'),
      ( 9, 'hatay',        '\m(hatay|antakya|iskenderun)'),
      (10, 'izmir',        '\m(izmir|kumru(?!lar)|boyoz)'),
      (11, 'karadeniz',    '\m(karadeniz|trabzon|rize)'),
      (12, 'kars',         '\mkars(li)?\M'),
      (13, 'kayseri',      '\m(kayseri|manti(\M|ci|si|lar))'),
      (14, 'mersin',       '\m(mersin|tantuni)'),
      (15, 'sivas',        '\msivas'),
      (16, 'tekirdag',     '\mtekirdag'),
      (17, 'urfa',         'urfa'),
      (18, 'van',          '\mvan( \w+)? kahvalt'),
      (19, 'burger',       'burger'),
      (20, 'chinese',      '\mchinese\M'),
      (21, 'fish',         '\m(balik(?!esir)|fish|deniz (urun|mahsul)|seafood)'),
      (22, 'french',       '\m(fransiz|french)'),
      (23, 'georgian',     '\m(gurcu|gurcistan|georgian)'),
      (24, 'home_cooking', '\m(ev yemek|esnaf lokanta)'),
      (25, 'indian',       '\m(hint|indian)\M'),
      (26, 'italian',      '\m(italyan|italian|makarna|trattoria)'),
      (27, 'japanese',     '\m(japon|japanese|sushi|susi)'),
      (28, 'korean',       '\m(kore\M(?! sehit)|korean)'),
      (29, 'lebanese',     '\m(lubnan|lebanese)'),
      (30, 'mexican',      '\m(meksika|mexican|taco|burrito)'),
      (31, 'pizza',        '\mpizz[ae]'),
      (32, 'thai',         '\m(tayland|thai)')
    ) as k(ord, key, pattern)
    where c.t ~ k.pattern
    order by k.ord
    limit 3
  ) m;
$$;

revoke execute on function private.guess_cuisine_keys(text, text) from public, anon, authenticated;

-- Existing places. Before the trigger exists, so this doesn't count as an edit.
update public.places p
set cuisine_keys = g.keys
from (
  select id, private.guess_cuisine_keys(name, cuisine) as keys from public.places
) g
where g.id = p.id and g.keys <> '{}';

-- On insert: keys sent by the app, or cuisine_keys_edited = true with none, are
-- a person's choice; otherwise guess. On update: changed keys are a person's
-- choice; until then a new name or category is guessed again.
create function private.set_place_cuisine_keys()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- No duplicates, in the order they were picked.
  select coalesce(array_agg(x.key order by x.ord), '{}') into new.cuisine_keys
  from (
    select u.key, min(u.ord) as ord
    from unnest(new.cuisine_keys) with ordinality as u(key, ord)
    where u.key is not null
    group by u.key
  ) x;

  if tg_op = 'INSERT' then
    new.cuisine_keys_edited := coalesce(new.cuisine_keys_edited, false) or new.cuisine_keys <> '{}';
    if not new.cuisine_keys_edited then
      new.cuisine_keys := private.guess_cuisine_keys(new.name, new.cuisine);
    end if;
    return new;
  end if;

  if not (new.cuisine_keys <@ old.cuisine_keys and new.cuisine_keys @> old.cuisine_keys) then
    new.cuisine_keys_edited := true;
  else
    new.cuisine_keys_edited := old.cuisine_keys_edited;
    if not new.cuisine_keys_edited
       and (new.name, new.cuisine) is distinct from (old.name, old.cuisine) then
      new.cuisine_keys := private.guess_cuisine_keys(new.name, new.cuisine);
    end if;
  end if;
  return new;
end;
$$;

revoke execute on function private.set_place_cuisine_keys() from public, anon, authenticated;

create trigger places_set_cuisine_keys
  before insert or update of name, cuisine, cuisine_keys, cuisine_keys_edited
  on public.places
  for each row execute function private.set_place_cuisine_keys();

-- Members edit the keys like the rest of a place; the flag is the trigger's.
grant update (cuisine_keys) on public.places to authenticated;

-- -----------------------------------------------------------------------------
-- 4. The group setting "Temalı günler" (admins only)
-- -----------------------------------------------------------------------------
create function public.set_themes_enabled(p_group_id uuid, p_on boolean)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  perform private.require_group_member(p_group_id, true);
  update public.groups set themes_enabled = coalesce(p_on, true) where id = p_group_id;
end;
$$;

comment on function public.set_themes_enabled(uuid, boolean) is
  'Admin turns themed days on or off (F-45). A poll that is already open keeps its theme.';

revoke execute on function public.set_themes_enabled(uuid, boolean) from public, anon;
grant execute on function public.set_themes_enabled(uuid, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- 5. Which theme, and which place
-- -----------------------------------------------------------------------------
-- The theme days a group could see from p_from to p_to, on the day they would
-- be shown.
create function private.group_theme_days(p_group_id uuid, p_from date, p_to date)
returns table (theme_day_id bigint, shown_on date, priority smallint)
language sql
stable
security definer
set search_path = ''
as $$
  select td.id, d.day, td.priority
  from public.groups g
  cross join lateral (
    select p_from + i as day from generate_series(0, p_to - p_from) as i
  ) d
  -- The real dates that are shown on d.day.
  cross join lateral (
    select d.day as real_day, null::boolean as to_monday
    union all
    select d.day + 1, false
    where extract(isodow from d.day) = 5 and not 6 = any (g.workdays)
    union all
    select d.day - 1, null
    where extract(isodow from d.day) = 1 and not 7 = any (g.workdays)
    union all
    select d.day - 2, true
    where extract(isodow from d.day) = 1 and not 6 = any (g.workdays)
  ) r
  join public.theme_days td
    on ((td.month = extract(month from r.real_day) and td.day = extract(day from r.real_day))
        or r.real_day = any (td.dates))
   and (r.to_monday is null or r.to_monday = td.weekend_to_monday)
  where g.id = p_group_id
    and to_char(d.day, 'MM-DD') not in ('02-06', '03-18', '11-10')
    and not private.is_skip_day(g.id, d.day);
$$;

-- The group's places that fit a theme and could be on this poll's shortlist,
-- the one visited longest ago first. A member's proposal stays a proposal.
create function private.theme_places(p_poll_id bigint, p_theme_day_id bigint)
returns table (place_id bigint, last_visit date)
language sql
stable
security definer
set search_path = ''
as $$
  select s.place_id, s.last_visit
  from public.theme_days td
  cross join private.shortlist_pool(p_poll_id) s
  join public.places pl on pl.id = s.place_id
  where td.id = p_theme_day_id
    and (td.cuisine_key = any (pl.cuisine_keys) or td.place_tag = any (pl.tags))
    and not exists (
      select 1 from public.poll_candidates c
      where c.poll_id = p_poll_id and c.place_id = s.place_id and c.source = 'proposal'
    );
$$;

-- The theme for a poll that is opening, or null.
create function private.pick_theme(p_poll_id bigint)
returns bigint
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_poll      public.polls;
  v_group     public.groups;
  v_week_end  date;
  v_first     record;
begin
  select * into v_poll from public.polls where id = p_poll_id;
  select * into v_group from public.groups where id = v_poll.group_id;
  if not found or not v_group.themes_enabled then
    return null;
  end if;

  v_week_end := v_poll.poll_date + (7 - extract(isodow from v_poll.poll_date)::int);

  -- One theme a week.
  if exists (
    select 1 from public.polls p
    where p.group_id = v_group.id
      and p.id <> p_poll_id
      and p.theme_day_id is not null
      and p.poll_date between v_week_end - 6 and v_week_end
  ) then
    return null;
  end if;

  -- The best day left this week. If that is a later day, today has no theme.
  -- Later days count only if the scheduler will open a poll then, and if the
  -- group has a place for them (weather and visits aren't known yet).
  select x.theme_day_id, x.shown_on into v_first
  from private.group_theme_days(v_group.id, v_poll.poll_date, v_week_end) x
  join public.theme_days td on td.id = x.theme_day_id
  where case
      when x.shown_on = v_poll.poll_date then
        exists (select 1 from private.theme_places(p_poll_id, x.theme_day_id))
        -- A Sunday poll opened by hand may have used Monday's theme already.
        and not exists (
          select 1 from public.polls p
          where p.group_id = v_group.id
            and p.theme_day_id = x.theme_day_id
            and p.poll_date between v_poll.poll_date - 6 and v_poll.poll_date - 1
        )
      else
        v_group.auto_polls
        and extract(isodow from x.shown_on)::smallint = any (v_group.workdays)
        and exists (
          select 1 from public.places pl
          where pl.group_id = v_group.id
            and not pl.is_archived
            and (td.cuisine_key = any (pl.cuisine_keys) or td.place_tag = any (pl.tags))
            and (pl.travel_mode is distinct from 'drive'
                 or pl.drive_minutes is null
                 or pl.drive_minutes <= v_group.max_drive_minutes)
        )
    end
  order by x.priority, x.shown_on, x.theme_day_id
  limit 1;

  if v_first.shown_on = v_poll.poll_date then
    return v_first.theme_day_id;
  end if;
  return null;
end;
$$;

-- Adds the theme place. Runs when the poll opens, and again when bad weather
-- has dropped the place: then another match takes over, or the theme goes away.
create function private.add_theme_place(p_poll_id bigint)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_theme  bigint;
  v_place  bigint;
begin
  if exists (select 1 from public.poll_candidates
             where poll_id = p_poll_id and source = 'theme') then
    return 0;
  end if;

  select theme_day_id into v_theme from public.polls where id = p_poll_id;
  if v_theme is null then
    -- A theme never appears in the middle of a vote.
    if exists (select 1 from public.poll_candidates where poll_id = p_poll_id) then
      return 0;
    end if;
    v_theme := private.pick_theme(p_poll_id);
    if v_theme is null then
      return 0;
    end if;
  end if;

  select t.place_id into v_place
  from private.theme_places(p_poll_id, v_theme) t
  order by t.last_visit nulls first, random()
  limit 1;

  if v_place is null then
    update public.polls set theme_day_id = null where id = p_poll_id;
    return 0;
  end if;

  -- After a weather change the next match may already be on the list.
  insert into public.poll_candidates (poll_id, place_id, source)
  values (p_poll_id, v_place, 'theme')
  on conflict (poll_id, place_id) do update set source = 'theme';

  update public.polls set theme_day_id = v_theme
  where id = p_poll_id and theme_day_id is distinct from v_theme;
  return 1;
end;
$$;

revoke execute on function private.group_theme_days(uuid, date, date) from public, anon, authenticated;
revoke execute on function private.theme_places(bigint, bigint) from public, anon, authenticated;
revoke execute on function private.pick_theme(bigint) from public, anon, authenticated;
revoke execute on function private.add_theme_place(bigint) from public, anon, authenticated;

-- -----------------------------------------------------------------------------
-- 6. The shortlist: the theme's place comes on top of the usual slots
-- -----------------------------------------------------------------------------
create or replace function private.generate_shortlist(p_poll_id bigint)
returns int
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_poll    public.polls;
  v_group   public.groups;
  v_target  int;
  v_auto    int;
  v_added   int := 0;
  v_n       int;
begin
  select * into v_poll from public.polls where id = p_poll_id;
  if not found or v_poll.status <> 'open' then
    return 0;
  end if;
  if exists (select 1 from public.poll_candidates
             where poll_id = p_poll_id and source = 'manual') then
    return 0;
  end if;
  select * into v_group from public.groups where id = v_poll.group_id;

  -- First, so the usual slots don't take the theme's place (F-45).
  v_added := private.add_theme_place(p_poll_id);

  v_target := v_group.shortlist_favourites + v_group.shortlist_rotation + v_group.shortlist_discovery;
  select count(*) into v_auto from public.poll_candidates
  where poll_id = p_poll_id and source not in ('proposal', 'theme');
  if v_auto >= v_target then
    return v_added;
  end if;

  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id, 'favourite'
  from private.shortlist_pool(p_poll_id) s
  where s.fav_score is not null
    and not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by s.fav_score desc, random()
  limit greatest(v_group.shortlist_favourites - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source = 'favourite'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id, 'rotation'
  from private.shortlist_pool(p_poll_id) s
  where s.last_visit is not null
    and s.last_visit < v_poll.poll_date - v_group.rotation_window_days
    and not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by s.last_visit, random()
  limit greatest(v_group.shortlist_rotation - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source = 'rotation'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id, 'discovery'
  from private.shortlist_pool(p_poll_id) s
  where s.last_visit is null
    and not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by random()
  limit greatest(v_group.shortlist_discovery - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source = 'discovery'), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  -- Slots that couldn't be filled: take the longest-unvisited of the rest.
  insert into public.poll_candidates (poll_id, place_id, source)
  select p_poll_id, s.place_id,
         case when s.last_visit is null then 'discovery' else 'rotation' end
  from private.shortlist_pool(p_poll_id) s
  where not exists (select 1 from public.poll_candidates c
                    where c.poll_id = p_poll_id and c.place_id = s.place_id)
  order by s.last_visit nulls first, random()
  limit greatest(v_target - (
    select count(*) from public.poll_candidates
    where poll_id = p_poll_id and source not in ('proposal', 'theme')), 0);
  get diagnostics v_n = row_count;
  v_added := v_added + v_n;

  return v_added;
end;
$$;

-- -----------------------------------------------------------------------------
-- 7. import_places also copies cuisine keys a person has set
-- -----------------------------------------------------------------------------
create or replace function public.import_places(p_group_id uuid, p_place_ids bigint[])
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid;
  v_ids       bigint[];
  v_target    public.groups;
  v_src       record;
  v_match     public.places;
  v_new_id    bigint;
  v_same      boolean;
  v_imported  bigint[] := '{}';
  v_restored  bigint[] := '{}';
  v_skipped   int := 0;
begin
  v_uid := private.require_group_member(p_group_id);

  select coalesce(array_agg(distinct x), '{}') into v_ids
  from unnest(p_place_ids) as x
  where x is not null;

  if cardinality(v_ids) = 0 or cardinality(v_ids) > 100 then
    raise exception 'invalid_import';
  end if;

  -- One import at a time per group, so two people can't add the same name twice.
  select * into v_target from public.groups where id = p_group_id for update;

  if (
    select count(*)
    from public.places pl
    where pl.id = any (v_ids)
      and not pl.is_archived
      and pl.group_id <> p_group_id
      and exists (
        select 1 from public.group_members gm
        where gm.group_id = pl.group_id and gm.user_id = v_uid
      )
  ) <> cardinality(v_ids) then
    raise exception 'place_not_found';
  end if;

  for v_src in
    select pl.*, g.office_lat as src_office_lat, g.office_lng as src_office_lng
    from public.places pl
    join public.groups g on g.id = pl.group_id
    where pl.id = any (v_ids)
    order by pl.id
  loop
    select * into v_match
    from public.places t
    where t.group_id = p_group_id
      and (
        (v_src.google_place_id is not null and t.google_place_id = v_src.google_place_id)
        or (
          (v_src.google_place_id is null or t.google_place_id is null)
          and lower(btrim(t.name)) = lower(btrim(v_src.name))
        )
      )
    order by t.is_archived, t.id
    limit 1;

    if found then
      if v_match.is_archived then
        update public.places set is_archived = false where id = v_match.id;
        v_restored := v_restored || v_match.id;
      else
        v_skipped := v_skipped + 1;
      end if;
      continue;
    end if;

    v_same := v_target.office_lat is not null
      and v_src.src_office_lat is not null
      and private.distance_m(v_target.office_lat, v_target.office_lng,
                             v_src.src_office_lat, v_src.src_office_lng) < 300;

    insert into public.places (
      group_id, name, cuisine, price_level, tags, google_place_id, lat, lng,
      walk_minutes, drive_minutes, fixed_travel_mode, created_by,
      cuisine_keys, cuisine_keys_edited
    )
    values (
      p_group_id, v_src.name, v_src.cuisine, v_src.price_level, v_src.tags,
      v_src.google_place_id, v_src.lat, v_src.lng,
      case when v_same then v_src.walk_minutes end,
      case when v_same then v_src.drive_minutes end,
      case when v_same then v_src.fixed_travel_mode end,
      v_uid,
      -- A person's choice comes along; a guess is made again.
      case when v_src.cuisine_keys_edited then v_src.cuisine_keys else '{}' end,
      v_src.cuisine_keys_edited
    )
    returning id into v_new_id;

    v_imported := v_imported || v_new_id;
  end loop;

  return jsonb_build_object(
    'imported', to_jsonb(v_imported),
    'restored', to_jsonb(v_restored),
    'skipped', v_skipped
  );
end;
$$;
