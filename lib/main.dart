import 'package:flutter/material.dart';

import 'api/mock_network.dart';
import 'api/mock_shuttle_api.dart';
import 'app/app.dart';
import 'app/app_router.dart';
import 'core/utils/ist_time.dart';
import 'repositories/mock_booking_repository.dart';
import 'repositories/mock_trip_repository.dart';

void main() => runApp(createShuttleApp());

ShuttleApp createShuttleApp({
  AppClock clock = DateTime.now,
  MockNetwork? network,
}) {
  final api = MockShuttleApi(clock: clock, network: network);
  return ShuttleApp(
    router: createAppRouter(clock: clock),
    tripRepository: MockTripRepository(api),
    bookingRepository: MockBookingRepository(api),
  );
}
