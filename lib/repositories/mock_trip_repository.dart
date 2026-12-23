import '../api/mock_shuttle_api.dart';
import '../models/shuttle_route.dart';
import '../models/trip.dart';
import 'trip_repository.dart';

final class MockTripRepository implements TripRepository {
  const MockTripRepository(this._api);

  final MockShuttleApi _api;

  @override
  Future<List<ShuttleRoute>> getRoutes() => _api.getRoutes();

  @override
  Future<List<Trip>> getTrips(String routeId, DateTime date) =>
      _api.getTrips(routeId, date);
}
