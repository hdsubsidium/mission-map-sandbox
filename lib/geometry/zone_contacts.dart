import '../models/vec2.dart';
import '../models/waypoint.dart';
import '../models/zone.dart';
import 'geometry.dart';

/// What the current route does to one zone.
class ZoneContact {
  const ZoneContact({
    required this.zone,
    required this.insideWaypointIds,
    required this.crossedSegmentIndexes,
  });

  final Zone zone;

  /// Waypoints that sit inside the zone.
  final List<String> insideWaypointIds;

  /// Route legs whose interior passes through the zone, in order.
  final List<int> crossedSegmentIndexes;

  bool get hasContent =>
      insideWaypointIds.isNotEmpty || crossedSegmentIndexes.isNotEmpty;

  /// Advisory zones are informational; restricted and protected ones are
  /// surfaced as warnings in the UI.
  bool get isWarning => zone.kind != ZoneKind.advisory;

  int get waypointCount => insideWaypointIds.length;

  int get crossingCount => crossedSegmentIndexes.length;
}

/// Reports which zones the route touches, in document order.
///
/// Zones with no waypoint inside and no leg passing through are omitted, so an
/// empty result means a clean route.
List<ZoneContact> analyseZoneContacts(
  List<Waypoint> waypoints,
  List<Zone> zones,
) {
  final contacts = <ZoneContact>[];
  for (final zone in zones) {
    final inside = <String>[
      for (final wp in waypoints)
        if (zone.contains(wp.position)) wp.id,
    ];
    final crossings = <int>[];
    for (var i = 0; i < waypoints.length - 1; i++) {
      final a = waypoints[i].position;
      final b = waypoints[i + 1].position;
      final aInside = zone.contains(a);
      final bInside = zone.contains(b);
      if (aInside && bInside) continue;
      if (aInside || bInside || _segmentCrossesBoundary(a, b, zone)) {
        crossings.add(i);
      }
    }
    if (inside.isEmpty && crossings.isEmpty) continue;
    contacts.add(
      ZoneContact(
        zone: zone,
        insideWaypointIds: List<String>.unmodifiable(inside),
        crossedSegmentIndexes: List<int>.unmodifiable(crossings),
      ),
    );
  }
  return contacts;
}

bool _segmentCrossesBoundary(Vec2 a, Vec2 b, Zone zone) {
  if (zone is CircleZone) {
    return distancePointToSegment(zone.center, a, b) <= zone.radius;
  }
  if (zone is PolygonZone) {
    final points = zone.points;
    for (var i = 0; i < points.length; i++) {
      final c = points[i];
      final d = points[(i + 1) % points.length];
      if (segmentsIntersect(a, b, c, d)) return true;
    }
  }
  return false;
}

/// One-line summary used in the status bar and in widget tests.
String describeContacts(List<ZoneContact> contacts) {
  if (contacts.isEmpty) return 'No zone contacts';
  final warnings = contacts.where((c) => c.isWarning).length;
  final label = contacts.length == 1 ? 'zone contact' : 'zone contacts';
  final names = contacts.map((c) => c.zone.name).join(', ');
  final warningPart = warnings == 0 ? '' : ' ($warnings to review)';
  return '${contacts.length} $label: $names$warningPart';
}
