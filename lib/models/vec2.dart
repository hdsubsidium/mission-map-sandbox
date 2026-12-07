import 'dart:math' as math;

/// A point or vector in the fictional map's planar coordinate system.
///
/// Coordinates are plain metres on a fictional grid; there is no projection,
/// no georeferencing and no real-world datum anywhere in this project.
class Vec2 {
  const Vec2(this.x, this.y);

  final double x;
  final double y;

  static const Vec2 zero = Vec2(0, 0);

  Vec2 operator +(Vec2 other) => Vec2(x + other.x, y + other.y);

  Vec2 operator -(Vec2 other) => Vec2(x - other.x, y - other.y);

  Vec2 operator *(double factor) => Vec2(x * factor, y * factor);

  Vec2 operator /(double divisor) => Vec2(x / divisor, y / divisor);

  Vec2 operator -() => Vec2(-x, -y);

  /// Euclidean length of the vector.
  double get length => math.sqrt(x * x + y * y);

  /// Distance to [other] in map units.
  double distanceTo(Vec2 other) => (this - other).length;

  /// Linear interpolation; values of [t] outside `0..1` extrapolate.
  Vec2 lerp(Vec2 other, double t) =>
      Vec2(x + (other.x - x) * t, y + (other.y - y) * t);

  /// True when both components differ by at most [epsilon].
  bool approximatelyEquals(Vec2 other, [double epsilon = 1e-9]) =>
      (x - other.x).abs() <= epsilon && (y - other.y).abs() <= epsilon;

  /// Clamps into the axis-aligned box `[minX, maxX] x [minY, maxY]`.
  Vec2 clampRect(double minX, double minY, double maxX, double maxY) =>
      Vec2(x.clamp(minX, maxX), y.clamp(minY, maxY));

  Map<String, dynamic> toJson() => {'x': x, 'y': y};

  /// Parses `{"x": num, "y": num}`; throws [FormatException] otherwise.
  factory Vec2.fromJson(Object? json) {
    if (json is! Map) {
      throw FormatException('point must be an object, got ${json.runtimeType}');
    }
    final x = json['x'];
    final y = json['y'];
    if (x is! num || y is! num) {
      throw const FormatException('point requires numeric x and y');
    }
    final px = x.toDouble();
    final py = y.toDouble();
    if (!px.isFinite || !py.isFinite) {
      throw const FormatException('point coordinates must be finite');
    }
    return Vec2(px, py);
  }

  @override
  bool operator ==(Object other) =>
      other is Vec2 && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Vec2(${_fmt(x)}, ${_fmt(y)})';

  static String _fmt(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);
}
