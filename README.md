<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="design/logo/final/lunchly-horizontal-reversed.svg">
    <img src="design/logo/final/lunchly-horizontal.svg" alt="Lunchly" width="420">
  </picture>
</p>

# Lunchly

Lunchly is a mobile app for iOS and Android that helps an office group decide where to have lunch each workday.

Each workday has two steps:

1. **Cafeteria or outside?** Majority vote. A tie goes to the cafeteria in bad weather and outside otherwise.
2. **Where outside?** Approval voting across the group's places. Each member also gets one super-like and one veto per week.

Anyone can create a group and invite others with a 10-character code. Each group sets its own poll times and timezone, and polls are skipped on Turkish public holidays. The app is in Turkish and English.

## Repository layout

| Path | Contents |
|---|---|
| `app/` | Flutter app (iOS + Android), bundle ID `com.boranozum.lunchly` |
| `supabase/migrations/` | Database schema, RLS policies and RPCs |
| `supabase/functions/` | Edge Functions: `places`, `geo`, `menu`, `weather`, `holidays`, `push`, `feedback-notion`, `delete-account` |
| `supabase/tests/database/` | pgTAP tests |
| `supabase/templates/` | Auth email templates |
| `site/`, `site-worker.js`, `wrangler.jsonc` | The lunchlyapp.fyi website (Cloudflare Workers) |
| `design/` | Logo and email assets |
| `docs/` | Product spec, multi-group design, market analysis, release checklist |

## Stack

- **App:** Flutter 3.50
- **Backend:** Supabase (Postgres, Auth, Realtime, Storage, Edge Functions, pg_cron)
- **Push notifications:** Firebase Cloud Messaging
- **Crash reporting:** Firebase Crashlytics (release builds only)
- **External APIs (server-side only):** Google Places, Open-Meteo, Gemini (menu extraction), a public holidays API

## Getting started

### Backend (local)

```sh
supabase start          # needs Docker
supabase db reset       # applies all migrations
supabase test db        # runs the pgTAP tests
```

Schema changes go through migrations only (`supabase migration new <name>`). Commands against the hosted project need `--remote`.

### App

```sh
cd app
cp config/maps.example.json config/maps.json   # then add the map tiles key
flutter pub get

# Against the local Supabase stack
flutter run --dart-define-from-file=config/local.json --dart-define-from-file=config/maps.json

# Against the hosted project
flutter run --dart-define-from-file=config/prod.json --dart-define-from-file=config/maps.json
```

Before committing, run `flutter analyze` and `flutter test`; both must pass.

## Documentation

- [`docs/v1-features.md`](docs/v1-features.md): product spec. Feature IDs (`F-xx`) are referenced in code and commits.
- [`docs/multi-group-plan.md`](docs/multi-group-plan.md): multi-group design. It supersedes the single-group parts of the spec.
- [`docs/release-checklist.md`](docs/release-checklist.md): release steps.
- [`CLAUDE.md`](CLAUDE.md): detailed conventions for the backend, security model, app and releases.

## Secrets

The app ships only the Supabase publishable key. Service-role keys, the database password and third-party API keys never go into the repo. Edge Function secrets are set with `supabase secrets set`.
