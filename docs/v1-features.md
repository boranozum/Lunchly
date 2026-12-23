# Lunchly — v1 Feature List

_Draft, 2026-11-20_

**Goal:** decide every workday lunch for our group by 11:45 with one quick interaction per person. Lunchly picks between the cafeteria and going out, and if going out, where to go.

**Stack:** Flutter (iOS + Android), Supabase (Postgres, Auth, Realtime, Edge Functions, Storage, pg_cron), FCM for push notifications.
**Languages:** Turkish (default) and English. **Timezone:** Europe/Istanbul.

---

## 1. The daily flow (summary)

```
10:30  Poll opens automatically (workdays)  → push: "Öğle yemeği anketi açıldı"
       ├─ Cafeteria card: today's menu (from Instagram story screenshot) + weather
       └─ Outside card: shortlist of ~5 places
10:45  If no menu uploaded yet               → push: "Has anyone seen today's menu?"
11:35  Nudge to members who haven't voted
11:45  Poll closes (only at this time, or earlier if an admin closes it)
       → Result computed → push: "Bugün: Cafeteria" / "Bugün: Kebapçı X 🚶 6 min"
13:30  Optional 1–5 star rating of today's lunch
```

The two steps are answered **on the same screen at the same time**. Step 2 approvals only count if "Outside" wins step 1, so nobody has to come back for a second round.

---

## 2. Features

### 2.1 Accounts & group
- **F-01 Sign in:** Sign in with Apple, Sign in with Google, and email magic link as a fallback (Supabase Auth).
- **F-02 Join the group:** a new user joins with an invite code or link. There is a single group and no group switcher UI.
- **F-03 Profile:** display name, avatar, language preference (TR/EN), and car and seat count (F-35).
- **F-04 Roles:** `admin` (settings, members, force-close) and `member`.
- **F-05 Daily availability:** "I'm not joining today" (leave, remote, meeting). Absent members are excluded from quorum and from nudges. Marking yourself out withdraws your Step 1 vote and Step 2 approvals (a super-like comes back; a veto stays). Voting again means you're joining. Can be set in advance for a date range.
  - **Away by default ("Genelde katılmıyorum", watcher; added 2026-12-10):** a per-group switch in the group sheet. A watcher counts as away every day: not in the vote count, no poll-open, reminder, nudge, menu-reminder or rating push. They still get the result push. Any poll action (vote, approval, super-like, veto, proposal) or "Bugün katılıyorum" joins them for that day only; an explicit absence still wins. Turning it on after voting today keeps today joined. Others see watchers in a separate "İzliyor" section of "Kimler var?". Design: canvas frames 153–157.
  - **Implementation note:** `group_members.away_by_default`, set with `set_away_by_default(p_group_id, p_on)`. Joins live in `public.day_joins` (a separate table, because shipped builds read any `absences` row as away; they show watchers as waiting). An absence and a join for the same day replace each other (triggers). `private.is_away()` is the one definition of away, used by `nudge_waiting` and `claim_push_jobs` (result and `car_cafeteria` check only explicit absences). `private.mark_joining()`, called from `lock_member_open_poll`, clears the absence and adds the join.

### 2.2 Daily poll — Step 1: Cafeteria or outside
- **F-10 Auto-open:** the poll is created by pg_cron at a configurable time on configured workdays. Admins can mark a date as a holiday to skip it.
- **F-11 Binary vote:** 🍽️ Cafeteria / 🚶 Outside. You can change your vote until the poll closes.
- **F-12 Context on the card:** today's cafeteria menu (or "not uploaded yet"), the current weather and the forecast for noon, and a **bad weather badge** when thresholds are hit.
- **F-13 Resolution:** simple majority of the people who voted. **Tie-break:** bad weather → Cafeteria, otherwise → Outside.
- **F-14 Closing:** the poll closes at its closing time, or earlier only when an admin closes it ("Close the poll now"). Everyone having voted does not close it, so votes can change until the deadline.
- **F-15 Manual polls:** a group setting "Her gün otomatik aç" (`groups.auto_polls`, on by default; also asked at group creation, where turning it off skips the schedule) stops F-10 for that group. Admins of any group can open today's poll by hand from the Today screen, on any day (a holiday or non-workday asks first): (1) menu, skippable; (2) places, either the usual shortlist (generated when the poll is created) or 2–20 active places they pick (source `manual`, kept in bad weather); (3) times, from now or a later start today, closing at least 5 minutes later and before midnight (default now + 10 min). One poll per day; both steps run as usual and the opener gets the poll-open push too. A poll scheduled for later shows as "opens at" and can be cancelled before it starts. RPCs `open_poll(group, closes_at, opens_at?, place_ids?)`, `cancel_poll(poll)`, `set_auto_polls(group, on)` (errors `invalid_poll_times`, `invalid_place_picks`, `poll_exists`, `poll_not_open_yet`, `poll_already_open`). Requested in TestFlight feedback (2026-11-26).

