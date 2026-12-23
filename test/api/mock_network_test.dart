import 'dart:math';
import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/api/mock_network.dart';
import 'package:tdb_shuttle_mobile/core/errors/shuttle_exception.dart';

class _BoundaryRandom implements Random {
  _BoundaryRandom(this.high);
  final bool high;
  @override
  int nextInt(int max) => high ? max - 1 : 0;
  @override
  double nextDouble() => high ? 0.2 : 0.199;
  @override
  bool nextBool() => high;
}

void main() {
  test('inclusive latency range and default 20 percent threshold', () async {
    final waits = <int>[];
    MockNetwork network(bool high) => MockNetwork(
      random: _BoundaryRandom(high),
      wait: (duration) async => waits.add(duration.inMilliseconds),
    );
    await expectLater(
      network(false).simulate(),
      throwsA(ShuttleException.network),
    );
    await network(true).simulate();
    expect(waits, [200, 1500]);
  });

  test('fixed latency and configurable failure rate', () async {
    for (final rate in [0.0, 1.0]) {
      final network = MockNetwork(
        failureRate: rate,
        fixedDelay: Duration.zero,
        random: _BoundaryRandom(false),
        wait: (delay) async => expect(delay, Duration.zero),
      );
      if (rate == 0) {
        await network.simulate();
      } else {
        await expectLater(
          network.simulate(),
          throwsA(ShuttleException.network),
        );
      }
    }
    for (final rate in [-0.1, 1.1, double.nan]) {
      expect(() => MockNetwork(failureRate: rate), throwsArgumentError);
    }
  });
}
