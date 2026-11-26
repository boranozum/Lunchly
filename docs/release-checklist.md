# Release checklist: TestFlight and Play internal testing

Goal: get Lunchly onto the office group's phones for a trial week, without a public store release.
Bundle / application ID everywhere: `com.boranozum.lunchly`. Version comes from `version:` in `app/pubspec.yaml` (`1.0.0+1` today; the part after `+` is the build number and must go up with every upload).

Status of the app as of 2026-11-22, checked in the code:

| Item | State |
|---|---|
| In-app account deletion | **Done** (2026-11-23, commit `6252abc`). "Hesabı sil" in the profile sheet; `delete_my_account` RPC and `delete-account` Edge Function, both deployed. Apple requires it for any app with sign-up (Guideline 5.1.1(v)). |
| Android release signing | **Done** (2026-11-23). Upload key `~/lunchly-upload.jks` (alias `upload`, outside the repo). `build.gradle.kts` signs with `android/key.properties` when it exists (see `key.properties.example`), otherwise with the debug key. The upload keystore itself still has to be created. |
| iOS privacy manifest (`PrivacyInfo.xcprivacy`) | **Done** (2026-11-23). `ios/Runner/PrivacyInfo.xcprivacy`, in the Runner target's resources. |
| Privacy policy URL | **Done** (2026-11-23). https://lunchlyapp.fyi/privacy (TR + EN), support at https://lunchlyapp.fyi/support. Linked on the sign-in screen and in the profile sheet. |
| iOS permission texts | Present (camera, photo library, location) in English and Turkish (`en.lproj`/`tr.lproj` `InfoPlist.strings`). |
| Android permissions | Internet, camera, notifications, coarse + fine location. |
| iOS push | **Done in code** (2026-11-23). APNs key uploaded to Firebase, App ID registered with Push; entitlements, background mode and FID flag in the app. Verified on the iOS simulator (sandbox APNs) on 2026-11-23; production APNs verified on 2026-11-24 with the first TestFlight build (`1.0.0+3`, internal testing). |
| Crash reporting | **Done in code** (2026-11-23). Firebase Crashlytics, release builds only (`lib/core/crash_reporting.dart`): crashes, uncaught errors, and errors the app shows as "something went wrong". Reports carry the Supabase user id. Android: Crashlytics Gradle plugin; iOS: "Upload Crashlytics Symbols" build phase (SPM path). Enabled in the Firebase console and test crashes checked on both platforms (2026-11-24). |

---

## 1. Before either store

- [x] **Account deletion in the app.** "Hesabı sil" row in the profile sheet with a hand-over step and type-to-confirm. Server side: `delete_my_account()` RPC (same rules as leaving a group; the last admin hands over first) and the `delete-account` Edge Function, which also removes photos and the auth user. Covered by `account_deletion_test.sql` and `app/test/account_deletion_test.dart`. Migration and function are deployed to production.
- [x] **Privacy policy** page on lunchlyapp.fyi (TR + EN): https://lunchlyapp.fyi/privacy, source `site/privacy.html`, deployed by the `lunchly-site` Worker on push to `main`. Linked in the app (sign-in email step, profile sheet). Covers: email (sign-in), display name and optional photo, votes and ratings, the group's office location, push tokens, menu screenshots sent to Google Gemini, Google Places lookups, Supabase hosting in Frankfurt (EU), in-app feedback (text, optional screenshot, name, group, app version, device) with a copy in Notion (USA), crash and error reports (Firebase Crashlytics, kept 90 days), how to delete the account.
- [x] **Support URL and email:** https://lunchlyapp.fyi/support, and support@lunchlyapp.fyi (Cloudflare Email Routing).
- [ ] Bump `version:` for every upload (for example `1.0.0+2`, `1.0.0+3`, …).
- [ ] **Release notes:** add an entry for the new build at the top of `app/assets/release_notes.json` (1–4 user-facing points, TR and EN; none for a bug-fix-only build). Claude can draft them from the commits since the last "Version …" commit. Reuse the text for TestFlight "What to Test" and the store's "What's New".
- [ ] **After the build is live** on a platform: a migration raising that platform's `latest_build` in `private.app_requirements` (shows the "new version" banner). Raise `min_build` only when a backend change breaks older builds, and only after the new build is live.
- [x] Run `flutter analyze` and `flutter test`, and do a final pass on a real phone (2026-11-24, iPhone via TestFlight: offline vote synced, splash/logo, account deletion, Crashlytics).

