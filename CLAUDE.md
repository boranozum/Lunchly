# Lunchly

A mobile app (iOS and Android) that helps one office group in Ankara decide lunch every workday. Step 1 is **cafeteria vs. outside**. Step 2 is **where outside**, decided by approval voting.

- Product spec: `docs/v1-features.md` (feature IDs `F-xx` are referenced in code and commits)
- Market research: `docs/market-analysis.md`
- Multi-group design: `docs/multi-group-plan.md`. It supersedes the spec's single-group parts (F-02, F-04, F-90–F-94).

## Stack
- **App:** Flutter 3.50 (iOS + Android) in `app/`. Bundle/application ID: `com.boranozum.lunchly`.
- **Backend:** Supabase project `Lunchly`, ref `ppiimtutbsqflzgbwxne`, region eu-central-1 (Frankfurt). Uses Postgres, Auth, Realtime, Storage, Edge Functions, and pg_cron.
- **Push notifications:** FCM, sent from Edge Functions.
- **Crash reporting:** Firebase Crashlytics, release builds only (`app/lib/core/crash_reporting.dart`). Reports carry the Supabase user id, never the email. `showError` reports only errors that `errorMessage` has no message for (`isUnexpectedError`), so new RPC error codes need a mapping to stay out of Crashlytics.
- **Auth email:** 6-digit email OTP codes sent via custom SMTP: Resend, from `noreply@lunchlyapp.fyi`. The domain `lunchlyapp.fyi` is registered at Cloudflare, which also hosts its DNS. The template is `supabase/templates/otp_code.html`. On the free plan, Supabase only accepts custom templates when custom SMTP is enabled. The SMTP credentials are set in the dashboard only, never in `config.toml`.
- **External APIs (server-side only):** Google Places, Open-Meteo (weather), Gemini (menu extraction from Instagram story screenshots, `menu` Edge Function, secret `GEMINI_API_KEY`), and a public holidays API for Turkey.

## Product rules (summary; the spec is authoritative)
- **Multiple groups.** Any user with a profile can create a group with `create_group` and becomes its admin. Others join with the group's 10-character invite code via `join_group`.
  - A user can be in up to 10 groups, and a group can have up to 50 members.
  - Roles are per group, stored in `group_members`. `profiles` holds global per-user data only.
  - Places, polls, menus, absences, and holiday overrides are all scoped by `group_id`.
  - The last admin can't leave while others remain. When the last member leaves, the group is deleted.
- **Daily poll:** opens at 10:30 and closes at 11:45 by default. Each group sets its own times and timezone in the `groups` row. Polls are skipped on Turkish public holidays: the shared `holidays` table, plus `group_holiday_overrides`.
- **Step 1:** majority wins. A tie goes to the cafeteria in bad weather, otherwise outside. No votes means `no_decision`.
- **Step 2:** approval votes. A super-like counts 2.
  - Each member gets 1 super-like and 1 veto per ISO week. They can't use both on the same day.
  - A veto can't remove the last remaining place.
  - Super-likes and vetoes used on a `no_decision` day don't count toward the weekly limit.
  - Ties go to the least recently visited place, then the higher average rating, then a place with a super-like, then random. `polls.tie_break` records which rule decided. While open, the app shows places still level after the non-random rules as tied.
- **Closing:** a poll closes only at its closing time (the pg_cron schedule) or when an admin closes it with `force_close_poll`. There is no early close when everyone has voted.

## Supabase conventions
- **Schema changes go through migrations only:** `supabase migration new <name>`, then edit `supabase/migrations/*.sql`. Never change the remote database by hand.
- **Remote commands need `--remote`.** CLI 3.x targets the local stack by default, so use for example `supabase migration list --remote` or `supabase db push --remote`. Get the user's review before pushing migrations to the remote project.
- **Local stack:** `supabase start` (Docker), then `supabase db reset` to re-apply all migrations.
- **Tests:** `supabase test db` runs the pgTAP tests in `supabase/tests/database/`. They cover voting rules, weekly limits, group isolation, roles, leave/delete, and menus. Every schema or RPC change must keep them passing and add tests for new rules.
- **Security model:**
  - RLS is enabled on every table. Members can read everything; `anon` has no access.
  - Vote, poll, and menu tables are **written only through `SECURITY DEFINER` RPCs** in `public` (e.g. `cast_step1_vote`, `set_approval`, `set_super_like`, `veto_place`, `propose_place`, `publish_menu`, `force_close_poll`). Direct insert, update, and delete on those tables are revoked.
  - Internal helpers live in the `private` schema, which is not exposed through the Data API. Examples: `private.my_group_ids()`, `private.require_group_member()`, `private.close_poll()`, `private.close_due_polls()`.
  - Every function sets `search_path = ''` and uses fully qualified names. RLS policies wrap auth calls as `(select auth.uid())` and scope rows with `group_id in (select private.my_group_ids())`. Non-members get `poll_not_found` rather than a hint that a poll exists.
  - New client-callable functions must explicitly `revoke execute ... from public, anon` and `grant execute ... to authenticated`.
  - The one exception: `public.app_requirements(p_platform)` is granted to `anon` too, because the update check runs before sign-in. It returns only `min_build`, `latest_build` and `update_url` from `private.app_requirements`.
