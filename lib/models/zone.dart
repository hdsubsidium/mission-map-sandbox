import 'dart:math' as math;

import '../geometry/geometry.dart';
import 'vec2.dart';

/// The three fictional zone classes the sandbox can draw.
enum ZoneKind {
  advisory('advisory', 'Advisory'),
  restricted('restricted', 'Restricted'),
  protected('protected', 'Protected');

  const ZoneKind(this.wireName, this.label);

  /// Identifier used in exported JSON.
  final String wireName;

  /// Human readable name shown in the UI.
  final String label;

  static ZoneKind parse(Object? value) {
    if (value is! String) {
      throw const FormatException('zone kind must be a string');
    }
    for (final kind in ZoneKind.values) {
      if (kind.wireName == value) return kind;
    }
    throw FormatException(
      'unknown zone kind "$value" (expected one of '
      '${ZoneKind.values.map((k) => k.wireName).join(', ')})',
    );
  }
}

/// A closed area on the map. Zones are drawn beneath waypoints and are
/// editable by dragging a handle.
abstract class Zone {
  Zone({required this.id, required this.name, required this.kind}) {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'zone id must not be empty');
    }
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'zone name must not be empty');
    }
  }

  final String id;
  final String name;
  final ZoneKind kind;

  /// Wire tag used to pick the concrete class when importing.
  String get typeName;

  /// True when [p] lies inside or on the boundary.
  bool contains(Vec2 p);

  MapBounds get bounds;

  /// Area in square map units (metres squared).
  double get area;

  Zone withName(String name);

  Zone withKind(ZoneKind kind);

  /// Returns a copy shifted by [delta].
  Zone translatedBy(Vec2 delta);

  /// Shared JSON fields; concrete classes add their geometry.
  Map<String, dynamic> baseJson() => {
    'type': typeName,
    'id': id,
    'name': name,
    'kind': kind.wireName,
  };

  Map<String, dynamic> toJson();

  static Zone parse(Object? json) {
    if (json is! Map) {
      throw FormatException('zone must be an object, got ${json.runtimeType}');
    }
    switch (json['type']) {
      case 'circle':
        return CircleZone.fromJson(json);
      case 'polygon':
        return PolygonZone.fromJson(json);
      default:
        throw FormatException(
          'unknown zone type "${json['type']}" '
          '(expected "circle" or "polygon")',
        );
    }
  }
}

/// A circular zone defined by a centre and a radius.
class CircleZone extends Zone {
  CircleZone({
    required super.id,
    required super.name,
    required super.kind,
    required this.center,
    required this.radius,
  }) {
    if (!radius.isFinite || radius < 0) {
      throw ArgumentError.value(
        radius,
        'radius',
        'radius must be >= 0 and finite',
      );
    }
  }

  final Vec2 center;
  final double radius;

  @override
  String get typeName => 'circle';

  @override
  bool contains(Vec2 p) => circleContains(center, radius, p);

  @override
  MapBounds get bounds => MapBounds(
    center.x - radius,
    center.y - radius,
    center.x + radius,
    center.y + radius,
  );

  @override
  double get area => math.pi * radius * radius;

  CircleZone movedTo(Vec2 center) => CircleZone(
    id: id,
    name: name,
    kind: kind,
    center: center,
    radius: radius,
  );

  CircleZone resized(double radius) => CircleZone(
    id: id,
    name: name,
    kind: kind,
    center: center,
    radius: radius,
  );

  @override
  CircleZone withName(String name) => CircleZone(
    id: id,
    name: name,
    kind: kind,
    center: center,
    radius: radius,
  );

  @override
  CircleZone withKind(ZoneKind kind) => CircleZone(
    id: id,
    name: name,
    kind: kind,
    center: center,
    radius: radius,
  );

  @override
  CircleZone translatedBy(Vec2 delta) => movedTo(center + delta);

  @override
  Map<String, dynamic> toJson() => {
    ...baseJson(),
    'center': center.toJson(),
    'radius': radius,
  };

