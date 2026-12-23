import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/api/mock_shuttle_api.dart';
import 'package:tdb_shuttle_mobile/core/errors/shuttle_exception.dart';
import 'package:tdb_shuttle_mobile/core/utils/ist_time.dart';
import 'package:tdb_shuttle_mobile/models/booking.dart';
import 'package:tdb_shuttle_mobile/models/booking_request.dart';
import 'package:tdb_shuttle_mobile/models/trip.dart';

void main() {
  const route = 'NLK-PMB';
  const phone = '9876543210';
  final day = DateTime.utc(2027, 1, 1);
  late DateTime now;
  late MockShuttleApi api;
  late Trip trip;
  late bool fail;
  DateTime? advanceTo;
  var sequence = 0;

  Future<Trip> current() async =>
      (await api.getTrips(route, day)).singleWhere((t) => t.id == trip.id);

  BookingRequest request(
    int seats, {
    String? id,
    String name = ' ലക്ഷ്മി ',
    String number = phone,
  }) => BookingRequest(
    idempotencyKey: 'request-${sequence++}',
    tripId: id ?? trip.id,
    passengerName: name,
    phone: number,
    seats: seats,
  );

  setUp(() async {
    now = DateTime.utc(2026, 12, 31, 18, 30);
    fail = false;
    advanceTo = null;
    api = MockShuttleApi(
      clock: () => now,
      network: MockNetwork(
        fixedDelay: const Duration(milliseconds: 200),
        wait: (_) async {
          now = advanceTo ?? now;
        },
        shouldFail: () => fail,
      ),
    );
    trip = (await api.getTrips(
      route,
      day,
    )).firstWhere((t) => t.remainingSeats == 10);
  });

  test('midnight adds day eight without overwriting reservations', () async {
    final tomorrow = day.add(const Duration(days: 1));
    final future = (await api.getTrips(
      route,
      tomorrow,
    )).firstWhere((t) => t.remainingSeats == 10);
    final booked = await api.createBooking(request(3, id: future.id));
    final newDay = day.add(const Duration(days: 8));
    expect(await api.getTrips(route, newDay), isEmpty);
    now = now.add(const Duration(days: 1));
    for (final r in await api.getRoutes()) {
      expect(await api.getTrips(r.id, newDay), hasLength(8));
    }
    final updated = (await api.getTrips(
      route,
      tomorrow,
    )).singleWhere((t) => t.id == future.id);
    expect(updated.remainingSeats, 7);
    expect((await api.getBookings(phone)).single.id, booked.booking.id);
    await api.cancelBooking(booked.booking.id);
    expect(
      (await api.getTrips(
        route,
        tomorrow,
      )).singleWhere((t) => t.id == future.id).remainingSeats,
      10,
    );
  });

  test(
    'IST midnight seeds today plus seven dates and a past departure on every route',
    () async {
      final routes = await api.getRoutes();
      expect(routes.map((r) => r.id).toSet().length, greaterThanOrEqualTo(3));
      final ids = <String>{};
      for (final r in routes) {
        final past = await api.getTrips(r.id, DateTime.utc(2026, 12, 31));
        expect(past.any((t) => t.hasDeparted(now)), isTrue);
        for (var i = 0; i <= 7; i++) {
          final date = day.add(Duration(days: i));
          final trips = await api.getTrips(r.id, date);
          expect(trips.any((t) => t.isFull), isTrue);
          expect(
            trips.any((t) => t.remainingSeats == 10 && t.isBookable(now)),
            isTrue,
          );
          for (var j = 1; j < trips.length; j++) {
            expect(
              trips[j].departureUtc.isAfter(trips[j - 1].departureUtc),
              isTrue,
            );
          }
          for (final t in trips) {
            expect(ids.add(t.id), isTrue);
            expect(t.routeId, r.id);
            expect(t.departureUtc.isUtc, isTrue);
            expect(IstTime.serviceDate(t.departureUtc), date);
            expect(t.remainingSeats, inInclusiveRange(0, t.capacity));
          }
        }
      }
      expect(await api.getTrips(route, DateTime.utc(2027, 1, 9)), isEmpty);
    },
  );

  test(
    'three of ten leaves seven and lookup isolates normalized phone numbers',
    () async {
      final result = await api.createBooking(request(3));
      expect(result.updatedTrip.remainingSeats, 7);
      expect((await current()).remainingSeats, 7);
      expect(result.booking.passengerName, 'ലക്ഷ്മി');
      expect(result.booking.createdAtUtc, now);
      expect(
        (await api.getBookings('+91 98765-43210')).single.id,
        result.booking.id,
      );
      expect(await api.getBookings('+44 7700 900123'), isEmpty);
    },
  );

  test('reject signed negative and control-containing phone inputs', () async {
    for (final input in ['-9876543210', '9876543210\n']) {
      await expectLater(
        api.createBooking(request(1, number: input)),
        throwsA(ShuttleException.invalidPhone),
      );
    }
  });

  test(
    'a slower request rechecks inventory after a later one finishes',
    () async {
      final gate = Completer<void>();
      var first = true;
      api = MockShuttleApi(
        clock: () => now,
        network: MockNetwork(
          fixedDelay: Duration.zero,
          shouldFail: () => false,
          wait: (_) async {
            if (first) {
              first = false;
              await gate.future;
            }
          },
        ),
      );
      final slow = api.createBooking(request(8));
      final fast = await api.createBooking(request(5));
      expect(fast.updatedTrip.remainingSeats, 5);
      gate.complete();
      await expectLater(slow, throwsA(ShuttleException.insufficientSeats));
      expect((await current()).remainingSeats, 5);
    },
  );

  test(
    'successful cancellation returns a cancelled reservation and restores inventory',
    () async {
      final result = await api.createBooking(request(10));
      final cancelled = await api.cancelBooking(result.booking.id);
      expect(cancelled.status, BookingStatus.cancelled);
      expect((await current()).remainingSeats, 10);
      await expectLater(
        api.cancelBooking(cancelled.id),
        throwsA(ShuttleException.alreadyCancelled),
      );
      expect((await current()).remainingSeats, 10);
    },
  );

  test('international phone with separators matches compact lookup', () async {
    final result = await api.createBooking(
      request(1, number: '+1 (202) 555-0123'),
    );
    expect(
      (await api.getBookings('+12025550123')).single.id,
      result.booking.id,
    );
  });

  for (final count in [-1, 0, 11]) {
    test('rejects $count seats without changing inventory', () async {
      await expectLater(
        api.createBooking(request(count)),
        throwsA(
          count <= 0
              ? ShuttleException.invalidSeats
              : ShuttleException.insufficientSeats,
        ),
      );
      expect((await current()).remainingSeats, 10);
      expect(await api.getBookings(phone), isEmpty);
    });
  }

  test('unknown route, trip and booking fail explicitly', () async {
    await expectLater(
      api.getTrips('missing', day),
      throwsA(ShuttleException.unknownRoute),
    );
    await expectLater(
      api.createBooking(request(1, id: 'missing')),
      throwsA(ShuttleException.unknownTrip),
    );
    await expectLater(
      api.cancelBooking('missing'),
      throwsA(ShuttleException.unknownBooking),
    );
  });

  test('full trips reject reservations', () async {
    final full = (await api.getTrips(route, day)).firstWhere((t) => t.isFull);
    await expectLater(
      api.createBooking(request(1, id: full.id)),
      throwsA(ShuttleException.insufficientSeats),
    );
  });

  test(
    'departure reached during latency rejects booking at exact instant',
    () async {
      advanceTo = trip.departureUtc;
      await expectLater(
        api.createBooking(request(1)),
        throwsA(ShuttleException.departed),
      );
      expect((await current()).remainingSeats, 10);
    },
  );

  test('past trip rejects booking', () async {
    now = trip.departureUtc.add(const Duration(microseconds: 1));
    await expectLater(
      api.createBooking(request(1)),
      throwsA(ShuttleException.departed),
    );
  });

  test('passenger validation protects API and lookup', () async {
    for (final name in [' ', '123', 'A\nB']) {
      await expectLater(
        api.createBooking(request(1, name: name)),
        throwsA(ShuttleException.invalidName),
      );
    }
    for (final value in [
      '',
      '123',
      '+012345678',
      '++123456789',
      'abcd',
      '+919876',
      '+1234567890123456',
    ]) {
      await expectLater(
        api.createBooking(request(1, number: value)),
        throwsA(ShuttleException.invalidPhone),
      );
      await expectLater(
        api.getBookings(value),
        throwsA(ShuttleException.invalidPhone),
      );
    }
    expect((await current()).remainingSeats, 10);
  });

  test('competing requests cannot oversell', () async {
    final attempts = [7, 6].map((n) => api.createBooking(request(n)));
    await expectLater(
      Future.wait(attempts),
      throwsA(ShuttleException.insufficientSeats),
    );
    final winner = (await api.getBookings(phone)).single;
    expect(winner.seats, anyOf(6, 7));
    expect((await current()).remainingSeats, 10 - winner.seats);
  });

  test('two concurrent valid requests exhaust inventory', () async {
    final results = await Future.wait([
      api.createBooking(request(6)),
      api.createBooking(request(4)),
    ]);
    expect(results.first.booking.id, isNot(results.last.booking.id));
    expect((await current()).remainingSeats, 0);
    expect(await api.getBookings(phone), hasLength(2));
  });

  test(
    'all calls simulate failures and mutations fail before writing',
    () async {
      fail = true;
      for (final call in [
        () => api.getRoutes(),
        () => api.getTrips(route, day),
        () => api.getBookings(phone),
        () => api.createBooking(request(3)),
      ]) {
        await expectLater(call(), throwsA(ShuttleException.network));
      }
      fail = false;
      expect(await api.getBookings(phone), isEmpty);
      expect((await current()).remainingSeats, 10);
      final result = await api.createBooking(request(3));
      fail = true;
      await expectLater(
        api.cancelBooking(result.booking.id),
        throwsA(ShuttleException.network),
      );
      fail = false;
      expect((await current()).remainingSeats, 7);
      expect(
        (await api.getBookings(phone)).single.status,
        BookingStatus.confirmed,
      );
    },
  );

  test(
    'concurrent cancellation releases seats once and preserves history',
    () async {
      final result = await api.createBooking(request(3));
      final id = result.booking.id;
      await expectLater(
        Future.wait([api.cancelBooking(id), api.cancelBooking(id)]),
        throwsA(ShuttleException.alreadyCancelled),
      );
      expect(
        (await api.getBookings(phone)).single.status,
        BookingStatus.cancelled,
      );
      expect((await current()).remainingSeats, 10);
      expect(result.booking.status, BookingStatus.confirmed);
      expect(result.updatedTrip.remainingSeats, 7);
    },
  );

  test('cannot cancel after departure during latency', () async {
    final result = await api.createBooking(request(3));
    advanceTo = trip.departureUtc.add(const Duration(seconds: 1));
    await expectLater(
      api.cancelBooking(result.booking.id),
      throwsA(ShuttleException.departed),
    );
    expect((await current()).remainingSeats, 7);
    expect(
      (await api.getBookings(phone)).single.status,
      BookingStatus.confirmed,
    );
  });

  test(
    'immutable lists, immutable old inventory and capacity guards',
    () async {
      final routes = await api.getRoutes();
      final trips = await api.getTrips(route, day);
      await api.createBooking(request(1));
      final bookings = await api.getBookings(phone);
      expect(routes.clear, throwsUnsupportedError);
      expect(trips.clear, throwsUnsupportedError);
      expect(bookings.clear, throwsUnsupportedError);
      expect(trips.singleWhere((t) => t.id == trip.id).remainingSeats, 10);
      expect(() => trip.withRemainingSeats(-1), throwsArgumentError);
      expect(
        () => trip.withRemainingSeats(trip.capacity + 1),
        throwsArgumentError,
      );
    },
  );
}
