import '../models/vec2.dart';
import '../models/waypoint.dart';
import 'geometry.dart';

/// One leg of the route, between two consecutive waypoints.
class RouteSegment {
  const RouteSegment({
    required this.index,
    required this.from,
    required this.to,
    required this.length,
  });

  /// Zero-based position of the leg in the route.
  final int index;
  final Waypoint from;
  final Waypoint to;
  final double length;

  String get label => '${from.label} → ${to.label}';
}

/// Derived numbers for the current waypoint order.
///
/// Everything here is pure arithmetic over the fictional metre grid; there is
/// no terrain, no detours and no real-world projection involved.
class RouteMetrics {
  RouteMetrics._({
    required this.waypoints,
    required this.segments,
    required this.totalDistance,
    required this.estimatedDuration,
    required this.centroid,
    required this.cumulativeDistances,
  });

  final List<Waypoint> waypoints;
  final List<RouteSegment> segments;
  final double totalDistance;
  final Duration? estimatedDuration;
  final Vec2? centroid;

  /// Distance covered after every waypoint, starting at zero.
  final List<double> cumulativeDistances;

  factory RouteMetrics.fromWaypoints(
    List<Waypoint> waypoints, {
    double? cruiseSpeedMps = 1.4,
  }) {
    final segments = <RouteSegment>[];
    final cumulative = <double>[0];
    var total = 0.0;
    for (var i = 0; i < waypoints.length - 1; i++) {
      final from = waypoints[i];
      final to = waypoints[i + 1];
      final length = from.position.distanceTo(to.position);
      segments.add(RouteSegment(index: i, from: from, to: to, length: length));
      total += length;
      cumulative.add(total);
    }

    Duration? duration;
    if (cruiseSpeedMps != null &&
        cruiseSpeedMps.isFinite &&
        cruiseSpeedMps > 0 &&
        total > 0) {
      duration = Duration(
        microseconds: (total / cruiseSpeedMps * 1000000).round(),
      );
    } else if (total == 0) {
      duration = Duration.zero;
    }

    Vec2? centroid;
    if (waypoints.isNotEmpty) {
      var sx = 0.0;
      var sy = 0.0;
      for (final wp in waypoints) {
        sx += wp.position.x;
        sy += wp.position.y;
      }
      centroid = Vec2(sx / waypoints.length, sy / waypoints.length);
    }

    return RouteMetrics._(
      waypoints: List<Waypoint>.unmodifiable(waypoints),
      segments: List<RouteSegment>.unmodifiable(segments),
      totalDistance: total,
      estimatedDuration: duration,
      centroid: centroid,
      cumulativeDistances: List<double>.unmodifiable(cumulative),
    );
  }

  bool get isEmpty => segments.isEmpty;

  /// Mean leg length; zero for a route with fewer than two waypoints.
  double get averageSegmentLength =>
      segments.isEmpty ? 0 : totalDistance / segments.length;

  double get longestSegment => segments.isEmpty
      ? 0
      : segments.map((s) => s.length).reduce((a, b) => a > b ? a : b);

  /// Distance covered when reaching waypoint [index].
  double distanceAt(int index) {
    if (index < 0 || index >= cumulativeDistances.length) {
      throw RangeError.index(index, cumulativeDistances, 'index');
    }
    return cumulativeDistances[index];
  }

  List<String> segmentLabels() => [for (final s in segments) s.label];

  /// True when [point] lies within [tolerance] map units of the route.
  bool routeContainsPoint(Vec2 point, {double tolerance = 0.5}) {
    if (waypoints.isEmpty) return false;
    if (waypoints.length == 1) {
      return waypoints.first.position.distanceTo(point) <= tolerance;
    }
    for (final segment in segments) {
      if (distancePointToSegment(
            point,
            segment.from.position,
            segment.to.position,
          ) <=
          tolerance) {
        return true;
      }
    }
    return false;
  }
}
