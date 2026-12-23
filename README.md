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
- All five mock operations simulate 200-1500 ms latency and 20% failures by default. The default timeout is 10 seconds. Tests inject controlled waits, clock, offline status and failures. Default failures occur before writes. Tests can also drop a booking response after inventory commits. There are no automatic booking retries.
- Names and normalized phones stay in memory for the session. Format validation and phone lookup do not establish ownership. Restarting resets all records. One-isolate consistency offers no distributed guarantees. Production needs authenticated access, server time, transactional inventory and idempotent mutation handling.
- P5 covers language preferences. Malayalam glyph fallback is bundled. Interface copy is English.

## P2 deep links and restoration

[P2 pull request #2](https://github.com/muhammedjanees23-crypto/tdb-shuttle-mobile/pull/2)

The device stores only the selected route ID and IST calendar date in one SharedPreferences entry. A valid link overrides that pair. Back retraces route and date changes within the current session. Reopening restores the last pair, without restoring history or reservations. Invalid links leave the current selection or startup defaults in place. A missing route falls back to Nilakkal to Pamba or the first route. An expired saved date falls back to today.

Install the updated app on a device or simulator. Run these commands from a host shell with a date in today's eight-day IST window. The example works from 20 through 27 December 2026 IST.

```sh
adb shell am start -W -a android.intent.action.VIEW -d "'tdbshuttle://trips?route=NLK-PMB&date=2026-12-27'" in.tdb.tdb_shuttle_mobile
xcrun simctl openurl booted 'tdbshuttle://trips?route=NLK-PMB&date=2026-12-27'
```

1. Select Erumely to Pamba and a different travel date. Close and reopen the app to verify restoration.
2. With Trips open, run the command for your platform. Check Nilakkal to Pamba and the requested date. On Android use system Back to restore the previous pair.
3. Repeat with an unavailable route or impossible date. Verify the current selection survives. Switch dates rapidly and check that only the last requested schedule appears.
4. Run `flutter test --no-pub test/features/trips/selection_test.dart` for deterministic link, restoration, back and out-of-order tests.

Preference failures allow session-only use. Custom schemes do not authenticate senders. Route and date values are validated before selecting trips.

## P4 My Bookings

[P4 pull request #4](https://github.com/muhammedjanees23-crypto/tdb-shuttle-mobile/pull/4)

Open **My Bookings** and enter the phone number used in this session. This demo lookup does not verify identity. Use synthetic details only. Reservations disappear when the mock service restarts.

Before departure, select **Cancel booking** and check the journey and seat count. Confirmation immediately shows **Cancelled**. If the request fails, the ticket returns to **Confirmed** with an error. Retry while the shuttle is still available. Successful cancellation updates the trip inventory without another lookup.

## P3 safe submit

[P3 pull request #3](https://github.com/muhammedjanees23-crypto/tdb-shuttle-mobile/pull/3)

One UUID identifies a logical booking. Retrying the same normalized payload reuses it. Changing details after a definite failure starts a new attempt. Concurrent taps are blocked. After a lost confirmation, the form locks its details and Back until **Check reservation** resolves the original request. A connection failure during this check leaves the result uncertain. There are no automatic retries.

The mock indexes committed bookings by key. Replays return the original reservation and current inventory even after departure. Conflicting payloads are rejected. No passenger details or keys are written to preferences. Protection lasts for this in-memory session. Production needs durable, authenticated server-side idempotency and recovery across process termination.

Run `flutter test --no-pub test/features/booking` for deterministic failure and retry checks. Use a scripted `MockNetwork.loseBookingResponse` callback to drop one or more committed replies. Return false to simulate recovery.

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
