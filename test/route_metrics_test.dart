import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/geometry/route_metrics.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/models/waypoint.dart';

Waypoint wp(String id, double x, double y) =>
    Waypoint(id: id, label: id.toUpperCase(), position: Vec2(x, y));

void main() {
  group('RouteMetrics', () {
    test('an empty route has no segments and zero distance', () {
      final metrics = RouteMetrics.fromWaypoints(const []);
      expect(metrics.segments, isEmpty);
      expect(metrics.totalDistance, 0);
      expect(metrics.estimatedDuration, Duration.zero);
      expect(metrics.centroid, isNull);
      expect(metrics.longestSegment, 0);
    });

    test('a single waypoint has no segments', () {
      final metrics = RouteMetrics.fromWaypoints([wp('a', 10, 10)]);
      expect(metrics.segments, isEmpty);
      expect(metrics.totalDistance, 0);
      expect(metrics.centroid, const Vec2(10, 10));
    });

    test('two waypoints produce one segment of the right length', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 3, 4),
      ]);
      expect(metrics.segments, hasLength(1));
      expect(metrics.segments.single.length, closeTo(5, 1e-12));
      expect(metrics.totalDistance, closeTo(5, 1e-12));
      expect(metrics.segments.single.from.id, 'a');
      expect(metrics.segments.single.to.id, 'b');
      expect(metrics.segments.single.index, 0);
    });

    test('three waypoints sum both legs', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 3, 4),
        wp('c', 3, 14),
      ]);
      expect(metrics.segments, hasLength(2));
      expect(metrics.totalDistance, closeTo(15, 1e-12));
      expect(metrics.averageSegmentLength, closeTo(7.5, 1e-12));
      expect(metrics.longestSegment, closeTo(10, 1e-12));
    });

    test('cumulative distance is reported per waypoint', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 6, 8),
        wp('c', 6, 8),
      ]);
      expect(metrics.distanceAt(0), 0);
      expect(metrics.distanceAt(1), closeTo(10, 1e-12));
      expect(metrics.distanceAt(2), closeTo(10, 1e-12));
      expect(() => metrics.distanceAt(5), throwsRangeError);
    });

    test('estimated duration divides distance by cruise speed', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 0, 140),
      ], cruiseSpeedMps: 1.4);
      expect(metrics.estimatedDuration, const Duration(seconds: 100));
    });

    test('a zero speed yields a null estimate instead of infinity', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 0, 140),
      ], cruiseSpeedMps: 0);
      expect(metrics.estimatedDuration, isNull);
    });

    test('non-finite cruise speeds yield a null estimate', () {
      final infMetrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 0, 140),
      ], cruiseSpeedMps: double.infinity);
      final nanMetrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 0, 140),
      ], cruiseSpeedMps: double.nan);
      expect(infMetrics.estimatedDuration, isNull);
      expect(nanMetrics.estimatedDuration, isNull);
    });

    test('centroid is the mean of the waypoints', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 10, 0),
        wp('c', 5, 30),
      ]);
      expect(metrics.centroid, const Vec2(5, 10));
    });

    test('segment labels follow the waypoint order', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 10, 0),
        wp('c', 10, 10),
      ]);
      expect(metrics.segmentLabels(), ['A → B', 'B → C']);
    });
  });

  group('routeContainsPoint', () {
    test('reports a point that lies on the route', () {
      final metrics = RouteMetrics.fromWaypoints([
        wp('a', 0, 0),
        wp('b', 10, 0),
      ]);
      expect(
        metrics.routeContainsPoint(const Vec2(5, 0), tolerance: 0.5),
        isTrue,
      );
      expect(
        metrics.routeContainsPoint(const Vec2(5, 2), tolerance: 0.5),
        isFalse,
      );
    });

    test('a single waypoint route contains only that point', () {
      final metrics = RouteMetrics.fromWaypoints([wp('a', 4, 4)]);
      expect(
        metrics.routeContainsPoint(const Vec2(4.2, 4), tolerance: 0.3),
        isTrue,
      );
    });
  });
}
