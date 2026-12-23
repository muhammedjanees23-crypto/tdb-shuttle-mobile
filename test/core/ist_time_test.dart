import 'package:flutter_test/flutter_test.dart';
import 'package:tdb_shuttle_mobile/core/utils/ist_time.dart';

void main() {
  test('IST midnight crosses a UTC year boundary at 18:30', () {
    final midnight = DateTime.utc(2026, 12, 31, 18, 30);
    expect(
      IstTime.serviceDate(midnight.subtract(const Duration(microseconds: 1))),
      DateTime.utc(2026, 12, 31),
    );
    expect(IstTime.serviceDate(midnight), DateTime.utc(2027, 1, 1));
    expect(IstTime.departureUtc(DateTime.utc(2027, 1, 1), 0, 0), midnight);
  });

  test('IST leap day and early March service use calendar fields', () {
    expect(
      IstTime.serviceDate(DateTime.utc(2028, 2, 28, 19)),
      DateTime.utc(2028, 2, 29),
    );
    expect(
      IstTime.departureUtc(DateTime.utc(2028, 3, 1, 23), 5, 0),
      DateTime.utc(2028, 2, 29, 23, 30),
    );
  });
}
