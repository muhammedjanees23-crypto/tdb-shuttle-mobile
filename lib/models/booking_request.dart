final class BookingRequest {
  const BookingRequest({
    required this.tripId,
    required this.passengerName,
    required this.phone,
    required this.seats,
  });

  final String tripId;
  final String passengerName;
  final String phone;
  final int seats;
}
