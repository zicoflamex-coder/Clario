import 'package:flutter_test/flutter_test.dart';
import 'package:clario/task_utils.dart';

void main() {
  group('ISO date validation', () {
    test('accepts valid leap and ordinary dates', () {
      expect(isValidIsoDate('2024-02-29'), isTrue);
      expect(isValidIsoDate('2026-12-26'), isTrue);
    });
    test('rejects overflow dates and malformed values', () {
      expect(isValidIsoDate('2026-02-29'), isFalse);
      expect(isValidIsoDate('2026-04-31'), isFalse);
      expect(isValidIsoDate('2026-02-30'), isFalse);
      expect(isValidIsoDate('2026-13-01'), isFalse);
      expect(isValidIsoDate('26-12-2026'), isFalse);
      expect(isValidIsoDate(''), isFalse);
    });
  });
}
