import 'shuttle_route.dart';

enum BookingStatus { confirmed, cancelled }

final class Booking {
  Booking({
    required this.id,
    required this.tripId,
    required this.route,
    required DateTime departureUtc,
    required this.passengerName,
    required this.phone,
    required this.seats,
    required DateTime createdAtUtc,
    this.status = BookingStatus.confirmed,
  }) : departureUtc = departureUtc.toUtc(),
       createdAtUtc = createdAtUtc.toUtc();

  final String id;
  final String tripId;
  final ShuttleRoute route;
  final DateTime departureUtc;
  final String passengerName;
  final String phone;
  final int seats;
  final DateTime createdAtUtc;
  final BookingStatus status;

  Booking cancelled() => Booking(
    id: id,
    tripId: tripId,
    route: route,
    departureUtc: departureUtc,
    passengerName: passengerName,
    phone: phone,
    seats: seats,
    createdAtUtc: createdAtUtc,
    status: BookingStatus.cancelled,
  );
}
