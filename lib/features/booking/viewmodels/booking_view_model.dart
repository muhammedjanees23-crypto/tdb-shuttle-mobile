import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../core/errors/shuttle_exception.dart';
import '../../../core/utils/booking_validator.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/booking_request.dart';
import '../../../models/booking_result.dart';
import '../../../models/trip.dart';
import '../../../repositories/booking_repository.dart';

final class BookingViewModel extends ChangeNotifier {
  BookingViewModel({
    required this.trip,
    required BookingRepository repository,
    required AppClock clock,
  }) : _repository = repository,
       _clock = clock {
    final remaining = trip.departureUtc.difference(clock());
    if (remaining > Duration.zero) {
      _departure = Timer(remaining, notifyListeners);
    }
  }

  final Trip trip;
  final BookingRepository _repository;
  final AppClock _clock;
  Timer? _departure;
  bool _disposed = false;
  bool _busy = false;
  bool _confirmed = false;
  BookingRequest? _attempt;
  bool _unresolved = false;
  int _quantity = 1;
  ShuttleException? _failure;

  int get quantity => _quantity;
  bool get busy => _busy;
  bool get unresolved => _unresolved;
  bool get locked => _busy || _unresolved;
  bool get departed => trip.hasDeparted(_clock());
  bool get canSubmit =>
      !_disposed &&
      !_busy &&
      !_confirmed &&
      (_unresolved || trip.isBookable(_clock()));
  ShuttleException? get failure => _failure;

  void changeSeats(int by) {
    if (locked || !canSubmit || by == 0) return;
    final next = _quantity + by;
    if (next < 1 || next > trip.remainingSeats) return;
    _quantity = next;
    _failure = null;
    notifyListeners();
  }

  Future<BookingResult?> submit(String name, String phone) async {
    if (_disposed || _busy || _confirmed) return null;
    if (!canSubmit) {
      notifyListeners();
      return null;
    }
    _busy = true;
    _failure = null;
    notifyListeners();
    try {
      if (!_unresolved) {
        BookingValidator.seats(_quantity, trip.remainingSeats);
        final passenger = BookingValidator.name(name);
        final number = BookingValidator.phone(phone);
        final previous = _attempt;
        if (previous == null ||
            previous.passengerName != passenger ||
            previous.phone != number ||
            previous.seats != _quantity) {
          _attempt = BookingRequest(
            idempotencyKey: const Uuid().v4(),
            tripId: trip.id,
            passengerName: passenger,
            phone: number,
            seats: _quantity,
          );
        }
      }
      final result = await _repository.createBooking(_attempt!);
      _unresolved = false;
      _confirmed = true;
      return result;
    } on ShuttleException catch (error) {
      // A failed retry cannot establish whether the original write succeeded.
      if (error == ShuttleException.outcomeUnknown) _unresolved = true;
      _failure = _unresolved ? ShuttleException.outcomeUnknown : error;
    } on Exception {
      _unresolved = _attempt != null;
      _failure = _unresolved
          ? ShuttleException.outcomeUnknown
          : ShuttleException.unexpected;
    } finally {
      _busy = false;
      if (!_disposed) notifyListeners();
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;
    _departure?.cancel();
    super.dispose();
  }
}