- **Scheduled jobs:** pg_cron runs the poll schedule every minute (in SQL). It also calls the `holidays` (monthly) and `weather` (every 5 min) Edge Functions through `private.call_edge_function` and pg_net.
  - Those calls need two Vault secrets in each project, `project_url` and `cron_secret`, plus the function secret `CRON_SECRET` with the same value. Without them (e.g. locally) the jobs do nothing.
  - The functions have `verify_jwt = false` and check the `x-cron-secret` header instead. They write only through service-role RPCs (`import_holidays`, `apply_weather`).
  - `feedback-notion` copies tester feedback (`private.app_feedback`) to the Notion database "Geri bildirimler" and trashes the Notion copy when feedback is deleted (the privacy policy promises this on account deletion). Triggers call it on insert/delete; a pg_cron job retries every 10 min. Secrets: `NOTION_TOKEN`, `NOTION_FEEDBACK_DB`. With `RESEND_API_KEY` and `FEEDBACK_NOTIFY_EMAIL` set, it also emails each new feedback once (via Resend, from `noreply@lunchlyapp.fyi`).
- **RPC errors** are raised as stable snake_case messages (`poll_closed`, `veto_used_this_week`, ...). The app maps them to TR/EN strings, so don't change existing codes casually.
- **Dates:** `poll_date` and `menu_date` are local Europe/Istanbul dates. Timestamps are `timestamptz`.

## Flutter app (`app/`)
- **Run:** use `flutter run --dart-define-from-file=config/prod.json --dart-define-from-file=config/maps.json` for the hosted project, or `config/local.json` instead of `prod.json` for the local `supabase start` stack.
  - `config/maps.json` holds the CARTO basemaps key for map tiles. It is git-ignored; copy `config/maps.example.json` to create it.
  - `prod.json`/`local.json` hold only the Supabase URL and publishable key.
  - `Env` (`lib/config/env.dart`) rewrites `127.0.0.1` to `10.0.2.2` on the Android emulator.
  - To look at loading states, add `--dart-define=DEBUG_SLOW_NETWORK_MS=2000`: every Supabase request waits that long (debug builds only, `lib/core/debug_slow_network.dart`).
- **Check:** `flutter analyze` and `flutter test`. Both must pass.
- **Flutter 3.50 splits Material and Cupertino into packages.**
  - Import `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.
  - `GlobalCupertinoLocalizations` comes from `cupertino_ui`, and `GlobalWidgetsLocalizations` from `flutter_localizations`.
  - The generated `lib/l10n/app_localizations*.dart` files still use the old names, so they're excluded from analysis.
- **Localization:** ARB files are in `lib/l10n/`. Turkish (`app_tr.arb`) is the template; code is generated on build (`generate: true`), or with `flutter gen-l10n`.
- **Debug-only network exceptions for the local stack:** Android allows cleartext HTTP (in the debug manifest only), and iOS sets `NSAllowsLocalNetworking`.

## Release notes and the update check
- **Release notes ("Yenilikler"):** `app/assets/release_notes.json`, newest build first, keyed by **build number**. Each item has an icon key (`releaseNoteIcons` in `lib/features/whats_new/release_notes.dart`) and `tr`/`en` title and body. The sheet shows unseen builds once on Bugün after an update; signing in marks everything installed as seen. Bug-fix-only builds get no entry. `release_notes_test.dart` checks the file.
- **Update check:** `UpdateGate` (`lib/features/update/`) sits above sign-in and reads `public.app_requirements`. Below `min_build` it blocks the app; below `latest_build` it shows a banner on Bugün; if the call fails, the app carries on.
  - Raise `min_build` only for a backend change that breaks shipped builds, after the build that works with it is live on that platform. Raise `latest_build` after each release goes live. Both through migrations.

## Secrets
- The app ships only the **publishable key**. Service-role/secret keys, the DB password, and third-party API keys never go into the repo, the app, or chat output. Edge Function secrets are set with `supabase secrets set`.
- When fetching keys with `supabase projects api-keys`, filter the output so only the publishable key is printed.

## Localization
- Turkish (default) and English. Every user-facing string goes in ARB files, except release notes, which live with both languages in `app/assets/release_notes.json`. Menu items are stored as `name_tr` / `name_en`.
