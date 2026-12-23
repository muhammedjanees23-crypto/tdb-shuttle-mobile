import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/core/errors/shuttle_exception.dart';
import 'package:tdb_shuttle_mobile/core/utils/ist_time.dart';
import 'package:tdb_shuttle_mobile/features/trips/viewmodels/trips_view_model.dart';
import 'package:tdb_shuttle_mobile/models/shuttle_route.dart';
import 'package:tdb_shuttle_mobile/models/trip.dart';
import 'package:tdb_shuttle_mobile/repositories/trip_repository.dart';

const preferred = ShuttleRoute(
  id: 'NLK-PMB',
  origin: 'Nilakkal',
  destination: 'Pamba',
);
const other = ShuttleRoute(
  id: 'PMB-NLK',
  origin: 'Pamba',
  destination: 'Nilakkal',
);
final today = DateTime.utc(2027);
Trip trip(
  int hour, {
  int seats = 10,
  String route = 'NLK-PMB',
  DateTime? day,
}) => Trip(
  id: '$hour',
  routeId: route,
  departureUtc: IstTime.departureUtc(day ?? today, hour, 0),
  capacity: 40,
  remainingSeats: seats,
);

class _Repository implements TripRepository {
  int routeCalls = 0;
  final queries = <(String, DateTime)>[];
  Future<List<ShuttleRoute>> Function() routes = () async => [other, preferred];
  Future<List<Trip>> Function(String, DateTime) trips = (id, date) async => [
    trip(9, route: id, day: date),
  ];

  @override
  Future<List<ShuttleRoute>> getRoutes() {
    routeCalls++;
    return routes();
  }

  @override
  Future<List<Trip>> getTrips(String routeId, DateTime date) {
    queries.add((routeId, date));
    return trips(routeId, date);
  }
}