### 2.3 Daily poll — Step 2: Where outside (approval voting)
- **F-20 Shortlist:** about 5 candidates generated when the poll opens (see F-40), plus member proposals.
- **F-21 Approval vote:** tick every place you're OK with. Ticking zero places is allowed. Approving or super-liking a place with no Step 1 vote casts an **Outside** Step 1 vote (added 2026-12-10 from tester feedback). It's a real vote: the Outside button lights up, it can be switched to Cafeteria, and like any Step 1 vote it clears an absence for the day. An existing Step 1 vote is never changed, a veto casts no vote, and taking the approval back keeps the vote.
- **F-22 Propose a place:** any member can add one place per day to today's shortlist, from the curated list or from a Google Places search.
- **F-23 Super-like ⭐:** **1 per member per week** (resets Monday 00:00). It counts as **+2** instead of +1 on one place.
- **F-24 Veto 🚫:** **1 per member per week**. It counts as **−2** on one place: the place stays on today's shortlist and keeps its approvals, and its score drops by 2 (a place can be vetoed by several members, −2 each). Scores can go below zero. Any place can be vetoed, including the only one. You **can't use a super-like and a veto on the same day**. Changed on 2026-11-27 from "removes the place and discards its votes", after TestFlight feedback that one veto was too strong in larger groups (1 of 11 people could knock out a place everyone else wanted).
- **Implementation note (F-24):** the veto penalty is fixed at 2, not a group setting. If groups ask for one later, add it as named levels (Hafif −1 / Normal −2 / Güçlü: removes the place), defaulting to Normal. Vetoes live in `public.vetoes` (one row per member per poll, written only by `veto_place`, in the Realtime publication); `poll_candidates.vetoed_by`/`vetoed_at` are deprecated and no longer written, but stay because builds up to 6 select them. In the app, the score on each Step 2 card, in the result breakdown and in the History day sheet is the net score, with a real minus sign when negative. A vetoed place stays where it is in the list, with a chip under its source label ("Veto: Ali, Selin · −4"); your own veto button shows as pressed. The confirm sheet shows the score before and after ("2 → 0"). Result bars clamp at zero width. The server no longer raises `cannot_veto_last_place`; the app keeps that error mapping for old servers. Builds up to 6 don't see vetoes made after the change (they show the score without the penalty), so raise `min_build` once the build with this change is live on both platforms. Past vetoes were copied into `vetoes`; their approvals had already been discarded, so History now shows those places at −2.
- **F-25 Resolution:** highest score wins (score = approvals + 1 per super-like − 2 per veto), even when every score is zero or negative. **Tie-breaks, in order:** least recently visited → higher average star rating → has a super-like → random. While the poll is open, the leader is shown using the same order without the random draw: places still level are shown as tied, and closing picks one of them at random. The result names the rule that decided (`polls.tie_break`).
- **F-26 Live results:** vote counts and who voted for what update in real time (Supabase Realtime). Votes are **visible, not anonymous**, because this is a small group of friends.
- **F-27 Nudge the waiting members:** in the "Kimler var?" sheet (opened from the voters row), an **admin** can press **"Bekleyenleri dürt"**. It sends one push, naming the admin ("Ana seni dürttü"), to every member who hasn't voted in step 1 and isn't marked away today. The admin who pressed it isn't nudged. There is one button for everyone waiting, with no per-person nudge. Added on 2026-11-28.
  - **When:** only while the poll is open, in its **last 10 minutes**. If the poll lasts 10 minutes or less, it's the last 5 minutes. Before that, the button is greyed out with a hint saying when it opens.
  - **Once per poll,** whichever admin presses it. Afterwards the sheet shows "Bekleyenleri 11:38'de sen dürttün" to that admin and "Ana 11:38'de bekleyenleri dürttü" to everyone else. If nobody else is waiting, the button is hidden.
  - **Who gets it:** members who have the vote reminder (F-74, `notify_vote_nudge`) turned on. There is no separate toggle. It can arrive alongside the automatic reminder (F-72).
  - **Implementation note (F-27):** `public.nudge_waiting(p_poll_id)` checks the rules, sets `polls.nudged_at`/`nudged_by`, queues one `admin_nudge` job in `private.push_jobs` and wakes the `push` function straight away. It returns how many members were waiting. Recipients are worked out when the job is claimed (`claim_push_jobs`, which also returns `nudged_by_name`). Error codes: `poll_not_found` (also for non-members), `not_an_admin`, `poll_closed`, `poll_not_open_yet`, `nudge_not_yet`, `nudge_already_sent`, `nobody_waiting`. Design: canvas frames 107/108 (greyed-out button) and 131–135.

