import 'dart:async';
import 'dart:math';

import '../core/errors/shuttle_exception.dart';

/// Supply a fixed delay, custom wait function or scripted failures in tests.
final class MockNetwork {
  static const _minMs = 200;
  static const _maxMs = 1500;

  MockNetwork({
    this.failureRate = 0.2,
    this.fixedDelay,
    this.timeout = const Duration(seconds: 10),
    this.isOffline,
    this.shouldFail,
    this.loseBookingResponse,
    Future<void> Function(Duration)? wait,
    Random? random,
  }) : _wait = wait,
       _random = random ?? Random() {
    if (!failureRate.isFinite || failureRate < 0 || failureRate > 1) {
      throw ArgumentError.value(failureRate, 'failureRate');
    }
    if (timeout <= Duration.zero) {
      throw ArgumentError.value(timeout, 'timeout');
    }
    if (fixedDelay?.isNegative ?? false) {
      throw ArgumentError('Negative latency.');
    }
  }

  final double failureRate;
  final Duration? fixedDelay;
  final Duration timeout;
  final bool Function()? isOffline;
  final bool Function()? shouldFail;

  /// Drop a committed result, including a reply to a same-key retry.
  final bool Function()? loseBookingResponse;
  final Future<void> Function(Duration)? _wait;
  final Random _random;

  Future<void> simulate() async {
    if (isOffline?.call() ?? false) throw ShuttleException.offline;
    final delay =
        fixedDelay ??
        Duration(milliseconds: _minMs + _random.nextInt(_maxMs - _minMs + 1));
    // Only race the pre-mutation wait. A timeout on an entire booking Future
    // could leave its inventory write running after a reported failure.
    final exceedsDeadline = delay >= timeout;
    final duration = exceedsDeadline ? timeout : delay;
    final wait = _wait;
    if (wait == null) {
      await Future<void>.delayed(duration);
    } else {
      try {
        await wait(duration).timeout(timeout);
      } on TimeoutException {
        throw ShuttleException.timeout;
      }
    }
    if (exceedsDeadline) throw ShuttleException.timeout;
    if (isOffline?.call() ?? false) throw ShuttleException.offline;
    if (shouldFail?.call() ?? (_random.nextDouble() < failureRate)) {
      throw ShuttleException.network;
    }
  }
}
