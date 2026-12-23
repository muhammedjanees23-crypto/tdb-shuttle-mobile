import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/errors/shuttle_exception.dart';
import '../../../core/storage/trip_selection.dart';
import '../../../core/utils/ist_time.dart';
import '../../../models/booking_result.dart';
import '../../../models/shuttle_route.dart';
import '../../../models/trip.dart';
import '../../../repositories/trip_repository.dart';

enum LoadPhase { initial, loading, success, empty, error, refreshing }

enum TripAvailability { available, fullyBooked, departed }

@immutable
final class LoadState<T> {
  const LoadState._(this.phase, {this.items = const [], this.failure});

  factory LoadState._result(List<T> items) => LoadState._(
    items.isEmpty ? LoadPhase.empty : LoadPhase.success,
    items: List<T>.unmodifiable(items),
  );

  final LoadPhase phase;
  final List<T> items;
  final ShuttleException? failure;

  bool get busy => phase == LoadPhase.loading || phase == LoadPhase.refreshing;
}

final class TripsViewModel extends ChangeNotifier {
  TripsViewModel({
    required TripRepository repository,
    required AppClock clock,
    SelectionStore? store,
    TripSelection? initialLink,
  }) : _store = store,
       _pendingLink = initialLink,
       _repository = repository,
       _clock = clock {
    _updateDates();
  }

  final SelectionStore? _store;
  TripSelection? _pendingLink;
  final _history = <TripSelection>[];
  bool get canGoBack =>
      _history.isNotEmpty && _routes.phase == LoadPhase.success;
  TripSelection get _current => (route: _routeId!, date: _date);
  final TripRepository _repository;
  final AppClock _clock;
  bool _disposed = false;
  int _request = 0;
  LoadState<ShuttleRoute> _routes = const LoadState._(LoadPhase.initial);
  LoadState<Trip> _trips = const LoadState._(LoadPhase.initial);
  String? _routeId;
  List<DateTime> _dates = const [];
  late DateTime _date;

  LoadState<ShuttleRoute> get routes => _routes;
  LoadState<Trip> get trips => _trips;
  String? get selectedRouteId => _routeId;
  DateTime get selectedDate => _date;
  List<DateTime> get serviceDates => _dates;

  TripAvailability availability(Trip trip) {
    if (trip.hasDeparted(_clock())) return TripAvailability.departed;
    return trip.isFull
        ? TripAvailability.fullyBooked
        : TripAvailability.available;
  }

  // The screen needs one wake-up at the next departure or IST midnight.
  Duration get nextScheduleChange {
    final now = _clock().toUtc();
    final today = IstTime.serviceDate(now);
    if (today != _dates.first) return Duration.zero;
    final midnight = IstTime.departureUtc(
      today,
      0,
      0,
    ).add(const Duration(days: 1));
    for (final trip in _trips.items) {
      if (trip.departureUtc.isAfter(now) &&
          trip.departureUtc.isBefore(midnight)) {
        return trip.departureUtc.difference(now);
      }
    }
    return midnight.difference(now);
  }

  void scheduleChanged() {
    if (_disposed) return;
    if (_dates.first != IstTime.serviceDate(_clock())) {
      unawaited(onResume());
    } else {
      notifyListeners();
    }
  }

  void _updateDates() {
    final today = IstTime.serviceDate(_clock());
    if (_dates.isNotEmpty && _dates.first == today) return;
    final firstLoad = _dates.isEmpty;
    _dates = List.unmodifiable(
      List.generate(8, (i) => today.add(Duration(days: i))),
    );
    if (firstLoad || !_dates.contains(_date)) _date = today;
  }

  ShuttleException _failure(Object error) => switch (error) {
    ShuttleException failure => failure,
    TimeoutException() => ShuttleException.timeout,
    _ => ShuttleException.unexpected,
  };

  Future<void> initialize() async {
    if (_routes.phase == LoadPhase.initial) await refreshRoutes();
  }

  Future<void> refreshRoutes() async {
    if (_disposed || _routes.busy || _trips.busy) return;
    _routes = LoadState._(
      _routes.phase == LoadPhase.initial
          ? LoadPhase.loading
          : LoadPhase.refreshing,
    );
    _trips = const LoadState._(LoadPhase.initial);
    notifyListeners();
    try {
      final response = await _repository.getRoutes();
      if (_disposed) return;
      final result = response.where((r) => r.id.trim().isNotEmpty).toList();
      _updateDates();
      _routes = LoadState._result(result);
      if (result.isEmpty) {
        _routeId = null;
        notifyListeners();
        return;
      }
      if (_routeId == null) {
        final saved = _store?.read();
        if (saved != null) {
          _routeId = saved.route;
          if (_dates.contains(saved.date)) _date = saved.date;
        }
      }
      if (!result.any((r) => r.id == _routeId)) {
        _routeId = result
            .firstWhere((r) => r.id == 'NLK-PMB', orElse: () => result.first)
            .id;
      }
    } catch (error) {
      if (_disposed) return;
      _routes = LoadState._(LoadPhase.error, failure: _failure(error));
      notifyListeners();
      return;
    }
    final link = _pendingLink;
    _pendingLink = null;
    if (link != null && _valid(link)) _select(link);
    await _loadTrips();
  }

