import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/features/trips/widgets/departure_ticket.dart';
import 'package:tdb_shuttle_mobile/main.dart' show createShuttleApp;

void main() {
  var now = DateTime.utc(2027, 1, 1, 2);
  setUp(() => now = DateTime.utc(2027, 1, 1, 2));
  int calls = 0;
  Future<void> open(
    WidgetTester tester, {
    bool fail = false,
    bool loseResponse = false,
    String time = '8:30 AM',
  }) async {
    calls = 0;
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final app = createShuttleApp(
      clock: () => now,
      network: MockNetwork(
        fixedDelay: const Duration(milliseconds: 300),
        loseBookingResponse: () => loseResponse && calls == 3,
        shouldFail: () {
          calls++;
          return fail && calls == 3;
        },
      ),
    );
    addTearDown(app.router.dispose);
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    final list = find.byType(CustomScrollView);
    await tester.dragUntilVisible(find.text(time), list, const Offset(0, -160));
    await tester.pumpAndSettle();
    final card = find.ancestor(
      of: find.text(time),
      matching: find.byType(DepartureTicket),
    );
    if (time == '8:30 AM') {
      expect(
        find.descendant(
          of: card,
          matching: find.text('10 seats left', findRichText: true),
        ),
        findsOneWidget,
      );
    }
    final book = find.descendant(of: card, matching: find.text('Book seats'));
    await tester.ensureVisible(book);
    await tester.pumpAndSettle();
    await tester.tap(book);
    await tester.pumpAndSettle();
    expect(find.text('Passenger details'), findsOneWidget);
    expect(find.textContaining('$time IST'), findsOneWidget);
  }

  Future<void> enter(WidgetTester tester) async {
    await tester.enterText(find.byType(TextFormField).first, 'Test Pilgrim');
    await tester.enterText(find.byType(TextFormField).last, '9876543210');
  }

  Future<void> press(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pump();
  }

  testWidgets('booking closes at departure even with the form open', (
    tester,
  ) async {
    now = DateTime.utc(2027, 1, 1, 2, 59, 50);
    await open(tester);
    final field = tester.element(find.byType(TextFormField).first);
    expect(Theme.of(field).textTheme.bodyMedium?.fontFamily, 'Poppins');
    now = DateTime.utc(2027, 1, 1, 3);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('This shuttle has already departed.'), findsOneWidget);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(calls, 2);
  });

  testWidgets(
    'lost confirmation locks edits and recovers seven remaining on retry',
    (tester) async {
      await open(tester, loseResponse: true);
      await enter(tester);
      await press(tester, find.byTooltip('Add seat'));
      await press(tester, find.byTooltip('Add seat'));
      await press(tester, find.text('Confirm booking'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Your reservation may have succeeded'),
        findsOneWidget,
      );
      expect(
        tester
            .widgetList<TextField>(find.byType(TextField))
            .every((field) => field.readOnly),
        isTrue,
      );
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await press(tester, find.text('Check reservation'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining(
          'Booking confirmed. 3 seats reserved. Reference B1',
        ),
        findsOneWidget,
      );
      expect(find.text('7 seats left', findRichText: true), findsOneWidget);
      expect(calls, 4);
    },
  );

  testWidgets('booking three of ten displays seven without any refresh', (
    tester,
  ) async {
    await open(tester);
    await enter(tester);
    await press(tester, find.byTooltip('Add seat'));
    await press(tester, find.byTooltip('Add seat'));
    final submit = find.text('Confirm booking');
    await tester.ensureVisible(submit);
    await tester.pumpAndSettle();
    await tester.tap(submit);
    await tester.tap(submit);
    await tester.pump();
    expect(find.text('Reserving seats...'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Booking confirmed. 3 seats reserved.'),
      findsOneWidget,
    );
    final card = find.ancestor(
      of: find.text('8:30 AM'),
      matching: find.byType(DepartureTicket),
    );
    expect(
      find.descendant(
        of: card,
        matching: find.text('7 seats left', findRichText: true),
      ),
      findsOneWidget,
    );
    expect(calls, 3);
  });

  testWidgets(
    'validation, seat cap, failed request and explicit retry preserve entries',
    (tester) async {
      await open(tester, fail: true, time: '5:30 PM');
      await press(tester, find.text('Confirm booking'));
      expect(find.text('Enter a passenger name.'), findsOneWidget);
      expect(find.textContaining('Enter an Indian mobile'), findsOneWidget);
      expect(calls, 2);
      await enter(tester);
      await press(tester, find.byTooltip('Add seat'));
      final plus = find.ancestor(
        of: find.byIcon(Icons.add),
        matching: find.byType(IconButton),
      );
      expect(tester.widget<IconButton>(plus).onPressed, isNull);
      await press(tester, find.text('Confirm booking'));
      await tester.pumpAndSettle();
      expect(find.text('Test Pilgrim'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(calls, 3);
      await press(tester, find.text('Retry booking'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Booking confirmed. 2 seats reserved.'),
        findsOneWidget,
      );
      expect(calls, 4);
    },
  );
}