  factory CircleZone.fromJson(Map<dynamic, dynamic> json) {
    final id = _requireId(json);
    final name = _requireName(json, id);
    final kind = _requireKind(json, id);
    final Vec2 center;
    try {
      center = Vec2.fromJson(json['center']);
    } on FormatException catch (error) {
      throw FormatException('zone "$id": ${error.message}');
    }
    final radius = json['radius'];
    if (radius is! num || !radius.toDouble().isFinite) {
      throw FormatException('zone "$id" requires a finite numeric radius');
    }
    if (radius.toDouble() < 0) {
      throw FormatException('zone "$id" has a negative radius');
    }
    return CircleZone(
      id: id,
      name: name,
      kind: kind,
      center: center,
      radius: radius.toDouble(),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is CircleZone &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      other.center == center &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(id, name, kind, center, radius);

  @override
  String toString() => 'CircleZone($id, $name, $center, r=$radius)';
}

/// A simple polygon zone; vertices are draggable handles in the editor.
class PolygonZone extends Zone {
  PolygonZone({
    required super.id,
    required super.name,
    required super.kind,
    required List<Vec2> points,
  }) : points = List<Vec2>.unmodifiable(points) {
    if (points.length < 3) {
      throw ArgumentError.value(
        points.length,
        'points',
        'a polygon needs at least 3 vertices',
      );
    }
  }

  final List<Vec2> points;

  @override
  String get typeName => 'polygon';

  @override
  bool contains(Vec2 p) => polygonContains(points, p);

  @override
  MapBounds get bounds => pathBounds(points);

  @override
  double get area => polygonArea(points);

  @override
  PolygonZone withName(String name) =>
      PolygonZone(id: id, name: name, kind: kind, points: points);

  @override
  PolygonZone withKind(ZoneKind kind) =>
      PolygonZone(id: id, name: name, kind: kind, points: points);

  @override
  PolygonZone translatedBy(Vec2 delta) => PolygonZone(
    id: id,
    name: name,
    kind: kind,
    points: [for (final p in points) p + delta],
  );

  /// Returns a copy with vertex [index] replaced.
  PolygonZone withVertex(int index, Vec2 value) {
    if (index < 0 || index >= points.length) {
      throw RangeError.index(index, points, 'index');
    }
    final next = [...points];
    next[index] = value;
    return PolygonZone(id: id, name: name, kind: kind, points: next);
  }

  @override
  Map<String, dynamic> toJson() => {
    ...baseJson(),
    'points': [for (final p in points) p.toJson()],
  };

  factory PolygonZone.fromJson(Map<dynamic, dynamic> json) {
    final id = _requireId(json);
    final name = _requireName(json, id);
    final kind = _requireKind(json, id);
    final rawPoints = json['points'];
    if (rawPoints is! List) {
      throw FormatException('zone "$id" requires a list of points');
    }
    if (rawPoints.length < 3) {
      throw FormatException(
        'zone "$id" needs at least 3 points, '
        'got ${rawPoints.length}',
      );
    }
    final points = <Vec2>[];
    for (final raw in rawPoints) {
      try {
        points.add(Vec2.fromJson(raw));
      } on FormatException catch (error) {
        throw FormatException('zone "$id": ${error.message}');
      }
    }
    return PolygonZone(id: id, name: name, kind: kind, points: points);
  }

  @override
  bool operator ==(Object other) =>
      other is PolygonZone &&
      other.id == id &&
      other.name == name &&
      other.kind == kind &&
      _listEquals(other.points, points);

  @override
  int get hashCode => Object.hash(id, name, kind, Object.hashAll(points));

  @override
  String toString() => 'PolygonZone($id, $name, ${points.length} vertices)';
}

String _requireId(Map<dynamic, dynamic> json) {
  final id = json['id'];
  if (id is! String || id.trim().isEmpty) {
    throw const FormatException('zone requires a non-empty string id');
  }
  return id;
}

String _requireName(Map<dynamic, dynamic> json, String id) {
  final name = json['name'];
  if (name is! String || name.trim().isEmpty) {
    throw FormatException('zone "$id" requires a non-empty string name');
  }
  return name;
}

ZoneKind _requireKind(Map<dynamic, dynamic> json, String id) {
  try {
    return ZoneKind.parse(json['kind']);
  } on FormatException catch (error) {
    throw FormatException('zone "$id": ${error.message}');
  }
}

bool _listEquals(List<Vec2> a, List<Vec2> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
