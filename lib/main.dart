import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api/mock_network.dart';
import 'api/mock_shuttle_api.dart';
import 'app/app.dart';
import 'app/app_router.dart';
import 'core/storage/trip_selection.dart';
import 'core/utils/ist_time.dart';
import 'repositories/mock_booking_repository.dart';
import 'repositories/mock_trip_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SelectionStore? store;
  try {
    store = SelectionStore(
      await SharedPreferences.getInstance().timeout(const Duration(seconds: 2)),
    );
  } on Exception {
    debugPrint('Trip preferences unavailable. Using session selections.');
  }
  runApp(createShuttleApp(store: store));
}

ShuttleApp createShuttleApp({
  AppClock clock = DateTime.now,
  MockNetwork? network,
  SelectionStore? store,
}) {
  final api = MockShuttleApi(clock: clock, network: network);
  return ShuttleApp(
    store: store,
    router: createAppRouter(clock: clock, store: store),
    tripRepository: MockTripRepository(api),
    bookingRepository: MockBookingRepository(api),
  );
}
