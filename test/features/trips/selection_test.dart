import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/core/storage/trip_selection.dart';
import 'package:tdb_shuttle_mobile/core/utils/ist_time.dart';
import 'package:tdb_shuttle_mobile/features/trips/viewmodels/trips_view_model.dart';
import 'package:tdb_shuttle_mobile/features/trips/views/trips_screen.dart';
import 'package:tdb_shuttle_mobile/main.dart' show createShuttleApp;
import 'package:tdb_shuttle_mobile/models/shuttle_route.dart';
import 'package:tdb_shuttle_mobile/models/trip.dart';
import 'package:tdb_shuttle_mobile/repositories/trip_repository.dart';

const url = 'tdbshuttle://trips?route=NLK-PMB&date=2026-12-27';
final day = DateTime.utc(2026, 12, 23);
final target = DateTime.utc(2026, 12, 27);

class _Controlled implements TripRepository {
  final requests = <Completer<List<Trip>>>[];
  @override
  Future<List<ShuttleRoute>> getRoutes() async => const [
    ShuttleRoute(id: 'NLK-PMB', origin: 'Nilakkal', destination: 'Pamba'),
    ShuttleRoute(id: 'PMB-NLK', origin: 'Pamba', destination: 'Nilakkal'),
  ];
  @override
  Future<List<Trip>> getTrips(String routeId, DateTime date) {
    final c = Completer<List<Trip>>();
    requests.add(c);
    return c.future;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'older slow successes never replace the latest route and date',
    () async {
      final repo = _Controlled();
      final vm = TripsViewModel(repository: repo, clock: () => day);
      addTearDown(vm.dispose);
      final initial = vm.initialize();
      await Future<void>.delayed(Duration.zero);
      final second = vm.selectRoute('PMB-NLK');
      final last = vm.selectDate(target);
      Trip trip(String route, DateTime date) => Trip(
        id: route,
        routeId: route,
        departureUtc: IstTime.departureUtc(date, 10, 0),
        capacity: 20,
        remainingSeats: 10,
      );
      final newest = trip('PMB-NLK', target);
      repo.requests[2].complete([newest]);
      await last;
      final snapshot = vm.trips;
      repo.requests[1].complete([trip('PMB-NLK', day)]);
      repo.requests[0].complete([trip('NLK-PMB', day)]);
      await Future.wait([initial, second]);
      expect(vm.trips, same(snapshot));
      expect(vm.trips.items.single, same(newest));
    },
  );

  test('strict platform URI and date validation', () {
    expect(parseSelection(Uri.parse(url)), (route: 'NLK-PMB', date: target));
    for (final invalid in [
      'https://trips?route=NLK-PMB&date=2026-12-27',
      url.replaceFirst('trips', 'evil'),
      url.replaceFirst('trips', 'trips/book'),
      '$url&route=OTHER',
      '$url#test',
      url.replaceFirst('12-27', '02-30'),
      'tdbshuttle://trips?date=bad',
    ]) {
      expect(parseSelection(Uri.parse(invalid)), isNull);
    }
  });

  late SharedPreferences prefs;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  Future<TripsViewModel> start(WidgetTester t, {bool cold = false}) async {
    final app = createShuttleApp(
      clock: () => day,
      network: MockNetwork(fixedDelay: Duration.zero, shouldFail: () => false),
      store: SelectionStore(prefs),
    );
    addTearDown(app.router.dispose);
    if (cold) app.router.go(url);
    await t.pumpWidget(app);
    await t.pumpAndSettle();
    return t.element(find.byType(TripsScreen)).read<TripsViewModel>();
  }

  Future<void> send(WidgetTester t, String uri) async {
    await GoRouter.of(t.element(find.byType(TripsScreen)))
        .routeInformationProvider
        .didPushRouteInformation(RouteInformation(uri: Uri.parse(uri)));
    await t.pumpAndSettle();
  }

  testWidgets(
    'reopen restores last pair then warm link and system back restore previous pair',
    (t) async {
      final first = await start(t);
      unawaited(first.selectRoute('PMB-NLK'));
      unawaited(first.selectDate(day.add(const Duration(days: 1))));
      await t.pumpAndSettle();
      expect(prefs.getKeys(), {SelectionStore.key});
      await t.pumpWidget(const SizedBox.shrink());
      await t.pumpAndSettle();
      // Keep the platform store, but discard the first app's cached preferences.
      SharedPreferences.resetStatic();
      prefs = await SharedPreferences.getInstance();
      final vm = await start(t);
      expect(vm.selectedRouteId, 'PMB-NLK');
      expect(vm.selectedDate, DateTime.utc(2026, 12, 24));
      await send(t, url);
      expect(vm.selectedRouteId, 'NLK-PMB');
      expect(vm.selectedDate, target);
      expect(vm.trips.items, hasLength(8));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(vm.selectedRouteId, 'PMB-NLK');
      expect(vm.selectedDate, DateTime.utc(2026, 12, 24));
      expect(SelectionStore(prefs).read()?.route, 'PMB-NLK');
      await send(t, url);
      expect(vm.selectedDate, target);
    },
  );

  testWidgets('cold link overrides valid persisted pair and back restores it', (
    t,
  ) async {
    await SelectionStore(prefs).save((route: 'ERY-PMB', date: day));
    final vm = await start(t, cold: true);
    expect(vm.selectedDate, target);
    expect(vm.selectedRouteId, 'NLK-PMB');
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(vm.selectedRouteId, 'ERY-PMB');
    expect(vm.selectedDate, day);
  });

  testWidgets(
    'expired storage and invalid links cannot select unavailable trips',
    (t) async {
      await SelectionStore(
        prefs,
      ).save((route: 'ERY-PMB', date: DateTime.utc(2025)));
      final vm = await start(t);
      expect(vm.selectedDate, day);
      for (final bad in [
        url.replaceFirst('NLK-PMB', 'UNKNOWN'),
        url.replaceFirst('12-27', '12-01'),
        url.replaceFirst('trips', 'wrong'),
      ]) {
        await send(t, bad);
        expect(vm.selectedRouteId, 'ERY-PMB');
        expect(vm.selectedDate, day);
      }
    },
  );

  testWidgets(
    'last day is visible on a narrow screen and manual Back restores today',
    (t) async {
      await t.binding.setSurfaceSize(const Size(320, 800));
      addTearDown(() => t.binding.setSurfaceSize(null));
      final vm = await start(t);
      await send(t, url.replaceFirst('12-27', '12-30'));
      expect(find.text('30').hitTestable(), findsOneWidget);
      unawaited(vm.selectRoute('ERY-PMB'));
      await t.pumpAndSettle();
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(vm.selectedRouteId, 'NLK-PMB');
      expect(vm.selectedDate, DateTime.utc(2026, 12, 30));
      await t.binding.handlePopRoute();
      await t.pumpAndSettle();
      expect(find.text('Today').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('malformed preference type falls back safely', (t) async {
    await prefs.setInt(SelectionStore.key, 12);
    final vm = await start(t);
    expect(vm.selectedRouteId, 'NLK-PMB');
    expect(vm.selectedDate, day);
  });
}
