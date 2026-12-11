# FootGuard 360 AI: Flutter app

One Flutter app with two sides: the patient app (phone layout, English / हिंदी / मराठी) and the doctor portal (wide layout: patients by risk, alerts, call list, appointments, ML lab, demo controls). Concept demo, simulated data, not a medical device.

## Run

The backend must be running on `http://localhost:8000` first (see `backend/`).

Development (hot reload):

```powershell
cd apps/footguard_app
flutter run -d chrome
```

Release build, served as static files:

```powershell
cd apps/footguard_app
flutter build web --release
python -m http.server 5180 --directory build/web
```

Then open http://localhost:5180. Pick a demo patient (for example Ramesh Patil) or a care-team account (Dr. Priya Sharma) on the first screen. Use a wide window for the doctor portal.

To point at another backend: `flutter build web --dart-define=API_BASE=http://<host>:8000`.

## Themes

Dark (default, `#191919`) and light (bone) themes follow the website's "Patient Tap" style: solid cobalt / red / green / plum cards, pill buttons, Anton headings, Newsreader card titles, Geist body and Geist Mono labels (all bundled in `assets/fonts`, with Noto Sans Devanagari for Hindi and Marathi). Tokens live in `lib/theme/tokens.dart` and `lib/theme/app_theme.dart`. The sun/moon toggle is on the welcome screen, the patient header and the doctor sidebar; the choice is saved. Animations are skipped when the OS asks for reduced motion.

## Languages

English, हिंदी and मराठी, chosen with the language picker (same places as the theme toggle; saved on the device). Strings are in `shared/i18n/{en,hi,mr}.json`; run `dart run tool/sync_i18n.dart` to copy them into `assets/i18n`. The backend only accepts `en` / `hi`, so Marathi is kept on the device and API calls use Hindi for server-written text (the profile is not updated with `mr`). Text that exists only in English or Hindi falls back mr, then hi, then en. Voice read-aloud uses `mr-IN` when the browser has it, otherwise `hi-IN`. The Hindi and Marathi drafts should get a native-speaker review.
