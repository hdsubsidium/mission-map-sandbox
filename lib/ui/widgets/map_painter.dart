import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../geometry/distance_format.dart';
import '../../geometry/geometry.dart';
import '../../models/map_document.dart';
import '../../models/vec2.dart';
import '../../models/waypoint.dart';
import '../../models/zone.dart';
import '../../state/viewport.dart';
import '../theme.dart';

/// Draws the grid, zones and route. Waypoint markers and zone handles are
/// widgets layered on top so they can be dragged and focused.
class MapPainter extends CustomPainter {
  MapPainter({
    required this.document,
    required this.viewport,
    required this.selectedId,
  });

  final MapDocument document;
  final MapViewport viewport;
  final String? selectedId;

  static const double _minorStep = 100;
  static const double _majorEvery = 5; // every 500 map units

  @override
  void paint(Canvas canvas, Size size) {
    final world = document.bounds;
    final worldRect = Rect.fromLTRB(
      viewport.mapToScreen(Vec2(world.minX, world.minY)).x,
      viewport.mapToScreen(Vec2(world.minX, world.minY)).y,
      viewport.mapToScreen(Vec2(world.maxX, world.maxY)).x,
      viewport.mapToScreen(Vec2(world.maxX, world.maxY)).y,
    );

    canvas.drawRect(Offset.zero & size, Paint()..color = MapTheme.paperShade);
    canvas.drawRect(worldRect, Paint()..color = MapTheme.paper);

    _paintGrid(canvas, size, world);
    _paintZones(canvas);
    _paintRoute(canvas);

    canvas.drawRect(
      worldRect,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = MapTheme.ink.withValues(alpha: 0.55),
    );
  }

  void _paintGrid(Canvas canvas, Size size, MapBounds world) {
    if (viewport.scale < 0.12) return;
    final visible = viewport.visibleBounds(size).intersectWorld(world);
    if (!visible.hasArea) return;

    final minor = Paint()
      ..color = MapTheme.grid.withValues(alpha: 0.16)
      ..strokeWidth = 1;
    final major = Paint()
      ..color = MapTheme.grid.withValues(alpha: 0.30)
      ..strokeWidth = 1.2;

    final startX = (visible.minX / _minorStep).floor() * _minorStep;
    final startY = (visible.minY / _minorStep).floor() * _minorStep;
    final maxLines = 400;

    final top = viewport.mapToScreen(Vec2(visible.minX, visible.minY)).y;
    final bottom = viewport.mapToScreen(Vec2(visible.maxX, visible.maxY)).y;
    final left = viewport.mapToScreen(Vec2(visible.minX, visible.minY)).x;
    final right = viewport.mapToScreen(Vec2(visible.maxX, visible.maxY)).x;

    var drawn = 0;
    for (
      var x = startX;
      x <= visible.maxX && drawn < maxLines;
      x += _minorStep
    ) {
      final screenX = viewport.mapToScreen(Vec2(x, 0)).x;
      final isMajor = (x / _minorStep) % _majorEvery == 0;
      canvas.drawLine(
        Offset(screenX, top),
        Offset(screenX, bottom),
        isMajor ? major : minor,
      );
      drawn++;
    }
    drawn = 0;
    for (
      var y = startY;
      y <= visible.maxY && drawn < maxLines;
      y += _minorStep
    ) {
      final screenY = viewport.mapToScreen(Vec2(0, y)).y;
      final isMajor = (y / _minorStep) % _majorEvery == 0;
      canvas.drawLine(
        Offset(left, screenY),
        Offset(right, screenY),
        isMajor ? major : minor,
      );
      drawn++;
    }
  }

  void _paintZones(Canvas canvas) {
    for (final zone in document.zones) {
      final color = MapTheme.zoneColor(zone.kind);
      final selected = zone.id == selectedId;
      final fill = Paint()
        ..style = PaintingStyle.fill
        ..color = color.withValues(alpha: selected ? 0.24 : 0.16);
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = selected ? 2.6 : 1.4
        ..color = selected ? color : color.withValues(alpha: 0.8);

      if (zone is CircleZone) {
        final center = viewport.mapToScreen(zone.center);
        canvas.drawCircle(
          Offset(center.x, center.y),
          zone.radius * viewport.scale,
          fill,
        );
        canvas.drawCircle(
          Offset(center.x, center.y),
          zone.radius * viewport.scale,
          stroke,
        );
      } else if (zone is PolygonZone) {
        final path = _polygonPath(zone.points);
        canvas.drawPath(path, fill);
        canvas.drawPath(path, stroke);
      }
    }
  }

  Path _polygonPath(List<Vec2> points) {
    final path = Path();
    for (var i = 0; i < points.length; i++) {
      final screen = viewport.mapToScreen(points[i]);
      if (i == 0) {
        path.moveTo(screen.x, screen.y);
      } else {
        path.lineTo(screen.x, screen.y);
      }
    }
    path.close();
    return path;
  }

  void _paintRoute(Canvas canvas) {
    final waypoints = document.waypoints;
    if (waypoints.length < 2) return;

    final path = Path();
    for (var i = 0; i < waypoints.length; i++) {
      final screen = viewport.mapToScreen(waypoints[i].position);
      if (i == 0) {
        path.moveTo(screen.x, screen.y);
      } else {
        path.lineTo(screen.x, screen.y);
      }
    }

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = MapTheme.paper.withValues(alpha: 0.9),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = MapTheme.accent,
    );

    if (viewport.scale >= 0.35) {
      _paintSegmentLabels(canvas, waypoints);
    }
  }

  void _paintSegmentLabels(Canvas canvas, List<Waypoint> waypoints) {
    for (var i = 0; i < waypoints.length - 1; i++) {
      final a = viewport.mapToScreen(waypoints[i].position);
      final b = viewport.mapToScreen(waypoints[i + 1].position);
      final mid = Offset((a.x + b.x) / 2, (a.y + b.y) / 2);
      final length = waypoints[i].position.distanceTo(
        waypoints[i + 1].position,
      );
      final painter = TextPainter(
        text: TextSpan(
          text: formatDistance(length),
          style: const TextStyle(
            color: MapTheme.mutedInk,
            fontSize: 10,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final rect = Rect.fromCenter(
        center: mid,
        width: painter.width + 8,
        height: painter.height + 4,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(4)),
        Paint()..color = MapTheme.paper.withValues(alpha: 0.85),
      );
      painter.paint(
        canvas,
        Offset(mid.dx - painter.width / 2, mid.dy - painter.height / 2),
      );
    }
  }

  @override
  bool shouldRepaint(MapPainter oldDelegate) =>
      oldDelegate.document != document ||
      oldDelegate.viewport != viewport ||
      oldDelegate.selectedId != selectedId;
}

/// Small helpers used by the painter and the canvas chrome.
extension MapBoundsIntersection on MapBounds {
  MapBounds intersectWorld(MapBounds world) => MapBounds(
    math.max(minX, world.minX),
    math.max(minY, world.minY),
    math.min(maxX, world.maxX),
    math.min(maxY, world.maxY),
  );
}
