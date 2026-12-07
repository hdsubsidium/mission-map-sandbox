import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../geometry/distance_format.dart';
import '../../geometry/zone_contacts.dart';
import '../../models/waypoint.dart';
import '../../models/zone.dart';
import '../../state/map_editor_controller.dart';
import '../theme.dart';

/// Side panel: document settings, item lists, or the selected item's fields.
class InspectorPanel extends StatefulWidget {
  const InspectorPanel({super.key, required this.controller});

  final MapEditorController controller;

  @override
  State<InspectorPanel> createState() => _InspectorPanelState();
}

class _InspectorPanelState extends State<InspectorPanel> {
  String? _speedError;
  String? _radiusError;
  String? _lastSelectedId;
  int _lastGeneration = -1;

  MapEditorController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _lastSelectedId = controller.selectedId;
    _lastGeneration = controller.documentGeneration;
    controller.addListener(_handleControllerChange);
  }

  @override
  void didUpdateWidget(InspectorPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_handleControllerChange);
      _lastSelectedId = controller.selectedId;
      _lastGeneration = controller.documentGeneration;
      _speedError = null;
      _radiusError = null;
      controller.addListener(_handleControllerChange);
    }
  }

  @override
  void dispose() {
    controller.removeListener(_handleControllerChange);
    super.dispose();
  }

  void _handleControllerChange() {
    final selectedChanged = controller.selectedId != _lastSelectedId;
    final documentChanged = controller.documentGeneration != _lastGeneration;
    if (!selectedChanged && !documentChanged) return;
    _lastSelectedId = controller.selectedId;
    _lastGeneration = controller.documentGeneration;
    if (_speedError != null || _radiusError != null) {
      setState(() {
        _speedError = null;
        _radiusError = null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('inspector-panel'),
      width: 344,
      decoration: const BoxDecoration(
        color: MapTheme.panel,
        border: Border(left: BorderSide(color: MapTheme.paperShade)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _header(),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
              children: _content(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    final selected = controller.selectedId != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
      child: Row(
        children: [
          Text(
            selected ? 'Selection' : 'Inspector',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
              color: MapTheme.mutedInk,
            ),
          ),
          const Spacer(),
          if (selected)
            TextButton(
              key: const ValueKey('clear-selection-button'),
              onPressed: controller.clearSelection,
              child: const Text('Overview'),
            ),
        ],
      ),
    );
  }

  List<Widget> _content() {
    if (controller.selectionType == EditorSelectionType.waypoint) {
      final waypoint = controller.selectedWaypoint;
      if (waypoint != null) return _waypointEditor(waypoint);
    }
    if (controller.selectionType == EditorSelectionType.zone) {
      final zone = controller.selectedZone;
      if (zone != null) return _zoneEditor(zone);
    }
    return _overview();
  }

  // ------------------------------------------------------------- overview

  List<Widget> _overview() {
    final doc = controller.document;
    return [
      const _SectionTitle('Map settings'),
      SyncedTextField(
        fieldKey: const ValueKey('document-name-field'),
        value: doc.name,
        label: 'Map name',
        onSubmitted: (value) {
          try {
            controller.renameDocument(value);
          } on ArgumentError {
            // Blank names are rejected by the controller; keep the old name.
          }
        },
      ),
      const SizedBox(height: 10),
      SyncedTextField(
        fieldKey: const ValueKey('cruise-speed-field'),
        value: doc.cruiseSpeedMps.toStringAsFixed(1),
        label: 'Cruise speed (m/s)',
        numeric: true,
        onSubmitted: (value) {
          final parsed = double.tryParse(value.replaceAll(',', '.'));
          if (parsed == null || !parsed.isFinite || parsed <= 0) {
            setState(
              () => _speedError =
                  'Enter a cruise speed greater than zero, e.g. 1.4',
            );
            return;
          }
          setState(() => _speedError = null);
          controller.setCruiseSpeed(parsed);
        },
      ),
      if (_speedError != null)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            _speedError!,
            key: const ValueKey('speed-error'),
            style: const TextStyle(fontSize: 11, color: MapTheme.restricted),
          ),
        ),
      const SizedBox(height: 22),
      _SectionTitle('Route · ${doc.waypoints.length}'),
      if (doc.waypoints.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'No waypoints yet. Double-tap the map or use the toolbar.',
            style: TextStyle(fontSize: 12, color: MapTheme.mutedInk),
          ),
        )
      else
        ..._waypointTiles(),
      const SizedBox(height: 22),
      _SectionTitle('Zones · ${doc.zones.length}'),
      if (doc.zones.isEmpty)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'No zones. Add a circle or polygon from the toolbar.',
            style: TextStyle(fontSize: 12, color: MapTheme.mutedInk),
          ),
        )
      else
        ..._zoneTiles(),
      const SizedBox(height: 22),
      const _SectionTitle('Route checks'),
      ..._contactLines(controller.contacts),
      const SizedBox(height: 22),
      Row(
        children: [
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('load-sample-button'),
              onPressed: controller.resetToSample,
              child: const Text('Load sample'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: OutlinedButton(
              key: const ValueKey('clear-map-button'),
              onPressed: controller.clearAll,
              child: const Text('Clear map'),
            ),
          ),
        ],
      ),
    ];
  }

  List<Widget> _waypointTiles() {
    final waypoints = controller.document.waypoints;
    final metrics = controller.metrics;
    return [
      for (var i = 0; i < waypoints.length; i++)
        _WaypointTile(
          key: ValueKey('waypoint-tile-${waypoints[i].id}'),
          index: i,
          waypoint: waypoints[i],
          distance: metrics.distanceAt(i),
          selected: controller.selectedId == waypoints[i].id,
          onTap: () => controller.select(waypoints[i].id),
          onUp: i == 0 ? null : () => controller.reorderWaypoints(i, i - 1),
          onDown: i == waypoints.length - 1
              ? null
              : () => controller.reorderWaypoints(i, i + 1),
        ),
    ];
  }

  List<Widget> _zoneTiles() {
    return [
      for (final zone in controller.document.zones)
        _ZoneTile(
          key: ValueKey('zone-tile-${zone.id}'),
          zone: zone,
          selected: controller.selectedId == zone.id,
          onTap: () => controller.select(zone.id),
        ),
    ];
  }

  List<Widget> _contactLines(List<ZoneContact> contacts) {
    if (contacts.isEmpty) {
      return const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 6),
          child: Text(
            'No zone contacts',
            style: TextStyle(fontSize: 12, color: MapTheme.mutedInk),
          ),
        ),
      ];
    }
    return [
      for (final contact in contacts)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                contact.isWarning
                    ? Icons.warning_amber_outlined
                    : Icons.info_outline,
                size: 15,
                color: MapTheme.zoneColor(contact.zone.kind),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${contact.zone.name} · '
                  '${contact.waypointCount} inside · '
                  '${contact.crossingCount} crossing',
                  style: const TextStyle(fontSize: 12, color: MapTheme.ink),
                ),
              ),
            ],
          ),
        ),
    ];
  }

  // -------------------------------------------------------------- waypoint

  List<Widget> _waypointEditor(Waypoint waypoint) {
    final metrics = controller.metrics;
    final index = controller.document.waypoints.indexWhere(
      (w) => w.id == waypoint.id,
    );
    final incoming = index > 0 ? metrics.segments[index - 1] : null;
    final outgoing = index >= 0 && index < metrics.segments.length
        ? metrics.segments[index]
        : null;

    return [
      const _SectionTitle('Waypoint'),
      SyncedTextField(
        fieldKey: const ValueKey('inspector-name-field'),
        value: waypoint.label,
        label: 'Label',
        onSubmitted: (value) {
          try {
            controller.renameWaypoint(waypoint.id, value);
          } on ArgumentError {
            // Blank labels are ignored.
          }
        },
      ),
      const SizedBox(height: 10),
      SyncedTextField(
        fieldKey: const ValueKey('inspector-note-field'),
        value: waypoint.note,
        label: 'Note',
        maxLines: 3,
        onSubmitted: (value) => controller.setWaypointNote(waypoint.id, value),
      ),
      const SizedBox(height: 16),
      _KeyValue(
        'Position',
        formatCoordinate(waypoint.position.x, waypoint.position.y),
      ),
      _KeyValue(
        'Order',
        '${index + 1} of ${controller.document.waypoints.length}',
      ),
      if (incoming != null)
        _KeyValue('From previous', formatDistance(incoming.length)),
      if (outgoing != null)
        _KeyValue('To next', formatDistance(outgoing.length)),
      const SizedBox(height: 18),
      _dangerButton(
        label: 'Delete waypoint',
        onPressed: () => controller.removeWaypoint(waypoint.id),
      ),
    ];
  }

  // ------------------------------------------------------------------ zone

  List<Widget> _zoneEditor(Zone zone) {
    return [
      const _SectionTitle('Zone'),
      SyncedTextField(
        fieldKey: const ValueKey('inspector-zone-name-field'),
        value: zone.name,
        label: 'Name',
        onSubmitted: (value) {
          try {
            controller.renameZone(zone.id, value);
          } on ArgumentError {
            // Blank names are ignored.
          }
        },
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          const SizedBox(
            width: 76,
            child: Text(
              'Type',
              style: TextStyle(fontSize: 12, color: MapTheme.mutedInk),
            ),
          ),
          Expanded(
            child: DropdownButtonFormField<ZoneKind>(
              key: const ValueKey('zone-kind-dropdown'),
              initialValue: zone.kind,
              isDense: true,
              decoration: const InputDecoration(
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
              ),
              items: [
                for (final kind in ZoneKind.values)
                  DropdownMenuItem(
                    value: kind,
                    child: Row(
                      children: [
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: MapTheme.zoneColor(kind),
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(kind.label, style: const TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
              ],
              onChanged: (kind) {
                if (kind == null) return;
                controller.setZoneKind(zone.id, kind);
              },
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      if (zone is CircleZone) ...[
        SyncedTextField(
          fieldKey: const ValueKey('inspector-radius-field'),
          value: zone.radius.toStringAsFixed(0),
          label: 'Radius (m)',
          numeric: true,
          onSubmitted: (value) {
            final parsed = double.tryParse(value.replaceAll(',', '.'));
            if (parsed == null || !parsed.isFinite || parsed < 0) {
              setState(() => _radiusError = 'Enter a radius of 0 m or more');
              return;
            }
            setState(() => _radiusError = null);
            controller.resizeZone(zone.id, parsed);
          },
        ),
        if (_radiusError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              _radiusError!,
              key: const ValueKey('radius-error'),
              style: const TextStyle(fontSize: 11, color: MapTheme.restricted),
            ),
          ),
        const SizedBox(height: 14),
        _KeyValue('Centre', formatCoordinate(zone.center.x, zone.center.y)),
      ],
      if (zone is PolygonZone) ...[
        const SizedBox(height: 2),
        _KeyValue('Vertices', '${zone.points.length}'),
        _KeyValue(
          'Centre',
          formatCoordinate(zone.bounds.center.x, zone.bounds.center.y),
        ),
      ],
      _KeyValue('Area', formatArea(zone.area)),
      const SizedBox(height: 18),
      _dangerButton(
        label: 'Delete zone',
        onPressed: () => controller.removeZone(zone.id),
      ),
    ];
  }

  Widget _dangerButton({
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: OutlinedButton.icon(
        key: const ValueKey('delete-selected-button'),
        onPressed: onPressed,
        icon: const Icon(Icons.delete_outline, size: 16),
        style: OutlinedButton.styleFrom(foregroundColor: MapTheme.restricted),
        label: Text(label),
      ),
    );
  }
}

// ------------------------------------------------------------------ pieces

class SyncedTextField extends StatefulWidget {
  const SyncedTextField({
    super.key,
    required this.fieldKey,
    required this.value,
    required this.label,
    required this.onSubmitted,
    this.numeric = false,
    this.maxLines = 1,
  });

  final Key fieldKey;
  final String value;
  final String label;
  final ValueChanged<String> onSubmitted;
  final bool numeric;
  final int maxLines;

  @override
  State<SyncedTextField> createState() => _SyncedTextFieldState();
}

class _SyncedTextFieldState extends State<SyncedTextField> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.value,
  );
  final FocusNode _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    _focus.addListener(_onFocusChange);
  }

  void _onFocusChange() {
    if (!_focus.hasFocus && _controller.text != widget.value) {
      // Leaving the field without submitting keeps the last accepted value.
      _controller.text = widget.value;
    }
  }

  @override
  void didUpdateWidget(SyncedTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value && !_focus.hasFocus) {
      _controller.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focus.removeListener(_onFocusChange);
    _focus.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: widget.fieldKey,
      controller: _controller,
      focusNode: _focus,
      style: const TextStyle(fontSize: 13, color: MapTheme.ink),
      maxLines: widget.maxLines,
      keyboardType: widget.maxLines > 1
          ? TextInputType.multiline
          : (widget.numeric ? TextInputType.number : TextInputType.text),
      inputFormatters: widget.numeric
          ? [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))]
          : null,
      decoration: InputDecoration(
        labelText: widget.label,
        labelStyle: const TextStyle(fontSize: 12, color: MapTheme.mutedInk),
      ),
      textInputAction: widget.maxLines > 1
          ? TextInputAction.newline
          : TextInputAction.done,
      onSubmitted: widget.onSubmitted,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        letterSpacing: 0.6,
        color: MapTheme.mutedInk,
      ),
    ),
  );
}