### 2.4 Poll lifecycle
- **F-30 Auto-close** at the deadline.
- **F-31 No early close:** everyone having voted does not close the poll; votes can change until the deadline (see F-14). Only F-30 and F-32 close it.
- **F-32 Force close:** an admin can close the poll early ("we're leaving now").
- **F-33 Result screen:** the winner, its travel time (walking or driving, F-41), a "Navigate" button (opens Google or Apple Maps in the matching mode), and a vote breakdown.
- **F-34 Edge cases:** if nobody votes, the result is "No decision", is not recorded in history, and no super-likes or vetoes are spent. If Outside wins but the shortlist is empty, the result falls back to Cafeteria. It also falls back to Cafeteria when the winner is driven to and the cars don't have enough seats (F-35). Vetoes never empty the shortlist (F-24).
- **F-35 Cars & seats:** when the winner is a place the group drives to (`places.travel_mode = 'drive'`, F-41), the app picks who brings a car and lets people pick a seat, like airline check-in. Requested in TestFlight feedback (2026-11-27).
  - *Car info (profile, global):* "I have a car" and its seat count **including the driver** (2, 4, 5 or 7; default 5). A "no car today" switch for the current day only (advance leave days were dropped, F-05), in the car settings or through "Bugün alamam" on the result screen. Only cars that are available that day count.
  - *Who's going:* at close, everyone who approved at least one place in step 2. Taking a seat also makes you going. "Gelmiyorum" on the result screen takes you off the list (and out of your seat); it doesn't touch the frozen votes.
  - *Picking drivers (at close, in `private.close_poll`):* candidates are going members with a car available today. They are taken in order until the seats cover everyone going. **Order:** longest since they last drove for this group first (never drove = first), then fewest drives for this group, then random. Each pick records the rule that decided (`last_drove`, `fewest_drives`, `random`), like `polls.tie_break`. When there was no choice, because every going member with an available car is needed, the rule is `only_cars` and the app shows no reason: no "Seçildi: …" line on the car, and no reason in the driver banner or the driver push.
  - *Not enough cars → cafeteria:* if all available cars together have fewer seats than people going (including when nobody going has a car), the result is **Cafeteria** instead, like the empty-shortlist fallback in F-34: the notice says "Arabalar yetmedi" with the place that won and the seat count, votes are recorded as usual, and super-likes/vetoes count as spent. Recorded as `polls.fallback = 'not_enough_cars'`.
  - *Warning while the poll is open:* when the place in the lead is one the group drives to and the seats of available cars are fewer than the people who approved it, its row shows "Koltuklar yetmiyor: böyle kapanırsa yemekhane seçilir" with a shortcut to the car settings (turn on "Arabam var", or turn off "no car today").
  - *Seat map:* each car is drawn from above with its seat layout. The driver's seat holds the driver and can't be taken. Tapping an empty seat takes it; tapping another empty seat moves you; tapping your own seat leaves it. One seat per person. Changes show live (Realtime). Seats stay open until the end of the day.
  - *"Yola çıkıyoruz":* a driver or an admin presses it. Going members without a seat are placed in empty seats (cars in pick order, front to back) and get a push naming the car and seat. Anyone left over is shown as without a seat. It can be pressed again; seats people picked are never moved.
  - *Driver drops out ("Bugün alamam", or "Gelmiyorum"/"no car today" while driving):* their car is removed and its passengers lose their seats. The next candidate in order is picked if seats now fall short; the new driver gets a push, and the unseated passengers get "pick your seat again". If no candidate is left and the seats no longer cover everyone going, the day's result **switches to Cafeteria** (`fallback = 'not_enough_cars'`) and everyone gets a push. The confirmation sheet says so before the driver confirms. Seats and drivers are cleared.
  - *Counting drives:* the drivers still assigned at the end of the poll day count as having driven on that date (feeds "last drove" and "fewest drives").
  - *Push:* at close, picked drivers get "Bugün arabayı sen alıyorsun" in place of the plain result push (F-73 toggle). Push for auto-seating and for driver changes as above.
  - *Group setting:* "Araba ve koltuk seçimi" in group settings → Ulaşım, **off by default** for every group, existing and new; an admin turns it on (and can turn it off again). Changed on 2026-11-28 from "on by default": builds up to 7 can't enter a car, so every drive-to winner would have fallen back to cafeteria. Once builds with the car screens are the minimum (`min_build`), new groups can start on. Not shown on days the group walks. With the setting off there are no drivers or seats and the not-enough-cars rule doesn't apply.
  - *Data:* `profiles.car_seats` (2/4/5/7, null = no car) and `profiles.no_car_on` (the one day without the car), `poll_goers (poll_id, user_id, going)`, `poll_drivers (poll_id, user_id, seats, pick_order, rule, picked_at)`, `poll_car_seats (poll_id, driver_id, seat_no, user_id, auto)` with unique `(poll_id, driver_id, seat_no)` and `(poll_id, user_id)`; `polls.fallback` (`not_enough_cars`) with `fallback_place_id`, `fallback_going`, `fallback_seats`; `polls.departed_at/by`; `groups.car_seats_enabled`. Written only through RPCs: `set_car`, `set_no_car_today`, `set_going`, `take_seat`, `leave_seat`, `drop_car`, `depart`, `set_car_seats_enabled` (errors `seat_taken`, `seat_not_found`, `poll_not_drive`, `already_driving`, `not_driving`, `invalid_car_seats`). Per-person pushes use `private.push_jobs.user_id`: `car_driver`, `car_seated`, `car_reseat`, `car_new_driver`; `car_cafeteria` goes to everyone.

