# Themed lunch days (F-45)

Status: built on the `theme-days` branch, not released. Database: `supabase/migrations/20261222230012_theme_days.sql`, tests in `theme_days_test.sql`, live on the hosted project since 2026-12-23. App: `app/lib/features/themes/`, drawings in `app/assets/themes/`, tests in `app/test/theme_days_test.dart`. Builds before 13 label the themed place "Rotasyon" and show no card.

On picked days (e.g. Sivas Kongresi) the poll gets one extra "Tema" place that fits the day, and Bugün shows a small card about it.

## Rules

- **The list is picked by hand** and lives in a server table (`theme_days`), so adding a day needs no app release.
- **Matching:** each day has a cuisine key. A place in the group's list matches when its new `cuisine_keys` column contains that key.
- **No match, no theme:** no card and no extra place. A place the shortlist rules exclude (too far, visited yesterday, bad weather) doesn't count as a match.
- **One extra place**, on top of the group's shortlist size. It gets no bonus points. If several places match, the one visited longest ago is taken.
- **Weekends:** Saturday moves to Friday, Sunday to Monday. Things that start on the day (Balık sezonu, Türk Mutfağı Haftası, Yerli Malı Haftası) move from Saturday to Monday instead, so they aren't announced early. A group that polls on that weekend day, or opens a poll by hand on it, gets the theme on the day itself.
- **Public holidays:** no poll, so no theme.
- **At most one theme a week.** If the group has a match for several days in one week, the lowest priority number wins, then the earlier date. So a day can go without its theme because a better one comes later that week. Groups without automatic polls don't look ahead, since nobody knows whether they'll vote on the later day.
- **Set when the poll opens.** A theme never appears in the middle of a vote. If bad weather drops the theme's place, another matching place takes over; without one, the theme goes away.
- **On by default.** Admins can turn themes off in the group settings ("Temalı günler", canvas frames 160–163).
- **Polls whose places an admin picks by hand** get no themed place and no card.
- **Decoration:** the card and the "Tema" option are decorated, never the other options (samples: canvas frames 164–167, every theme: 176–179). Countries get bunting in their colours, Turkish regions a woven edge and a local dish.
- **Card text:** the title names the day without "Bugün", so it stays true on a moved day ("Sivas Kongresi'nin yıl dönümü"). The line below is always "{place} bugün oylamada." / "{place} is in today's vote."
- **Never themed:** 6 Şubat, 18 Mart, 10 Kasım.

## The days

Priority: 1 = main, 2 = normal, 3 = light.

