# P1 - Browse shuttle departures and book seats

## Problem

Pilgrims need to select a route and date, see departure times and remaining seats, and book an eligible shuttle despite slow or unreliable responses.

## Assumptions

- The three sample routes and schedules are illustrative. Each route has today's departures plus seven future IST dates. A departure closes at its scheduled instant.
- A booking covers one named pilgrim and a positive seat count up to current inventory. Domestic numbers default to Indian mobile format. International numbers require + and a country code. Validation checks format only.
- Mock data lasts one session. Simulated failures precede mutation. Use synthetic details.

## Decisions & trade-offs

- Feature-based MVVM, Provider and repository interfaces isolate the views from one shared MockShuttleApi. The clock and network are injectable.
- All five API operations return typed Futures. getTrips uses IST calendar fields. createBooking returns BookingResult with both the booking and updated Trip so a failed follow-up query cannot hide a successful reservation. cancelBooking returns the updated Booking to expose its status.
- Read failures retain filters. Booking errors retain form entries and allow manual retry. The submit guard covers simultaneous taps. Lost post-commit responses and durable idempotency remain P3.
- Final eligibility checks and inventory updates run synchronously after simulated latency. Production needs server-authoritative transactions and verified identities. The mock has neither distributed concurrency nor real authentication.
- Bundled Poppins and Malayalam fallback fonts plus a local WebP avoid runtime asset downloads.

## How to test

1. Follow the README setup and run `flutter analyze --no-pub` and `flutter test --no-pub`.
2. Run `flutter test --no-pub test/features/booking/booking_flow_test.dart`. Verify the 10-to-7 journey, rapid double tap, validation, seat cap, retained entries, retry and exact departure boundary.
3. Manually select tomorrow's 8:30 AM Nilakkal to Pamba trip. Reserve three seats from ten. Check the returned reference and seven seats left without refreshing. Try a full or departed trip and confirm booking is unavailable.
4. Check formatting and whitespace using the README commands.

Local verification before publication passed all 60 tests and static analysis. Physical-device validation and GitHub review remain pending.