### 2.5 Places
- **F-40 Shortlist generation (Edge Function, runs when the poll opens).** The shortlist size and the count per slot are **admin-configurable** (F-92). The defaults below give 5:
  - 2 × **favourites**: highest average star rating, or historical approval rate before any ratings
  - 2 × **rotation**: curated places not visited in the last N days (default 14)
  - 1 × **discovery**: a highly rated nearby place from Google Places that isn't in the curated list yet
  - Filters: open at lunchtime (Places opening hours), not visited **yesterday**, and close enough: places the group walks to always qualify (**on bad-weather days only up to 5 min**), places it drives to qualify up to the driving limit (default 15 min by car, in any weather)
  - *Implemented (2026-11-22)* in the database (`private.generate_shortlist`, run when the poll opens) rather than an Edge Function. For now, discovery uses curated places nobody has visited yet instead of a live Google Places query, and opening hours aren't checked. Slots that can't be filled are filled from the remaining eligible places.
- **F-41 Curated list:** name, cuisine/category, walking and driving minutes from the office, price level (₺–₺₺₺₺), tags (`fast`, `vegetarian-friendly`, `takeaway`, `cozy`), optional Google Place ID, and notes.
  - *Travel mode (2026-11-22):* a place is walked to when the walk takes up to the group's walking limit (default 15 min) and driven to beyond it. Members can pin a place to always walk or always drive. The database keeps the mode that applies in `places.travel_mode`; the app, the shortlist, and the result push all use it.
