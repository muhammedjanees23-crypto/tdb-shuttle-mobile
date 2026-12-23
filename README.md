# TDB Pilgrim Shuttle

Flutter assessment for Travancore Devaswom Board. P1 lets a pilgrim browse departures by route and IST service date, then reserve seats in a simulated service. All schedules are illustrative. Use synthetic passenger details. No travel ticket is issued.

## Run

Use Flutter stable 3.38.3 with Dart 3.10.1 (the development SDK), an Android SDK and a connected device or emulator. From the repository root run:

```sh
flutter pub get
flutter run
```

Android is the primary target. Native iOS builds require macOS and Xcode.

## Try the booking flow

1. Choose Nilakkal to Pamba and tomorrow's date. The 8:30 AM IST departure starts with 10 seats in a fresh session.
2. Tap **Book seats**. Enter a sample name and a synthetic Indian mobile number or an international number with its + country code.
3. Select three seats and confirm. On a simulated failure, retry with the retained entries.
4. Verify the confirmation reference and seven remaining seats on the same departure. Check that tomorrow's 7:00 AM IST trip is fully booked and has no booking action.
5. Select Today at or after 5:30 AM IST. The first departure should show Departed with no booking action. Before then, use the deterministic departure check in [the trip screen tests](test/features/trips/trips_screen_test.dart).

## Design and limits

- `lib/main.dart` builds one in-memory API and injects both repositories with the same inventory. Provider scopes ChangeNotifier ViewModels to go_router routes.
- The Trips ViewModel maintains independent route and trip states. The rolling window covers today plus seven IST dates. UTC instants and an injectable clock drive departures.
- The booking screen owns its form controllers. The booking ViewModel bounds quantity and prevents overlapping submits. The API validates again after latency and updates inventory synchronously. A successful booking returns an immutable booking and updated trip together, avoiding a second network call.
- All five mock operations simulate 200-1500 ms latency and 20% failures by default. The default timeout is 10 seconds. Tests inject controlled waits, clock, offline status and failures. Failures occur before writes. There are no automatic booking retries.
- Names and normalized phones stay in memory for the session. Format validation and phone lookup do not establish ownership. Restarting resets all records. One-isolate consistency offers no distributed guarantees. Production needs authenticated access, server time, transactional inventory and idempotent mutation handling.
- P2-P5 cover deep links and restoration, uncertain booking outcomes, booking management and language preferences. Malayalam glyph fallback is bundled. Interface copy is English.

## Verify

```sh
dart format --output=none --set-exit-if-changed lib test
flutter analyze --no-pub
flutter test --no-pub
git diff --check
```

Run `flutter test --no-pub test/features/booking/booking_flow_test.dart` for the deterministic booking journey.

## Assets and submission

[Hero provenance](assets/images/README.md). Local fonts from Google Fonts include [Poppins](https://github.com/google/fonts/tree/main/ofl/poppins) ([license](assets/fonts/OFL.txt)) and [Noto Sans Malayalam](https://github.com/google/fonts/tree/main/ofl/notosansmalayalam) ([license](assets/fonts/OFL-Malayalam.txt)). No runtime asset downloads.

P1 branch `feature/p1-trip-list` - [PR description](docs/P1-PR.md). [P1 pull request #1](https://github.com/muhammedjanees23-crypto/tdb-shuttle-mobile/pull/1).