| Date | Title (TR) | Key | Priority | 2027 |
|---|---|---|---|---|
| 3 Jan | Mersin'in kurtuluşu (1922) | `mersin` | 2 | Mon 4 Jan |
| 5 Jan | Adana'nın kurtuluşu (1922) | `adana` | 1 | Tue 5 Jan |
| 17 Jan | Dünya Pizza Günü | `pizza` | 2 | Mon 18 Jan |
| 26 Jan | Hindistan Cumhuriyet Günü | `indian` | 3 | Tue 26 Jan |
| moves | Çin Yeni Yılı | `chinese` | 3 | Skipped, see "Decided" (2028: Wed 26 Jan) |
| 24 Feb | Trabzon'un kurtuluşu (1918) | `karadeniz` | 1 | Wed 24 Feb |
| 12 Mar | Erzurum'un kurtuluşu (1918) | `erzurum` | 1 | Skipped, Ramazan Bayramı |
| 2 Apr | Van'ın kurtuluşu (1918) | `van` | 1 | Fri 2 Apr |
| 11 Apr | Şanlıurfa'nın kurtuluşu (1920) | `urfa` | 1 | Mon 12 Apr |
| 13 Apr | Songkran, Tayland yeni yılı | `thai` | 3 | Tue 13 Apr |
| 5 May | Cinco de Mayo | `mexican` | 2 | Wed 5 May |
| 21 May | Türk Mutfağı Haftası (21–27 May) | `home_cooking` | 2 | Fri 21 May |
| 26 May | Gürcistan Bağımsızlık Günü | `georgian` | 3 | Wed 26 May |
| 28 May | Dünya Hamburger Günü | `burger` | 2 | Fri 28 May |
| 2 Jun | İtalya Cumhuriyet Günü | `italian` | 2 | Wed 2 Jun |
| 18 Jun | Dünya Suşi Günü | `japanese` | 2 | Fri 18 Jun |
| 14 Jul | Fransa Millî Günü | `french` | 3 | Wed 14 Jul |
| 23 Jul | Hatay'ın anavatana katılması (1939) | `hatay` | 1 | Fri 23 Jul |
| 23 Jul | Erzurum Kongresi (1919) | `erzurum` | 2 | Fri 23 Jul |
| 27 Aug | Afyonkarahisar'ın kurtuluşu (1922) | `afyon` | 1 | Fri 27 Aug |
| 1 Sep | Balık sezonu açıldı | `fish` | 2 | Wed 1 Sep |
| 2 Sep | Eskişehir'in kurtuluşu (1922) | `eskisehir` | 2 | Thu 2 Sep |
| 4 Sep | Sivas Kongresi (1919) | `sivas` | 1 | Fri 3 Sep |
| 9 Sep | İzmir'in kurtuluşu (1922) | `izmir` | 1 | Thu 9 Sep |
| 11 Sep | Bursa'nın kurtuluşu (1922) | `bursa` | 2 | Fri 10 Sep |
| 1 Oct | Dünya Vejetaryen Günü | tag `vegetarian-friendly` | 2 | Fri 1 Oct |
| 9 Oct | Hangul Günü (Kore) | `korean` | 3 | Fri 8 Oct |
| 13 Oct | Ankara'nın başkent oluşu (1923) | `ankara` | 1 | Wed 13 Oct |
| 25 Oct | Dünya Makarna Günü | `italian` | 2 | Mon 25 Oct |
| 30 Oct | Kars'ın kurtuluşu (1920) | `kars` | 1 | Skipped, moves onto 29 Ekim |
| 13 Nov | Tekirdağ'ın kurtuluşu (1922) | `tekirdag` | 1 | Fri 12 Nov |
| 22 Nov | Lübnan Bağımsızlık Günü | `lebanese` | 3 | Mon 22 Nov |
| 25 Nov | Edirne'nin kurtuluşu (1922) | `edirne` | 1 | Thu 25 Nov |
| 12 Dec | Yerli Malı Haftası (12–18 Dec) | `home_cooking` | 3 | Mon 13 Dec |
| 19 Dec | Atatürk'ün Kayseri'ye gelişi (1919) | `kayseri` | 2 | Mon 20 Dec |
| 25 Dec | Gaziantep'in kurtuluşu (1921) | `antep` | 1 | Fri 24 Dec |
| 27 Dec | Atatürk'ün Ankara'ya gelişi (1919) | `ankara` | 1 | Mon 27 Dec |

37 days. In 2027, 34 fall on a poll day (Monday–Friday groups), in 25 different weeks. So a group sees **at most 25 themes in 2027**, and only for cuisines it has in its list.

Weeks with more than one day in 2027: Mersin/Adana, Urfa/Songkran, Gürcistan/Hamburger, Hatay/Erzurum Kongresi (the same day; Hatay goes first because it has no other), Balık/Eskişehir/Sivas, İzmir/Bursa, Lübnan/Edirne, Kayseri/Antep.

## Cuisine keys

32 keys. A place can have up to 3. The database guesses them from the name and `cuisine` text using the words below, without asking anyone to confirm. Any member can change them on the place edit screen; after that the app never guesses again for that place. `cuisine` ("Mutfak / kategori") stays as the text people see.

