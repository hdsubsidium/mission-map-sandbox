import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/models/map_document.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/models/waypoint.dart';
import 'package:mission_map_sandbox/models/zone.dart';

void main() {
  group('Waypoint', () {
    test('holds id, label, position and a trimmed note', () {
      final wp = Waypoint(
        id: 'wp-1',
        label: 'WP-1',
        position: Vec2(10, 20),
        note: '  trail head  ',
      );
      expect(wp.label, 'WP-1');
      expect(wp.position, const Vec2(10, 20));
      expect(wp.note, 'trail head');
    });

    test('empty id or label is rejected', () {
      expect(
        () => Waypoint(id: '', label: 'WP', position: Vec2.zero),
        throwsArgumentError,
      );
      expect(
        () => Waypoint(id: 'a', label: '  ', position: Vec2.zero),
        throwsArgumentError,
      );
    });

    test('movedTo returns a copy with the new position', () {
      final wp = Waypoint(id: 'a', label: 'A', position: Vec2(0, 0));
      final moved = wp.movedTo(const Vec2(5, -5));
      expect(moved.position, const Vec2(5, -5));
      expect(wp.position, const Vec2(0, 0));
      expect(moved.id, wp.id);
    });

    test('renamed and withNote copy without touching the original', () {
      final wp = Waypoint(id: 'a', label: 'A', position: Vec2(1, 1));
      expect(wp.renamed('Base').label, 'Base');
      expect(wp.withNote('survey mark').note, 'survey mark');
      expect(wp.label, 'A');
      expect(wp.note, '');
    });

    test('json round trip keeps every field', () {
      final wp = Waypoint(
        id: 'wp-7',
        label: 'WP-7',
        position: Vec2(3.5, 4.5),
        note: 'bench',
      );
      final restored = Waypoint.fromJson(wp.toJson());
      expect(restored, wp);
    });

    test('fromJson rejects missing and mistyped fields', () {
      expect(() => Waypoint.fromJson({'label': 'A'}), throwsFormatException);
      expect(
        () => Waypoint.fromJson({
          'id': 'a',
          'label': 3,
          'position': {'x': 1, 'y': 2},
        }),
        throwsFormatException,
      );
      expect(
        () => Waypoint.fromJson({'id': 'a', 'label': 'A', 'position': 'nope'}),
        throwsFormatException,
      );
    });
  });

  group('CircleZone', () {
    final circle = CircleZone(
      id: 'z-1',
      name: 'Training loop',
      kind: ZoneKind.advisory,
      center: Vec2(100, 100),
      radius: 50,
    );

    test('contains points inside the radius only', () {
      expect(circle.contains(const Vec2(120, 120)), isTrue);
      expect(circle.contains(const Vec2(200, 100)), isFalse);
    });

    test('bounds are the circumscribing square', () {
      final b = circle.bounds;
      expect(b.minX, 50);
      expect(b.minY, 50);
      expect(b.maxX, 150);
      expect(b.maxY, 150);
    });

    test('area matches pi r squared', () {
      expect(circle.area, closeTo(3.141592653589793 * 2500, 1e-6));
    });

    test('negative radius is rejected', () {
      expect(
        () => CircleZone(
          id: 'z',
          name: 'n',
          kind: ZoneKind.advisory,
          center: Vec2.zero,
          radius: -1,
        ),
        throwsArgumentError,
      );
    });

    test('movedTo and resized return copies', () {
      final moved = circle.movedTo(const Vec2(0, 0));
      expect(moved.center, Vec2.zero);
      expect(circle.center, const Vec2(100, 100));
      final resized = circle.resized(80);
      expect(resized.radius, 80);
      expect(circle.radius, 50);
    });

    test('json round trip preserves the shape', () {
      final restored = CircleZone.fromJson(circle.toJson());
      expect(restored, circle);
      expect(restored.toJson()['type'], 'circle');
    });

    test('json rejects a non-positive or mistyped radius', () {
      expect(
        () => CircleZone.fromJson({
          'id': 'z',
          'name': 'n',
          'kind': 'advisory',
          'center': {'x': 0, 'y': 0},
          'radius': -2,
        }),
        throwsFormatException,
      );
      expect(
        () => CircleZone.fromJson({
          'id': 'z',
          'name': 'n',
          'kind': 'advisory',
          'center': {'x': 0, 'y': 0},
          'radius': 'wide',
        }),
        throwsFormatException,
      );
    });
  });

  group('PolygonZone', () {
    final polygon = PolygonZone(
      id: 'z-2',
      name: 'Ridge survey',
      kind: ZoneKind.protected,
      points: [Vec2(0, 0), Vec2(30, 0), Vec2(30, 30), Vec2(0, 30)],
    );

    test('contains interior points', () {
      expect(polygon.contains(const Vec2(15, 15)), isTrue);
      expect(polygon.contains(const Vec2(45, 15)), isFalse);
    });

    test('bounds and area come from the vertices', () {
      expect(polygon.bounds.maxX, 30);
      expect(polygon.area, closeTo(900, 1e-9));
    });

    test('fewer than three vertices is rejected', () {
      expect(
        () => PolygonZone(
          id: 'z',
          name: 'n',
          kind: ZoneKind.advisory,
          points: const [Vec2(0, 0), Vec2(1, 1)],
        ),
        throwsArgumentError,
      );
    });

    test('translatedBy shifts every vertex and withVertex edits one', () {
      final moved = polygon.translatedBy(const Vec2(5, 5));
      expect(moved.points.first, const Vec2(5, 5));
      final edited = polygon.withVertex(1, const Vec2(40, 1));
      expect(edited.points[1], const Vec2(40, 1));
      expect(polygon.points[1], const Vec2(30, 0));
      expect(moved.id, polygon.id);
    });

    test('withVertex rejects an out-of-range index', () {
      expect(() => polygon.withVertex(9, Vec2.zero), throwsRangeError);
    });

    test('json round trip preserves the ring', () {
      final restored = PolygonZone.fromJson(polygon.toJson());
      expect(restored, polygon);
      expect(restored.toJson()['type'], 'polygon');
    });

    test('Zone.parse dispatches on the type tag', () {
      expect(Zone.parse(polygon.toJson()), isA<PolygonZone>());
      expect(Zone.parse(polygon.toJson()).id, 'z-2');
    });

    test('Zone.parse rejects unknown types and bad kinds', () {
      expect(
        () => Zone.parse({
          'type': 'hexagon',
          'id': 'z',
          'name': 'n',
          'kind': 'advisory',
        }),
        throwsFormatException,
      );
      expect(
        () => Zone.parse({
          'type': 'circle',
          'id': 'z',
          'name': 'n',
          'kind': 'forbidden',
          'center': {'x': 0, 'y': 0},
          'radius': 10,
        }),
        throwsFormatException,
      );
    });
  });

  group('ZoneKind', () {
    test('wire names round trip', () {
      for (final kind in ZoneKind.values) {
        expect(ZoneKind.parse(kind.wireName), kind);
      }
    });

    test('labels are human readable', () {
      expect(ZoneKind.restricted.label, 'Restricted');
      expect(ZoneKind.advisory.label, 'Advisory');
      expect(ZoneKind.protected.label, 'Protected');
    });

    test('unknown wire names throw', () {
      expect(() => ZoneKind.parse('military'), throwsFormatException);
    });
  });

  group('MapDocument', () {
    test('sample document is well formed and unique', () {
      final doc = MapDocument.sample();
      expect(doc.name, isNotEmpty);
      expect(doc.width, greaterThan(0));
      expect(doc.height, greaterThan(0));
      expect(doc.waypoints.length, greaterThanOrEqualTo(3));
      expect(doc.zones.length, greaterThanOrEqualTo(2));
      expect(doc.zones.whereType<CircleZone>(), isNotEmpty);
      expect(doc.zones.whereType<PolygonZone>(), isNotEmpty);

      final ids = [
        ...doc.waypoints.map((w) => w.id),
        ...doc.zones.map((z) => z.id),
      ];
      expect(ids.toSet().length, ids.length);
    });

    test('sample waypoints sit inside the map bounds', () {
      final doc = MapDocument.sample();
      for (final wp in doc.waypoints) {
        expect(wp.position.x, inInclusiveRange(0, doc.width));
        expect(wp.position.y, inInclusiveRange(0, doc.height));
      }
    });

    test('constructor rejects non-positive map size', () {
      expect(
        () => MapDocument(
          name: 'x',
          width: 0,
          height: 10,
          waypoints: const [],
          zones: const [],
        ),
        throwsArgumentError,
      );
    });

    test('constructor rejects duplicate ids across items', () {
      expect(
        () => MapDocument(
          name: 'x',
          width: 100,
          height: 100,
          waypoints: [Waypoint(id: 'dup', label: 'A', position: Vec2(1, 1))],
          zones: [
            CircleZone(
              id: 'dup',
              name: 'Z',
              kind: ZoneKind.advisory,
              center: Vec2(5, 5),
              radius: 2,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('constructor rejects waypoints outside the map', () {
      expect(
        () => MapDocument(
          name: 'x',
          width: 100,
          height: 100,
          waypoints: [Waypoint(id: 'a', label: 'A', position: Vec2(200, 5))],
          zones: const [],
        ),
        throwsArgumentError,
      );
    });

    test('copyWith replaces only what is given', () {
      final doc = MapDocument.sample();
      final renamed = doc.copyWith(name: 'Renamed');
      expect(renamed.name, 'Renamed');
      expect(renamed.waypoints, doc.waypoints);
      expect(renamed.zones, doc.zones);
    });

    test('empty document is a valid blank canvas', () {
      final doc = MapDocument.empty();
      expect(doc.waypoints, isEmpty);
      expect(doc.zones, isEmpty);
      expect(doc.copyWith(name: 'still empty').waypoints, isEmpty);
    });

    test('json round trip preserves everything', () {
      final doc = MapDocument.sample();
      final restored = MapDocument.fromJson(doc.toJson());
      expect(restored, doc);
    });

    test('fromJson ignores unknown forward-compatible keys', () {
      final json = MapDocument.sample().toJson()..['futureField'] = 42;
      expect(() => MapDocument.fromJson(json), returnsNormally);
    });

    test('fromJson reports which field is wrong', () {
      expect(
        () => MapDocument.fromJson({
          'schemaVersion': 1,
          'name': '',
          'size': {'width': 10, 'height': 10},
          'waypoints': [],
          'zones': [],
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('name'),
          ),
        ),
      );
      expect(
        () => MapDocument.fromJson({
          'schemaVersion': 1,
          'name': 'x',
          'size': {'width': 'wide', 'height': 10},
          'waypoints': [],
          'zones': [],
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('size'),
          ),
        ),
      );
    });

    test('schema version guards the file format', () {
      final json = MapDocument.sample().toJson()..['schemaVersion'] = 99;
      expect(
        () => MapDocument.fromJson(json),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('schema version'),
          ),
        ),
      );
    });

    test('waypoints and zones lists must be lists of objects', () {
      expect(
        () => MapDocument.fromJson({
          'schemaVersion': 1,
          'name': 'x',
          'size': {'width': 10, 'height': 10},
          'waypoints': 'nope',
          'zones': [],
        }),
        throwsFormatException,
      );
      expect(
        () => MapDocument.fromJson({
          'schemaVersion': 1,
          'name': 'x',
          'size': {'width': 10, 'height': 10},
          'waypoints': [],
          'zones': [7],
        }),
        throwsFormatException,
      );
    });

    test('duplicate ids in a file are rejected', () {
      expect(
        () => MapDocument.fromJson({
          'schemaVersion': 1,
          'name': 'x',
          'size': {'width': 100, 'height': 100},
          'waypoints': [
            {
              'id': 'a',
              'label': 'A',
              'position': {'x': 1, 'y': 1},
            },
            {
              'id': 'a',
              'label': 'B',
              'position': {'x': 2, 'y': 2},
            },
          ],
          'zones': [],
        }),
        throwsA(
          isA<FormatException>().having(
            (e) => e.message,
            'message',
            contains('duplicate'),
          ),
        ),
      );
    });

    test('waypoint at the exact map corner is allowed', () {
      final doc = MapDocument(
        name: 'edge',
        width: 100,
        height: 100,
        waypoints: [Waypoint(id: 'a', label: 'A', position: Vec2(100, 100))],
        zones: const [],
      );
      expect(MapDocument.fromJson(doc.toJson()), doc);
    });
  });
}
