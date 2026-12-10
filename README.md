# Cyber Potter (Flutter app)

A Flutter build of the **Cyber Potter MVP**: a student-led, expert-backed cyber-safety companion for India. It is built from the product brief in [`data/`](data/). The app runs fully on the device with seeded launch content, so you can try every MVP journey without a backend.

## Run it

1. **Install Flutter (stable).** Your PATH already expects it at `C:\src\flutter\bin`:
   ```powershell
   git clone https://github.com/flutter/flutter.git -b stable C:\src\flutter
   flutter doctor
   ```
2. **Generate the platform folders** (Android, iOS, web). This only adds missing files. It does not overwrite `lib/` or `test/`:
   ```powershell
   cd C:\Users\livan\cyberpotter
   flutter create --org in.cyberpotter --project-name cyber_potter --platforms android,ios,web .
   ```
3. **Fetch packages, test and run:**
   ```powershell
   flutter pub get
   flutter test
   flutter run            # or: flutter run -d chrome
   ```

**Android release builds:** fonts come from Google Fonts at runtime. Add
`<uses-permission android:name="android.permission.INTERNET"/>` to `android/app/src/main/AndroidManifest.xml`, or bundle Manrope and Inter as assets.

## What's in the MVP

| Brief feature | Where |
|---|---|
| Splash, 3-slide onboarding (skippable) | `screens/splash_screen.dart`, `onboarding_screen.dart` |
| Registration: name + mobile + OTP (all required), guest mode | `screens/auth_screens.dart`, `services/auth_service.dart` |
| Setup: language, user type, **institute (required)**, age band, notification frequency | `screens/setup_screen.dart` |
| Institute picker: category (School, College, Coaching, Workplace) then suggestions from Google Places, or save what you typed | `widgets/institute_picker.dart`, `services/institute_search.dart` |
| Personalised home: urgent alert, "What do you need help with?", tips, Cyber Shorts, topics, For you, Learn something new | `screens/home_screen.dart` |
| Information hub, 12 safety topics, scam alerts list | `screens/info_screens.dart` |
| Alert / tip / article / guide detail, login wall on deep dives, language fallback, share | `screens/content_detail_screen.dart` |
| Cyber Shorts (captioned, auto-advancing) | `screens/short_player_screen.dart` |
| Search in everyday words (typos and synonyms) | `screens/search_screen.dart`, `services/search_service.dart` |
| Scripted chatbot on verified flows, with escalation | `screens/chatbot_screen.dart`, `services/chatbot_service.dart` |
| "What do I do now?" action guides (9 situations) | `screens/help_screens.dart`, `data/seed_content.dart` |
| Reporting guide (category → evidence checklist → official channel) | `screens/help_screens.dart` |
| Call / Help tab with official helplines (1930, cybercrime.gov.in, 112, 1098, 181, Chakshu, Tele-MANAS) | `screens/help_screens.dart`, `data/helplines.dart` |
| Ask an Expert (registered only), confirmation, My Requests | `screens/expert_screens.dart` |
| Avatar profile (no photos), settings, account deletion | `screens/profile_screens.dart` |
| Senior Safety Mode, adjustable text size (guests too) | `state/app_state.dart`, `theme/app_theme.dart` |
| About Cyber Potter | `screens/profile_screens.dart` |
| Admin CMS demo: publish / schedule / withdraw / target, live in the app | `screens/admin_screens.dart` (About → "Staff: admin panel (demo)") |

**Design system:** Warm Canvas / Soft Paper / Pebble / Graphite Ink / Potter Navy / Quiet Blue / Logo Spark, Manrope + Inter, 18px cards, 8px spacing (`lib/theme/`).

**Targeting, built in from day 1:** every `ContentItem` carries an `Audience` (user types + age bands, or an explicit "All users") and per-language text with English fallback. Guests see only "All users" content. Content with an empty audience is never shown. Drafts are never public, scheduled items go live on their own, and withdrawn items disappear from open screens.

**Privacy:** registration asks for a name, a mobile number (stored masked) and an institute. No email, photo or date of birth is collected. Under-18s confirm a parent or guardian knows they use the app.

## Connect to the server

Start the server (see `backend/README.md`): `cd backend`, `npm install`, `npm run dev`.
Then run the app with the server address:

| Where | Command |
|---|---|
| Browser / Antigravity side panel | `flutter run -d web-server --web-port 8765 --dart-define=API_BASE_URL=http://localhost:3000` |
| Android phone on the same Wi-Fi | `flutter run --dart-define=API_BASE_URL=http://<this PC's Wi-Fi IP>:3000` |
| Android phone on USB | `adb reverse tcp:3000 tcp:3000`, then `flutter run --dart-define=API_BASE_URL=http://localhost:3000` |

With `API_BASE_URL` set, sign-in, institute suggestions and the profile use the server
(`ApiOtpGateway`, `ApiInstituteSearch`, `BackendSync`). Tokens are kept in secure storage.
Without it, the app runs on the demo stand-ins, fully offline. Debug builds allow plain
`http` to the test server; release builds need `https`.

## Demo stand-ins to replace before launch

| Demo piece | Production replacement |
|---|---|
| `LocalContentRepository` (in-memory seed) | An API-backed `ContentRepository` with live updates (WebSocket or push) and an offline cache |
| `AuthService` generates OTPs on the device and shows the code on screen | Server-side OTP with a DLT-registered SMS provider. The same rules (expiry, attempt caps, rate limits) are enforced there |
| Expert requests saved on the device | Expert request queue API |
| `DemoInstituteSearch` (sample list of Indian institutes) | `GET /v1/institutes/suggest` on our server, which proxies Google Places Autocomplete (New), India only, with session tokens and a cache |
| In-app admin demo | The separate web admin panel (PWA) with staff login, 2-step verification, roles and an audit log |
| Notification preference saved only | Firebase Cloud Messaging, with deep links into the exact alert |
| Hindi translations for a few items only | Full English and Hindi launch content, approved by the expert reviewer |

All seed guidance in `lib/data/seed_content.dart` must be signed off by Cyber Potter's cybersecurity reviewer before public launch.
