import 'package:flutter_kaiyaletz/core/utils/units.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('imperial formatting', () {
    test('wall lengths in feet and inches, 1/8" steps', () {
      expect(Units.length(3984, units: UnitSystem.imperial), "13' 0 7/8\"");
      expect(Units.length(2285, units: UnitSystem.imperial), "7' 6\"");
      expect(Units.length(305, units: UnitSystem.imperial), "1' 0\"");
      expect(Units.length(190, units: UnitSystem.imperial), '7 1/2"');
    });

    test('cabinet sizes in inches', () {
      expect(Units.size(762, units: UnitSystem.imperial), '30"');
      expect(Units.size(876, units: UnitSystem.imperial), '34 1/2"');
      expect(Units.sizes(762, 876, 610, units: UnitSystem.imperial), '30 × 34 1/2 × 24 in');
    });
  });

  group('metric formatting', () {
    test('walls in metres, cabinets in mm', () {
      expect(Units.length(3984, units: UnitSystem.metric), '3.98 m');
      expect(Units.size(762, units: UnitSystem.metric), '762 mm');
      expect(Units.sizes(762, 876, 610, units: UnitSystem.metric), '762 × 876 × 610 mm');
    });
  });

  group('parsing', () {
    int? imp(String s) => Units.parse(s, units: UnitSystem.imperial);
    int? met(String s) => Units.parse(s, units: UnitSystem.metric);

    test('imperial forms', () {
      expect(imp("13' 0 7/8\""), closeTo(3984, 2)); // 1/8" ≈ 3 mm steps
      expect(imp('13ft 1in'), 3988);
      expect(imp('30'), 762); // bare number = inches
      expect(imp('34.5'), 876);
      expect(imp('7 1/2'), 191);
      expect(imp('3/4'), 19);
      expect(imp("8'"), 2438);
      expect(imp('abc'), isNull);
      expect(imp('1/0'), isNull);
      expect(imp(''), isNull);
    });

    test('metric forms', () {
      expect(met('3984'), 3984);
      expect(met('3984 mm'), 3984);
      expect(met('398.4 cm'), 3984);
      expect(met('3.98 m'), 3980);
      expect(met('12 ft'), isNull);
    });

    test('feet + inches boxes round-trip within 1/8"', () {
      for (final mm in [0, 19, 762, 2285, 3984, 9999]) {
        final (ft, inch) = Units.toFeetInches(mm);
        expect((Units.fromFeetInches(ft, inch) - mm).abs(), lessThanOrEqualTo(2));
      }
    });
  });

  group('inch box', () {
    test('shows fractions, not decimals', () {
      expect(Units.inchText(10.125), '10 1/8');
      expect(Units.inchText(10.5), '10 1/2');
      expect(Units.inchText(0), '0');
      expect(Units.inchText(0.375), '3/8');
    });

    test('reads decimals, fractions and mixed numbers', () {
      expect(Units.parseInches('10 1/8'), 10.125);
      expect(Units.parseInches('10.125'), 10.125);
      expect(Units.parseInches(' 3/4 '), 0.75);
      expect(Units.parseInches(''), 0);
      expect(Units.parseInches('10 1/'), isNull);
      expect(Units.parseInches('1/0'), isNull);
    });
  });
}
