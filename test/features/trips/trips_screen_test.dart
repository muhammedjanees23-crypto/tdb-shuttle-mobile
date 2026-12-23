import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/core/errors/shuttle_exception.dart';
import 'package:tdb_shuttle_mobile/core/theme/app_theme.dart';
import 'package:tdb_shuttle_mobile/core/utils/ist_time.dart';
import 'package:tdb_shuttle_mobile/features/trips/viewmodels/trips_view_model.dart';
import 'package:tdb_shuttle_mobile/features/trips/views/trips_screen.dart';

import 'package:tdb_shuttle_mobile/main.dart' show createShuttleApp;
import 'package:tdb_shuttle_mobile/models/shuttle_route.dart';
import 'package:tdb_shuttle_mobile/models/trip.dart';
import 'package:tdb_shuttle_mobile/repositories/trip_repository.dart';

class _Schedule implements TripRepository {
  bool fail = false;
  List<Trip> data = [];
  @override
  Future<List<ShuttleRoute>> getRoutes() async => const [
    ShuttleRoute(id: 'NLK-PMB', origin: 'Nilakkal', destination: 'Pamba'),
  ];
  @override
  Future<List<Trip>> getTrips(String routeId, DateTime date) async {
    if (fail) throw ShuttleException.timeout;
    return data;
  }
}

void main() {
  final now = DateTime.utc(2027, 1, 1, 3);
  Future<void> open(WidgetTester tester) async {
    final app = createShuttleApp(
      clock: () => now,
      network: MockNetwork(
        fixedDelay: const Duration(milliseconds: 100),
        shouldFail: () => false,
      ),
    );
    addTearDown(app.router.dispose);
    await tester.pumpWidget(app);
    await tester.pump();
    expect(
      tester
          .element(find.byType(TripsScreen))
          .read<TripsViewModel>()
          .routes
          .busy,
      isTrue,
    );
    await tester.pumpAndSettle();
  }

  testWidgets(
    'choose a route, scroll to day eight, refresh and keep selection',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(390, 844));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await open(tester);
      final vm = tester
          .element(find.byType(TripsScreen))
          .read<TripsViewModel>();
      await tester.tap(find.text('Nilakkal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Erumely to Pamba'));
      await tester.pumpAndSettle();
      expect(vm.selectedRouteId, 'ERY-PMB');
      await tester.drag(find.text('Today'), const Offset(-550, 0));
      await tester.pumpAndSettle();
      await tester.tap(find.text('8'));
      await tester.pumpAndSettle();
      expect(vm.selectedDate, DateTime.utc(2027, 1, 8));
      await tester.tap(find.byTooltip('Refresh departures'));
      await tester.pump();
      expect(find.text('Refreshing departures...'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(vm.trips.items, hasLength(8));
      expect(
        vm.trips.items.every(
          (t) =>
              t.routeId == 'ERY-PMB' &&
              IstTime.serviceDate(t.departureUtc) == vm.selectedDate,
        ),
        isTrue,
      );
      expect(
        tester
            .widgetList<FilledButton>(find.byType(FilledButton))
            .any((b) => b.onPressed != null),
        isTrue,
      );
    },
  );

  testWidgets('timeout retry, empty schedule and only eligible callback', (
    tester,
  ) async {
    final repo = _Schedule()..fail = true;
    Trip? chosen;
    final vm = TripsViewModel(repository: repo, clock: () => now);
    addTearDown(vm.dispose);
    await vm.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChangeNotifierProvider.value(
          value: vm,
          child: TripsScreen(onBook: (t) => chosen = t),
        ),
      ),
    );
    expect(find.text('The request timed out.'), findsOneWidget);
    repo.fail = false;
    await tester.ensureVisible(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('No departures on this date.'), findsOneWidget);
    Trip trip(int hour, int seats) => Trip(
      id: '$hour',
      routeId: 'NLK-PMB',
      departureUtc: DateTime.utc(2027, 1, 1, hour),
      capacity: 40,
      remainingSeats: seats,
    );
    repo.data = [trip(5, 3), trip(4, 0), trip(3, 5)];
    await vm.refresh();
    await tester.pumpAndSettle();
    final list = find.byType(CustomScrollView);
    await tester.dragUntilVisible(
      find.text('Departed'),
      list,
      const Offset(0, -120),
    );
    await tester.dragUntilVisible(
      find.text('Fully booked'),
      list,
      const Offset(0, -120),
    );
    await tester.dragUntilVisible(
      find.text('Book seats'),
      list,
      const Offset(0, -120),
    );
    expect(find.text('Book seats'), findsOneWidget);
    expect(find.text('Few seats'), findsOneWidget);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Book seats'));
    expect(chosen?.id, '5');
  });

  testWidgets(
    'landscape at double text size scrolls through tickets without overflow',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(640, 320));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await open(tester);
      await tester.dragUntilVisible(
        find.text('12:30 PM'),
        find.byType(CustomScrollView),
        const Offset(0, -180),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('a visible departure closes at its boundary without polling', (
    tester,
  ) async {
    var instant = now.subtract(const Duration(seconds: 5));
    final repo = _Schedule()
      ..data = [
        Trip(
          id: 'demo',
          routeId: 'NLK-PMB',
          departureUtc: now,
          capacity: 40,
          remainingSeats: 10,
        ),
      ];
    final vm = TripsViewModel(repository: repo, clock: () => instant);
    addTearDown(vm.dispose);
    await vm.initialize();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: ChangeNotifierProvider.value(
          value: vm,
          child: TripsScreen(onBook: (_) => fail('departed')),
        ),
      ),
    );
    expect(find.text('Book seats'), findsOneWidget);
    instant = now;
    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Departed'), findsOneWidget);
    expect(find.text('Book seats'), findsNothing);
  });

  testWidgets('interactive controls meet Android target and label guidelines', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await open(tester);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  });
}
