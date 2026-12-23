import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/errors/shuttle_exception.dart';
import '../../../core/utils/booking_validator.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/booking.dart';
import '../../../models/booking_result.dart';
import '../../../repositories/booking_repository.dart';

class MyBookingsViewModel extends ChangeNotifier {
  MyBookingsViewModel({
    required BookingRepository repository,
    required AppClock clock,
    required ValueChanged<BookingResult> onCancelled,
  }) : _repository = repository,
       _clock = clock,
       _onCancelled = onCancelled;
  final BookingRepository _repository;
  final AppClock _clock;
  final ValueChanged<BookingResult> _onCancelled;
  Timer? _boundary;
  int _request = 0;
  bool _disposed = false;
  List<Booking>? _items;
  List<Booking>? get items => _items;
  bool _loading = false;
  bool get loading => _loading;
  String? _pending;
  String? get pending => _pending;
  ShuttleException? _error;
  ShuttleException? get error => _error;
  String? _failedId;
  String? get failedId => _failedId;

  bool departed(Booking item) => !item.departureUtc.isAfter(_clock());

  void _reset() {
    _boundary?.cancel();
    _request++;
    _items = null;
    _error = null;
    _failedId = null;
    _loading = false;
  }

  void clear() {
    if (_pending != null) return;
    _reset();
    notifyListeners();
  }

  Future<void> lookup(String input) async {
    if (_pending != null || _loading) return;
    _reset();
    final request = _request;
    _loading = true;
    notifyListeners();
    try {
      final results = await _repository.getBookings(
        BookingValidator.phone(input),
      );
      if (request != _request) return;
      _items = List.unmodifiable(results.reversed);
    } catch (e) {
      if (request != _request) return;
      _error = e is ShuttleException ? e : ShuttleException.unexpected;
    }
    _loading = false;
    updateDepartures();
  }

  void updateDepartures() {
    _boundary?.cancel();
    final now = _clock();
    DateTime? next;
    for (final b in _items ?? const <Booking>[]) {
      if (b.status == BookingStatus.confirmed &&
          b.departureUtc.isAfter(now) &&
          (next == null || b.departureUtc.isBefore(next))) {
        next = b.departureUtc;
      }
    }
    if (next != null) _boundary = Timer(next.difference(now), updateDepartures);
    notifyListeners();
  }

  Future<void> cancel(Booking item) async {
    if (_disposed ||
        _pending != null ||
        item.status != BookingStatus.confirmed ||
        _items?.contains(item) != true) {
      return;
    }
    if (departed(item)) {
      updateDepartures();
      return;
    }
    final before = _items!;
    _pending = item.id;
    _error = null;
    _failedId = null;
    _items = List.unmodifiable(
      before.map((b) => b == item ? b.cancelled() : b),
    );
    notifyListeners();
    BookingResult? result;
    try {
      result = await _repository.cancelBooking(item.id);
    } catch (e) {
      if (_disposed) return;
      if (e != ShuttleException.alreadyCancelled) {
        _items = before;
        _failedId = item.id;
        _error = e is ShuttleException ? e : ShuttleException.unexpected;
      }
    }
    if (result != null) _onCancelled(result);
    if (_disposed) return;
    _pending = null;
    updateDepartures();
  }

  @override
  void dispose() {
    _disposed = true;
    _request++;
    _boundary?.cancel();
    super.dispose();
  }
}
