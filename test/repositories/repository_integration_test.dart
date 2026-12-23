import 'dart:async';

import 'package:flutter/material.dart' show MaterialApp;
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/app/app.dart';
import 'package:tdb_shuttle_mobile/app/app_router.dart';
import 'package:tdb_shuttle_mobile/core/errors/shuttle_exception.dart';
import 'package:tdb_shuttle_mobile/main.dart' show createShuttleApp;
import 'package:tdb_shuttle_mobile/models/booking_request.dart';
import 'package:tdb_shuttle_mobile/models/shuttle_route.dart';
import 'package:tdb_shuttle_mobile/models/trip.dart';
import 'package:tdb_shuttle_mobile/repositories/booking_repository.dart';
import 'package:tdb_shuttle_mobile/repositories/trip_repository.dart';

class _Trips extends Fake implements TripRepository {
  @override
  Future<List<ShuttleRoute>> getRoutes() async => const [];
  @override
  Future<List<Trip>> getTrips(String routeId, DateTime date) async => const [];
}

class _Bookings extends Fake implements BookingRepository {
  @override
  Future<Never> createBooking(BookingRequest request) async =>
      throw ShuttleException.offline;
}

void main() {
  final date = DateTime.utc(2027, 1, 1);
  const phone = '9876543210';

  ShuttleApp start(MockNetwork network) {
    final app = createShuttleApp(clock: () => date, network: network);
    addTearDown(app.router.dispose);
    return app;
  }

  Future<Trip> departure(TripRepository trips) async => (await trips.getTrips(
    'NLK-PMB',
    date,
  )).singleWhere((t) => t.departureUtc.hour == 3);

  BookingRequest request(Trip trip) => BookingRequest(
    idempotencyKey: 'test-booking',
    tripId: trip.id,
    passengerName: 'Test',
    phone: phone,
    seats: 3,
  );

  testWidgets(
    'app repositories share inventory through rebuild and cancellation',
    (tester) async {
      final app = start(
        MockNetwork(
          fixedDelay: Duration.zero,
          shouldFail: () => false,
          wait: (_) async {},
        ),
      );
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      final screen = find.byType(MaterialApp);
      final context = tester.element(screen);
      final trips = context.read<TripRepository>();
      final bookings = context.read<BookingRepository>();
      final before = await departure(trips);
      expect(before.remainingSeats, 10);
      final result = await bookings.createBooking(request(before));
      expect(result.updatedTrip.remainingSeats, 7);
      app.router.refresh();
      await tester.pumpWidget(app);
      await tester.pumpAndSettle();
      final rebuilt = tester.element(screen);
      expect(rebuilt.read<TripRepository>(), same(trips));
      expect(rebuilt.read<BookingRepository>(), same(bookings));
      expect((await departure(trips)).remainingSeats, 7);
      expect(before.remainingSeats, 10);
      expect((await bookings.getBookings(phone)).single.id, result.booking.id);
      await bookings.cancelBooking(result.booking.id);
      expect((await departure(trips)).remainingSeats, 10);
    },
  );

  testWidgets(
    'constructor accepts independent substitutes without a mock API',
    (tester) async {
      final router = createAppRouter(clock: () => date);
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ShuttleApp(
          router: router,
          tripRepository: _Trips(),
          bookingRepository: _Bookings(),
        ),
      );
      await tester.pumpAndSettle();
      final context = tester.element(find.byType(MaterialApp));
      expect(
        await context.read<TripRepository>().getTrips('test', date),
        isEmpty,
      );
      await expectLater(
        context.read<BookingRepository>().createBooking(
          const BookingRequest(
            idempotencyKey: 'substitute',
            tripId: 'test',
            passengerName: 'Test',
            phone: phone,
            seats: 1,
          ),
        ),
        throwsA(ShuttleException.offline),
      );
    },
  );

  testWidgets('scripted intermittent failure propagates until manual retry', (
    tester,
  ) async {
    final failures = [false, true, false, false, false].iterator;
    final app = start(
      MockNetwork(
        fixedDelay: Duration.zero,
        wait: (_) async {},
        shouldFail: () {
          expect(failures.moveNext(), isTrue);
          return failures.current;
        },
      ),
    );
    final trip = await departure(app.tripRepository);
    final bookings = app.bookingRepository;
    await expectLater(
      bookings.createBooking(request(trip)),
      throwsA(ShuttleException.network),
    );
    expect(await bookings.getBookings(phone), isEmpty);
    await bookings.createBooking(request(trip));
    expect((await departure(app.tripRepository)).remainingSeats, 7);
    expect(failures.moveNext(), isFalse);
  });

  testWidgets(
    'offline, mid-request connection loss and recovery use one session',
    (tester) async {
      var offline = true;
      var disconnect = false;
      final app = start(
        MockNetwork(
          isOffline: () => offline,
          fixedDelay: Duration.zero,
          shouldFail: () => false,
          wait: (_) async {
            offline = disconnect;
          },
        ),
      );
      final trips = app.tripRepository;
      await expectLater(trips.getRoutes(), throwsA(ShuttleException.offline));
      offline = false;
      final trip = await departure(trips);
      disconnect = true;
      await expectLater(
        app.bookingRepository.createBooking(request(trip)),
        throwsA(ShuttleException.offline),
      );
      disconnect = offline = false;
      expect((await departure(trips)).remainingSeats, 10);
      expect(await app.bookingRepository.getBookings(phone), isEmpty);
    },
  );

  testWidgets(
    'late waits cannot book or cancel after timeout, manual retry succeeds once',
    (tester) async {
      const deadline = Duration(seconds: 2);
      Completer<void>? pending;
      final app = start(
        MockNetwork(
          timeout: deadline,
          fixedDelay: Duration.zero,
          shouldFail: () => false,
          wait: (_) => pending?.future ?? Future<void>.value(),
        ),
      );
      final trip = await departure(app.tripRepository);
      final bookings = app.bookingRepository;

      Future<void> timeOut(Future<Object> Function() action) async {
        pending = Completer<void>();
        final check = expectLater(action(), throwsA(ShuttleException.timeout));
        await tester.pump(deadline);
        await check;
        pending!.complete();
        pending = null;
        await tester.pump();
      }

      await timeOut(() => bookings.createBooking(request(trip)));
      expect(await bookings.getBookings(phone), isEmpty);
      expect((await departure(app.tripRepository)).remainingSeats, 10);
      final result = await bookings.createBooking(request(trip));
      await timeOut(() => bookings.cancelBooking(result.booking.id));
      expect((await departure(app.tripRepository)).remainingSeats, 7);
      expect((await bookings.getBookings(phone)).single.id, result.booking.id);
      await bookings.cancelBooking(result.booking.id);
      expect((await departure(app.tripRepository)).remainingSeats, 10);
    },
  );

  testWidgets('separate composition roots isolate bookings and inventory', (
    tester,
  ) async {
    ShuttleApp session() => start(
      MockNetwork(
        fixedDelay: Duration.zero,
        shouldFail: () => false,
        wait: (_) async {},
      ),
    );
    final first = session();
    final other = session();
    final trip = await departure(first.tripRepository);
    await first.bookingRepository.createBooking(request(trip));
    expect((await departure(other.tripRepository)).remainingSeats, 10);
    expect(await other.bookingRepository.getBookings(phone), isEmpty);
    expect((await departure(first.tripRepository)).remainingSeats, 7);
  });

  testWidgets('extreme latency stops at deadline and slow reads can succeed', (
    tester,
  ) async {
    for (final delay in [
      const Duration(hours: 1),
      const Duration(seconds: 10),
      const Duration(seconds: 9),
    ]) {
      final app = start(
        MockNetwork(fixedDelay: delay, shouldFail: () => false),
      );
      final timesOut = delay.inSeconds >= 10;
      final result = expectLater(
        app.tripRepository.getRoutes(),
        timesOut ? throwsA(ShuttleException.timeout) : completion(isNotEmpty),
      );
      var completed = false;
      final observed = result.then((_) {
        completed = true;
      });
      await tester.pump(const Duration(seconds: 8));
      expect(completed, isFalse);
      await tester.pump(Duration(seconds: timesOut ? 2 : 1));
      await observed;
    }
    expect(() => MockNetwork(timeout: Duration.zero), throwsArgumentError);
  });
}