- **F-42 Add from Google Places:** search near the office location and import into the curated list. Search results show estimates from the straight-line distance (walk at 80 m/min over distance × 1.3; drive at 25 km/h over distance × 1.4). When a place is saved, the `places` function's `travel` action replaces them with Routes API times: walking, and driving with typical traffic at noon on the next workday. Places saved before driving times existed get them the first time someone opens the place list (their walking time is kept).
- **F-43 Edit / archive** curated places. Any member can edit, so admin approval isn't required.
- **F-44 Import from another group:** any member copies places from their other groups into this one: from the new-group starter ("Diğer gruplarından") or "Mekân ekle" → "Diğer gruplarından al". Name, cuisine, price, tags, Google id and coordinates are copied; notes, ratings and visit history are not. Places the group already has (same Google id, or same name when either has none) are skipped; an archived match is restored. Walking/driving times and the pinned mode are copied only when the two offices are less than 300 m apart; otherwise the app asks `places` (`travel`) for routed times. RPC `import_places(group, place_ids)` (1–100 ids; errors `invalid_import`, `place_not_found`). Requested in TestFlight feedback (2026-11-26).
- **F-45 Themed days ("Temalı günler"):** on hand-picked days (e.g. Sivas Kongresi) one extra place that fits the day joins the shortlist, and Bugün shows a card about it. It gets no bonus points. No matching place in the group's list means no theme. On by default; admins can turn it off. Rules, days and cuisines: `docs/theme-days.md`. *Database part written on 2026-12-23, app part not built yet.*

