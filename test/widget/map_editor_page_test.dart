import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/app.dart';
import 'package:mission_map_sandbox/geometry/distance_format.dart';
import 'package:mission_map_sandbox/models/map_document.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/models/zone.dart';
import 'package:mission_map_sandbox/state/map_editor_controller.dart';
import 'package:mission_map_sandbox/state/map_viewport_controller.dart';
import 'package:mission_map_sandbox/state/viewport.dart';

Future<void> pumpApp(
  WidgetTester tester, {
  MapEditorController? controller,
  MapViewportController? viewport,
  Size size = const Size(1400, 900),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MissionMapApp(controller: controller, viewportController: viewport),
  );
  await tester.pumpAndSettle();
}

Finder statusText(String key) => find.byKey(ValueKey(key));

String textOf(WidgetTester tester, String key) {
  final widget = tester.widget<Text>(statusText(key));
  return widget.data ?? '';
}

/// Global position of a map coordinate inside the canvas.
Offset globalPoint(
  WidgetTester tester,
  MapViewportController vp,
  Vec2 mapPoint,
) {
  final canvas = tester.getTopLeft(find.byKey(const ValueKey('map-canvas')));
  final screen = vp.viewport.mapToScreen(mapPoint);
  return canvas + Offset(screen.x, screen.y);
}

