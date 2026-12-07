import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/geometry/geometry.dart';
import 'package:mission_map_sandbox/models/vec2.dart';
import 'package:mission_map_sandbox/state/viewport.dart';

void main() {
  group('map <-> screen', () {
    test('mapToScreen applies scale then translation', () {
      const vp = MapViewport(scale: 2, offset: Vec2(100, 50));
      expect(vp.mapToScreen(const Vec2(10, 20)), const Vec2(120, 90));
    });

    test('screenToMap inverts mapToScreen', () {
      const vp = MapViewport(scale: 1.75, offset: Vec2(-30, 12.5));
      const point = Vec2(123.25, 456.75);
      expect(vp.screenToMap(vp.mapToScreen(point)).x, closeTo(point.x, 1e-9));
      expect(vp.screenToMap(vp.mapToScreen(point)).y, closeTo(point.y, 1e-9));
    });
  });

  group('panning', () {
    test('panBy moves the offset by a screen delta', () {
      const vp = MapViewport(scale: 1, offset: Vec2(10, 10));
      final panned = vp.pannedBy(const Vec2(5, -3));
      expect(panned.offset, const Vec2(15, 7));
      expect(panned.scale, 1);
    });

    test('panning does not change the map point under the pointer start', () {
      const vp = MapViewport(scale: 0.5, offset: Vec2(0, 0));
      final startMap = vp.screenToMap(const Vec2(100, 100));
      final panned = vp.pannedBy(const Vec2(40, 0));
      expect(panned.screenToMap(const Vec2(140, 100)), startMap);
    });
  });

  group('zooming', () {
    test('zooming keeps the focus point anchored', () {
      const vp = MapViewport(scale: 1, offset: Vec2(0, 0));
      const focus = Vec2(200, 150);
      final anchor = vp.screenToMap(focus);
      final zoomed = vp.zoomedAt(focus, 2);
      expect(zoomed.scale, 2);
      expect(zoomed.mapToScreen(anchor).x, closeTo(focus.x, 1e-9));
      expect(zoomed.mapToScreen(anchor).y, closeTo(focus.y, 1e-9));
    });

    test('zoom out keeps the focus point anchored too', () {
      const vp = MapViewport(scale: 1.2, offset: Vec2(-10, 5));
      const focus = Vec2(300, 220);
      final anchor = vp.screenToMap(focus);
      final zoomed = vp.zoomedAt(focus, 0.5);
      expect(zoomed.mapToScreen(anchor).x, closeTo(focus.x, 1e-9));
    });

    test('scale is clamped to the allowed range', () {
      const vp = MapViewport(scale: 1, offset: Vec2(0, 0));
      expect(vp.zoomedAt(const Vec2(0, 0), 1000).scale, MapViewport.maxScale);
      expect(vp.zoomedAt(const Vec2(0, 0), 0.0001).scale, MapViewport.minScale);
    });

    test('a factor of one is a no-op', () {
      const vp = MapViewport(scale: 1.3, offset: Vec2(7, 9));
      final same = vp.zoomedAt(const Vec2(100, 100), 1);
      expect(same.scale, vp.scale);
      expect(same.offset.x, closeTo(vp.offset.x, 1e-9));
    });
  });

  group('fit', () {
    const world = MapBounds(0, 0, 2400, 1600);

    test('fits the whole world inside the viewport', () {
      final vp = MapViewport.fit(world, const Size(1200, 800), padding: 0);
      expect(vp.scale, closeTo(0.5, 1e-9));
      final tl = vp.mapToScreen(const Vec2(0, 0));
      final br = vp.mapToScreen(const Vec2(2400, 1600));
      expect(tl.x, closeTo(0, 1e-9));
      expect(tl.y, closeTo(0, 1e-9));
      expect(br.x, closeTo(1200, 1e-9));
      expect(br.y, closeTo(800, 1e-9));
    });

    test('padding leaves a margin on the tighter axis', () {
      final vp = MapViewport.fit(world, const Size(1200, 800), padding: 40);
      // Height is the tighter axis: (800 - 80) / 1600 = 0.45.
      expect(vp.scale, closeTo(0.45, 1e-9));
      final tl = vp.mapToScreen(const Vec2(0, 0));
      expect(tl.y, closeTo(40, 1e-9));
      expect(tl.x, greaterThanOrEqualTo(40));
    });

    test('centres the world in a mismatched aspect ratio', () {
      // A very wide view: height limits the scale, so the leftover space is
      // split equally on the left and right.
      final vp = MapViewport.fit(world, const Size(4800, 400), padding: 0);
      expect(vp.scale, closeTo(0.25, 1e-9));
      final tl = vp.mapToScreen(const Vec2(0, 0));
      expect(tl.y, closeTo(0, 1e-9));
      expect(tl.x, closeTo(2100, 1e-9));
    });

    test('an empty or zero-size viewport does not divide by zero', () {
      final vp = MapViewport.fit(world, Size.zero, padding: 0);
      expect(vp.scale, MapViewport.minScale);
      expect(vp.scale.isFinite, isTrue);
      expect(vp.offset.x.isFinite, isTrue);
      expect(vp.offset.y.isFinite, isTrue);
    });

    test('fitting a degenerate box still produces a usable scale', () {
      final vp = MapViewport.fit(
        pathBounds(const [Vec2(500, 500)]),
        const Size(800, 600),
        padding: 20,
      );
      expect(vp.scale.isFinite, isTrue);
      expect(vp.scale, greaterThanOrEqualTo(MapViewport.minScale));
      final p = vp.mapToScreen(const Vec2(500, 500));
      expect(p.x, closeTo(400, 1e-6));
      expect(p.y, closeTo(300, 1e-6));
    });
  });

  group('visibleBounds', () {
    test('reports the map rectangle covered by the viewport', () {
      const vp = MapViewport(scale: 0.5, offset: Vec2(0, 0));
      final visible = vp.visibleBounds(const Size(1200, 800));
      expect(visible.minX, 0);
      expect(visible.minY, 0);
      expect(visible.maxX, 2400);
      expect(visible.maxY, 1600);
    });

    test('tracks a panned viewport', () {
      const vp = MapViewport(scale: 1, offset: Vec2(-100, -50));
      final visible = vp.visibleBounds(const Size(400, 300));
      expect(visible.minX, 100);
      expect(visible.minY, 50);
      expect(visible.maxX, 500);
      expect(visible.maxY, 350);
    });
  });

  group('zoom labels', () {
    test('formats the scale as a percentage', () {
      expect(const MapViewport(scale: 0.5, offset: Vec2.zero).zoomLabel, '50%');
      expect(const MapViewport(scale: 1, offset: Vec2.zero).zoomLabel, '100%');
      expect(
        const MapViewport(scale: 1.234, offset: Vec2.zero).zoomLabel,
        '123%',
      );
    });
  });
}
