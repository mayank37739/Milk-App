import 'package:flutter_test/flutter_test.dart';

import 'package:milk_app/billing.dart';

void main() {
  test('wrap cycle before its start belongs to the previous cycle', () {
    final cycle = cycleBoundsFor(DateTime(2026, 1, 3), 5, 4);
    expect(cycle.start, DateTime(2025, 12, 5));
    expect(cycle.end, DateTime(2026, 1, 4));
  });

  test('wrap cycle after its start belongs to the next cycle', () {
    final cycle = cycleBoundsFor(DateTime(2026, 1, 10), 5, 4);
    expect(cycle.start, DateTime(2026, 1, 5));
    expect(cycle.end, DateTime(2026, 2, 4));
  });

  test('clamps configured day to the month end', () {
    expect(clampDate(2026, 2, 31), DateTime(2026, 2, 28));
  });
}
