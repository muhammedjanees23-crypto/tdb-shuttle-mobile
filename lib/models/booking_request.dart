final class BookingRequest {
  const BookingRequest({
    required this.idempotencyKey,
    required this.tripId,
    required this.passengerName,
    required this.phone,
    required this.seats,
  });

  final String idempotencyKey;
  final String tripId;
  final String passengerName;
  final String phone;
  final int seats;
}