void main() {
  group('layout', () {
    testWidgets('shows title, canvas, inspector and status bar', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.text('Mission Map Sandbox'), findsOneWidget);
      expect(find.byKey(const ValueKey('map-canvas')), findsOneWidget);
      expect(find.byKey(const ValueKey('inspector-panel')), findsOneWidget);
      expect(find.byKey(const ValueKey('status-distance')), findsOneWidget);
    });

    testWidgets('status bar reports the sample distance and counts', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      expect(
        textOf(tester, 'status-distance'),
        formatDistance(controller.metrics.totalDistance),
      );
      expect(textOf(tester, 'status-counts'), '4 waypoints · 3 zones');
      expect(
        textOf(tester, 'status-eta'),
        contains(formatDuration(controller.metrics.estimatedDuration)),
      );
    });

    testWidgets('narrow screens hide the inspector behind a button', (
      tester,
    ) async {
      await pumpApp(tester, size: const Size(700, 800));
      expect(find.byKey(const ValueKey('inspector-panel')), findsNothing);
      expect(
        find.byKey(const ValueKey('inspector-toggle-button')),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const ValueKey('inspector-toggle-button')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('inspector-panel')), findsOneWidget);
    });

    testWidgets('renders the attribution and fictional-data notice', (
      tester,
    ) async {
      await pumpApp(tester);
      expect(find.textContaining('Fictional map'), findsOneWidget);
    });
  });

  group('waypoints', () {
    testWidgets('add button appends a waypoint and updates the status bar', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.empty());
      await pumpApp(tester, controller: controller);

      expect(find.byKey(const ValueKey('empty-hint')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('add-waypoint-button')));
      await tester.pumpAndSettle();

      expect(controller.document.waypoints, hasLength(1));
      expect(find.byKey(const ValueKey('empty-hint')), findsNothing);
      expect(textOf(tester, 'status-counts'), '1 waypoint · 0 zones');
      final id = controller.document.waypoints.first.id;
      expect(find.byKey(ValueKey('waypoint-marker-$id')), findsOneWidget);
    });

    testWidgets('double tapping the canvas adds a waypoint there', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.empty());
      final vp = MapViewportController();
      await pumpApp(tester, controller: controller, viewport: vp);

      final target = globalPoint(tester, vp, const Vec2(600, 400));
      await tester.tapAt(target);
      await tester.pump(const Duration(milliseconds: 40));
      await tester.tapAt(target);
      await tester.pumpAndSettle();

      expect(controller.document.waypoints, hasLength(1));
      final position = controller.document.waypoints.first.position;
      expect(position.x, closeTo(600, 12));
      expect(position.y, closeTo(400, 12));
    });

    testWidgets('tapping a marker selects it and fills the inspector', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      final wp = controller.document.waypoints[1];
      await tester.tap(find.byKey(ValueKey('waypoint-marker-${wp.id}')));
      await tester.pumpAndSettle();

      expect(controller.selectedId, wp.id);
      expect(find.text('Creek crossing'), findsWidgets);
    });

    testWidgets('dragging a marker moves the waypoint', (tester) async {
      final controller = MapEditorController(document: MapDocument.sample());
      final vp = MapViewportController();
      await pumpApp(tester, controller: controller, viewport: vp);

      final wp = controller.document.waypoints.first;
      final before = wp.position;
      final beforeDistance = controller.metrics.totalDistance;

      await tester.drag(
        find.byKey(ValueKey('waypoint-marker-${wp.id}')),
        const Offset(80, 40),
      );
      await tester.pumpAndSettle();

      final after = controller.document.waypoints.first.position;
      final dX = after.x - before.x;
      final dY = after.y - before.y;
      // The pointer moved right and down; the gesture recogniser consumes a
      // few pixels of slop first, so check the 2:1 ratio rather than the
      // absolute distance.
      expect(dX, greaterThan(0));
      expect(dY, greaterThan(0));
      expect(dX, closeTo(dY * 2, 1.5));
      expect(
        controller.metrics.totalDistance,
        isNot(closeTo(beforeDistance, 0.5)),
      );
      expect(
        textOf(tester, 'status-distance'),
        formatDistance(controller.metrics.totalDistance),
      );
    });

    testWidgets('a drag is one undo step', (tester) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);
      final depthBefore = controller.undoDepth;

      await tester.drag(
        find.byKey(
          ValueKey('waypoint-marker-${controller.document.waypoints.first.id}'),
        ),
        const Offset(60, 30),
      );
      await tester.pumpAndSettle();
      expect(controller.undoDepth, depthBefore + 1);

      await tester.tap(find.byKey(const ValueKey('undo-button')));
      await tester.pumpAndSettle();
      expect(controller.document, MapDocument.sample());
    });

    testWidgets('renaming through the inspector updates the marker list', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      final wp = controller.document.waypoints.first;
      await tester.tap(find.byKey(ValueKey('waypoint-marker-${wp.id}')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('inspector-name-field')),
        'Kitchen rock',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(controller.document.waypoints.first.label, 'Kitchen rock');
    });

    testWidgets('delete removes the selected waypoint', (tester) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      final wp = controller.document.waypoints.first;
      await tester.tap(find.byKey(ValueKey('waypoint-tile-${wp.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('delete-selected-button')));
      await tester.pumpAndSettle();

      expect(controller.document.waypoints, hasLength(3));
      expect(find.byKey(ValueKey('waypoint-marker-${wp.id}')), findsNothing);
    });

    testWidgets('undo is disabled until something changes', (tester) async {
      await pumpApp(tester);
      IconButton undo() =>
          tester.widget<IconButton>(find.byKey(const ValueKey('undo-button')));
      expect(undo().onPressed, isNull);

      await tester.tap(find.byKey(const ValueKey('add-waypoint-button')));
      await tester.pumpAndSettle();
      expect(undo().onPressed, isNotNull);

      await tester.tap(find.byKey(const ValueKey('undo-button')));
      await tester.pumpAndSettle();
      expect(undo().onPressed, isNull);
    });
  });

  group('zones', () {
    testWidgets('adding a circle zone selects it and shows a radius field', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.empty());
      await pumpApp(tester, controller: controller);

      await tester.tap(find.byKey(const ValueKey('add-circle-zone-button')));
      await tester.pumpAndSettle();

      expect(controller.document.zones, hasLength(1));
      final zone = controller.document.zones.single as CircleZone;
      expect(controller.selectedId, zone.id);
      expect(find.byKey(ValueKey('zone-center-${zone.id}')), findsOneWidget);
      expect(find.byKey(ValueKey('zone-radius-${zone.id}')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('inspector-radius-field')),
        findsOneWidget,
      );
    });

    testWidgets('dragging the radius handle resizes the circle', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.empty());
      final vp = MapViewportController();
      await pumpApp(tester, controller: controller, viewport: vp);

      await tester.tap(find.byKey(const ValueKey('add-circle-zone-button')));
      await tester.pumpAndSettle();
      final zone = controller.document.zones.single as CircleZone;
      final before = zone.radius;

      await tester.drag(
        find.byKey(ValueKey('zone-radius-${zone.id}')),
        const Offset(50, 0),
      );
      await tester.pumpAndSettle();

      final after = (controller.document.zones.single as CircleZone).radius;
      expect(after, greaterThan(before));
      expect(after, lessThanOrEqualTo(before + 50 / vp.viewport.scale + 1));
    });

    testWidgets('dragging a polygon vertex edits that vertex', (tester) async {
      final controller = MapEditorController(document: MapDocument.empty());
      await pumpApp(tester, controller: controller);

      await tester.tap(find.byKey(const ValueKey('add-polygon-zone-button')));
      await tester.pumpAndSettle();
      final zone = controller.document.zones.single as PolygonZone;
      final before = zone.points.first;

      await tester.drag(
        find.byKey(ValueKey('zone-vertex-${zone.id}-0')),
        const Offset(30, 20),
      );
      await tester.pumpAndSettle();

      final after =
          (controller.document.zones.single as PolygonZone).points.first;
      expect(after.x, greaterThan(before.x));
      expect(after.y, greaterThan(before.y));
    });

    testWidgets('tapping inside a zone selects it', (tester) async {
      // Zones only, so no waypoint marker can intercept the tap.
      final document = MapDocument.empty().copyWith(
        zones: MapDocument.sample().zones,
      );
      final controller = MapEditorController(document: document);
      final vp = MapViewportController();
      await pumpApp(tester, controller: controller, viewport: vp);

      final polygon = controller.document.zones.whereType<PolygonZone>().first;
      controller.clearSelection();
      await tester.pumpAndSettle();

      await tester.tapAt(globalPoint(tester, vp, polygon.bounds.center));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();

      expect(controller.selectedId, polygon.id);
      expect(controller.selectionType, EditorSelectionType.zone);
    });

    testWidgets('changing the zone kind from the inspector works', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      final circle = controller.document.zones.whereType<CircleZone>().first;
      await tester.tap(find.byKey(ValueKey('zone-tile-${circle.id}')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('zone-kind-dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restricted').last);
      await tester.pumpAndSettle();

      final updated = controller.document.zones.firstWhere(
        (z) => z.id == circle.id,
      ) as CircleZone;
      expect(updated.kind, ZoneKind.restricted);
    });

    testWidgets('editing the radius field resizes the circle', (tester) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      final circle = controller.document.zones.whereType<CircleZone>().first;
      await tester.tap(find.byKey(ValueKey('zone-tile-${circle.id}')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const ValueKey('inspector-radius-field')),
        '420',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      final updated = controller.document.zones.firstWhere(
        (z) => z.id == circle.id,
      ) as CircleZone;
      expect(updated.radius, 420);
    });
  });

  group('viewport', () {
    testWidgets('zoom buttons change the scale and update the label', (
      tester,
    ) async {
      final vp = MapViewportController();
      await pumpApp(tester, viewport: vp);
      final initial = vp.viewport.scale;

      await tester.tap(find.byKey(const ValueKey('zoom-in-button')));
      await tester.pumpAndSettle();
      expect(vp.viewport.scale, greaterThan(initial));
      expect(textOf(tester, 'status-zoom'), vp.viewport.zoomLabel);

      await tester.tap(find.byKey(const ValueKey('zoom-out-button')));
      await tester.tap(find.byKey(const ValueKey('zoom-out-button')));
      await tester.pumpAndSettle();
      expect(vp.viewport.scale, lessThan(initial));
    });

    testWidgets('fit restores the whole map', (tester) async {
      final vp = MapViewportController();
      await pumpApp(tester, viewport: vp);
      final fitted = vp.viewport.scale;

      await tester.tap(find.byKey(const ValueKey('zoom-in-button')));
      await tester.pumpAndSettle();
      expect(vp.viewport.scale, isNot(fitted));

      await tester.tap(find.byKey(const ValueKey('fit-button')));
      await tester.pumpAndSettle();
      expect(vp.viewport.scale, closeTo(fitted, 1e-6));
    });

    testWidgets('fit uses the resized canvas without resetting the zoom', (
      tester,
    ) async {
      final vp = MapViewportController();
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller, viewport: vp);

      await tester.tap(find.byKey(const ValueKey('zoom-in-button')));
      await tester.pumpAndSettle();
      final zoomed = vp.viewport;

      // Simulate a window resize: the canvas gets a smaller box from layout.
      tester.view.physicalSize = const Size(900, 650);
      await tester.pumpAndSettle();

      // Resizing records the new size but must not silently re-fit the map.
      expect(vp.viewport.scale, closeTo(zoomed.scale, 1e-6));
      expect(vp.viewport.offset.x, closeTo(zoomed.offset.x, 1e-6));
      expect(vp.viewport.offset.y, closeTo(zoomed.offset.y, 1e-6));

      final canvasSize = tester.getSize(
        find.byKey(const ValueKey('map-canvas')),
      );
      expect(vp.size, canvasSize);
      final expected = MapViewport.fit(
        controller.document.bounds,
        canvasSize,
        padding: 32,
      );

      await tester.tap(find.byKey(const ValueKey('fit-button')));
      await tester.pumpAndSettle();

      expect(vp.viewport.scale, closeTo(expected.scale, 1e-6));
      expect(vp.viewport.offset.x, closeTo(expected.offset.x, 1e-6));
      expect(vp.viewport.offset.y, closeTo(expected.offset.y, 1e-6));
    });

    testWidgets('dragging the canvas background pans the map', (tester) async {
      final vp = MapViewportController();
      await pumpApp(tester, viewport: vp);
      final before = vp.viewport.offset;

      await tester.drag(
        find.byKey(const ValueKey('map-canvas')),
        const Offset(60, 45),
      );
      await tester.pumpAndSettle();

      final dx = vp.viewport.offset.x - before.x;
      final dy = vp.viewport.offset.y - before.y;
      expect(dx, inInclusiveRange(30, 60));
      expect(dy, inInclusiveRange(20, 45));
    });
  });

  group('document settings', () {
    testWidgets('map settings are shown when nothing is selected', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);
      expect(find.text('Map settings'), findsOneWidget);
      final nameField = tester.widget<TextField>(
        find.byKey(const ValueKey('document-name-field')),
      );
      expect(nameField.controller?.text, MapDocument.sample().name);
    });

    testWidgets('cruise speed can be changed from the inspector', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      await tester.enterText(
        find.byKey(const ValueKey('cruise-speed-field')),
        '2.5',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(controller.document.cruiseSpeedMps, 2.5);
      expect(find.textContaining('at 2.5 m/s'), findsWidgets);
    });

    testWidgets('invalid cruise speed is rejected without crashing', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      await tester.enterText(
        find.byKey(const ValueKey('cruise-speed-field')),
        '0',
      );
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();

      expect(controller.document.cruiseSpeedMps, 1.4);
      expect(find.textContaining('speed'), findsWidgets);
    });
  });

  group('clipboard export', () {
    testWidgets('export dialog shows JSON and copies it', (tester) async {
      final calls = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          calls.add(call);
          return null;
        },
      );
      addTearDown(() {
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        );
      });

      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      await tester.tap(find.byKey(const ValueKey('export-button')));
      await tester.pumpAndSettle();

      expect(find.text('Export map'), findsOneWidget);
      expect(find.textContaining('"schemaVersion": 1'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('export-copy-button')));
      await tester.pumpAndSettle();

      final clipboardCall = calls.firstWhere(
        (call) => call.method == 'Clipboard.setData',
        orElse: () => throw StateError('clipboard was never called'),
      );
      final text = (clipboardCall.arguments as Map)['text'] as String;
      expect(text, contains('"waypoints"'));
      expect(controller.isDirty, isFalse);
      expect(find.text('Copied to the clipboard'), findsOneWidget);
    });
  });

  group('import', () {
    testWidgets('importing valid JSON replaces the document', (tester) async {
      final controller = MapEditorController(document: MapDocument.empty());
      await pumpApp(tester, controller: controller);

      final imported = MapDocument.empty().copyWith(name: 'Imported map');
      final json = const JsonEncoder.withIndent('  ')
          .convert(imported.toJson());

      await tester.tap(find.byKey(const ValueKey('import-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('import-text-field')),
        json,
      );
      await tester.tap(find.byKey(const ValueKey('import-load-button')));
      await tester.pumpAndSettle();

      expect(controller.document.name, 'Imported map');
      expect(find.text('Import map'), findsNothing);
      expect(find.textContaining('Imported map'), findsWidgets);
    });

    testWidgets('invalid JSON shows an inline error and keeps the document', (
      tester,
    ) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      await tester.tap(find.byKey(const ValueKey('import-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const ValueKey('import-text-field')),
        '{oops',
      );
      await tester.tap(find.byKey(const ValueKey('import-load-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('import-error')), findsOneWidget);
      expect(find.textContaining('not valid JSON'), findsOneWidget);
      expect(controller.document, MapDocument.sample());
    });

    testWidgets('an empty import is rejected', (tester) async {
      final controller = MapEditorController(document: MapDocument.sample());
      await pumpApp(tester, controller: controller);

      await tester.tap(find.byKey(const ValueKey('import-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('import-load-button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('empty'), findsOneWidget);
      expect(controller.document, MapDocument.sample());
    });
  });
}
