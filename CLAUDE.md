# Lunchly

A mobile app (iOS and Android) that helps one office group in Ankara decide lunch every workday. Step 1 is **cafeteria vs. outside**. Step 2 is **where outside**, decided by approval voting.

- Product spec: `docs/v1-features.md` (feature IDs `F-xx` are referenced in code and commits)
- Market research: `docs/market-analysis.md`

## Stack
- **App:** Flutter (iOS + Android). Not created yet; it will live in `app/`.
- **Backend:** Supabase project `Lunchly`, ref `ppiimtutbsqflzgbwxne`, region eu-central-1 (Frankfurt). Uses Postgres, Auth, Realtime, Storage, Edge Functions, and pg_cron.
- **Push notifications:** FCM, sent from Edge Functions.
- **External APIs (server-side only):** Google Places, Open-Meteo (weather), Anthropic (menu extraction from Instagram story screenshots), and a public holidays API for Turkey.

## Product rules (summary; the spec is authoritative)
- **Single group.** There is no multi-tenancy. Membership is an active row in `public.profiles`, created via `join_group(invite_code)`. The first member to join becomes admin.
- **Daily poll:** opens at 10:30 and closes at 11:45 (Europe/Istanbul; configurable in `app_settings`). Polls are skipped on Turkish public holidays.
- **Step 1:** majority wins. A tie goes to the cafeteria in bad weather, otherwise outside. No votes means `no_decision`.
- **Step 2:** approval votes. A super-like counts 2.
  - Each member gets 1 super-like and 1 veto per ISO week. They can't use both on the same day.
  - A veto can't remove the last remaining place.
  - Super-likes and vetoes used on a `no_decision` day don't count toward the weekly limit.
  - Ties go to the least recently visited place, then the higher average rating, then random.
- **Early close:** the poll closes early only when every available member has voted in Step 1 and the cafeteria has a strict majority.

## Supabase conventions
- **Schema changes go through migrations only:** `supabase migration new <name>`, then edit `supabase/migrations/*.sql`. Never change the remote database by hand.
- **Remote commands need `--remote`.** CLI 3.x targets the local stack by default, so use for example `supabase migration list --remote` or `supabase db push --remote`. Get the user's review before pushing migrations to the remote project.
- **Local stack:** `supabase start` (Docker), then `supabase db reset` to re-apply all migrations.
- **Security model:**
  - RLS is enabled on every table. Members can read everything; `anon` has no access.
  - Vote, poll, and menu tables are **written only through `SECURITY DEFINER` RPCs** in `public` (e.g. `cast_step1_vote`, `set_approval`, `set_super_like`, `veto_place`, `propose_place`, `publish_menu`, `force_close_poll`). Direct insert, update, and delete on those tables are revoked.
  - Internal helpers live in the `private` schema, which is not exposed through the Data API. Examples: `private.is_member()`, `private.close_poll()`, `private.close_due_polls()`.
  - Every function sets `search_path = ''` and uses fully qualified names. RLS policies wrap auth calls as `(select auth.uid())` and `(select private.is_member())`.
  - New client-callable functions must explicitly `revoke execute ... from public, anon` and `grant execute ... to authenticated`.
- **RPC errors** are raised as stable snake_case messages (`poll_closed`, `veto_used_this_week`, ...). The app maps them to TR/EN strings, so don't change existing codes casually.
- **Dates:** `poll_date` and `menu_date` are local Europe/Istanbul dates. Timestamps are `timestamptz`.

## Secrets
- The app ships only the **publishable key**. Service-role/secret keys, the DB password, and third-party API keys never go into the repo, the app, or chat output. Edge Function secrets are set with `supabase secrets set`.
- When fetching keys with `supabase projects api-keys`, filter the output so only the publishable key is printed.

## Localization
- Turkish (default) and English. Every user-facing string goes in ARB files. Menu items are stored as `name_tr` / `name_en`.
