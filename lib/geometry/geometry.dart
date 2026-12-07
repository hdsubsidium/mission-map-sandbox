import 'dart:math' as math;

import '../models/vec2.dart';

/// Axis-aligned bounding box in map coordinates.
class MapBounds {
  const MapBounds(this.minX, this.minY, this.maxX, this.maxY);

  final double minX;
  final double minY;
  final double maxX;
  final double maxY;

  static const MapBounds empty = MapBounds(0, 0, 0, 0);

  bool get hasArea => maxX > minX && maxY > minY;

  double get width => maxX - minX;

  double get height => maxY - minY;

  Vec2 get center => Vec2((minX + maxX) / 2, (minY + maxY) / 2);

  MapBounds union(MapBounds other) => MapBounds(
    math.min(minX, other.minX),
    math.min(minY, other.minY),
    math.max(maxX, other.maxX),
    math.max(maxY, other.maxY),
  );

  MapBounds padded(double amount) =>
      MapBounds(minX - amount, minY - amount, maxX + amount, maxY + amount);

  bool contains(Vec2 p) =>
      p.x >= minX && p.x <= maxX && p.y >= minY && p.y <= maxY;

  @override
  bool operator ==(Object other) =>
      other is MapBounds &&
      other.minX == minX &&
      other.minY == minY &&
      other.maxX == maxX &&
      other.maxY == maxY;

  @override
  int get hashCode => Object.hash(minX, minY, maxX, maxY);

  @override
  String toString() => 'MapBounds($minX, $minY, $maxX, $maxY)';
}

/// Sum of the lengths of every edge of [points].
///
/// With `closed: true` the edge from the last point back to the first is
/// included, which is what zone outlines need.
double polylineLength(List<Vec2> points, {bool closed = false}) {
  if (points.length < 2) return 0;
  var total = 0.0;
  for (var i = 0; i < points.length - 1; i++) {
    total += points[i].distanceTo(points[i + 1]);
  }
  if (closed) total += points.last.distanceTo(points.first);
  return total;
}

/// One entry per edge; includes the closing edge when [closed] is set.
List<double> segmentLengths(List<Vec2> points, {bool closed = false}) {
  if (points.length < 2) return const [];
  final lengths = <double>[
    for (var i = 0; i < points.length - 1; i++)
      points[i].distanceTo(points[i + 1]),
  ];
  if (closed) lengths.add(points.last.distanceTo(points.first));
  return lengths;
}

/// Shortest distance from [p] to the segment `a..b`.
double distancePointToSegment(Vec2 p, Vec2 a, Vec2 b) {
  final ab = b - a;
  final lengthSquared = ab.x * ab.x + ab.y * ab.y;
  if (lengthSquared == 0) return p.distanceTo(a);
  final ap = p - a;
  var t = (ap.x * ab.x + ap.y * ab.y) / lengthSquared;
  t = t.clamp(0.0, 1.0);
  return p.distanceTo(a + ab * t);
}

/// True when the closed segments `a..b` and `c..d` share at least one point.
bool segmentsIntersect(Vec2 a, Vec2 b, Vec2 c, Vec2 d) {
  final d1 = _cross(c, d, a);
  final d2 = _cross(c, d, b);
  final d3 = _cross(a, b, c);
  final d4 = _cross(a, b, d);

  if (((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0))) {
    return true;
  }
  if (d1 == 0 && _onSegment(c, d, a)) return true;
  if (d2 == 0 && _onSegment(c, d, b)) return true;
  if (d3 == 0 && _onSegment(a, b, c)) return true;
  if (d4 == 0 && _onSegment(a, b, d)) return true;
  return false;
}

double _cross(Vec2 origin, Vec2 toward, Vec2 p) =>
    (toward.x - origin.x) * (p.y - origin.y) -
    (toward.y - origin.y) * (p.x - origin.x);

bool _onSegment(Vec2 a, Vec2 b, Vec2 p) =>
    p.x >= math.min(a.x, b.x) - 1e-12 &&
    p.x <= math.max(a.x, b.x) + 1e-12 &&
    p.y >= math.min(a.y, b.y) - 1e-12 &&
    p.y <= math.max(a.y, b.y) + 1e-12;

/// True when [p] lies inside or on the boundary of the circle.
bool circleContains(Vec2 center, double radius, Vec2 p) =>
    center.distanceTo(p) <= radius + 1e-9;

/// Even-odd point-in-polygon test; boundary points are treated as inside.
bool polygonContains(List<Vec2> polygon, Vec2 p) {
  if (polygon.length < 3) return false;

  for (var i = 0; i < polygon.length; i++) {
    if (distancePointToSegment(
          p,
          polygon[i],
          polygon[(i + 1) % polygon.length],
        ) <
        1e-9) {
      return true;
    }
  }

  var inside = false;
  for (var i = 0, j = polygon.length - 1; i < polygon.length; j = i++) {
    final pi = polygon[i];
    final pj = polygon[j];
    final straddles = (pi.y > p.y) != (pj.y > p.y);
    if (!straddles) continue;
    final xAtY = (pj.x - pi.x) * (p.y - pi.y) / (pj.y - pi.y) + pi.x;
    if (p.x < xAtY) inside = !inside;
  }
  return inside;
}

/// Bounding box of [points]; empty input yields [MapBounds.empty].
MapBounds pathBounds(List<Vec2> points) {
  if (points.isEmpty) return MapBounds.empty;
  var minX = points.first.x;
  var minY = points.first.y;
  var maxX = points.first.x;
  var maxY = points.first.y;
  for (final p in points.skip(1)) {
    if (p.x < minX) minX = p.x;
    if (p.y < minY) minY = p.y;
    if (p.x > maxX) maxX = p.x;
    if (p.y > maxY) maxY = p.y;
  }
  return MapBounds(minX, minY, maxX, maxY);
}

/// Absolute area of a simple polygon via the shoelace formula.
double polygonArea(List<Vec2> polygon) {
  if (polygon.length < 3) return 0;
  var twiceArea = 0.0;
  for (var i = 0; i < polygon.length; i++) {
    final a = polygon[i];
    final b = polygon[(i + 1) % polygon.length];
    twiceArea += a.x * b.y - b.x * a.y;
  }
  return twiceArea.abs() / 2;
}
