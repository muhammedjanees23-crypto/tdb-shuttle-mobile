import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tdb_shuttle_mobile/features/trips/viewmodels/trips_view_model.dart';
import 'package:tdb_shuttle_mobile/features/trips/views/trips_screen.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/main.dart' show createShuttleApp;

void main() {
  testWidgets('route provider uses the API clock and reloads on resume', (
    tester,
  ) async {
    var now = DateTime.utc(2026, 12, 31, 18, 30);
    var offline = true;
    final app = createShuttleApp(
      clock: () => now,
      network: MockNetwork(
        fixedDelay: Duration.zero,
        shouldFail: () => false,
        isOffline: () => offline,
      ),
    );
    addTearDown(app.router.dispose);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('Connection unavailable.'), findsOneWidget);
    offline = false;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    final model = tester
        .element(find.byType(TripsScreen))
        .read<TripsViewModel>();
    expect(model.selectedDate, DateTime.utc(2027));
    expect(model.trips.items, hasLength(8));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    now = now.add(const Duration(days: 1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(model.selectedDate, DateTime.utc(2027, 1, 2));
    expect(model.trips.items, hasLength(8));
  });

  testWidgets('Opens Trips and supports large text on small screens', (
    tester,
  ) async {
    final app = createShuttleApp(
      clock: () => DateTime.utc(2027),
      network: MockNetwork(fixedDelay: Duration.zero, shouldFail: () => false),
    );
    addTearDown(app.router.dispose);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();

    final title = find.text('Pilgrim Shuttle');
    expect(title, findsOneWidget);
    final theme = Theme.of(tester.element(title));
    expect(theme.useMaterial3, isTrue);
    expect(theme.colorScheme.primary, const Color(0xFF172B26));
    expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);

    await tester.binding.setSurfaceSize(const Size(320, 400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final dispatcher = tester.platformDispatcher;
    dispatcher.textScaleFactorTestValue = 2;
    addTearDown(dispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    expect(MediaQuery.textScalerOf(tester.element(title)).scale(16), 32);
    final message = find.text('Travel date');
    await tester.dragUntilVisible(
      message,
      find.byType(CustomScrollView),
      const Offset(0, -160),
    );
    await tester.pumpAndSettle();
    expect(message.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