| Key | Label (TR) | Guess words |
|---|---|---|
| `adana` | Adana | adana |
| `afyon` | Afyon | afyon |
| `ankara` | Ankara | aspava (not the city name: it's too common in local place names). Four döner shops in Ankara were set once, by name, on 2026-12-23 |
| `antep` | Antep | antep, Düveroğlu |
| `bursa` | Bursa | bursa, iskender (not İskenderun), Köfteci Yusuf |
| `edirne` | Edirne | edirne, tava ciğer |
| `erzurum` | Erzurum | erzurum, cağ kebap, oltu |
| `eskisehir` | Eskişehir | eskişehir, çibörek, çiğ börek |
| `hatay` | Hatay | hatay, antakya, iskenderun |
| `izmir` | İzmir | izmir, kumru, boyoz |
| `karadeniz` | Karadeniz | karadeniz, trabzon, rize |
| `kars` | Kars | kars (whole word) |
| `kayseri` | Kayseri | kayseri, mantı |
| `mersin` | Mersin | mersin, tantuni |
| `sivas` | Sivas | sivas |
| `tekirdag` | Tekirdağ | tekirdağ |
| `urfa` | Urfa | urfa, Cennetkuşu Kebap / Çukurambar |
| `van` | Van | van kahvaltı, van gölü kahvaltı |
| `burger` | Hamburger | burger, Big Baker |
| `chinese` | Çin | çin (whole word), chinese |
| `fish` | Balık | balık (not Balıkesir), fish, deniz ürünleri, deniz mahsulleri, seafood |
| `french` | Fransız | fransız, french |
| `georgian` | Gürcü | gürcü, gürcistan, georgian |
| `home_cooking` | Ev yemekleri | ev yemek, esnaf lokanta, Çatı Açık Büfe |
| `indian` | Hint | hint (whole word), indian |
| `italian` | İtalyan | italyan, italian, makarna, trattoria |
| `japanese` | Japon | japon, japanese, sushi, suşi |
| `korean` | Kore | kore (whole word), korean, Korelee |
| `lebanese` | Lübnan | lübnan, lebanese |
| `mexican` | Meksika | meksika, mexican, taco, burrito |
| `pizza` | Pizza | pizza, pizzeria |
| `thai` | Tay | tayland, thai |

Before matching, drop phrases that only look like a cuisine: road names ("Eskişehir Yolu", and any city followed by yolu, caddesi, bulvarı or sokak) and "french tacos".

Google's own type covers the world cuisines, burger, pizza and fish (`italian_restaurant`, `chinese_restaurant`, `hamburger_restaurant`, `seafood_restaurant`...), except Georgian. For Turkish places it only has `turkish_restaurant` and `kebab_shop`, so regional keys depend on the name or on a member. The labels Google returns in Turkish and English already contain the guess words, so the first version only reads the text. Later, the `places` function could also ask for `primaryType`, which doesn't change with the search language the way the label in `cuisine` does ([type list](https://developers.google.com/maps/documentation/places/web-service/place-types)).

The edit screen has a "Tema mutfağı" field under "Mutfak / kategori": the chosen ones as chips plus an "Ekle" button that opens a searchable sheet in three groups (Türkiye 18, Dünya 10, Yemek türü 4). The Mekânlar list gets a "Tema mutfağı yok" filter for places with no key. Both are hidden while the group has themes turned off; saved keys are kept. Canvas frames 168–175.

Vegetarian isn't a key: Dünya Vejetaryen Günü matches the existing `vegetarian-friendly` tag.

## Decided

1. **Çin Yeni Yılı 2027** is Saturday 6 February, which is also the earthquake anniversary, and would move to the day before it. Skipped in 2027.
2. **Kahramanmaraş'ın kurtuluşu (12 February) and Şeb-i Arus (17 December)** are left out, and so are the `maras` and `konya` keys. More days can be added later.
3. **Kayseri:** most sources give 19 December 1919 for Atatürk's arrival, but the ministry's museum page says 20 December. 19 December is kept, and the card text leaves the exact day out.

## Sources

- Turkish anniversaries: the Turkish Wikipedia page for each date. Those pages don't list Kayseri; its date is from the [Atatürk Museum page](https://www.ktb.gov.tr/EN-103978/kayseri---ataturk-museum.html) (20 Dec) and [Atatürk's Visits to Kayseri](https://dergipark.org.tr/tr/pub/aamd/article/759255).
- Public holidays 2027–2028: [Nager.Date](https://date.nager.at/api/v3/PublicHolidays/2027/TR). The bayram dates are still marked tentative.
- National days: the English Wikipedia page for each date, plus Nager.Date for Italy, France, Georgia and Korea.
- [Türk Mutfağı Haftası](https://mugla.ktb.gov.tr/TR-318781/21-27-mayis-2022-turk-mutfagi-haftasi.html), [Yerli Malı Haftası](https://kureansiklopedi.com/tr/detay/tutum-yatirim-ve-turk-mallari-haftasi-382ec), [fishing season](https://tarimorman.gov.tr/Haber/6260/2023-2024-Balikcilik-Av-Sezonu-15-Nisanda-Kapaniyor)
- [Pizza](https://www.euronews.com/2025/01/17/its-world-pizza-day-from-italy-to-the-conquest-of-the-world), [hamburger](https://nationaldaycalendar.com/national-hamburger-day-may-28/), [sushi](https://nationaldaycalendar.com/international-sushi-day-june-18/), [vegetarian](https://timeanddate.com/holidays/world/world-vegetarian-day), [pasta](https://nationaldaycalendar.com/world-pasta-day-october-25/)
- [Lunar New Year 2027 and 2028](https://publicholidays.com/lunar-new-year/)
