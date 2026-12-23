import '../core/errors/shuttle_exception.dart';
import '../core/utils/booking_validator.dart';
import '../core/utils/ist_time.dart';
import '../models/booking.dart';
import '../models/booking_request.dart';
import '../models/booking_result.dart';
import '../models/shuttle_route.dart';
import '../models/trip.dart';
import 'mock_network.dart';
import 'mock_seed_data.dart';

/// Share one instance per mock session. Atomicity is limited to this isolate.
/// Phone lookup and IDs provide no authentication. Production requires server
/// authorization, authoritative time and transactional inventory.
final class MockShuttleApi {
  MockShuttleApi({AppClock clock = DateTime.now, MockNetwork? network})
    : _clock = clock,
      _network = network ?? MockNetwork() {
    _ensureWindow();
  }

  DateTime? _seededDay;

  void _ensureWindow() {
    final now = _clock();
    final today = IstTime.serviceDate(now);
    if (_seededDay == today) return;
    // Reuse overlapping departures, including inventory changed by bookings.
    final booked = _bookings.values.map((b) => b.tripId).toSet();
    final cutoff = IstTime.departureUtc(
      today,
      0,
      0,
    ).subtract(const Duration(days: 1));
    _trips.removeWhere(
      (id, t) => t.departureUtc.isBefore(cutoff) && !booked.contains(id),
    );
    for (final trip in MockSeedData.trips(now)) {
      _trips.putIfAbsent(trip.id, () => trip);
    }
    _seededDay = today;
  }

  final AppClock _clock;
  final MockNetwork _network;
  final _trips = <String, Trip>{};
  final _bookings = <String, Booking>{};
  final _bookingIdsByKey = <String, String>{};

  Future<List<ShuttleRoute>> getRoutes() async {
    await _network.simulate();
    return MockSeedData.routes;
  }

  /// The supplied year, month and day identify the IST service date.
  Future<List<Trip>> getTrips(String routeId, DateTime date) async {
    await _network.simulate();
    if (!MockSeedData.routes.any((route) => route.id == routeId)) {
      throw ShuttleException.unknownRoute;
    }
    _ensureWindow();
    final start = IstTime.departureUtc(date, 0, 0);
    final end = start.add(const Duration(days: 1));
    // Map insertion order preserves the chronological seed order on replacement.
    return List.unmodifiable(
      _trips.values.where(
        (trip) =>
            trip.routeId == routeId &&
            !trip.departureUtc.isBefore(start) &&
            trip.departureUtc.isBefore(end),
      ),
    );
  }

  Future<BookingResult> createBooking(BookingRequest request) async {
    await _network.simulate();
    // Resolve replays before checking today's inventory or departure eligibility.
    // No await separates lookup, validation and the three writes below.
    final key = request.idempotencyKey;
    if (key.trim().isEmpty) throw ShuttleException.invalidKey;
    final name = BookingValidator.name(request.passengerName);
    final phone = BookingValidator.phone(request.phone);
    final previousId = _bookingIdsByKey[key];
    if (previousId != null) {
      final previous = _bookings[previousId]!;
      if (previous.tripId != request.tripId ||
          previous.seats != request.seats ||
          previous.passengerName != name ||
          previous.phone != phone) {
        throw ShuttleException.conflictingRequest;
      }
      return _reply(previous);
    }
    final trip = _trips[request.tripId] ?? (throw ShuttleException.unknownTrip);
    final now = _clock().toUtc();
    if (trip.hasDeparted(now)) throw ShuttleException.departed;
    BookingValidator.seats(request.seats, trip.remainingSeats);

    final updated = trip.withRemainingSeats(
      trip.remainingSeats - request.seats,
    );
    final booking = Booking(
      id: 'B${_bookings.length + 1}',
      tripId: trip.id,
      route: MockSeedData.routes.firstWhere((r) => r.id == trip.routeId),
      departureUtc: trip.departureUtc,
      passengerName: name,
      phone: phone,
      seats: request.seats,
      createdAtUtc: now,
    );
    _trips[trip.id] = updated;
    _bookings[booking.id] = booking;
    _bookingIdsByKey[key] = booking.id;
    return _reply(booking);
  }

  BookingResult _reply(Booking booking) {
    if (_network.loseBookingResponse?.call() ?? false) {
      throw ShuttleException.outcomeUnknown;
    }
    return BookingResult(
      booking: booking,
      updatedTrip: _trips[booking.tripId]!,
    );
  }

  Future<List<Booking>> getBookings(String phone) async {
    await _network.simulate();
    final normalized = BookingValidator.phone(phone);
    return List.unmodifiable(
      _bookings.values.where((booking) => booking.phone == normalized),
    );
  }

  Future<Booking> cancelBooking(String bookingId) async =>
      (await cancelWithInventory(bookingId)).booking;

  Future<BookingResult> cancelWithInventory(String bookingId) async {
    await _network.simulate();
    final booking =
        _bookings[bookingId] ?? (throw ShuttleException.unknownBooking);
    if (booking.status == BookingStatus.cancelled) {
      throw ShuttleException.alreadyCancelled;
    }
    final trip = _trips[booking.tripId] ?? (throw ShuttleException.unknownTrip);
    if (trip.hasDeparted(_clock())) throw ShuttleException.departed;

    final updated = trip.withRemainingSeats(
      trip.remainingSeats + booking.seats,
    );
    final cancelled = booking.cancelled();
    _trips[trip.id] = updated;
    _bookings[booking.id] = cancelled;
    return BookingResult(booking: cancelled, updatedTrip: updated);
  }
}
