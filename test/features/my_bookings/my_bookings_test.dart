import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/main.dart' show createShuttleApp;
import 'package:tdb_shuttle_mobile/models/booking_request.dart';

void main() {
  late DateTime now;
  late Completer<void> reply;
  bool offline = false;
  bool hold = false;
  Future<void> open(WidgetTester tester, {bool departed = false}) async {
    now = DateTime.utc(2027, 1, 1);
    hold = false;
    offline = false;
    reply = Completer<void>();
    final app = createShuttleApp(
      clock: () => now,
      network: MockNetwork(
        fixedDelay: Duration.zero,
        wait: (_) async {
          if (hold) await reply.future;
        },
        shouldFail: () => false,
        isOffline: () => offline,
      ),
    );
    addTearDown(app.router.dispose);
    final trips = await app.tripRepository.getTrips('NLK-PMB', now);
    final trip = trips.singleWhere((t) => t.remainingSeats == 10);
    await app.bookingRepository.createBooking(
      BookingRequest(
        idempotencyKey: 'lookup',
        tripId: trip.id,
        passengerName: 'Test',
        phone: '9876543210',
        seats: 3,
      ),
    );
    if (departed) now = trip.departureUtc;
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.text('My Bookings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '+91 9876543210');
    await tester.tap(find.text('Find bookings'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmed'), findsOneWidget);
  }

  Future<void> confirm(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Cancel booking'));
    await tester.tap(find.text('Cancel booking'));
    await tester.pumpAndSettle();
    expect(find.text('Confirmed'), findsOneWidget);
    expect(
      find.text(
        'Release 3 seats for Nilakkal to Pamba on Fri, 1 Jan 2027 at 8:30 AM IST?',
      ),
      findsOneWidget,
    );
    hold = true;
    await tester.tap(find.text('Confirm cancellation'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('Cancel booking'), findsNothing);
  }

  testWidgets('optimistic cancellation releases seats on return', (
    tester,
  ) async {
    await open(tester);
    await confirm(tester);
    reply.complete();
    await tester.pumpAndSettle();
    expect(find.text('Cancelled'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.dragUntilVisible(
      find.text('8:30 AM'),
      find.byType(CustomScrollView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    expect(find.text('10 seats left', findRichText: true), findsOneWidget);
  });
  testWidgets('connection loss restores confirmation and offers retry', (
    tester,
  ) async {
    await open(tester);
    await confirm(tester);
    offline = true;
    reply.complete();
    await tester.pumpAndSettle();
    expect(find.text('Confirmed'), findsOneWidget);
    expect(find.textContaining('Cancellation failed'), findsOneWidget);
    expect(find.text('Retry cancellation'), findsOneWidget);
  });
  testWidgets(
    '03:00 UTC displays in IST and blocks cancellation at departure',
    (tester) async {
      await open(tester, departed: true);
      expect(find.text('8:30 AM IST'), findsOneWidget);
      expect(find.text('Fri, 1 Jan 2027'), findsOneWidget);
      expect(find.textContaining('has departed'), findsOneWidget);
      expect(find.text('Cancel booking'), findsNothing);
    },
  );
}
