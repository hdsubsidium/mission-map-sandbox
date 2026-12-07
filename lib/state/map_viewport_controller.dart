import 'dart:ui' show Size;

import 'package:flutter/foundation.dart';

import '../geometry/geometry.dart';
import '../models/vec2.dart';
import 'viewport.dart';

/// Owns the [MapViewport] for one canvas and drives the zoom controls.
///
/// Kept outside the widget so the toolbar, the status bar and tests can read
/// and change the transform without reaching into widget state.
class MapViewportController extends ChangeNotifier {
  MapViewport _viewport = MapViewport.identity;
  Size _size = Size.zero;
  bool _fitted = false;

  MapViewport get viewport => _viewport;

  Size get size => _size;

  bool get hasFitted => _fitted;

  void setViewport(MapViewport next) {
    if (next == _viewport) return;
    _viewport = next;
    notifyListeners();
  }

  /// Records the size of the canvas after each layout without touching the
  /// transform, so a later [fit] or [zoomBy] uses the current box instead of
  /// the size the canvas had when it was first fitted.
  void updateSize(Size size) {
    if (size.width <= 0 || size.height <= 0 || size == _size) return;
    _size = size;
  }

  /// Called after layout; fits the document the first time it is seen, or
  /// whenever [force] is set (after an import or reset).
  void ensureFitted(Size size, MapBounds bounds, {bool force = false}) {
    if (size.width <= 0 || size.height <= 0) return;
    _size = size;
    if (_fitted && !force) return;
    _fitted = true;
    _viewport = MapViewport.fit(bounds, size, padding: 32);
    notifyListeners();
  }

  /// Re-fits the current document (the “Fit” button and after an import).
  void fit(MapBounds bounds, {double padding = 32}) {
    if (_size.width <= 0 || _size.height <= 0) return;
    _fitted = true;
    setViewport(MapViewport.fit(bounds, _size, padding: padding));
  }

  /// Multiplies the zoom, anchored on the centre of the canvas.
  void zoomBy(double factor) {
    final focus = Vec2(_size.width / 2, _size.height / 2);
    setViewport(_viewport.zoomedAt(focus, factor));
  }

  void panBy(Vec2 screenDelta) => setViewport(_viewport.pannedBy(screenDelta));
}
