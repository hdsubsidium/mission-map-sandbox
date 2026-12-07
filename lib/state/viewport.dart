import 'dart:math' as math;
import 'dart:ui' show Size;

import '../geometry/geometry.dart';
import '../models/vec2.dart';

/// Immutable pan/zoom transform between map metres and screen pixels.
///
/// Keeping this as a value object (instead of leaning on
/// `InteractiveViewer`) means the canvas, the hit-testing and the tests all
/// agree on exactly one transform.
class MapViewport {
  const MapViewport({required this.scale, required this.offset});

  static const double minScale = 0.1;
  static const double maxScale = 8.0;

  /// Screen pixels per map metre.
  final double scale;

  /// Screen position of map coordinate `(0, 0)`.
  final Vec2 offset;

  static const MapViewport identity = MapViewport(scale: 1, offset: Vec2.zero);

  Vec2 mapToScreen(Vec2 point) =>
      Vec2(point.x * scale + offset.x, point.y * scale + offset.y);

  Vec2 screenToMap(Vec2 screen) =>
      Vec2((screen.x - offset.x) / scale, (screen.y - offset.y) / scale);

  MapViewport pannedBy(Vec2 screenDelta) =>
      MapViewport(scale: scale, offset: offset + screenDelta);

  MapViewport withScale(double newScale) =>
      MapViewport(scale: _clampScale(newScale), offset: offset);

  /// Multiplies the scale by [factor] while keeping the map point under
  /// [focus] pinned to the same screen pixel.
  MapViewport zoomedAt(Vec2 focus, double factor) {
    if (!factor.isFinite || factor <= 0) return this;
    final target = _clampScale(scale * factor);
    if (target == scale) return this;
    final anchor = screenToMap(focus);
    return MapViewport(
      scale: target,
      offset: Vec2(focus.x - anchor.x * target, focus.y - anchor.y * target),
    );
  }

  /// Rectangle of map space currently visible in a viewport of [size].
  MapBounds visibleBounds(Size size) {
    final topLeft = screenToMap(Vec2.zero);
    final bottomRight = screenToMap(Vec2(size.width, size.height));
    return MapBounds(
      math.min(topLeft.x, bottomRight.x),
      math.min(topLeft.y, bottomRight.y),
      math.max(topLeft.x, bottomRight.x),
      math.max(topLeft.y, bottomRight.y),
    );
  }

  /// Fits [bounds] into [size], leaving [padding] pixels on each edge.
  ///
  /// Degenerate boxes (a single point, an empty document) fall back to the
  /// maximum zoom so the point is visible instead of dividing by zero.
  static MapViewport fit(MapBounds bounds, Size size, {double padding = 0}) {
    if (size.width <= 0 || size.height <= 0) {
      return const MapViewport(scale: minScale, offset: Vec2.zero);
    }
    final availableWidth = math.max(size.width - padding * 2, 1.0);
    final availableHeight = math.max(size.height - padding * 2, 1.0);
    final width = bounds.hasArea ? bounds.width : 0.0;
    final height = bounds.hasArea ? bounds.height : 0.0;

    double scale;
    if (width <= 0 && height <= 0) {
      scale = maxScale;
    } else if (width <= 0) {
      scale = _clampScale(availableHeight / height);
    } else if (height <= 0) {
      scale = _clampScale(availableWidth / width);
    } else {
      scale = _clampScale(
        math.min(availableWidth / width, availableHeight / height),
      );
    }

    final offset = Vec2(
      (size.width - width * scale) / 2 - bounds.minX * scale,
      (size.height - height * scale) / 2 - bounds.minY * scale,
    );
    return MapViewport(scale: scale, offset: offset);
  }

  /// e.g. `125%`.
  String get zoomLabel => '${(scale * 100).round()}%';

  static double _clampScale(double value) {
    if (!value.isFinite) return maxScale;
    return value.clamp(minScale, maxScale);
  }

  @override
  bool operator ==(Object other) =>
      other is MapViewport && other.scale == scale && other.offset == offset;

  @override
  int get hashCode => Object.hash(scale, offset);

  @override
  String toString() => 'MapViewport($zoomLabel, $offset)';
}
