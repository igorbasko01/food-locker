# Web end-to-end tests

Playwright smoke tests that drive the FoodLocker web build in headless Chromium:
the app loads, tabs navigate, a weight and a bite can be logged and survive a
reload, the offline service worker registers, and nothing logs an error; and
the Weight tab's "Max lost" tile tracks the all-time high (`max_lost.spec.js`).

CI runs them on every PR to `main` (`.github/workflows/e2e_web.yml`).

## Run locally

From the repository root:

```sh
flutter pub get
flutter build web --base-href=/ --no-web-resources-cdn
dart run tool/generate_service_worker.dart

cd e2e
npm ci
npx playwright install chromium   # once, if no matching browser is installed
npx playwright test
```

The config serves `../build/web` with `python3 -m http.server` on
`127.0.0.1:8765`. Environment overrides:

- `E2E_PORT` — port for the built-in server (default `8765`).
- `E2E_BASE_URL` — test an already running server instead; no server is started.
- `E2E_CHROMIUM_PATH` — launch this Chromium binary instead of Playwright's own.

On failure, traces and screenshots land in `test-results/`; open a trace with
`npx playwright show-trace <path>/trace.zip`.

## Notes on driving Flutter web

- Flutter draws to a canvas. Role and text locators work only after the hidden
  `flt-semantics-placeholder` is clicked (`enableSemantics` in `tests/helpers.js`).
- Type into text fields by clicking the textbox and using `page.keyboard.type`;
  `fill` and `focus` don't reach Flutter.
- Headless Chromium denies the Screen Wake Lock API the bite counter requests, so
  the tests stub `navigator.wakeLock.request`.
- `addWeight` in `tests/helpers.js` logs a weigh-in, optionally on another day:
  it opens the date picker, switches to input mode and types `m/d/yyyy`, so a
  spec that passes a date runs under `test.use({ locale: 'en-US' })`.
- A `StatTile` is one semantics node labelled `<label>: <value>[, <sub-line>]`;
  `statTile(page, label)` returns that text.
