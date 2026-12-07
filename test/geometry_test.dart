import 'package:flutter_test/flutter_test.dart';
import 'package:mission_map_sandbox/geometry/geometry.dart';
import 'package:mission_map_sandbox/models/vec2.dart';

void main() {
  group('Vec2', () {
    test('addition and subtraction are component-wise', () {
      expect(const Vec2(3, 4) + const Vec2(-1, 2), const Vec2(2, 6));
      expect(const Vec2(3, 4) - const Vec2(-1, 2), const Vec2(4, 2));
    });

    test('scalar multiplication and division scale both components', () {
      expect(const Vec2(3, -4) * 2, const Vec2(6, -8));
      expect(const Vec2(3, -4) / 2, const Vec2(1.5, -2));
    });

    test('length uses the Euclidean norm', () {
      expect(const Vec2(3, 4).length, closeTo(5, 1e-12));
      expect(Vec2.zero.length, 0);
    });

    test('distanceTo is symmetric', () {
      const a = Vec2(-2, 7);
      const b = Vec2(6, 1);
      expect(a.distanceTo(b), closeTo(b.distanceTo(a), 1e-12));
      expect(a.distanceTo(b), closeTo(10, 1e-12));
    });

    test('lerp interpolates and clamps nothing by itself', () {
      expect(
        const Vec2(0, 0).lerp(const Vec2(10, 20), 0.25),
        const Vec2(2.5, 5),
      );
      expect(const Vec2(0, 0).lerp(const Vec2(10, 20), 2), const Vec2(20, 40));
    });

    test('equality is exact but approximatelyEquals tolerates epsilon', () {
      expect(const Vec2(1, 2), const Vec2(1, 2));
      expect(const Vec2(1, 2), isNot(const Vec2(1, 2.0001)));
      expect(
        const Vec2(1, 2).approximatelyEquals(const Vec2(1 + 1e-10, 2 - 1e-10)),
        isTrue,
      );
      expect(
        const Vec2(1, 2).approximatelyEquals(const Vec2(1.001, 2)),
        isFalse,
      );
    });

    test('hashCode agrees with equality', () {
      expect(const Vec2(1.5, -2).hashCode, const Vec2(1.5, -2).hashCode);
    });

    test('clamp keeps the point inside an axis-aligned box', () {
      const p = Vec2(-5, 30);
      expect(p.clampRect(0, 0, 10, 20), const Vec2(0, 20));
      expect(const Vec2(5, 5).clampRect(0, 0, 10, 20), const Vec2(5, 5));
    });

    test('json round trip preserves coordinates', () {
      const p = Vec2(12.5, -3.25);
      final restored = Vec2.fromJson(p.toJson());
      expect(restored, p);
      expect(restored.x, 12.5);
      expect(restored.y, -3.25);
    });
  });

  group('polylineLength', () {
    test('empty and single point polylines have zero length', () {
      expect(polylineLength(const []), 0);
      expect(polylineLength(const [Vec2(4, 4)]), 0);
    });

    test('sums consecutive segment lengths', () {
      const points = [Vec2(0, 0), Vec2(3, 4), Vec2(3, 14)];
      expect(polylineLength(points), closeTo(15, 1e-12));
    });

    test('closed polylines include the return leg', () {
      const triangle = [Vec2(0, 0), Vec2(3, 0), Vec2(0, 4)];
      expect(polylineLength(triangle, closed: true), closeTo(12, 1e-12));
      expect(polylineLength(triangle), closeTo(8, 1e-12));
    });

    test('a repeated point contributes no length', () {
      const points = [Vec2(1, 1), Vec2(1, 1), Vec2(4, 5)];
      expect(polylineLength(points), closeTo(5, 1e-12));
    });
  });

  group('segmentLengths', () {
    test('returns one entry per edge, including the closing edge', () {
      const square = [Vec2(0, 0), Vec2(2, 0), Vec2(2, 2), Vec2(0, 2)];
      final lengths = segmentLengths(square, closed: true);
      expect(lengths, hasLength(4));
      expect(lengths, everyElement(closeTo(2, 1e-12)));
    });

    test('open polyline with a single point yields no segments', () {
      expect(segmentLengths(const [Vec2(0, 0)]), isEmpty);
    });
  });

  group('distancePointToSegment', () {
    test('perpendicular projection inside the segment', () {
      expect(
        distancePointToSegment(
          const Vec2(5, 3),
          const Vec2(0, 0),
          const Vec2(10, 0),
        ),
        closeTo(3, 1e-12),
      );
    });

    test('clamps to the nearest endpoint', () {
      expect(
        distancePointToSegment(
          const Vec2(-4, 3),
          const Vec2(0, 0),
          const Vec2(10, 0),
        ),
        closeTo(5, 1e-12),
      );
      expect(
        distancePointToSegment(
          const Vec2(14, -3),
          const Vec2(0, 0),
          const Vec2(10, 0),
        ),
        closeTo(5, 1e-12),
      );
    });

    test('degenerate segment behaves like a point', () {
      expect(
        distancePointToSegment(
          const Vec2(3, 4),
          const Vec2(0, 0),
          const Vec2(0, 0),
        ),
        closeTo(5, 1e-12),
      );
    });

    test('point on the segment has zero distance', () {
      expect(
        distancePointToSegment(
          const Vec2(5, 0),
          const Vec2(0, 0),
          const Vec2(10, 0),
        ),
        closeTo(0, 1e-12),
      );
    });
  });

  group('segment intersection', () {
    test('crossing segments intersect', () {
      expect(
        segmentsIntersect(
          const Vec2(0, 0),
          const Vec2(10, 10),
          const Vec2(0, 10),
          const Vec2(10, 0),
        ),
        isTrue,
      );
    });

    test('parallel segments do not intersect', () {
      expect(
        segmentsIntersect(
          const Vec2(0, 0),
          const Vec2(10, 0),
          const Vec2(0, 2),
          const Vec2(10, 2),
        ),
        isFalse,
      );
    });

    test('collinear but disjoint segments do not intersect', () {
      expect(
        segmentsIntersect(
          const Vec2(0, 0),
          const Vec2(2, 0),
          const Vec2(5, 0),
          const Vec2(9, 0),
        ),
        isFalse,
      );
    });

    test('touching at a shared endpoint counts as intersecting', () {
      expect(
        segmentsIntersect(
          const Vec2(0, 0),
          const Vec2(4, 0),
          const Vec2(4, 0),
          const Vec2(4, 6),
        ),
        isTrue,
      );
    });
  });

  group('circleContains', () {
    test('centre and interior points are contained', () {
      expect(circleContains(const Vec2(10, 10), 5, const Vec2(10, 10)), isTrue);
      expect(circleContains(const Vec2(10, 10), 5, const Vec2(13, 14)), isTrue);
    });

    test('boundary points count as inside', () {
      expect(circleContains(const Vec2(0, 0), 5, const Vec2(5, 0)), isTrue);
    });

    test('outside points are rejected', () {
      expect(circleContains(const Vec2(0, 0), 5, const Vec2(5.01, 0)), isFalse);
    });

    test('zero-radius circle contains only its centre', () {
      expect(circleContains(const Vec2(1, 1), 0, const Vec2(1, 1)), isTrue);
      expect(circleContains(const Vec2(1, 1), 0, const Vec2(1.1, 1)), isFalse);
    });
  });

  group('polygonContains', () {
    const square = [Vec2(0, 0), Vec2(10, 0), Vec2(10, 10), Vec2(0, 10)];

    test('interior point is contained', () {
      expect(polygonContains(square, const Vec2(5, 5)), isTrue);
    });

    test('exterior point is rejected', () {
      expect(polygonContains(square, const Vec2(15, 5)), isFalse);
      expect(polygonContains(square, const Vec2(-1, 5)), isFalse);
    });

    test('concave polygon excludes the notch', () {
      const chevron = [
        Vec2(0, 0),
        Vec2(10, 0),
        Vec2(10, 10),
        Vec2(5, 2),
        Vec2(0, 10),
      ];
      expect(polygonContains(chevron, const Vec2(5, 8)), isFalse);
      expect(polygonContains(chevron, const Vec2(2, 2)), isTrue);
      expect(polygonContains(chevron, const Vec2(8, 2)), isTrue);
    });

    test('degenerate polygons never contain anything', () {
      expect(polygonContains(const [], const Vec2(0, 0)), isFalse);
      expect(
        polygonContains(const [Vec2(0, 0), Vec2(5, 5)], const Vec2(1, 1)),
        isFalse,
      );
    });

    test('works for a non-convex L shape', () {
      const lShape = [
        Vec2(0, 0),
        Vec2(10, 0),
        Vec2(10, 4),
        Vec2(4, 4),
        Vec2(4, 10),
        Vec2(0, 10),
      ];
      expect(polygonContains(lShape, const Vec2(2, 8)), isTrue);
      expect(polygonContains(lShape, const Vec2(8, 8)), isFalse);
      expect(polygonContains(lShape, const Vec2(8, 2)), isTrue);
    });
  });

  group('pathBounds', () {
    test('bounds cover every point', () {
      final b = pathBounds(const [Vec2(3, -2), Vec2(-4, 9), Vec2(0, 1)]);
      expect(b.minX, -4);
      expect(b.minY, -2);
      expect(b.maxX, 3);
      expect(b.maxY, 9);
      expect(b.width, 7);
      expect(b.height, 11);
    });

    test('empty input yields zero-area bounds at the origin', () {
      final b = pathBounds(const []);
      expect(b.hasArea, isFalse);
      expect(b.width, 0);
      expect(b.height, 0);
    });

    test('a single point has zero-area bounds', () {
      final b = pathBounds(const [Vec2(2, 2)]);
      expect(b.hasArea, isFalse);
      expect(b.width, 0);
      expect(b.height, 0);
      expect(b.center, const Vec2(2, 2));
    });

    test('union expands to include another box', () {
      final a = pathBounds(const [Vec2(0, 0), Vec2(1, 1)]);
      final b = pathBounds(const [Vec2(5, -5)]);
      final u = a.union(b);
      expect(u.minX, 0);
      expect(u.minY, -5);
      expect(u.maxX, 5);
      expect(u.maxY, 1);
    });

    test('padded grows by the amount on every side', () {
      final b = pathBounds(const [Vec2(0, 0), Vec2(10, 10)]).padded(2);
      expect(b.minX, -2);
      expect(b.minY, -2);
      expect(b.maxX, 12);
      expect(b.maxY, 12);
    });
  });

  group('polygonArea', () {
    test('square area is positive', () {
      const square = [Vec2(0, 0), Vec2(4, 0), Vec2(4, 4), Vec2(0, 4)];
      expect(polygonArea(square), closeTo(16, 1e-12));
    });

    test('area is orientation independent', () {
      const ccw = [Vec2(0, 0), Vec2(4, 0), Vec2(4, 4), Vec2(0, 4)];
      final cw = ccw.reversed.toList();
      expect(polygonArea(cw), closeTo(polygonArea(ccw), 1e-12));
    });
  });
}
