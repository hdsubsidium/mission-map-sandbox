import 'package:material_ui/material_ui.dart';

import '../../geometry/distance_format.dart';
import '../../models/vec2.dart';
import '../../models/waypoint.dart';
import '../../models/zone.dart';
import '../../state/map_editor_controller.dart';
import '../../state/map_viewport_controller.dart';
import '../../state/viewport.dart';
import '../theme.dart';
import 'map_painter.dart';

/// Interactive canvas: painted map, draggable waypoints and zone handles.
class MapCanvas extends StatefulWidget {
  const MapCanvas({
    super.key,
    required this.controller,
    required this.viewportController,
  });

  final MapEditorController controller;
  final MapViewportController viewportController;

  @override
  State<MapCanvas> createState() => _MapCanvasState();
}

class _MapCanvasState extends State<MapCanvas> {
  bool _fitScheduled = false;
  int _fittedGeneration = -1;
  MapViewport _gestureStart = MapViewport.identity;
  Offset _gestureFocal = Offset.zero;
  Offset? _doubleTapLocal;

  MapEditorController get _editor => widget.controller;

  MapViewportController get _vp => widget.viewportController;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_editor, _vp]),
      builder: (context, _) {
        return LayoutBuilder(
          builder: (context, constraints) {
            final size = constraints.biggest;
            _scheduleFit(size);
            final vp = _vp.viewport;

            // The map background handles tap/double-tap/pan. Markers and
            // zone handles sit above it in the stack, so their own gestures
            // never compete with the canvas double-tap recogniser.
            return ClipRect(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: GestureDetector(
                      key: const ValueKey('map-canvas'),
                      behavior: HitTestBehavior.opaque,
                      onTapUp: (details) =>
                          _handleTap(details.localPosition, vp),
                      onDoubleTapDown: (details) =>
                          _doubleTapLocal = details.localPosition,
                      onDoubleTap: () => _addWaypointAt(_doubleTapLocal, vp),
                      onScaleStart: (details) {
                        _gestureStart = _vp.viewport;
                        _gestureFocal = details.localFocalPoint;
                      },
                      onScaleUpdate: (details) => _handleScale(details),
                      child: CustomPaint(
                        painter: MapPainter(
                          document: _editor.document,
                          viewport: vp,
                          selectedId: _editor.selectedId,
                        ),
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                  ..._buildZoneHandles(vp),
                  ..._buildWaypoints(vp),
                  _buildChrome(vp),
                  if (_editor.document.waypoints.isEmpty) _buildEmptyHint(),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _scheduleFit(Size size) {
    // Track every layout so Fit and the zoom anchor use the current canvas,
    // even while an existing zoom is preserved across a window resize.
    _vp.updateSize(size);
    final generationChanged = _fittedGeneration != _editor.documentGeneration;
    if (!generationChanged && _vp.hasFitted) return;
    if (_fitScheduled) return;
    _fitScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fitScheduled = false;
      if (!mounted) return;
      final force = _fittedGeneration != _editor.documentGeneration;
      _fittedGeneration = _editor.documentGeneration;
      _vp.ensureFitted(size, _editor.document.bounds, force: force);
    });
  }

  void _handleScale(ScaleUpdateDetails details) {
    if (details.pointerCount >= 2) {
      _vp.setViewport(
        _gestureStart.zoomedAt(_toVec(details.localFocalPoint), details.scale),
      );
      return;
    }
    final delta = details.localFocalPoint - _gestureFocal;
    _vp.setViewport(_gestureStart.pannedBy(Vec2(delta.dx, delta.dy)));
  }

  void _handleTap(Offset local, MapViewport vp) {
    final point = vp.screenToMap(_toVec(local));
    Zone? hit;
    for (final zone in _editor.document.zones) {
      if (zone.contains(point)) hit = zone;
    }
    if (hit != null) {
      _editor.select(hit.id);
    } else if (_editor.selectedId != null) {
      _editor.clearSelection();
    }
  }

  void _addWaypointAt(Offset? local, MapViewport vp) {
    if (local == null) return;
    _editor.addWaypoint(vp.screenToMap(_toVec(local)));
  }

  List<Widget> _buildWaypoints(MapViewport vp) {
    final waypoints = _editor.document.waypoints;
    return [
      for (var i = 0; i < waypoints.length; i++)
        _waypointMarker(waypoints[i], i, vp),
    ];
  }

  Widget _waypointMarker(Waypoint waypoint, int index, MapViewport vp) {
    final screen = vp.mapToScreen(waypoint.position);
    final selected = _editor.selectedId == waypoint.id;
    return Positioned(
      left: screen.x - 17,
      top: screen.y - 17,
      child: Semantics(
        label: 'Waypoint ${waypoint.label}',
        button: true,
        child: GestureDetector(
          key: ValueKey('waypoint-marker-${waypoint.id}'),
          behavior: HitTestBehavior.opaque,
          onTap: () => _editor.select(waypoint.id),
          onPanStart: (_) => _editor.beginInteraction('Move ${waypoint.label}'),
          onPanUpdate: (details) {
            final current = _editor.waypointById(waypoint.id);
            if (current == null || vp.scale <= 0) return;
            _editor.moveWaypoint(
              waypoint.id,
              current.position +
                  Vec2(details.delta.dx, details.delta.dy) / vp.scale,
            );
          },
          onPanEnd: (_) => _editor.endInteraction(),
          onPanCancel: () => _editor.endInteraction(),
          child: Tooltip(
            message: '${index + 1}. ${waypoint.label}',
            child: Container(
              width: 34,
              height: 34,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? MapTheme.accent : MapTheme.panel,
                shape: BoxShape.circle,
                border: Border.all(color: MapTheme.accent, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x33000000),
                    blurRadius: 4,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: selected ? Colors.white : MapTheme.accent,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildZoneHandles(MapViewport vp) {
    final selectedZone = _editor.selectedZone;
    if (selectedZone == null) return const [];
    final widgets = <Widget>[];

    final center = vp.mapToScreen(
      selectedZone is CircleZone
          ? selectedZone.center
          : (selectedZone as PolygonZone).bounds.center,
    );

    widgets.add(
      Positioned(
        left: center.x - 11,
        top: center.y - 11,
        child: Semantics(
          label: 'Move zone ${selectedZone.name}',
          child: GestureDetector(
            key: ValueKey('zone-center-${selectedZone.id}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => _editor.select(selectedZone.id),
            onPanStart: (_) => _editor.beginInteraction('Move zone'),
            onPanUpdate: (details) {
              final zone = _editor.zoneById(selectedZone.id);
              if (zone == null || vp.scale <= 0) return;
              final base = zone is CircleZone
                  ? zone.center
                  : zone.bounds.center;
              _editor.moveZone(
                zone.id,
                base + Vec2(details.delta.dx, details.delta.dy) / vp.scale,
              );
            },
            onPanEnd: (_) => _editor.endInteraction(),
            onPanCancel: () => _editor.endInteraction(),
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: MapTheme.zoneColor(selectedZone.kind),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(color: Color(0x33000000), blurRadius: 3),
                ],
              ),
              transformAlignment: Alignment.center,
              transform: Matrix4.rotationZ(0.785398),
            ),
          ),
        ),
      ),
    );

    if (selectedZone is CircleZone) {
      final handle = vp.mapToScreen(
        selectedZone.center + Vec2(selectedZone.radius, 0),
      );
      widgets.add(
        Positioned(
          left: handle.x - 9,
          top: handle.y - 9,
          child: Semantics(
            label: 'Resize zone ${selectedZone.name}',
            child: GestureDetector(
              key: ValueKey('zone-radius-${selectedZone.id}'),
              behavior: HitTestBehavior.opaque,
              onPanStart: (_) => _editor.beginInteraction('Resize zone'),
              onPanUpdate: (details) {
                final zone = _editor.zoneById(selectedZone.id);
                if (zone is! CircleZone || vp.scale <= 0) return;
                final from = zone.center + Vec2(zone.radius, 0);
                final next =
                    from + Vec2(details.delta.dx, details.delta.dy) / vp.scale;
                _editor.resizeZone(zone.id, (next - zone.center).length);
              },
              onPanEnd: (_) => _editor.endInteraction(),
              onPanCancel: () => _editor.endInteraction(),
              child: Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: MapTheme.zoneColor(selectedZone.kind),
                    width: 2,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (selectedZone is PolygonZone) {
      for (var i = 0; i < selectedZone.points.length; i++) {
        final screen = vp.mapToScreen(selectedZone.points[i]);
        final zone = selectedZone;
        widgets.add(
          Positioned(
            left: screen.x - 8,
            top: screen.y - 8,
            child: Semantics(
              label: 'Vertex ${i + 1} of ${zone.name}',
              child: GestureDetector(
                key: ValueKey('zone-vertex-${zone.id}-$i'),
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => _editor.beginInteraction('Move vertex'),
                onPanUpdate: (details) {
                  final current = _editor.zoneById(zone.id);
                  if (current is! PolygonZone || vp.scale <= 0) return;
                  if (i >= current.points.length) return;
                  _editor.moveZoneVertex(
                    zone.id,
                    i,
                    current.points[i] +
                        Vec2(details.delta.dx, details.delta.dy) / vp.scale,
                  );
                },
                onPanEnd: (_) => _editor.endInteraction(),
                onPanCancel: () => _editor.endInteraction(),
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: MapTheme.zoneColor(zone.kind),
                      width: 2,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    return widgets;
  }

  Widget _buildChrome(MapViewport vp) {
    return Positioned.fill(
      child: IgnorePointer(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Stack(
            children: [
              Align(
                alignment: Alignment.bottomLeft,
                child: _ScaleBar(scale: vp.scale),
              ),
              const Align(
                alignment: Alignment.bottomRight,
                child: Text(
                  'Fictional map · educational sandbox · no real-world data',
                  style: TextStyle(fontSize: 10, color: MapTheme.mutedInk),
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: MapTheme.panel.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: MapTheme.paperShade),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.north,
                        size: 12,
                        color: MapTheme.mutedInk,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'N',
                        style: TextStyle(
                          fontSize: 10,
                          color: MapTheme.mutedInk,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyHint() {
    return Positioned.fill(
      child: IgnorePointer(
        child: Center(
          child: Container(
            key: const ValueKey('empty-hint'),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: MapTheme.panel.withValues(alpha: 0.9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: MapTheme.paperShade),
            ),
            child: const Text(
              'Double-tap anywhere to add your first waypoint',
              style: TextStyle(fontSize: 12, color: MapTheme.mutedInk),
            ),
          ),
        ),
      ),
    );
  }
}

class _ScaleBar extends StatelessWidget {
  const _ScaleBar({required this.scale});

  final double scale;

  static const List<double> _candidates = [
    10,
    20,
    50,
    100,
    200,
    500,
    1000,
    2000,
  ];

  @override
  Widget build(BuildContext context) {
    var metres = _candidates.last;
    for (final candidate in _candidates) {
      final width = candidate * scale;
      if (width >= 60 && width <= 140) {
        metres = candidate;
        break;
      }
    }
    final width = (metres * scale).clamp(24.0, 180.0);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: MapTheme.panel.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: MapTheme.paperShade),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            formatDistance(metres),
            style: const TextStyle(fontSize: 10, color: MapTheme.mutedInk),
          ),
          const SizedBox(height: 2),
          Container(width: width, height: 2, color: MapTheme.ink),
        ],
      ),
    );
  }
}

Vec2 _toVec(Offset offset) => Vec2(offset.dx, offset.dy);
