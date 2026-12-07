import 'package:material_ui/material_ui.dart';

import '../../geometry/distance_format.dart';
import '../../geometry/zone_contacts.dart';
import '../../state/map_editor_controller.dart';
import '../../state/map_viewport_controller.dart';
import '../theme.dart';

/// Bottom strip with the numbers the editor keeps up to date.
class EditorStatusBar extends StatelessWidget {
  const EditorStatusBar({
    super.key,
    required this.controller,
    required this.viewportController,
  });

  final MapEditorController controller;
  final MapViewportController viewportController;

  @override
  Widget build(BuildContext context) {
    final metrics = controller.metrics;
    final contacts = controller.contacts;
    final warnings = contacts.where((c) => c.isWarning).length;

    return Material(
      color: MapTheme.panel,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: MapTheme.paperShade)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Wrap(
                spacing: 18,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _Metric(
                    icon: Icons.straighten,
                    fieldKey: 'status-distance',
                    text: formatDistance(metrics.totalDistance),
                    tooltip: 'Total route length',
                  ),
                  _Metric(
                    icon: Icons.schedule,
                    fieldKey: 'status-eta',
                    text:
                        'est ${formatDuration(metrics.estimatedDuration)} '
                        'at ${controller.document.cruiseSpeedMps.toStringAsFixed(1)} m/s',
                    tooltip: 'Estimate at the cruise speed set in Map settings',
                  ),
                  _Metric(
                    icon: Icons.place_outlined,
                    fieldKey: 'status-counts',
                    text:
                        '${_plural(controller.document.waypoints.length, 'waypoint')}'
                        ' · ${_plural(controller.document.zones.length, 'zone')}',
                    tooltip: 'Waypoints and zones in the document',
                  ),
                  _Metric(
                    icon: warnings > 0
                        ? Icons.warning_amber_outlined
                        : Icons.check_circle_outline,
                    fieldKey: 'status-contacts',
                    text: describeContacts(contacts),
                    tooltip: 'Zones the route enters or crosses',
                    color: warnings > 0
                        ? MapTheme.restricted
                        : MapTheme.mutedInk,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Text(
              viewportController.viewport.zoomLabel,
              key: const ValueKey('status-zoom'),
              style: const TextStyle(fontSize: 11, color: MapTheme.mutedInk),
            ),
          ],
        ),
      ),
    );
  }

  static String _plural(int count, String noun) =>
      count == 1 ? '1 $noun' : '$count ${noun}s';
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.icon,
    required this.fieldKey,
    required this.text,
    required this.tooltip,
    this.color,
  });

  final IconData icon;
  final String fieldKey;
  final String text;
  final String tooltip;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final effective = color ?? MapTheme.mutedInk;
    return Tooltip(
      message: tooltip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: effective),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              key: ValueKey(fieldKey),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: effective),
            ),
          ),
        ],
      ),
    );
  }
}