  bool _valid(TripSelection choice) =>
      _dates.contains(choice.date) &&
      _routes.items.any((r) => r.id == choice.route);

  bool _select(TripSelection choice) {
    if (choice == _current) return false;
    _history.add(_current);
    _routeId = choice.route;
    _date = choice.date;
    return true;
  }

  Future<void> openLink(TripSelection choice) async {
    if (_disposed) return;
    if (_routes.phase != LoadPhase.success) {
      _pendingLink = choice;
      if (!_routes.busy) await refreshRoutes();
      return;
    }
    final previous = _date;
    _updateDates();
    final changed = _valid(choice) && _select(choice);
    if (changed || previous != _date) await _loadTrips();
  }

  Future<void> back() async {
    if (_disposed || !canGoBack) return;
    _updateDates();
    while (_history.isNotEmpty) {
      final previous = _history.removeLast();
      if (!_valid(previous) || previous == _current) continue;
      _routeId = previous.route;
      _date = previous.date;
      await _loadTrips();
      return;
    }
    notifyListeners();
  }

  Future<void> selectRoute(String id) async {
    if (_disposed || _routeId == id || !_routes.items.any((r) => r.id == id)) {
      return;
    }
    _updateDates();
    _select((route: id, date: _date));
    await _loadTrips();
  }

  Future<void> selectDate(DateTime date) async {
    final day = IstTime.dateKey(date);
    if (_disposed || _routes.phase != LoadPhase.success) return;
    final previous = _date;
    final window = _dates;
    _updateDates();
    if (_dates.contains(day)) _select((route: _routeId!, date: day));
    if (_date == previous) {
      if (window != _dates) notifyListeners();
      return;
    }
    await _loadTrips();
  }

  void applyBooking(BookingResult result) {
    final updated = result.updatedTrip;
    if (_disposed ||
        updated.routeId != _routeId ||
        IstTime.serviceDate(updated.departureUtc) != _date) {
      return;
    }
    final index = _trips.items.indexWhere((trip) => trip.id == updated.id);
    if (index < 0) return;
    final items = _trips.items.toList()..[index] = updated;
    _trips = LoadState._result(items);
    notifyListeners();
  }

  Future<void> retry() async {
    if (_routes.phase == LoadPhase.error || _trips.phase == LoadPhase.error) {
      await refresh();
    }
  }

  Future<void> refresh() async {
    if (_disposed || _routes.busy || _trips.busy) return;
    if (_routes.phase != LoadPhase.success) {
      await refreshRoutes();
      return;
    }
    _updateDates();
    await _loadTrips(refreshing: true);
  }

  Future<void> onResume() async {
    if (_disposed || _routes.phase != LoadPhase.success) return;
    final previous = _date;
    final window = _dates;
    _updateDates();
    if (previous != _date) {
      // A pending request for yesterday must not block today's selection.
      await _loadTrips();
    } else if (_trips.busy || _trips.phase == LoadPhase.error) {
      if (window != _dates) notifyListeners();
    } else {
      await refresh();
    }
  }

  Future<void> _loadTrips({bool refreshing = false}) async {
    final id = _routeId!;
    final day = _date;
    final token = ++_request;
    if (!refreshing || _store?.read() != _current) {
      unawaited(_store?.save(_current));
    }
    _trips = LoadState._(refreshing ? LoadPhase.refreshing : LoadPhase.loading);
    notifyListeners();
    try {
      final result = await _repository.getTrips(id, day);
      if (_disposed || token != _request) return;
      final sorted =
          result
              .where(
                (t) =>
                    t.routeId == id &&
                    IstTime.serviceDate(t.departureUtc) == day,
              )
              .toList()
            ..sort((a, b) => a.departureUtc.compareTo(b.departureUtc));
      _trips = LoadState._result(sorted);
    } catch (error) {
      if (_disposed || token != _request) return;
      _trips = LoadState._(LoadPhase.error, failure: _failure(error));
    }
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
