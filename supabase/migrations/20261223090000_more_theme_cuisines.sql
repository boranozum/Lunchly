-- =============================================================================
-- Theme cuisines for 21 more places (F-45)
--
-- 1. The guess knows six restaurants whose names don't give their cuisine away,
--    so they also match when a group adds them later.
-- 2. Places nobody has edited and that have no cuisine are guessed again.
-- 3. Four döner shops in Ankara count as Ankara food ("Ankara döneri"). Once,
--    by name: a döner shop in another city isn't Ankara food.
--
-- These stay guesses: cuisine_keys_edited is not set, and places a person has
-- edited are left alone.
-- =============================================================================

create or replace function private.guess_cuisine_keys(p_name text, p_cuisine text)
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
      ( 4, 'antep',        'antep|\mduveroglu'),
      ( 5, 'bursa',        '\m(bursa|iskender(?!un|og)|kofteci yusuf)'),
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
      (17, 'urfa',         'urfa|\mcennetkusu (kebap|cukurambar)'),
      (18, 'van',          '\mvan( \w+)? kahvalt'),
      (19, 'burger',       'burger|\mbig baker'),
      (20, 'chinese',      '\mchinese\M'),
      (21, 'fish',         '\m(balik(?!esir)|fish|deniz (urun|mahsul)|seafood)'),
      (22, 'french',       '\m(fransiz|french)'),
      (23, 'georgian',     '\m(gurcu|gurcistan|georgian)'),
      (24, 'home_cooking', '\m(ev yemek|esnaf lokanta|cati acik bufe)'),
      (25, 'indian',       '\m(hint|indian)\M'),
      (26, 'italian',      '\m(italyan|italian|makarna|trattoria)'),
      (27, 'japanese',     '\m(japon|japanese|sushi|susi)'),
      (28, 'korean',       '\m(kore\M(?! sehit)|korean|korelee)'),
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

-- The trigger would record these updates as a person's choice.
alter table public.places disable trigger places_set_cuisine_keys;

update public.places p
set cuisine_keys = g.keys
from (
  select id, private.guess_cuisine_keys(name, cuisine) as keys
  from public.places
  where cuisine_keys = '{}' and not cuisine_keys_edited
) g
where g.id = p.id and g.keys <> '{}';

update public.places
set cuisine_keys = '{ankara}'
where cuisine_keys = '{}'
  and not cuisine_keys_edited
  and name in (
    'Has Döner Eryaman Şubesi',
    'Kent Döner - Pide',
    'Özlem Özler Döner',
    'Peçenek Döner Eskişehir Yolu Şubesi'
  );

alter table public.places enable trigger places_set_cuisine_keys;