void main() {
  late _Repository repo;
  late TripsViewModel vm;
  late DateTime now;
  setUp(() {
    now = DateTime.utc(2026, 12, 31, 18, 30);
    repo = _Repository();
    vm = TripsViewModel(repository: repo, clock: () => now);
  });

  test(
    'independent transitions, preferred route and IST year boundary',
    () async {
      final states = <(LoadPhase, LoadPhase)>[];
      vm.addListener(() => states.add((vm.routes.phase, vm.trips.phase)));
      expect(vm.routes.phase, LoadPhase.initial);
      expect(vm.trips.phase, LoadPhase.initial);
      await vm.initialize();
      expect(states, [
        (LoadPhase.loading, LoadPhase.initial),
        (LoadPhase.success, LoadPhase.loading),
        (LoadPhase.success, LoadPhase.success),
      ]);
      expect(vm.selectedRouteId, preferred.id);
      expect(vm.selectedDate, today);
      expect(
        vm.serviceDates,
        List.generate(8, (i) => today.add(Duration(days: i))),
      );
      expect(repo.queries, [(preferred.id, today)]);
    },
  );

  test('fallback route and empty trip result', () async {
    repo.routes = () async => [other];
    repo.trips = (_, _) async => [];
    await vm.initialize();
    expect(vm.selectedRouteId, other.id);
    expect(vm.trips.phase, LoadPhase.empty);
  });

  test('empty routes skip trips and refresh recovers', () async {
    repo.routes = () async => [];
    await vm.initialize();
    expect(vm.routes.phase, LoadPhase.empty);
    expect(vm.selectedRouteId, isNull);
    expect(repo.queries, isEmpty);
    repo.routes = () async => [preferred];
    await vm.refresh();
    expect(vm.trips.phase, LoadPhase.success);
  });

  test(
    'route failure retries only route loading before initial trip query',
    () async {
      repo.routes = () async => throw ShuttleException.offline;
      await vm.initialize();
      expect(vm.routes.failure, ShuttleException.offline);
      expect(repo.queries, isEmpty);
      repo.routes = () async => [preferred];
      await vm.retry();
      expect(repo.routeCalls, 2);
      expect(repo.queries, hasLength(1));
      expect(vm.routes.failure, isNull);
    },
  );

  test('sorts without mutating source and removes mismatched rows', () async {
    final source = [
      trip(15),
      trip(8),
      trip(3, route: other.id),
      trip(10, day: DateTime.utc(2027, 1, 2)),
    ];
    repo.trips = (_, _) async => source;
    await vm.initialize();
    expect(vm.trips.items.map((t) => t.id), ['8', '15']);
    expect(source.first.id, '15');
    source.clear();
    expect(vm.trips.items, hasLength(2));
    expect(vm.trips.items.clear, throwsUnsupportedError);
    expect(vm.routes.items.clear, throwsUnsupportedError);
    expect(vm.serviceDates.clear, throwsUnsupportedError);
  });

  for (final failure in [
    ShuttleException.offline,
    ShuttleException.timeout,
    ShuttleException.network,
  ]) {
    test(
      '$failure preserves selection, clears inventory and retries trips alone',
      () async {
        await vm.initialize();
        await vm.selectRoute(other.id);
        final good = repo.trips;
        repo.trips = (_, _) async => throw failure;
        final day = vm.serviceDates.last;
        await vm.selectDate(day);
        expect(vm.selectedRouteId, other.id);
        expect(vm.selectedDate, day);
        expect(vm.trips.failure, failure);
        expect(vm.trips.phase, LoadPhase.error);
        expect(vm.trips.items, isEmpty);
        repo.trips = good;
        await vm.retry();
        await vm.retry();
        expect(repo.routeCalls, 1);
        expect(repo.queries, [
          (preferred.id, today),
          (other.id, today),
          (other.id, day),
          (other.id, day),
        ]);
        expect(vm.trips.phase, LoadPhase.success);
        expect(vm.trips.failure, isNull);
      },
    );
  }

  test('invalid and duplicate selections are ignored', () async {
    await vm.initialize();
    var changes = 0;
    vm.addListener(() => changes++);
    await vm.selectRoute('unrecognized');
    await vm.selectRoute(preferred.id);
    await vm.selectDate(today);
    await vm.selectDate(today.subtract(const Duration(days: 1)));
    await vm.selectDate(today.add(const Duration(days: 8)));
    expect(changes, 0);
    expect(repo.queries, hasLength(1));
  });

  test('departure at exact instant takes precedence over full', () {
    final future = trip(9);
    expect(vm.availability(future), TripAvailability.available);
    expect(vm.availability(trip(9, seats: 0)), TripAvailability.fullyBooked);
    now = future.departureUtc;
    expect(vm.availability(future), TripAvailability.departed);
    expect(vm.availability(trip(8, seats: 0)), TripAvailability.departed);
  });

  test('slow requests coalesce initialization and refresh', () async {
    final routes = Completer<List<ShuttleRoute>>();
    repo.routes = () => routes.future;
    final init = vm.initialize();
    await vm.initialize();
    await vm.refresh();
    expect(repo.routeCalls, 1);
    routes.complete([preferred]);
    await init;
    final previous = vm.trips;
    final gate = Completer<List<Trip>>();
    repo.trips = (_, _) => gate.future;
    final refresh = vm.refresh();
    await vm.refresh();
    await vm.initialize();
    expect(vm.trips.phase, LoadPhase.refreshing);
    expect(vm.trips.items, isEmpty);
    expect(previous.items, hasLength(1));
    expect(repo.queries, hasLength(2));
    gate.complete([]);
    await refresh;
    expect(vm.trips.phase, LoadPhase.empty);
  });

  test('late failure cannot replace newer selection', () async {
    await vm.initialize();
    final gate = Completer<List<Trip>>();
    final good = repo.trips;
    repo.trips = (_, _) => gate.future;
    final old = vm.refresh();
    repo.trips = good;
    await vm.selectRoute(other.id);
    gate.completeError(ShuttleException.network);
    await old;
    expect(vm.trips.items.single.routeId, other.id);
    expect(vm.trips.failure, isNull);
  });

  test('foreground updates dates and departures after IST midnight', () async {
    await vm.initialize();
    final old = vm.trips.items.single;
    now = DateTime.utc(2027, 1, 1, 18, 30);
    await vm.onResume();
    expect(vm.selectedDate, DateTime.utc(2027, 1, 2));
    expect(vm.serviceDates.last, DateTime.utc(2027, 1, 9));
    expect(vm.availability(old), TripAvailability.departed);
    expect(repo.queries.last, (preferred.id, vm.selectedDate));
  });

  test(
    'pending result for yesterday cannot replace the resumed selection',
    () async {
      await vm.initialize();
      final gate = Completer<List<Trip>>();
      final good = repo.trips;
      repo.trips = (_, _) => gate.future;
      final slow = vm.refresh();
      now = DateTime.utc(2027, 1, 1, 18, 30);
      repo.trips = good;
      await vm.onResume();
      gate.complete([trip(9)]);
      await slow;
      expect(vm.selectedDate, DateTime.utc(2027, 1, 2));
      expect(
        IstTime.serviceDate(vm.trips.items.single.departureUtc),
        vm.selectedDate,
      );
    },
  );

  test(
    'route refresh failure preserves selection and clears old inventory',
    () async {
      await vm.initialize();
      await vm.selectRoute(other.id);
      final day = vm.serviceDates.last;
      await vm.selectDate(day);
      final good = repo.routes;
      repo.routes = () async => throw TimeoutException('test');
      final pending = vm.refreshRoutes();
      expect(vm.routes.phase, LoadPhase.refreshing);
      await pending;
      expect(vm.routes.failure, ShuttleException.timeout);
      expect(vm.trips.items, isEmpty);
      expect(vm.selectedRouteId, other.id);
      expect(vm.selectedDate, day);
      repo.routes = good;
      await vm.retry();
      expect(repo.queries.last, (other.id, day));
    },
  );

  test(
    'unexpected repository exception exits loading with safe typed failure',
    () async {
      repo.trips = (_, _) async => throw const FormatException();
      await vm.initialize();
      expect(vm.trips.phase, LoadPhase.error);
      expect(vm.trips.failure, ShuttleException.unexpected);
    },
  );

  test('dispose during route load prevents trip query', () async {
    final pending = vm.initialize();
    vm.dispose();
    await pending;
    expect(repo.queries, isEmpty);
  });

  test('dispose during trip request ignores late errors', () async {
    await vm.initialize();
    repo.trips = (_, _) async => throw ShuttleException.timeout;
    final pending = vm.refresh();
    vm.dispose();
    await pending;
    expect(vm.trips.failure, isNull);
  });
}
