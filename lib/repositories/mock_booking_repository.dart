import '../api/mock_shuttle_api.dart';
import '../models/booking.dart';
import '../models/booking_request.dart';
import '../models/booking_result.dart';
import 'booking_repository.dart';

final class MockBookingRepository implements BookingRepository {
  const MockBookingRepository(this._api);

  final MockShuttleApi _api;

  @override
  Future<BookingResult> createBooking(BookingRequest request) =>
      _api.createBooking(request);

  @override
  Future<List<Booking>> getBookings(String phone) => _api.getBookings(phone);

  @override
  Future<BookingResult> cancelBooking(String bookingId) =>
      _api.cancelWithInventory(bookingId);
}
