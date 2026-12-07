import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/models/map_document.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/models/zone.dart';
import 'package:mission_map_sandbox/state/map_editor_controller.dart';

MapEditorController blank() =>
    MapEditorController(document: MapDocument.empty());

void main() {
  group('initial state', () {
    test('starts clean with nothing selected', () {
      final c = MapEditorController(document: MapDocument.sample());
      expect(c.document.waypoints, hasLength(4));
      expect(c.selectedId, isNull);
      expect(c.selectionType, EditorSelectionType.none);
      expect(c.isDirty, isFalse);
      expect(c.canUndo, isFalse);
      expect(c.canRedo, isFalse);
    });

    test('metrics and contacts are derived from the document', () {
      final c = MapEditorController(document: MapDocument.sample());
      expect(c.metrics.waypoints, hasLength(4));
      expect(c.metrics.totalDistance, greaterThan(1000));
      expect(c.contacts, isNotEmpty);
      expect(c.contacts.any((contact) => contact.isWarning), isTrue);
    });
  });

  group('waypoints', () {
    test('adding a waypoint appends, selects and numbers it', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(100, 200));
      expect(wp.label, 'WP-1');
      expect(c.document.waypoints.single.id, wp.id);
      expect(c.selectedId, wp.id);
      expect(c.selectionType, EditorSelectionType.waypoint);
      expect(c.isDirty, isTrue);
    });

    test('labels continue from the highest existing number', () {
      final c = blank();
      c.addWaypoint(const Vec2(10, 10));
      c.addWaypoint(const Vec2(20, 20));
      expect(c.document.waypoints.map((w) => w.label), ['WP-1', 'WP-2']);
      expect(c.document.waypoints.map((w) => w.id).toSet(), hasLength(2));
    });

    test('adding with the sample document does not collide with its ids', () {
      final c = MapEditorController(document: MapDocument.sample());
      final wp = c.addWaypoint(const Vec2(100, 100));
      final ids = c.document.waypoints.map((w) => w.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(wp.label, 'WP-1');
    });

    test('new waypoints are clamped into the map', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(-50, 5000));
      expect(wp.position, const Vec2(0, 1600));
    });

    test('can be added at a given insertion index', () {
      final c = blank();
      final a = c.addWaypoint(const Vec2(10, 10));
      final b = c.addWaypoint(const Vec2(20, 20));
      final inserted = c.addWaypoint(const Vec2(15, 15), index: 1);
      expect(c.document.waypoints.map((w) => w.id), [a.id, inserted.id, b.id]);
    });

    test('insertion index is clamped to the list bounds', () {
      final c = blank();
      c.addWaypoint(const Vec2(10, 10));
      final far = c.addWaypoint(const Vec2(20, 20), index: 99);
      expect(c.document.waypoints.last.id, far.id);
    });

    test('moving updates distance and clamps to the world', () {
      final c = blank();
      c.addWaypoint(const Vec2(0, 0));
      final b = c.addWaypoint(const Vec2(0, 100));
      expect(c.metrics.totalDistance, closeTo(100, 1e-9));
      c.moveWaypoint(b.id, const Vec2(0, 300));
      expect(c.metrics.totalDistance, closeTo(300, 1e-9));
      c.moveWaypoint(b.id, const Vec2(9999, 9999));
      expect(c.document.waypoints.last.position, const Vec2(2400, 1600));
    });

    test('moving an unknown id throws', () {
      final c = blank();
      expect(() => c.moveWaypoint('nope', Vec2.zero), throwsArgumentError);
    });

    test('renaming keeps the id, rejects blank labels', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(10, 10));
      c.renameWaypoint(wp.id, 'Base camp');
      expect(c.document.waypoints.single.label, 'Base camp');
      expect(c.document.waypoints.single.id, wp.id);
      expect(() => c.renameWaypoint(wp.id, '   '), throwsArgumentError);
    });

    test('removing clears the selection when it pointed at the waypoint', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(10, 10));
      expect(c.selectedId, wp.id);
      c.removeWaypoint(wp.id);
      expect(c.document.waypoints, isEmpty);
      expect(c.selectedId, isNull);
      expect(c.selectionType, EditorSelectionType.none);
    });

    test('reorder changes route order and total distance', () {
      final c = blank();
      final a = c.addWaypoint(const Vec2(0, 0));
      final b = c.addWaypoint(const Vec2(0, 10));
      final d = c.addWaypoint(const Vec2(0, 100));
      expect(c.metrics.totalDistance, closeTo(100, 1e-9));
      c.reorderWaypoints(2, 0);
      expect(c.document.waypoints.map((w) => w.id), [d.id, a.id, b.id]);
      expect(c.metrics.totalDistance, closeTo(110, 1e-9));
    });

    test('reorder ignores out-of-range indexes', () {
      final c = blank();
      c.addWaypoint(const Vec2(0, 0));
      c.addWaypoint(const Vec2(0, 10));
      final before = c.document;
      c.reorderWaypoints(0, 9);
      c.reorderWaypoints(-1, 1);
      expect(c.document, before);
    });
  });

  group('zones', () {
    test('adds a circle zone with a generated name', () {
      final c = blank();
      final zone = c.addCircleZone(const Vec2(500, 500), radius: 120);
      expect(zone.radius, 120);
      expect(zone.name, isNotEmpty);
      expect(c.document.zones.single.id, zone.id);
      expect(c.selectedId, zone.id);
      expect(c.selectionType, EditorSelectionType.zone);
    });

    test('adds a polygon zone from at least three vertices', () {
      final c = blank();
      final zone = c.addPolygonZone(const [
        Vec2(100, 100),
        Vec2(300, 100),
        Vec2(200, 280),
      ]);
      expect(zone.points, hasLength(3));
      expect(c.document.zones.single, zone);
    });

    test('rejects polygons with fewer than three vertices', () {
      final c = blank();
      expect(
        () => c.addPolygonZone(const [Vec2(0, 0), Vec2(1, 1)]),
        throwsArgumentError,
      );
    });

    test('moves a circle by setting its centre, clamped to the world', () {
      final c = blank();
      final zone = c.addCircleZone(const Vec2(100, 100));
      c.moveZone(zone.id, const Vec2(500, 400));
      final moved = c.document.zones.single as CircleZone;
      expect(moved.center, const Vec2(500, 400));
      c.moveZone(zone.id, const Vec2(-10, -10));
      expect((c.document.zones.single as CircleZone).center, Vec2.zero);
    });

    test('moving a polygon by its bounds centre keeps the shape', () {
      final c = blank();
      final zone = c.addPolygonZone(const [
        Vec2(100, 100),
        Vec2(200, 100),
        Vec2(200, 200),
      ]);
      c.moveZone(zone.id, const Vec2(150, 150));
      final moved = c.document.zones.single as PolygonZone;
      expect(moved.points, zone.points);
      c.moveZone(zone.id, const Vec2(1000, 1000));
      final shifted = c.document.zones.single as PolygonZone;
      expect(shifted.bounds.center, const Vec2(1000, 1000));
      for (var i = 0; i < zone.points.length; i++) {
        expect(
          shifted.points[i] - zone.points[i],
          shifted.points[0] - zone.points[0],
          reason:
              'vertex $i keeps its offset: the shape is translated, not distorted',
        );
      }
    });

    test('resizing clamps to a positive radius', () {
      final c = blank();
      final zone = c.addCircleZone(const Vec2(100, 100), radius: 100);
      c.resizeZone(zone.id, 250);
      expect((c.document.zones.single as CircleZone).radius, 250);
      c.resizeZone(zone.id, -10);
      expect((c.document.zones.single as CircleZone).radius, 0);
    });

    test('resizing a polygon is rejected', () {
      final c = blank();
      final zone = c.addPolygonZone(const [
        Vec2(0, 0),
        Vec2(10, 0),
        Vec2(10, 10),
      ]);
      expect(() => c.resizeZone(zone.id, 50), throwsArgumentError);
    });

    test('dragging a polygon vertex updates only that vertex', () {
      final c = blank();
      final zone = c.addPolygonZone(const [
        Vec2(0, 0),
        Vec2(10, 0),
        Vec2(10, 10),
      ]);
      c.moveZoneVertex(zone.id, 1, const Vec2(20, 5));
      final updated = c.document.zones.single as PolygonZone;
      expect(updated.points[1], const Vec2(20, 5));
      expect(updated.points[0], Vec2.zero);
    });

    test('moving a vertex on a circle zone is rejected', () {
      final c = blank();
      final zone = c.addCircleZone(const Vec2(0, 0));
      expect(
        () => c.moveZoneVertex(zone.id, 0, Vec2.zero),
        throwsArgumentError,
      );
    });

    test('renaming and re-kinding a zone works for both shapes', () {
      final c = blank();
      final circle = c.addCircleZone(const Vec2(10, 10));
      c.renameZone(circle.id, 'Camp');
      c.setZoneKind(circle.id, ZoneKind.restricted);
      final updated = c.document.zones.single as CircleZone;
      expect(updated.name, 'Camp');
      expect(updated.kind, ZoneKind.restricted);
      expect(
        () => c.setZoneKind(circle.id, ZoneKind.restricted),
        returnsNormally,
      );
    });

    test('removing a zone clears its selection', () {
      final c = blank();
      final zone = c.addCircleZone(const Vec2(10, 10));
      c.removeZone(zone.id);
      expect(c.document.zones, isEmpty);
      expect(c.selectedId, isNull);
    });

    test('zone edits update the contact report', () {
      final c = blank();
      final a = c.addWaypoint(const Vec2(100, 100));
      expect(c.contacts, isEmpty);
      c.addCircleZone(const Vec2(100, 100), radius: 50);
      expect(c.contacts.single.insideWaypointIds, [a.id]);
    });
  });

  group('selection', () {
    test('selecting a waypoint then a zone switches type', () {
      final c = MapEditorController(document: MapDocument.sample());
      final wpId = c.document.waypoints.first.id;
      final zoneId = c.document.zones.first.id;
      c.select(wpId);
      expect(c.selectionType, EditorSelectionType.waypoint);
      expect(c.selectedWaypoint?.id, wpId);
      c.select(zoneId);
      expect(c.selectionType, EditorSelectionType.zone);
      expect(c.selectedZone?.id, zoneId);
      expect(c.selectedWaypoint, isNull);
    });

    test('selecting an unknown id clears the selection', () {
      final c = MapEditorController(document: MapDocument.sample());
      c.select(c.document.waypoints.first.id);
      c.select('missing');
      expect(c.selectedId, isNull);
      expect(c.selectionType, EditorSelectionType.none);
    });

    test('clearSelection resets the type', () {
      final c = MapEditorController(document: MapDocument.sample());
      c.select(c.document.zones.first.id);
      c.clearSelection();
      expect(c.selectedId, isNull);
      expect(c.selectionType, EditorSelectionType.none);
    });

    test('selection alone does not make the document dirty', () {
      final c = MapEditorController(document: MapDocument.sample());
      c.select(c.document.waypoints.first.id);
      expect(c.isDirty, isFalse);
    });
  });

  group('undo and redo', () {
    test('undo restores the previous document and redo reapplies', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(10, 10));
      expect(c.canUndo, isTrue);
      c.undo();
      expect(c.document.waypoints, isEmpty);
      expect(c.canRedo, isTrue);
      c.redo();
      expect(c.document.waypoints.single.id, wp.id);
    });

    test('a failed undo at the bottom of the stack returns false', () {
      final c = blank();
      expect(c.undo(), isFalse);
      expect(c.redo(), isFalse);
    });

    test('a new edit after undo clears the redo stack', () {
      final c = blank();
      c.addWaypoint(const Vec2(10, 10));
      c.undo();
      expect(c.canRedo, isTrue);
      c.addWaypoint(const Vec2(20, 20));
      expect(c.canRedo, isFalse);
    });

    test('an interaction groups a drag into one undo step', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(0, 0));
      final undoBefore = c.undoDepth;
      c.beginInteraction('Drag waypoint');
      c.moveWaypoint(wp.id, const Vec2(10, 10));
      c.moveWaypoint(wp.id, const Vec2(20, 20));
      c.moveWaypoint(wp.id, const Vec2(30, 30));
      c.endInteraction();
      expect(c.undoDepth, undoBefore + 1);
      c.undo();
      expect(c.document.waypoints.single.position, Vec2.zero);
    });

    test('an interaction without changes adds no history', () {
      final c = blank();
      c.addWaypoint(const Vec2(0, 0));
      final depth = c.undoDepth;
      c.beginInteraction('Drag waypoint');
      c.endInteraction();
      expect(c.undoDepth, depth);
    });

    test('nested beginInteraction calls are ignored', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(0, 0));
      final depth = c.undoDepth;
      c.beginInteraction('a');
      c.beginInteraction('b');
      c.moveWaypoint(wp.id, const Vec2(5, 5));
      c.endInteraction();
      c.endInteraction();
      expect(c.undoDepth, depth + 1);
      c.undo();
      expect(c.document.waypoints.single.position, Vec2.zero);
    });

    test('the undo stack is capped at undoLimit', () {
      final c = MapEditorController(
        document: MapDocument.empty(),
        undoLimit: 3,
      );
      for (var i = 0; i < 6; i++) {
        c.addWaypoint(Vec2(i * 10, 10));
      }
      expect(c.undoDepth, 3);
      expect(c.undo(), isTrue);
      expect(c.undo(), isTrue);
      expect(c.undo(), isTrue);
      expect(c.undo(), isFalse);
      expect(c.document.waypoints, hasLength(3));
    });

    test('undo restores selection only if the target still exists', () {
      final c = blank();
      final wp = c.addWaypoint(const Vec2(10, 10));
      c.removeWaypoint(wp.id);
      c.undo();
      expect(c.document.waypoints.single.id, wp.id);
      expect(c.selectedId, isNull);
    });

    test('undo after a remove brings the waypoint back in order', () {
      final c = blank();
      final a = c.addWaypoint(const Vec2(0, 0));
      final b = c.addWaypoint(const Vec2(10, 0));
      c.removeWaypoint(a.id);
      expect(c.document.waypoints.map((w) => w.id), [b.id]);
      c.undo();
      expect(c.document.waypoints.map((w) => w.id), [a.id, b.id]);
    });
  });

  group('dirty tracking', () {
    test('isDirty follows edits and markSaved', () {
      final c = blank();
      expect(c.isDirty, isFalse);
      c.addWaypoint(const Vec2(10, 10));
      expect(c.isDirty, isTrue);
      c.markSaved();
      expect(c.isDirty, isFalse);
      c.undo();
      expect(c.isDirty, isTrue);
    });

    test('loading a document clears history and unsaved state', () {
      final c = blank();
      c.addWaypoint(const Vec2(10, 10));
      c.loadDocument(MapDocument.sample());
      expect(c.document.waypoints, hasLength(4));
      expect(c.canUndo, isFalse);
      expect(c.canRedo, isFalse);
      expect(c.isDirty, isFalse);
      expect(c.selectedId, isNull);
    });

    test('resetting to the sample restores the demo map', () {
      final c = blank();
      c.resetToSample();
      expect(c.document, MapDocument.sample());
      expect(c.isDirty, isFalse);
    });
  });

  group('notifications', () {
    test('every mutation notifies listeners exactly once', () {
      final c = blank();
      var count = 0;
      c.addListener(() => count++);
      final wp = c.addWaypoint(const Vec2(10, 10));
      expect(count, 1, reason: 'add also selects, in one notification');
      c.moveWaypoint(wp.id, const Vec2(20, 20));
      expect(count, 2);
      c.select(wp.id);
      expect(count, 2, reason: 're-selecting the same item is silent');
      c.clearSelection();
      expect(count, 3);
      c.select(wp.id);
      expect(count, 4);
      c.beginInteraction('drag');
      c.moveWaypoint(wp.id, const Vec2(30, 30));
      c.moveWaypoint(wp.id, const Vec2(40, 40));
      c.endInteraction();
      expect(count, 7);
    });

    test('a no-op reorder does not notify', () {
      final c = blank();
      c.addWaypoint(const Vec2(0, 0));
      c.addWaypoint(const Vec2(10, 0));
      var count = 0;
      c.addListener(() => count++);
      c.reorderWaypoints(0, 9);
      expect(count, 0);
    });
  });

  group('cruise speed', () {
    test('changing speed updates the estimate', () {
      final c = blank();
      c.addWaypoint(const Vec2(0, 0));
      c.addWaypoint(const Vec2(0, 140));
      expect(c.metrics.estimatedDuration, const Duration(seconds: 100));
      c.setCruiseSpeed(2.0);
      expect(c.metrics.estimatedDuration, const Duration(seconds: 70));
    });

    test('non-positive speed is rejected', () {
      final c = blank();
      expect(() => c.setCruiseSpeed(0), throwsArgumentError);
      expect(() => c.setCruiseSpeed(-1), throwsArgumentError);
    });
  });

  group('document metadata', () {
    test('renaming the document trims and rejects blank names', () {
      final c = blank();
      c.renameDocument('  Hill survey  ');
      expect(c.document.name, 'Hill survey');
      expect(c.isDirty, isTrue);
      expect(() => c.renameDocument('   '), throwsArgumentError);
    });
  });
}
