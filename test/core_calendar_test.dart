import 'package:flutter_test/flutter_test.dart';
import 'package:clario/core.dart';

void main() {
  group('Jalali calendar conversion', () {
    test('converts the first day of 1403 to Gregorian', () {
      expect(toJalali(DateTime(2024, 3, 20)), [1403, 1, 1]);
    });

    test('converts the first day of 1403 back to Gregorian', () {
      expect(jToG(1403, 1, 1), DateTime(2024, 3, 20));
    });

    test('round-trips representative dates', () {
      final dates = [
        DateTime(2024, 3, 20),
        DateTime(2024, 8, 15),
        DateTime(2025, 3, 20),
        DateTime(2025, 12, 31),
      ];

      for (final date in dates) {
        final jalali = toJalali(date);
        expect(jToG(jalali[0], jalali[1], jalali[2]), date);
      }
    });
  });

  group('Persian digit helpers', () {
    test('formats ASCII digits as Persian digits', () {
      expect(fa('Clario 1403/01/02'), 'Clario ۱۴۰۳/۰۱/۰۲');
    });

    test('normalizes Persian digits to ASCII', () {
      expect(en('۱۴۰۳/۰۱/۰۲'), '1403/01/02');
    });
  });
}
