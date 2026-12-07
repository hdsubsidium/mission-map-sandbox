import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/geometry/distance_format.dart';

void main() {
  group('formatDistance', () {
    test('zero is plain metres', () {
      expect(formatDistance(0), '0 m');
    });

    test('sub-kilometre values round to whole metres', () {
      expect(formatDistance(12.4), '12 m');
      expect(formatDistance(12.6), '13 m');
      expect(formatDistance(999.4), '999 m');
    });

    test('kilometre values keep two decimals below ten kilometres', () {
      expect(formatDistance(1000), '1.00 km');
      expect(formatDistance(1234), '1.23 km');
      expect(formatDistance(9994), '9.99 km');
    });

    test('large values keep one decimal', () {
      expect(formatDistance(12345), '12.3 km');
      expect(formatDistance(1234567), '1234.6 km');
    });

    test('negative input is clamped to zero rather than printed', () {
      expect(formatDistance(-12), '0 m');
    });

    test('non-finite input returns a placeholder', () {
      expect(formatDistance(double.nan), '—');
      expect(formatDistance(double.infinity), '—');
    });

    test('places a single space between number and unit', () {
      expect(formatDistance(950), '950 m');
      expect(formatDistance(2500), '2.50 km');
    });
  });

  group('formatDuration', () {
    test('under a minute shows seconds', () {
      expect(formatDuration(const Duration(seconds: 0)), '0 s');
      expect(formatDuration(const Duration(seconds: 45)), '45 s');
    });

    test('minutes and seconds are separated', () {
      expect(formatDuration(const Duration(seconds: 90)), '1 min 30 s');
      expect(formatDuration(const Duration(minutes: 5)), '5 min');
      expect(formatDuration(const Duration(seconds: 59)), '59 s');
    });

    test('hours keep two-digit minutes', () {
      expect(
        formatDuration(const Duration(hours: 1, minutes: 2)),
        '1 h 02 min',
      );
      expect(formatDuration(const Duration(hours: 2)), '2 h');
      expect(
        formatDuration(const Duration(hours: 1, minutes: 5, seconds: 9)),
        '1 h 05 min',
      );
    });

    test('null duration renders as an em dash', () {
      expect(formatDuration(null), '—');
    });

    test('negative durations render as an em dash', () {
      expect(formatDuration(const Duration(seconds: -3)), '—');
    });
  });

  group('formatCoordinate', () {
    test('pairs are printed with one decimal and a separator', () {
      expect(formatCoordinate(123.456, -7.89), '123.5, -7.9');
    });
  });

  group('formatArea', () {
    test('small areas use square metres', () {
      expect(formatArea(950), '950 m²');
    });

    test('large areas use hectares', () {
      expect(formatArea(10000), '1.00 ha');
      expect(formatArea(24500), '2.45 ha');
    });
  });

  group('stableZoom', () {
    test('clamps out-of-range and non-finite scales', () {
      expect(stableZoom(1.5), 1.5);
      expect(stableZoom(0.05), 0.2);
      expect(stableZoom(12.0), 6.0);
      expect(stableZoom(double.nan), 0.2);
      expect(stableZoom(double.infinity), 0.2);
    });
  });
}
