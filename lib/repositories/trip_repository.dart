import '../models/shuttle_route.dart';
import '../models/trip.dart';

abstract interface class TripRepository {
  Future<List<ShuttleRoute>> getRoutes();

  /// The calendar fields of [date] select the IST service day.
  Future<List<Trip>> getTrips(String routeId, DateTime date);
}
