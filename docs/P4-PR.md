## Problem
Pilgrims need to find reservations and cancel future journeys with immediate feedback even on slow connections.

## Assumptions
Phone lookup is an unauthenticated demo limited to this in-memory session. Departure closes cancellation at the exact scheduled instant. All displayed journey times use IST.

## Decisions & trade-offs
- Carry route and departure on each immutable reservation to avoid individual trip requests.
- Ignore obsolete searches after edits. Serialize cancellations and show Cancelled while the request is pending. Restore the original ticket on failure and offer a manual retry.
- Recheck departure and status after latency. Return the updated inventory directly to Trips. Mock cancellation failures precede writes.

## How to test
1. Book three of ten seats with a synthetic phone number. Open My Bookings and look up that number. Check the journey, time, quantity and status.
2. Dismiss the dialog once, then confirm cancellation. Check the immediate status change and ten seats on return after success.
3. Run `flutter test --no-pub test/features/my_bookings` for controlled latency, connection loss, rollback and exact departure in IST. Run `flutter analyze --no-pub` and `flutter test --no-pub` for regression coverage.
