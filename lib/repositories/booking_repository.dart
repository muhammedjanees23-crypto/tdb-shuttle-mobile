import '../models/booking.dart';
import '../models/booking_request.dart';
import '../models/booking_result.dart';

abstract interface class BookingRepository {
  Future<BookingResult> createBooking(BookingRequest request);
  Future<List<Booking>> getBookings(String phone);
  Future<BookingResult> cancelBooking(String bookingId);
}
