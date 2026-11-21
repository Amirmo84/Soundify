# Soundify — Online Music Streaming App

A Flutter (Android) music streaming app built for the Mobile Programming midterm.
It talks to the course API at `https://soundify.easyfound.ir/api/v1`
(docs: `https://soundify.easyfound.ir/docs`).

The UI is **Persian, right-to-left**, with **light and dark** themes.

> **Status:** complete — authentication & security, navigation, catalog &
> search, favorites, playlists and the **audio player with background
> playback**. Release APK: `app-arm64-v8a-release.apk` (see
> [Release build](#release-build)); links to the repo, APK and demo video are
> in [`LINKS.txt`](LINKS.txt).

---

## Contents

1. [Running the project](#1-running-the-project)
2. [Features](#2-features)
3. [Architecture](#3-architecture)
4. [Server API notes (observed behaviour)](#4-server-api-notes-observed-behaviour)
5. [Tests](#5-tests)
6. [Libraries](#6-libraries)
7. [Project structure](#7-project-structure)

---

## 1. Running the project

### Requirements

| Tool | Version |
|---|---|
| Flutter | 3.47.5 (stable), Dart 3.13 |
| Android | minSdk 24 (Android 7.0), compileSdk 36 |
| JDK | 17 (Android Studio's bundled JBR works) |
| CMake | any recent one on `PATH` (e.g. `brew install cmake ninja`) — see below |

### Run

```bash
flutter pub get
flutter run                      # debug, on a connected device
flutter test                     # unit + widget tests
```

### Release build

```bash
flutter build apk --release --split-per-abi --target-platform android-arm64
# → build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

- **R8** code shrinking is on for release; **resource shrinking is off** on
  purpose: the notification icon and `audio_service`'s play/pause/next/
  previous button icons are looked up by name from Dart, so the shrinker
  can't see they're used and deletes them (the notification then has no
  icon or no buttons).
- **Signing:** `android/key.properties` (gitignored) points at the release
  keystore `android/app/soundify-release.jks` (also gitignored):
  ```properties
  storePassword=…
  keyPassword=…
  keyAlias=soundify
  storeFile=soundify-release.jks
  ```
  Without that file (e.g. a fresh clone) the release build is signed with the
  debug keys, so it still builds and installs.
- An APK signed with a different key can't replace an installed one —
  uninstall the debug build first (`adb uninstall ir.soundify.soundify`).

### If pub.dev / Google Maven are blocked (e.g. from Iran)

The project is set up to build from mirrors:

- **Dart packages** — use the Flutter China mirror:
  ```bash
  export PUB_HOSTED_URL=https://pub.flutter-io.cn
  export FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn
  ```
- **Gradle / Maven** — `android/settings.gradle.kts` and
  `android/build.gradle.kts` put the Aliyun mirrors in front of `google()` /
  `mavenCentral()`; nothing to do.
- **Android SDK platform** — plugins that pin an old `compileSdk`
  (e.g. `safe_device` → 34) are raised to 36 automatically, so only an
  installed platform is needed.
- **CMake** — the `jni` plugin wants the SDK's CMake 3.22.1. If it can't be
  downloaded, set your own version in `~/.gradle/gradle.properties`
  (not `local.properties`, which Flutter rewrites):
  ```properties
  local.cmakeVersion=4.2.3
  ```

---

## 2. Features

### 2.1 Sign-up & login

- **Login** with email + password; **sign-up** with display name (optional),
  username, email, password and password confirmation.
- Client-side validation before anything is sent:
  valid email, username 3–30 Latin letters/digits/`.`/`_`, password ≥ 8
  characters with at least one letter and one digit, matching confirmation.
- Latin inputs (email, username, password) are typed left-to-right inside the
  RTL layout.
- Server errors are shown as Persian messages (wrong password, email already
  registered, no connection, timeout, server error…).
- **Email verification:** the server creates accounts *unverified* and
  emails a code. After sign-up the app goes straight to a "تأیید ایمیل"
  screen; a correct code verifies the email and signs the user in
  automatically (the sign-up password is kept in memory for that screen only).
- Logging into an unverified account offers **"ارسال کد تأیید"** so the user
  can finish verification later.

### 2.2 One-time code (OTP)

- "ورود با کد یک‌بار مصرف" on the login screen: enter email → code is emailed
  → enter code.
- **Resend countdown** ("ارسال مجدد کد تا 0:42") using the server's
  `resend_after`; resend is only possible when it reaches 0.
- The code field accepts **Persian / Arabic digits** (۱۲۳ → 123), and supports
  Android one-time-code autofill.
- Back from the code step returns to the email step; the email can be edited.
- See [§4](#4-server-api-notes-observed-behaviour): the server's verify
  endpoint returns no tokens, so after verifying the user logs in with their
  password (email pre-filled). If the server starts returning tokens there,
  the app signs in directly — no code change needed.

### 2.3 Forgot password (two steps)

1. Enter email → a reset code is emailed.
2. Enter the code + new password + confirmation → password is changed and the
   user is **signed in with the new password** automatically.

Same resend countdown, digit handling and back behaviour as OTP (both flows
share one implementation, see `email_code_flow.dart`).

### 2.4 Session management

- **Secure token storage:** access & refresh tokens are stored only with
  `flutter_secure_storage` (AES, key kept in the Android Keystore).
  **Nothing token-related is written to SharedPreferences** — it only holds the
  non-secret "biometric on/off" flag.
- **Automatic token renewal** (`AuthInterceptor`):
  - attaches `Authorization: Bearer <access>` to every request (except
    `/auth/*`);
  - on **401**, calls `/auth/token/refresh/` with the refresh token, saves the
    new tokens and **retries the original request** — the user notices nothing;
  - if several requests fail at once, **only one refresh** is made; the others
    wait and reuse the new token;
  - the user is logged out **only** if the refresh token itself is rejected.
- **Logout** signs out on the phone immediately and, in the background,
  calls `POST /auth/logout/` so the server blacklists the refresh token
  (logging out never waits on the network).
  - Verified on the real server:
    `401 GET /users/me/ → 200 POST /auth/token/refresh/ → 200 GET /users/me/`.
- **Session restore:** on start the app reads the saved tokens and loads the
  profile; being offline at startup does **not** log the user out.

### 2.5 Biometric login

- A **"ورود با اثر انگشت"** switch (fingerprint / face). Turning it on requires
  a successful scan first; it's disabled with an explanation if the phone has
  no sensor or nothing enrolled.
- On the next app start with a saved session, a **lock screen** prompts
  automatically. Cancel → stays locked (no error); "ورود با رمز عبور" → logs out.
- A fresh login never shows the lock; logging out / session expiry turns
  biometrics off so it never carries over to another account.
- The system prompt is in Persian; device PIN is not accepted as a fallback.

### 2.6 Device security check

Checks run once per launch (`safe_device`) and are shown to the user:

| Check | Severity |
|---|---|
| Rooted device | 🔴 not secure |
| Emulator | 🔴 not secure |
| Developer options | 🟠 warning |
| USB debugging | 🟠 warning |
| Installed on external storage | 🟠 warning |

- A **status card** shows the verdict and each check
  (شناسایی نشد / شناسایی شد / نامشخص).
- A **red banner** appears on the login and profile screens only on
  a rooted device or emulator.
- A check that fails to run shows "نامشخص" and never raises a false alarm.

### 2.7 UI foundation

- **Persian RTL** for the whole app via the `fa_IR` locale (rows, icons, back
  arrows, text fields all mirror automatically).
- **Vazirmatn** font bundled in the app (no runtime download).
- **App icon** from `assets/logo`: an adaptive icon (logo gradient + white
  glyph, fits every launcher mask shape), a monochrome layer for Android 13+
  themed icons, and the full logo for older Android. To regenerate:
  `python3 tool/make_launcher_layers.py assets/logo assets/logo/launcher`
  then `dart run flutter_launcher_icons`.
- **Material 3 light & dark themes** (violet brand colour, near-black dark
  surfaces); follows the system setting.
- **Theme:** system / light / dark, chosen on the profile screen and
  remembered across app starts.
- Bottom messages come in three types, each with its own colour and icon
  (`showAppMessage`): **success** (green ✓), **error** (red ⚠), **info**
  (blue ⓘ).

### 2.8 Navigation, splash & onboarding

- **Native launch screen** (dark background + logo, including the Android 12+
  system splash) instead of a white flash, followed by a **Flutter splash**
  with the logo while the saved session is restored. Same background, so the
  hand-over is seamless.
- **Onboarding:** a 4-slide intro (welcome, search, playlists, background
  playback) with page dots, "بعدی", "رد شدن" and "شروع کنید". Shown **only on
  the first launch after install** — finishing or skipping saves a flag.
- **One redirect rule decides where the user is** (`appRedirect`):
  first launch → onboarding · session loading → splash · signed out → login
  (register / OTP / forgot password allowed) · saved session + biometrics →
  lock · otherwise → the app. Logging in, out, or a session expiring moves
  the user automatically.
- **Bottom tabs:** خانه، جست‌وجو، کتابخانه (پلی‌لیست‌ها / علاقه‌مندی‌ها)،
  پروفایل. Each tab keeps its own page and scroll position; tapping the
  current tab returns it to its first page.
- **Profile:** user card (name, @username, email; pull down to refresh),
  theme mode, biometric switch, device security status, logout with a
  confirmation dialog.

### 2.9 Catalog & search

- **Home (خانه):** greeting · **منتخب‌ها** carousel (featured tracks, large
  covers) · **خواننده‌ها** chips — the catalog has no genre field, so the
  "categories" are the most frequent artists; a chip opens that artist's
  page · **همه آهنگ‌ها** with the total count and **infinite scroll** (30 per
  page, the next page is fetched before reaching the end).
- **Search (جست‌وجو):** live search by **track title or artist**. Requests go
  out **400 ms after typing stops** (debounce); fewer than 2 characters
  doesn't search; changing the text **cancels** the previous request; the
  keyboard's search key searches immediately. Shows the number of results.
- **Each track row:** cover, title, artist · album, duration — numbers are
  shown in **Persian digits** (۳:۵۸, ۴۰ آهنگ).
- **Network states everywhere:** loading skeleton, empty view
  ("نتیجه‌ای یافت نشد"), error view with **تلاش مجدد**, a retry footer if a
  later page fails (loaded tracks stay), and **pull-to-refresh**.
- **Covers** are cached on disk; if they can't load (Google's image servers
  may be blocked), a gradient placeholder is shown instead.

### 2.10 Favorites

- **♡ on every track row** (home, artist page, search, favorites). Liking /
  unliking is **optimistic**: the heart flips instantly and the server is
  updated right away (`POST /favorites/` · `DELETE /favorites/:id/`); if the
  request fails, it flips back and an error is shown. Double taps while a
  request is running are ignored; "already liked" (409) / "already removed"
  (404) count as success.
- **Library → علاقه‌مندی‌ها:** the liked tracks, newest first, with a count,
  pull-to-refresh, empty / error views. Unliking there removes the row and
  offers **بازگرداندن** (undo).
- Favorites load when the user signs in and are cleared on sign-out.

### 2.11 Playlists (CRUD)

- **Library → پلی‌لیست‌ها:** the user's playlists (cover = first track's
  cover, name, track count · description), **پلی‌لیست جدید** (name required,
  description optional), and per playlist **ویرایش** (name/description,
  `PATCH`) and **حذف** (with confirmation). Empty / error / loading views
  and pull-to-refresh.
- **Playlist page:** header with cover, name, description, count and
  **پخش همه**; its tracks — remove one by **swiping** or from its ⋮ menu;
  edit / delete from the app bar.
- **Add a track from anywhere:** the ⋮ next to every track's ♡ →
  **افزودن به پلی‌لیست** → pick a playlist (or create one right there).
  Adding a track that's already there says so instead of failing.
- Edits, deletes and track removals show instantly and are rolled back with
  an error message if the server refuses.

### 2.12 Audio player & background playback

- **Streaming** with `just_audio` from each track's `stream_url`; the server
  answers byte-range requests with **HTTP 206 Partial Content**, so playback
  starts quickly and seeking doesn't download the whole file.
- **Tapping any track** (home, artist, search, favorites, playlist, "پخش همه")
  plays it with the rest of that list as the queue; the **next track starts
  automatically** when one ends. A track that fails to load is skipped with
  an error message.
- **Mini player** above the tabs on every page (cover, title, artist,
  play/pause, next, progress line); the playing track is highlighted in
  lists.
- **Full-screen player** (tap the mini player; close with ⌄, back, or by
  **swiping down**): large cover, ♡, add to playlist, **seek bar** with
  buffered part and elapsed / total time (Persian digits), previous ·
  play/pause · next, shuffle, repeat (off / all / one) and an **equalizer**
  (Android's built-in effect: on/off + per-band gain).
- **Volume slider** in the full player: controls the phone's **media
  volume** (the one the hardware buttons change) and follows the buttons /
  system panel live; the speaker icon mutes and restores. Done with a small
  `MethodChannel` + `EventChannel` in `MainActivity.kt` (a `ContentObserver`
  reports every volume change).
- **Background playback** (`just_audio_background`): keeps playing with the
  screen off or the app in the background; an **audio session** for music
  pauses for calls and when headphones are unplugged.
- **Media notification & lock screen:** cover, title, artist and album with
  play/pause, next and previous; a white status-bar icon of the logo, tinted
  violet. On Android 13+ the app asks for the **notification permission**
  once, at the first playback (via a small channel in `MainActivity.kt`).
- Media controls and the seek bar keep a left-to-right layout in the RTL app
  (Material's bidirectionality guidance for media).
- Logging out stops playback.

### 2.13 Developer aids (debug builds only)

- One-line request log: `[dio] 200 POST /auth/login/ (312 ms)` —
  never logs headers or bodies (no tokens/passwords in logs).
- "آزمایش تمدید توکن" card on the profile screen: corrupts the
  access token so the automatic refresh can be watched on a real device.

---

## 3. Architecture

**State management: Riverpod 3.** Layers depend only downward:

```
features/*  (screens + controllers)     ← UI and screen state
   │  ref.watch / ref.read
data/repositories  (AuthRepository)     ← one method per API endpoint
   │
core/network  (Dio + interceptors)      ← HTTP, tokens, errors, logging
core/storage, core/security             ← secure storage, prefs, biometrics, device checks
```

| Piece | Role |
|---|---|
| `dioProvider` | The single configured Dio client (base URL, timeouts, JSON, logging, `AuthInterceptor`). |
| `ApiException` | The only error type the UI sees; turns server errors `{error:{code,message}}`, timeouts and connection errors into Persian messages. |
| `AuthRepository` | register, login, OTP request/verify, password reset request/confirm, `/users/me/`. |
| `TracksRepository` | `/tracks/featured/`, `/tracks/` (page, `q` search, `artist`), with request cancellation. |
| `trackListProvider(TrackQuery)` | One paged list per query (all / search / artist): infinite scroll, refresh, load-more errors; auto-disposed, cancelling its request. |
| `searchQueryProvider` | The debounced search text. |
| `favoritesProvider`, `isFavoriteProvider(track)` | The user's liked tracks (reloaded on sign-in/out) and per-track liked state; optimistic `toggle` with rollback. |
| `playlistsProvider`, `playlistDetailProvider(id)` | The user's playlists (create / edit / delete / add track) and one playlist with its tracks (remove track); instant changes with rollback, kept in sync with each other. |
| `PlayerEngine` / `AudioPlayerEngine` | Wraps `just_audio` + `just_audio_background` (queue, 206 streaming, media items for the notification, equalizer); a fake in tests. |
| `playerControllerProvider`, `playerPositionProvider` | What's playing (queue, index, playing/buffering, shuffle, repeat) and the seek-bar position; `playQueue`, next/previous, seek. |
| `authControllerProvider` | App-wide session state (`signedIn(user)` / `signedOut`); login, OTP verify, reset, register, logout, session restore. |
| `EmailCodeController` | Shared base for "email a code → countdown → submit" flows; `OtpController` and `PasswordResetController` extend it. |
| `biometricEnabledProvider`, `appLockProvider` | Biometric setting and startup lock. |
| `deviceSecurityProvider` | Cached device security report. |
| `routerProvider`, `appRedirect` | go_router configuration; the redirect picks splash / onboarding / login / lock / app from `authControllerProvider`, `appLockProvider` and `onboardingSeenProvider`, and re-runs whenever they change. |
| `onboardingSeenProvider`, `themeModeProvider` | First-launch flag and theme choice, saved in SharedPreferences. |

Screens keep only local UI state (form fields, loading spinners); all logic
lives in controllers so it can be unit-tested without widgets.

---

## 4. Server API notes (observed behaviour)

The server's full OpenAPI description (v1.1.0) is at
`https://soundify.easyfound.ir/docs` (raw: `/schema`). The app follows it;
the formats below were also checked on a real device.

| Endpoint | Request | Response |
|---|---|---|
| `POST /auth/register/` | `email, username, password (≥8), display_name?` | `{message, user_id, verification_required}` — **no tokens**; a code is emailed |
| `POST /auth/login/` | `email, password` | `{access, refresh, user:{id, username, email, display_name, avatar_url}}`; **403** while the email is unverified |
| `POST /auth/otp/request/` | `email` | `{message, expires_in, resend_after}` |
| `POST /auth/otp/verify/` | `email, code` | `{message, verified}` — **no tokens** (see below) |
| `POST /auth/password/reset/request/` | `email` | code emailed |
| `POST /auth/password/reset/confirm/` | `email, code, new_password` | `{message, success}` |
| `POST /auth/token/refresh/` | `refresh` | `{access, refresh}` — the refresh token is rotated |
| `POST /auth/logout/` | Bearer token + `refresh` | blacklists the refresh token |
| `GET /users/me/` | Bearer token | user object |
| `GET /favorites/` | Bearer token | `{count, next, previous, results: [track…]}` (tracks without `is_favorite`) |
| `POST /favorites/` | `track_id` | 201 (409 if already liked) |
| `DELETE /favorites/:trackId/` | Bearer token | 204 |
| `GET /playlists/` | Bearer token | `{count, next, previous, results: [Playlist]}`; Playlist = `{id, name, description, is_public, track_count, created_at, updated_at}` |
| `GET /playlists/:id/` | Bearer token | Playlist + `tracks: [track + position]` |
| `POST /playlists/` · `PATCH /playlists/:id/` · `DELETE /playlists/:id/` | `name, description, is_public` | Playlist / Playlist / — |
| `POST /playlists/:id/tracks/` · `DELETE /playlists/:id/tracks/:trackId/` | `track_id` | `{message, playlist_id, track_id, position}` (409 if already there) / — |

- All paths end with a trailing `/`.
- Lists use `{count, next, previous, results}`; errors use
  `{error: {code, message, details}}`.

**Note on OTP:** the exam's API table describes `/auth/otp/verify/` as
"تأیید کد و دریافت توکن" (verify code and receive token), but the server's own
documentation defines it as **account verification** ("Account verified
successfully") returning `{message, verified}` without tokens. So a code
alone can't sign a user in: after sign-up the app verifies the code and signs
in with the password just entered; from the login screen it verifies the
code and then asks for the password (email pre-filled). If the endpoint ever
returns `access`/`refresh`, the app signs in directly — no code change
needed.

---

## 5. Tests

`flutter test` — **199 tests**, no network or device needed (fake server,
in-memory storage, fake biometric sensor and fake security checker in
`test/helpers/fakes.dart`).

| File | Covers |
|---|---|
| `auth_interceptor_test.dart` | token attached; 401 → refresh → retry; one refresh for simultaneous 401s; failed refresh logs out; retried 401 doesn't hang |
| `auth_unit_test.dart` | parsing of the real server responses; login uses the user from the response; validators |
| `auth_requests_test.dart` | documented request bodies (reset confirm, logout + token); logout signs out locally even offline |
| `register_flow_test.dart` | sign-up → verification screen → signed in; unverified login offers a code |
| `otp_controller_test.dart`, `otp_screen_test.dart` | countdown, resend rules, Persian digits, wrong code, full OTP screen flow |
| `password_reset_test.dart` | reset endpoint, new password works / old doesn't, wrong code, full screen flow |
| `biometric_test.dart` | enabling needs a scan, startup lock, cancel/retry, "use password", no lock after fresh login |
| `device_security_test.dart` | verdict rules, banner for root/emulator only, status card rows |
| `widget_test.dart` | app starts in Persian RTL; login form validation |
| `router_test.dart` | every redirect rule; onboarding only on first launch (finish / skip); tabs; logout → login; theme saved |
| `tracks_repository_test.dart` | track parsing, query parameters, last page, errors, cancellation, Persian digits/durations |
| `catalog_state_test.dart` | paging to the end, no duplicates, load-more error + retry, refresh, stale pages dropped, search debounce + cancellation, artist ranking |
| `catalog_widgets_test.dart` | track row, cover placeholder, empty / error / loading views, load-more footer |
| `catalog_screens_test.dart` | home sections, infinite scroll, error → retry, artist page, search (debounce, short input, no results, clear) |
| `favorites_test.dart` | real list response parsing, 409 & 404 as success, optimistic like/unlike, rollback on error, double tap, ♡ on home → favorites tab, undo |
| `playlists_test.dart` | playlist parsing, every CRUD request (method, path, body; 409 on add), instant edit/delete/remove with rollback, create via dialog, add from Home's ⋮, swipe-remove, rename, delete |
| `player_controller_test.dart` | queue playback, no reload of the current track, auto-advance, play/pause, next/previous (3 s rule), shuffle, repeat (one replays the ending track but ⏭/⏮ still change track; all wraps; off stops at the end), load failure, logout stops, notification info |
| `mini_player_test.dart` | shown while playing, controls, progress, across tabs, playing-track highlight, error messages |
| `player_screen_test.dart` | opens with the current track, seek bar (Persian times, buffered, seek on release), controls, shuffle/repeat, like, equalizer sheet, close, swipe down to close, volume (drag, hardware buttons, mute/restore) |
| `notification_permission_test.dart` | asks once at the first playback, not when already granted |
| `app_message_test.dart` | success / error / info message colours and icons, light & dark |

---

## 6. Libraries

| Package | Used for |
|---|---|
| `flutter_riverpod` | State management |
| `dio` | HTTP client, interceptors |
| `flutter_secure_storage` | Encrypted token storage |
| `shared_preferences` | Non-secret settings (biometric flag) |
| `local_auth`, `local_auth_android` | Fingerprint / face login |
| `safe_device` | Root / emulator / developer-mode detection |
| `flutter_localizations`, `intl` | Persian locale, RTL |
| `go_router` | Routing, redirects, bottom-tab shell |
| `just_audio`, `just_audio_background`, `audio_session` | Streaming playback, background audio, media notification *(Step 8)* |
| `cached_network_image` | Album covers *(Step 6)* |
| `smooth_page_indicator` | Onboarding page dots |
| `fake_async` *(dev)* | Testing countdown timers |
| `flutter_launcher_icons` *(dev)* | Generates the Android app icon |
| `flutter_native_splash` *(dev)* | Generates the native launch screen |

Font: [Vazirmatn](https://github.com/rastikerdar/vazirmatn) (SIL OFL 1.1,
`assets/fonts/OFL.txt`).

---

## 7. Project structure

```
lib/
  main.dart                     app start: SharedPreferences, ProviderScope
  app.dart                      MaterialApp: themes, fa_IR locale (RTL)
  core/
    config.dart                 base URL, timeouts
    router/                     go_router routes + redirect rule
    network/                    Dio client, AuthInterceptor, ApiException, logger
    storage/                    secure token storage, SharedPreferences
    security/                   biometric service, device security checks
    theme/                      colours, light/dark themes, theme mode
    utils/                      countdown timer, Persian digits & durations
    platform/                   notification permission (Android 13+), media volume
  data/
    models/                     Track, Playlist, Paged, AuthTokens, User, auth results
    repositories/               Auth, Tracks, Favorites, Playlists repositories
  features/
    auth/                       login, register, OTP, forgot password,
                                biometric lock, controllers, validators, widgets
    onboarding/, splash/        first-launch slider, splash screen
    shell/                      bottom-tab frame
    home/                       home tab, featured / artist sections, artist page
    search/                     search tab + debounced query
    tracks/                     paged track list (state + widget), track tap, ♡ + ⋮
    player/                     engine (just_audio), controller, mini player,
                                full player, equalizer
    favorites/                  favorites state, ♡ button, favorites tab
    playlists/                  playlists state, tab, playlist page, dialogs,
                                add-to-playlist sheet, track ⋮ menu
    library/                    library tab (playlists + favorites)
    profile/                    profile & settings
    dev/                        debug-only token-refresh check
  shared/widgets/               logo, cover image, track row, loading/empty/error
                                views, bottom messages, device security widgets
test/                           unit + widget tests, helpers/fakes.dart
android/                        manifest (permissions, audio service), Gradle mirrors
```