class _KeyValue extends StatelessWidget {
  const _KeyValue(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 96,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, color: MapTheme.mutedInk),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 12, color: MapTheme.ink),
          ),
        ),
      ],
    ),
  );
}

class _WaypointTile extends StatelessWidget {
  const _WaypointTile({
    super.key,
    required this.index,
    required this.waypoint,
    required this.distance,
    required this.selected,
    required this.onTap,
    this.onUp,
    this.onDown,
  });

  final int index;
  final Waypoint waypoint;
  final double distance;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onUp;
  final VoidCallback? onDown;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: selected ? MapTheme.accent.withValues(alpha: 0.08) : null,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: selected ? MapTheme.accent : MapTheme.paperShade,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 4, 6),
          child: Row(
            children: [
              _IndexBadge(index: index, selected: selected),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      waypoint.label,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      formatDistance(distance),
                      style: const TextStyle(
                        fontSize: 11,
                        color: MapTheme.mutedInk,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                key: ValueKey('waypoint-up-${waypoint.id}'),
                visualDensity: VisualDensity.compact,
                iconSize: 15,
                tooltip: 'Move earlier',
                onPressed: onUp,
                icon: const Icon(Icons.keyboard_arrow_up),
              ),
              IconButton(
                key: ValueKey('waypoint-down-${waypoint.id}'),
                visualDensity: VisualDensity.compact,
                iconSize: 15,
                tooltip: 'Move later',
                onPressed: onDown,
                icon: const Icon(Icons.keyboard_arrow_down),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexBadge extends StatelessWidget {
  const _IndexBadge({required this.index, required this.selected});

  final int index;
  final bool selected;

  @override
  Widget build(BuildContext context) => Container(
    width: 22,
    height: 22,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: selected ? MapTheme.accent : MapTheme.paperShade,
      shape: BoxShape.circle,
    ),
    child: Text(
      '${index + 1}',
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: selected ? Colors.white : MapTheme.ink,
      ),
    ),
  );
}

class _ZoneTile extends StatelessWidget {
  const _ZoneTile({
    super.key,
    required this.zone,
    required this.selected,
    required this.onTap,
  });

  final Zone zone;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = MapTheme.zoneColor(zone.kind);
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color: selected ? color.withValues(alpha: 0.10) : null,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: selected ? color : MapTheme.paperShade),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 9, 10, 9),
          child: Row(
            children: [
              Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  zone.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Text(
                '${zone.kind.label} · ${zone is CircleZone ? 'circle' : 'polygon'}',
                style: const TextStyle(fontSize: 10, color: MapTheme.mutedInk),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
