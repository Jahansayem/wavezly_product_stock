import 'package:flutter_test/flutter_test.dart';
import 'package:wavezly/utils/number_formatter.dart';

void main() {
  group('formatTaka', () {
    final cases = <num, String>{
      0: '০ ৳',
      -0.0: '০ ৳',
      0.004: '০ ৳',
      50: '৫০ ৳',
      -50: '-৫০ ৳',
      5000: '৫,০০০ ৳',
      4570.0: '৪,৫৭০ ৳',
      123456: '১,২৩,৪৫৬ ৳',
      1234567: '১২,৩৪,৫৬৭ ৳',
      123456789: '১২,৩৪,৫৬,৭৮৯ ৳',
      12.5: '১২.৫০ ৳',
      1234.567: '১,২৩৪.৫৭ ৳',
      -1500.25: '-১,৫০০.২৫ ৳',
      99.999: '১০০ ৳',
    };
    cases.forEach((input, expected) {
      test('$input → $expected', () => expect(formatTaka(input), expected));
    });

    test('never contains Latin digits', () {
      for (final v in [0, 7, 4570.0, 1234567.89, -3]) {
        expect(formatTaka(v), isNot(matches(RegExp(r'[0-9]'))));
      }
    });
  });

  group('formatCount', () {
    test('20 → ২০ টি', () => expect(formatCount(20), '২০ টি'));
    test('1500 → ১,৫০০ টি', () => expect(formatCount(1500), '১,৫০০ টি'));
    test('custom unit', () => expect(formatCount(3, unit: 'জন'), '৩ জন'));
    test('fractional', () => expect(formatCount(2.5, unit: 'কেজি'), '২.৫০ কেজি'));
    test('no unit', () => expect(formatCount(0, unit: ''), '০'));
  });
}
