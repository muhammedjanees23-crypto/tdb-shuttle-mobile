import '../core/utils/ist_time.dart';
import '../models/shuttle_route.dart';
import '../models/trip.dart';

/// Illustrative assessment fixtures only. These are not operational schedules.
abstract final class MockSeedData {
  static const routes = [
    ShuttleRoute(id: 'NLK-PMB', origin: 'Nilakkal', destination: 'Pamba'),
    ShuttleRoute(id: 'PMB-NLK', origin: 'Pamba', destination: 'Nilakkal'),
    ShuttleRoute(id: 'ERY-PMB', origin: 'Erumely', destination: 'Pamba'),
  ];

  static Iterable<Trip> trips(DateTime now) sync* {
    final today = IstTime.serviceDate(now);
    for (final route in routes) {
      // Preserve a departed fixture even just after IST midnight.
      yield _trip(route, today.subtract(const Duration(days: 1)), 20, 0, 20);
      for (var day = 0; day <= 7; day++) {
        final date = today.add(Duration(days: day));
        for (final (hour, minute, remaining) in const [
          (5, 30, 18),
          (7, 0, 0),
          (8, 30, 10),
          (10, 0, 4),
          (12, 30, 28),
          (15, 0, 12),
          (17, 30, 2),
          (20, 0, 20),
        ]) {
          yield _trip(route, date, hour, minute, remaining);
        }
      }
    }
  }

  static Trip _trip(
    ShuttleRoute route,
    DateTime date,
    int hour,
    int minute,
    int remaining,
  ) {
    final departure = IstTime.departureUtc(date, hour, minute);
    return Trip(
      id: '${route.id}-${departure.millisecondsSinceEpoch}',
      routeId: route.id,
      departureUtc: departure,
      capacity: 40,
      remainingSeats: remaining,
    );
  }
}
