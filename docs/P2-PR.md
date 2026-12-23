# P2 - Restore trip filters and handle shuttle links

## Problem

Preserve route and travel date across launches, support inbound shuttle links and system Back, and keep old responses from replacing newer selections.

## Assumptions

Dates are IST calendar days within today plus seven days. A valid link wins over saved filters. History belongs to one session. Storage is best effort and contains no passenger information.

## Decisions & trade-offs

- Register the custom scheme on Android and iOS. Validate the host, path, parameter count, calendar date, service window and current route list. A repeated URI gets a new visit identifier.
- Store the pair in one preference and serialize writes. Fall back to session defaults on storage errors.
- Keep the existing Trips screen mounted, handle Back through PopScope and reuse the request counter. Obsolete reads may finish but cannot publish results.
- Platform intents require manual device validation. Widget tests exercise go_router with an injected clock and controlled futures.

## How to test

Run the README setup and verification commands. Follow the Android and iOS examples under P2 deep links and restoration. Verify the previous pair on Back, reopen after changing filters and check invalid links. The selection test completes older successful requests after the newest one and checks that the displayed snapshot stays unchanged.