### 2.6 Cafeteria menu (from the Instagram story)
- **F-50 Share-to-app:** Lunchly appears in the iOS and Android share sheet. A member screenshots the stories and shares them to Lunchly. Picking images from the gallery inside the app also works. The cafeteria often posts the menu as more than one story (main course; sides and desserts), so a menu takes up to 4 screenshots.
- **F-51 AI extraction:** the images go to Supabase Storage, then to the `menu` Edge Function, which reads them together in one Gemini call (`gemini-3.5-flash-lite` by default), listing a dish shown on two stories once. It returns structured items `{category: soup|main|side|dessert|other, name_tr, name_en}`.
- **F-52 Confirm & publish:** the uploader reviews and edits the parsed items, then publishes them as today's menu. During review they can add another story; only its new dishes are added (marked "YENİ"), and their edits to the list are kept. One menu per day. If today's menu already exists, publishing **adds** to it by default (dishes already on it are skipped, by name ignoring case and spaces); the confirmation sheet also offers "replace all".
- **F-53 Manual entry:** a fallback form with the same structure.
- **F-54 Menu reminder:** push notification at a configurable time (default 10:45) if there's no menu yet.
- **F-55 Menu history:** past menus are stored, which feeds later dish-level insights (v1.1).
- **Implementation note (F-50):** Android shows Lunchly in the share sheet for images (`receive_sharing_intent`). A shared image opens the menu flow at the intake step with the image preselected, over whatever was open on Today. With several groups the intake step's group pick applies, and the add-to-menu note and confirmation work as for a gallery pick. A share while a menu flow is open joins it (before reading: as another screenshot; during review: its new dishes are added; while reading: after the read), unless the flow is in manual entry or already published. Shares that arrive before Today add up, to 4. Any member can add the menu. A share that arrives before the user reaches Today (signed out, onboarding) is kept until then, through an app restart, but only on the same day. Non-image shares are ignored; formats the upload doesn't take (e.g. HEIC) or images over 10 MB get an explanation. iOS needs a Share Extension target and an App Group set up in Xcode first; until then `iosShareExtensionReady` stays false and the how-to keeps "pick it here".
- **Implementation note (F-50–F-53):** The `menu` Edge Function has two actions: `read` (1–4 screenshots → dishes, with an `unsure` flag for text that's hard to read; error `menu_images_too_large` over 14 MB in total) and `translate` (fills in English names for manual entries when publishing). Each call first goes through `start_menu_read`, which allows members only and 20 calls per person per day (error `menu_read_limit`). The model can be changed with the `GEMINI_MODEL` secret. Publishing doesn't send a "menu added" push; the 10:45 reminder is skipped once a menu exists. `publish_menu(group, date, image_paths, items, mode)` takes `mode` `replace` or `add`; `add` merges on the server (under a lock, so two people adding at once both land), keeps the newest 4 screenshot paths in `menus.image_paths`, re-orders the menu by category, and records the last publisher.

### 2.7 Weather
- **F-60 Weather source:** Open-Meteo (free, no API key), queried for the office coordinates. It shows the current conditions and the 12:00 forecast.
- **F-61 Bad weather rule:** configurable thresholds (defaults: feels-like < 5 °C, or precipitation ≥ 1 mm/h, or snow, or feels-like > 35 °C). The rule affects the badge (F-12), the step 1 tie-break (F-13), and the walking limit (F-40).
  - *Implemented (2026-11-22):* the `weather` Edge Function runs every 5 minutes and refreshes open polls every 30 minutes. It judges the 12:00 forecast against the group's thresholds. When a day turns bad, generated places beyond the bad-weather walking limit leave the shortlist, unless someone already approved them, and nearer ones fill in.

### 2.8 Notifications (FCM)
- **F-70 Poll opened**
- **F-71 Menu reminder** (F-54)
- **F-72 Vote nudge:** sent 10 minutes before close to available members who haven't voted. Admins can also send one by hand (F-27).
- **F-73 Result announced**
- **F-74 Per-user toggles** for each notification type.

### 2.9 History & stats
- **F-80 History:** a list of past days showing the winner, the vote breakdown, and the menu if the cafeteria won.
- **Implementation note (F-80):** the header's history button opens the day list. Days are grouped by week and can be filtered by all, outside, cafeteria, or "my super-like won". The list comes from the `group_history` RPC, which pages by date. Tapping a day opens a sheet with the Step 1 counts, lunchtime weather, Step 2 scores (super-likers, vetoes), ratings, and the cafeteria menu. Not built yet: the stats tab (F-82) and rows for holidays.
- **F-81 Post-lunch rating:** optional 1–5 stars after lunch (push at 13:30, can be turned off). It feeds the favourites (F-40) and the tie-breaks (F-25). Changed on 2026-11-27 from 👍/👎, after TestFlight feedback asking for a 1–5 scale.
- **Implementation note (F-81):** only outside days are rated. From the group's rating time (13:30 by default), the Today screen shows a card with five stars, each with a word under it (Kötü / İdare eder / İyi / Çok iyi / Harika), and "Gitmedim"; the push at that time goes to members who haven't answered, aren't away, and have the rating notification on. "Didn't go" isn't a rating, so it doesn't move the place's score. 1–3★ can add reasons (slow, taste, portion, price, crowded, clean, parking) and a note; the group sees them only as an anonymous summary in the History day sheet. Only 1–2★ say the place will come up less often. After answering, the sheet shows the day's average with a count per star and the place's average across all ratings (before → after). Places and History show average stars (e.g. "★ 4,2"); the Places "Favoriler" filter means an average of 4★ or more. Ratings are written only through `rate_lunch_stars` (`lunch_ratings.stars`). Existing 👍/👎 ratings converted to 5★/1★. For builds up to 6, `rate_lunch(±1)` still works (stored as 5★/1★), `lunch_ratings.rating` stays as a generated 👍/👎 view (4–5★ → 1, 1–2★ → −1, 3★ → 0), and the summary keeps `ups`/`downs`; drop these once `min_build` passes 6. Tapping the notification opens the rating sheet; there are no lock-screen quick replies.
- **F-82 Stats:** cafeteria vs. outside ratio, top places, longest cafeteria streak, and each member's super-likes and vetoes used.

### 2.10 Settings (admin)
- **F-90 Office location:** a map pin, used for Places search, travel times, and weather.
- **F-91 Schedule:** workdays, poll open time, menu reminder time, and close time.
- **F-92 Thresholds:** bad weather rules, the walking limit (beyond it the group drives), the driving limit, rotation window N, shortlist size, and the count per slot (favourites, rotation, discovery).
- **F-93 Holidays:** Turkish public holidays are **skipped automatically**. A yearly scheduled job (pg_cron + Edge Function) imports them from a public holidays API (e.g. Nager.Date, country `TR`) into a `holidays` table. That covers fixed holidays and the Ramazan and Kurban Bayramı dates, which move each year.
  - Half-day *arife* days still get a poll, because the half-day off starts after lunch.
  - Admins can override in either direction: add skip days (bridge days, office closures) or un-skip an imported day.
  - _Check during implementation:_ that the API's TR data includes the religious holidays. Fall back to the Google public Turkish holidays calendar (ICS) if it doesn't.
- **Implementation note (F-92, F-93):** group settings → Kötü hava eşiği edits the feels-like range, the rain per hour, and the walking limit on bad days (`update_weather_settings`); the weather job uses them on its next run. Tatil günleri lists the next year's imported holidays that fall on poll days (multi-day ones as one row) with a switch to open the poll anyway, and lets admins add days the office is closed, with an optional note (`set_holiday_override`). Half-day arife entries from the design aren't shown, since arife days already get a poll.
- **Implementation note (F-92, travel):** group settings → Ulaşım sets the walking limit (farther places are driven to) and the driving limit for the shortlist (`update_travel_settings`). Changing the walking limit re-evaluates every place's mode right away. Ulaşım also has the "Araba ve koltuk seçimi" switch (F-35).
- **F-94 Members:** invite, remove, change role, and regenerate the invite code.
- **Implementation note (F-94):** every member can see the member list and share the invite code (group sheet → Üyeler, or group settings). Only admins can change roles, remove people, and regenerate the code. When someone leaves or is removed, their Step 1 vote and Step 2 approvals in the group's open poll are deleted; closed polls keep them. The only admin can't leave until they pick someone to make admin (or delete the group). Deleting a group requires typing its name.

### 2.11 Cross-cutting
- **F-100 Localization:** all UI strings in ARB files for TR and EN. Menu items are stored in both languages.
- **F-101 Security:** Supabase RLS restricts all data to group members. Edge functions hold the API keys (Google Maps, Gemini), never the app.
- **F-102 Light/dark theme** that follows the system setting.
- **F-103 Offline tolerance:** the app shows the last known state and queues a vote if sent offline, with clear "not synced" feedback.

---

## 3. Out of scope for v1
| Feature | Why later |
|---|---|
| Swipe "discover" mode | Fun, but not needed for the daily decision → v1.1 |
| Web vote link (no install) | The group will install the app → v1.2 if guests join |
| Favourite-dish alerts ("İskender today 🔥") | Needs menu history first → v1.1 |
| Personalized AI ranking | Needs data → v2 |
| Multiple groups / companies | Not a goal |
| Booking, delivery, payments, bill splitting | Not part of the problem |
| Slack/Teams integration | Not needed for one group |

---

## 4. Milestones
| # | Milestone | Features |
|---|---|---|
| M1 | Foundation | Flutter project, Supabase project, auth, group join, profiles, i18n scaffold, theme (F-01–F-04, F-100–F-102) |
| M2 | Places | Curated list, Google Places import, office location (F-40–F-43, F-90) |
| M3 | Core poll | Scheduled poll, step 1 and step 2 voting, super-like/veto, resolution, realtime, result screen (F-05, F-10–F-34, F-91, F-93) |
| M4 | Menu | Share-to-app, Gemini extraction, confirm/publish, manual entry (F-50–F-55) |
| M5 | Weather & notifications | Open-Meteo, bad weather rule, FCM push (F-60–F-61, F-70–F-74, F-92) |
| M6 | History & polish | History, ratings, stats, offline handling, member admin (F-80–F-82, F-94, F-103) |

M3 is usable on its own: the group can start voting before the menu and weather features exist.

---

## 5. Resolved decisions (2026-11-20)
1. Poll times: **10:30 open / 11:45 close** (configurable).
2. Super-like and veto: **not on the same day**.
3. Shortlist size and slot mix: **configurable**.
4. Turkish public holidays: **skipped automatically**, with admin overrides.
