import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/geometry/zone_contacts.dart';
import 'package:mission_map_sandbox/models/map_document.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/models/waypoint.dart';
import 'package:mission_map_sandbox/models/zone.dart';

Waypoint wp(String id, double x, double y) =>
    Waypoint(id: id, label: id.toUpperCase(), position: Vec2(x, y));

CircleZone circle(
  String id,
  Vec2 center,
  double radius, {
  ZoneKind kind = ZoneKind.advisory,
}) => CircleZone(id: id, name: id, kind: kind, center: center, radius: radius);

PolygonZone square(
  String id,
  double size, {
  ZoneKind kind = ZoneKind.advisory,
}) => PolygonZone(
  id: id,
  name: id,
  kind: kind,
  points: [Vec2.zero, Vec2(size, 0), Vec2(size, size), Vec2(0, size)],
);

void main() {
  group('analyseZoneContacts', () {
    test('a waypoint inside a circle is reported once', () {
      final contacts = analyseZoneContacts(
        [wp('a', 100, 100)],
        [circle('z', const Vec2(100, 100), 50)],
      );
      expect(contacts, hasLength(1));
      expect(contacts.single.zone.id, 'z');
      expect(contacts.single.insideWaypointIds, ['a']);
      expect(contacts.single.crossedSegmentIndexes, isEmpty);
      expect(contacts.single.hasContent, isTrue);
    });

    test('a segment crossing a circle is flagged by index', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0), wp('b', 100, 0)],
        [circle('z', const Vec2(50, 0), 10)],
      );
      expect(contacts.single.crossedSegmentIndexes, [0]);
      expect(contacts.single.insideWaypointIds, isEmpty);
    });

    test('a near miss does not produce a contact', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0), wp('b', 100, 0)],
        [circle('z', const Vec2(50, 40), 10)],
      );
      expect(contacts, isEmpty);
    });

    test('a segment wholly inside a circle is not a crossing', () {
      final contacts = analyseZoneContacts(
        [wp('a', 90, 100), wp('b', 110, 100)],
        [circle('z', const Vec2(100, 100), 50)],
      );
      expect(contacts.single.insideWaypointIds, ['a', 'b']);
      expect(contacts.single.crossedSegmentIndexes, isEmpty);
    });

    test('entering a circle flags both boundary legs', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0), wp('b', 50, 0), wp('c', 120, 0)],
        [circle('z', const Vec2(50, 0), 10)],
      );
      expect(contacts.single.crossedSegmentIndexes, [0, 1]);
      expect(contacts.single.insideWaypointIds, ['b']);
    });

    test('a polygon vertex inside is reported, edge crossing too', () {
      final contacts = analyseZoneContacts(
        [wp('a', -10, 5), wp('b', 5, 5)],
        [square('z', 20)],
      );
      expect(contacts.single.insideWaypointIds, ['b']);
      expect(contacts.single.crossedSegmentIndexes, [0]);
    });

    test('a segment passing through a polygon without touching a vertex', () {
      final contacts = analyseZoneContacts(
        [wp('a', -10, 10), wp('b', 30, 10)],
        [square('z', 20)],
      );
      expect(contacts.single.crossedSegmentIndexes, [0]);
      expect(contacts.single.insideWaypointIds, isEmpty);
    });

    test('untouched zones are omitted from the report', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0)],
        [
          circle('far', const Vec2(900, 900), 20),
          circle('near', const Vec2(1, 1), 20),
        ],
      );
      expect(contacts.map((c) => c.zone.id), ['near']);
    });

    test('contacts keep the zone order of the document', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0)],
        [
          circle('z1', const Vec2(0, 0), 10),
          circle('z2', const Vec2(0, 0), 20),
        ],
      );
      expect(contacts.map((c) => c.zone.id), ['z1', 'z2']);
    });

    test('restricted and protected contacts are warnings, advisory is not', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0)],
        [
          circle('adv', const Vec2(0, 0), 15, kind: ZoneKind.advisory),
          circle('res', const Vec2(0, 0), 15, kind: ZoneKind.restricted),
          circle('pro', const Vec2(0, 0), 15, kind: ZoneKind.protected),
        ],
      );
      expect(contacts[0].isWarning, isFalse);
      expect(contacts[1].isWarning, isTrue);
      expect(contacts[2].isWarning, isTrue);
      expect(contacts.where((c) => c.isWarning), hasLength(2));
    });

    test('one segment can cross two different zones', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0), wp('b', 100, 0)],
        [
          circle('z1', const Vec2(30, 0), 5),
          circle('z2', const Vec2(70, 0), 5),
        ],
      );
      expect(contacts, hasLength(2));
      expect(contacts[0].crossedSegmentIndexes, [0]);
      expect(contacts[1].crossedSegmentIndexes, [0]);
    });

    test('no waypoints means no contacts', () {
      expect(
        analyseZoneContacts(const [], [circle('z', Vec2.zero, 10)]),
        isEmpty,
      );
    });

    test('describeContacts renders a short human summary', () {
      final contacts = analyseZoneContacts(
        [wp('a', 0, 0), wp('b', 100, 0)],
        [circle('z', const Vec2(50, 0), 10, kind: ZoneKind.restricted)],
      );
      final text = describeContacts(contacts);
      expect(text, contains('1 zone'));
    });

    test('describeContacts handles a clean route', () {
      expect(describeContacts(const []), 'No zone contacts');
    });
  });

  group('document summary helpers', () {
    test('waypoint count and zone count come from the document', () {
      final doc = MapDocument.sample();
      expect(doc.waypoints.length, 4);
      expect(doc.zones.length, 3);
    });
  });
}
