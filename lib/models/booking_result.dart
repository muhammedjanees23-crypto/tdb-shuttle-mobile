import 'booking.dart';
import 'trip.dart';

final class BookingResult {
  const BookingResult({required this.booking, required this.updatedTrip});

  final Booking booking;
  final Trip updatedTrip;
}