## 2. Apple: TestFlight

Account
- [x] Enrol in the **Apple Developer Program** ($99 a year), as an individual unless you want a company name on the store.
- [x] In **Certificates, Identifiers & Profiles**, register the App ID `com.boranozum.lunchly` with **Push Notifications** turned on (and **App Groups**, if the share extension needs one).

Push (unblocks iOS notifications)
- [x] Create an **APNs key (.p8)**, note its Key ID and your Team ID, and upload it in Firebase › Project settings › Cloud Messaging › Apple app configuration.
- [x] App side: add the Push Notifications and Background Modes (remote notifications) capabilities in Xcode, set the FCM installation-ID flag in Info.plist, remove the Android-only guard in `PushNotifications.init`, and register with platform `ios`.

Xcode project
- [x] Open `app/ios/Runner.xcworkspace`, then **Runner › Signing & Capabilities**: pick your team and keep automatic signing. (Team `33U43K6Q78`, set 2026-11-23.)
- [x] **Register at least one iPhone** with the team (done 2026-11-24: select the phone as the run destination before **Try Again**, or Xcode won't register it): connect any iPhone once and press **Try Again** in Signing. Without a registered device, automatic signing can't make the development profile and `flutter build ipa` fails at archive ("Your team has no devices"), checked 2026-11-23. Fallback without a device: manual Release signing with an Apple Distribution certificate and an App Store Connect profile.
- [x] Add `PrivacyInfo.xcprivacy` to Runner: declare the data collected (email, name, photo, user content such as votes, coarse location of the office, device ID for push), "not used for tracking", and the required-reason APIs the plugins use (UserDefaults through shared_preferences, file timestamps). Check that each plugin ships its own manifest.
- [x] Optional: Turkish permission texts through `tr.lproj/InfoPlist.strings`.
- [ ] Check that `NSAllowsLocalNetworking` stays acceptable. It only allows local-network HTTP, which Apple accepts, but you can limit it to Debug builds if you prefer.

App Store Connect
- [x] **My Apps › +** to create a new app: name "Lunchly", primary language Turkish, bundle ID `com.boranozum.lunchly`, SKU `lunchly`.
- [ ] Fill in **App Privacy** (the same data as the privacy manifest) and the privacy policy URL. Include **Crash Data** and **Other Diagnostic Data** (Crashlytics) and **Customer Support** (in-app feedback), all linked to the user, not used for tracking, purpose App Functionality.
- [x] **Local Apple Distribution certificate** (created 2026-11-24) (Xcode › Settings › Accounts › Manage Certificates › + › Apple Distribution). Without it, export uses Xcode's cloud-managed distribution signing, which writes the certificate name into the designated requirement with a decomposed "Ö" (O + U+0308) while the certificate has the precomposed one. App Store Connect then rejects every binary with 90035 "Invalid Signature" (seen 2026-11-24). Check before uploading: unzip the .ipa and run `codesign --verify --strict -vv Payload/Runner.app`; it must say "satisfies its Designated Requirement".
- [x] Build and upload (first build `1.0.0+3` uploaded 2026-11-24): `cd app && flutter build ipa --dart-define-from-file=config/prod.json --dart-define-from-file=config/maps.json`, then upload the `.ipa` with **Transporter** (or Xcode › Organizer).
- [x] **Export compliance:** the app uses only standard HTTPS. Answer "uses standard encryption only / exempt", or set `ITSAppUsesNonExemptEncryption = NO` in Info.plist to skip the question every time.
- [x] **TestFlight › Internal testing:** (developer's own iPhone, 2026-11-24; production push arrived) add up to 100 people who are members of your App Store Connect team. No review needed.
- [x] Or **External testing** (chosen; group "Ofis", build 1.0.0 (3) submitted for Beta App Review 2026-11-24 and approved the same day, build expires 2027-02-22; no testers added yet so no invites go out; share a public link when ready): invite by email or a public link. The first build needs a short Beta App Review, which needs the **review account** below.

### App Review account

App Review can't read our sign-in emails, so the review account signs in with a fixed 6-digit code: the app tries a wrong or expired emailed code once more as the account's password (`verify_email_code.dart`), and only this account has a known password.

- Email: `review@lunchlyapp.fyi` (Cloudflare Email Routing forwards it to the developer's inbox).
- Fixed code: in `~/lunchly-review-code.txt` on the developer's Mac. Never in the repo. Set with `update auth.users set encrypted_password = extensions.crypt('<code>', extensions.gen_salt('bf', 10)) where email = 'review@lunchlyapp.fyi'`.
- Demo group: "Demo Group" near Kızılay, Ankara, invite code `76HA5DMZTY`. The account is already a member and admin.
- To turn it off after review: set a new random password the same way.

Text for **TestFlight › Test Information › Beta App Review Information** (sign-in required: yes; user name `review@lunchlyapp.fyi`; password: the fixed code):

> Lunchly helps one office group decide lunch each workday: step 1 votes cafeteria vs. outside, step 2 picks the place by approval voting. Sign-in is by a 6-digit email code. For review, enter review@lunchlyapp.fyi, tap "Kod gönder" (Send code), then type the code given in the password field above; it works at any time. The account is already in "Demo Group" (Ankara). The daily poll opens at 10:30 and closes at 11:45 Turkey time (UTC+3), on weekdays. Places, menu, history and settings can be explored at any time. The app's default language follows the device (Turkish or English).

## 3. Google Play: internal testing

First release `1.0.0+1` published to internal testing on 2026-11-23. `1.0.0+3` (in-app feedback, Crashlytics) built for internal testing the same day; the next upload needs `1.0.0+4` or higher.

Account
- [x] Create a **Google Play Console** developer account ($25 once). New personal accounts must run a closed test with at least 12 testers for 14 days before a production release. Internal testing has no such rule.

Signing
- [x] Create an upload key: `keytool -genkey -v -keystore ~/lunchly-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`. Keep it **out of the repo** and back it up.
- [x] Add `app/android/key.properties` (copy `key.properties.example`) (git-ignored) pointing at it, and the `release` signing config in `android/app/build.gradle.kts` already reads it.
- [x] Turn on **Play App Signing** when you create the app (Google keeps the app signing key).

Build and upload
- [x] `cd app && flutter build appbundle --dart-define-from-file=config/prod.json --dart-define-from-file=config/maps.json`
- [x] In Play Console, **Create app**: name "Lunchly", default language Turkish, app (not a game), free.
- [ ] (Not needed for internal testing, per Play Console on 2026-11-24; required before closed/production.) Complete **App content**: privacy policy URL, **Data safety** (the same data as Apple's; under *App info and performance*: **Crash logs** and **Diagnostics** from Crashlytics; under *App activity*: **Other user-generated content** for the in-app feedback), ads: none, target audience: 18+ (it's a workplace app), and **app access** with the same review sign-in instructions as Apple.
- [x] **Testing › Internal testing:** create an email list of the office group, upload the `.aab`, and share the opt-in link.
- [ ] If you use Google Sign-In or Maps keys restricted by SHA-1, add the **Play app signing SHA-1** to those keys (Google Cloud console). The places/geo keys are called server-side, so this probably isn't needed; check the CARTO tiles key in `config/maps.json`.

## 4. Trial week

- [ ] Create the real group, add the places, and share the invite code.
- [ ] Ask everyone to allow notifications.
- [ ] Watch the first few 10:30 polls: did pushes arrive, did the poll close at 11:45, did the result notification go out?
- [ ] Collect feedback in one place (a group chat thread is fine) and triage it daily.
