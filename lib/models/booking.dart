enum BookingStatus { confirmed, cancelled }

final class Booking {
  Booking({
    required this.id,
    required this.tripId,
    required this.passengerName,
    required this.phone,
    required this.seats,
    required DateTime createdAtUtc,
    this.status = BookingStatus.confirmed,
  }) : createdAtUtc = createdAtUtc.toUtc();

  final String id;
  final String tripId;
  final String passengerName;
  final String phone;
  final int seats;
  final DateTime createdAtUtc;
  final BookingStatus status;

  Booking cancelled() => Booking(
    id: id,
    tripId: tripId,
    passengerName: passengerName,
    phone: phone,
    seats: seats,
    createdAtUtc: createdAtUtc,
    status: BookingStatus.cancelled,
  );
}
