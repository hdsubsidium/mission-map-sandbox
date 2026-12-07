import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/vec2.dart';
import '../../state/map_editor_controller.dart';
import '../../state/map_viewport_controller.dart';
import '../theme.dart';

/// Row of editing actions above the canvas.
class EditorToolbar extends StatelessWidget {
  const EditorToolbar({
    super.key,
    required this.controller,
    required this.viewportController,
  });

  final MapEditorController controller;
  final MapViewportController viewportController;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: MapTheme.panel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: MapTheme.paperShade)),
        ),
        child: Row(
          children: [
            _Action(
              fieldKey: 'add-waypoint-button',
              icon: Icons.add_location_alt_outlined,
              tooltip: 'Add waypoint at view centre',
              onPressed: _addWaypoint,
            ),
            _Action(
              fieldKey: 'add-circle-zone-button',
              icon: Icons.circle_outlined,
              tooltip: 'Add circle zone',
              onPressed: _addCircleZone,
            ),
            _Action(
              fieldKey: 'add-polygon-zone-button',
              icon: Icons.pentagon_outlined,
              tooltip: 'Add polygon zone',
              onPressed: _addPolygonZone,
            ),
            const _Separator(),
            _Action(
              fieldKey: 'undo-button',
              icon: Icons.undo,
              tooltip: controller.nextUndoLabel == null
                  ? 'Nothing to undo'
                  : 'Undo: ${controller.nextUndoLabel}',
              onPressed: controller.canUndo ? controller.undo : null,
            ),
            _Action(
              fieldKey: 'redo-button',
              icon: Icons.redo,
              tooltip: 'Redo',
              onPressed: controller.canRedo ? controller.redo : null,
            ),
            _Action(
              fieldKey: 'toolbar-delete-button',
              icon: Icons.delete_outline,
              tooltip: 'Delete selection',
              onPressed: controller.selectedId == null
                  ? null
                  : () => _deleteSelected(controller),
            ),
            const Spacer(),
            _Action(
              fieldKey: 'zoom-out-button',
              icon: Icons.remove,
              tooltip: 'Zoom out',
              onPressed: () => viewportController.zoomBy(0.8),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                viewportController.viewport.zoomLabel,
                style: const TextStyle(
                  fontSize: 12,
                  color: MapTheme.mutedInk,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            _Action(
              fieldKey: 'zoom-in-button',
              icon: Icons.add,
              tooltip: 'Zoom in',
              onPressed: () => viewportController.zoomBy(1.25),
            ),
            _Action(
              fieldKey: 'fit-button',
              icon: Icons.fit_screen_outlined,
              tooltip: 'Fit map to window',
              onPressed: () =>
                  viewportController.fit(controller.document.bounds),
            ),
          ],
        ),
      ),
    );
  }

  Vec2 get _viewCentre {
    final size = viewportController.size;
    if (size.width <= 0 || size.height <= 0) {
      return Vec2(
        controller.document.width / 2,
        controller.document.height / 2,
      );
    }
    return viewportController.viewport.screenToMap(
      Vec2(size.width / 2, size.height / 2),
    );
  }

  void _addWaypoint() {
    controller.addWaypoint(_viewCentre);
  }

  void _addCircleZone() {
    controller.addCircleZone(_viewCentre, radius: 200);
  }

  void _addPolygonZone() {
    final centre = _viewCentre;
    final points = <Vec2>[
      for (var i = 0; i < 5; i++)
        centre +
            Vec2(
              math.cos(-math.pi / 2 + i * 2 * math.pi / 5) * 220,
              math.sin(-math.pi / 2 + i * 2 * math.pi / 5) * 220,
            ),
    ];
    controller.addPolygonZone(points);
  }

  void _deleteSelected(MapEditorController controller) {
    final id = controller.selectedId;
    if (id == null) return;
    if (controller.selectionType == EditorSelectionType.waypoint) {
      controller.removeWaypoint(id);
    } else if (controller.selectionType == EditorSelectionType.zone) {
      controller.removeZone(id);
    }
  }
}

class _Action extends StatelessWidget {
  const _Action({
    required this.fieldKey,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final String fieldKey;
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    key: ValueKey(fieldKey),
    icon: Icon(icon, size: 20),
    tooltip: tooltip,
    onPressed: onPressed,
    visualDensity: VisualDensity.compact,
    color: MapTheme.ink,
    disabledColor: MapTheme.mutedInk.withValues(alpha: 0.4),
  );
}

class _Separator extends StatelessWidget {
  const _Separator();

  @override
  Widget build(BuildContext context) => Container(
    width: 1,
    height: 22,
    margin: const EdgeInsets.symmetric(horizontal: 6),
    color: MapTheme.paperShade,
  );
}
