import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/api/mock_shuttle_api.dart';
import 'package:tdb_shuttle_mobile/core/errors/shuttle_exception.dart';
import 'package:tdb_shuttle_mobile/features/booking/viewmodels/booking_view_model.dart';
import 'package:tdb_shuttle_mobile/models/booking_request.dart';
import 'package:tdb_shuttle_mobile/models/booking_result.dart';
import 'package:tdb_shuttle_mobile/models/trip.dart';
import 'package:tdb_shuttle_mobile/repositories/booking_repository.dart';

class _Recording extends Fake implements BookingRepository {
  _Recording(this.api);
  final MockShuttleApi api;
  final attempts = <BookingRequest>[];
  @override
  Future<BookingResult> createBooking(BookingRequest request) {
    attempts.add(request);
    return api.createBooking(request);
  }
}

void main() {
  const phone = '9876543210';
  final date = DateTime.utc(2027);
  late DateTime now;
  late MockShuttleApi api;
  late Trip trip;
  late _Recording repo;
  late BookingViewModel vm;
  late bool failBefore;
  late bool loseAfter;
  late bool offline;
  Future<Trip> current() async =>
      (await api.getTrips('NLK-PMB', date)).singleWhere((t) => t.id == trip.id);

  BookingRequest request({
    String key = 'a',
    int seats = 3,
    String name = 'Test',
    String number = phone,
    String? id,
  }) => BookingRequest(
    idempotencyKey: key,
    tripId: id ?? trip.id,
    passengerName: name,
    phone: number,
    seats: seats,
  );

  setUp(() async {
    now = date;
    failBefore = false;
    loseAfter = false;
    offline = false;
    api = MockShuttleApi(
      clock: () => now,
      network: MockNetwork(
        fixedDelay: Duration.zero,
        wait: (_) async {},
        shouldFail: () => failBefore,
        isOffline: () => offline,
        loseBookingResponse: () => loseAfter,
      ),
    );
    trip = (await api.getTrips(
      'NLK-PMB',
      date,
    )).firstWhere((t) => t.remainingSeats == 10);
    repo = _Recording(api);
    vm = BookingViewModel(trip: trip, repository: repo, clock: () => now);
    addTearDown(vm.dispose);
  });

  test(
    'concurrent normalized duplicate requests allocate once and return the same booking',
    () async {
      final results = await Future.wait([
        api.createBooking(request()),
        api.createBooking(request(number: '+91 98765 43210', name: ' Test ')),
      ]);
      expect(results.first.booking.id, results.last.booking.id);
      expect((await current()).remainingSeats, 7);
      expect(await api.getBookings(phone), hasLength(1));
    },
  );

  test(
    'conflicting trip, passenger, phone or quantity cannot reuse a key',
    () async {
      await api.createBooking(request());
      for (final conflict in [
        request(id: 'other'),
        request(name: 'Someone else'),
        request(number: '9876543211'),
        request(seats: 1),
      ]) {
        await expectLater(
          api.createBooking(conflict),
          throwsA(ShuttleException.conflictingRequest),
        );
      }
      await expectLater(
        api.createBooking(request(key: '')),
        throwsA(ShuttleException.invalidKey),
      );
      expect((await current()).remainingSeats, 7);
    },
  );

  test(
    'double submit suppressed, definite failure keeps key until payload changes',
    () async {
      failBefore = true;
      await Future.wait([vm.submit('Test', phone), vm.submit('Test', phone)]);
      expect(repo.attempts, hasLength(1));
      expect(vm.locked, isFalse);
      await vm.submit('Test', '+91$phone');
      expect(
        repo.attempts.last.idempotencyKey,
        repo.attempts.first.idempotencyKey,
      );
      vm.changeSeats(2);
      failBefore = false;
      final success = await vm.submit('Test', phone);
      expect(
        repo.attempts.last.idempotencyKey,
        isNot(repo.attempts.first.idempotencyKey),
      );
      expect(success!.updatedTrip.remainingSeats, 7);
    },
  );

  test(
    'lost reply followed by offline retry and departure resolves original reservation',
    () async {
      vm.changeSeats(9);
      loseAfter = true;
      expect(await vm.submit('Test', phone), isNull);
      expect(vm.unresolved, isTrue);
      final original = (await api.getBookings(phone)).single;
      expect((await current()).remainingSeats, 0);
      vm.changeSeats(-1);
      expect(vm.quantity, 10);
      offline = true;
      await vm.submit('Changed', phone);
      expect(vm.unresolved, isTrue);
      offline = false;
      await vm.submit('Changed', '9876543211');
      expect(vm.failure, ShuttleException.outcomeUnknown);
      expect(repo.attempts, everyElement(same(repo.attempts.first)));
      now = trip.departureUtc;
      loseAfter = false;
      final recovered = await vm.submit('Test', phone);
      expect(recovered!.booking.id, original.id);
      expect(repo.attempts.map((a) => a.idempotencyKey).toSet(), hasLength(1));
      expect(await api.getBookings(phone), hasLength(1));
      expect((await current()).remainingSeats, 0);
    },
  );

  test(
    'replaying after another booking or cancellation returns live inventory',
    () async {
      final first = await api.createBooking(request());
      await api.createBooking(request(key: 'b'));
      expect(
        (await api.createBooking(request())).updatedTrip.remainingSeats,
        4,
      );
      await api.cancelBooking(first.booking.id);
      expect(
        (await api.createBooking(request())).updatedTrip.remainingSeats,
        7,
      );
      expect((await current()).remainingSeats, 7);
    },
  );
}
