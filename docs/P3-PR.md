# P3 - Safe booking submission and recovery

## Problem

Repeated taps, delayed requests and lost confirmations can consume inventory twice or leave a pilgrim unsure whether a reservation exists.

## Assumptions

One logical booking uses a UUID and a normalized passenger, phone, trip and seat count. A deliberate new booking uses a new key. A pre-write failure leaves the form editable. Unknown outcomes require reconciliation with the same request.

## Decisions & trade-offs

- BookingRequest requires an idempotency key. The API checks the key and commits the booking, inventory and key index synchronously after network simulation. Replays return the original reservation with current inventory. Conflicts fail explicitly.
- The form blocks concurrent submissions, retains inputs and freezes unresolved requests for manual recovery. No automatic retries or passenger persistence.
- Response loss is injectable. The default failure rate remains 20% before mutation. Guarantees are limited to one mock session and isolate. Real deployments require durable server transactions and authenticated keys.

## How to test

Run `flutter test --no-pub test/features/booking` and the README verification commands. Check the double-tap and manual retry journeys, simultaneous same-key requests, changed payload rejection, recovery after departure, and a three-seat reservation leaving seven seats after lost confirmation.
