import 'package:flutter/foundation.dart';

import '../geometry/route_metrics.dart';
import '../geometry/zone_contacts.dart';
import '../models/map_document.dart';
import '../models/vec2.dart';
import '../models/waypoint.dart';
import '../models/zone.dart';

/// What the inspector is currently editing.
enum EditorSelectionType { none, waypoint, zone }

class _Snapshot {
  const _Snapshot(this.document, this.label);

  final MapDocument document;
  final String label;
}

/// Holds the current document plus selection, undo history and unsaved state.
///
/// All edits go through this class so that clamping, history and change
/// notifications stay in one place. [ChangeNotifier] keeps the widget layer
/// dumb: it only reacts to [notifyListeners].
class MapEditorController extends ChangeNotifier {
  MapEditorController({MapDocument? document, int undoLimit = 50})
    : assert(undoLimit > 0),
      _undoLimit = undoLimit,
      _document = document ?? MapDocument.sample(),
      _savedDocument = document ?? MapDocument.sample() {
    _savedDocument = _document;
  }

  final int _undoLimit;

  MapDocument _document;
  MapDocument _savedDocument;

  final List<_Snapshot> _undo = [];
  final List<_Snapshot> _redo = [];

  MapDocument? _interactionStart;
  String _interactionLabel = '';
  bool _interactionChanged = false;

  String? _selectedId;
  EditorSelectionType _selectionType = EditorSelectionType.none;
  int _generation = 0;

  // ---------------------------------------------------------------- reading

  MapDocument get document => _document;

  List<Waypoint> get waypoints => _document.waypoints;

  List<Zone> get zones => _document.zones;

  RouteMetrics get metrics => RouteMetrics.fromWaypoints(
    _document.waypoints,
    cruiseSpeedMps: _document.cruiseSpeedMps,
  );

  List<ZoneContact> get contacts =>
      analyseZoneContacts(_document.waypoints, _document.zones);

  String? get selectedId => _selectedId;

  EditorSelectionType get selectionType => _selectionType;

  Waypoint? get selectedWaypoint {
    if (_selectionType != EditorSelectionType.waypoint) return null;
    for (final wp in _document.waypoints) {
      if (wp.id == _selectedId) return wp;
    }
    return null;
  }

  Zone? get selectedZone {
    if (_selectionType != EditorSelectionType.zone) return null;
    for (final zone in _document.zones) {
      if (zone.id == _selectedId) return zone;
    }
    return null;
  }

  Waypoint? waypointById(String id) {
    for (final wp in _document.waypoints) {
      if (wp.id == id) return wp;
    }
    return null;
  }

  Zone? zoneById(String id) {
    for (final zone in _document.zones) {
      if (zone.id == id) return zone;
    }
    return null;
  }

  bool get canUndo => _undo.isNotEmpty;

  bool get canRedo => _redo.isNotEmpty;

  int get undoDepth => _undo.length;

  int get redoDepth => _redo.length;

  /// Label of the edit that [undo] would revert, for tooltips.
  String? get nextUndoLabel => _undo.isEmpty ? null : _undo.last.label;

  bool get isDirty => _document != _savedDocument;

  /// Increments whenever a whole document is loaded or reset, so the canvas
  /// knows to re-fit instead of keeping the old viewport.
  int get documentGeneration => _generation;

  // --------------------------------------------------------------- editing

  Waypoint addWaypoint(Vec2 position, {int? index}) {
    final clamped = _clamp(position);
    final wp = Waypoint(
      id: _uniqueId('wp'),
      label: _nextWaypointLabel(),
      position: clamped,
    );
    final next = [..._document.waypoints];
    final target = index == null ? next.length : index.clamp(0, next.length);
    next.insert(target, wp);
    _apply(
      _document.copyWith(waypoints: next),
      'Add waypoint',
      selectId: wp.id,
      selectType: EditorSelectionType.waypoint,
    );
    return wp;
  }

  void moveWaypoint(String id, Vec2 position) {
    final wp = waypointById(id);
    if (wp == null) {
      throw ArgumentError.value(id, 'id', 'no such waypoint');
    }
    final clamped = _clamp(position);
    if (wp.position == clamped) return;
    final next = [
      for (final item in _document.waypoints)
        item.id == id ? item.movedTo(clamped) : item,
    ];
    _apply(_document.copyWith(waypoints: next), 'Move waypoint');
  }

  void removeWaypoint(String id) {
    if (waypointById(id) == null) return;
    final next = [
      for (final wp in _document.waypoints)
        if (wp.id != id) wp,
    ];
    _apply(_document.copyWith(waypoints: next), 'Delete waypoint');
  }

  void renameWaypoint(String id, String label) {
    if (label.trim().isEmpty) {
      throw ArgumentError.value(label, 'label', 'label must not be blank');
    }
    final wp = waypointById(id);
    if (wp == null) {
      throw ArgumentError.value(id, 'id', 'no such waypoint');
    }
    final next = [
      for (final item in _document.waypoints)
        item.id == id ? item.renamed(label.trim()) : item,
    ];
    _apply(_document.copyWith(waypoints: next), 'Rename waypoint');
  }

  void setWaypointNote(String id, String note) {
    final wp = waypointById(id);
    if (wp == null) {
      throw ArgumentError.value(id, 'id', 'no such waypoint');
    }
    final next = [
      for (final item in _document.waypoints)
        item.id == id ? item.withNote(note) : item,
    ];
    _apply(_document.copyWith(waypoints: next), 'Edit note');
  }

  /// Moves the waypoint at [oldIndex] to [newIndex]; out-of-range calls are
  /// ignored so a sloppy drag cannot corrupt the route.
  void reorderWaypoints(int oldIndex, int newIndex) {
    final length = _document.waypoints.length;
    if (oldIndex < 0 || oldIndex >= length) return;
    if (newIndex < 0 || newIndex >= length) return;
    if (oldIndex == newIndex) return;
    final next = [..._document.waypoints];
    final wp = next.removeAt(oldIndex);
    next.insert(newIndex, wp);
    _apply(_document.copyWith(waypoints: next), 'Reorder waypoints');
  }

  CircleZone addCircleZone(Vec2 center, {double radius = 180}) {
    final zone = CircleZone(
      id: _uniqueId('zone'),
      name: _nextZoneName(),
      kind: ZoneKind.advisory,
      center: _clamp(center),
      radius: radius < 1 ? 1 : radius,
    );
    _addZone(zone);
    return zone;
  }

  PolygonZone addPolygonZone(List<Vec2> points) {
    if (points.length < 3) {
      throw ArgumentError.value(
        points.length,
        'points',
        'a polygon needs at least 3 vertices',
      );
    }
    final zone = PolygonZone(
      id: _uniqueId('zone'),
      name: _nextZoneName(),
      kind: ZoneKind.advisory,
      points: [for (final p in points) _clamp(p)],
    );
    _addZone(zone);
    return zone;
  }

  void _addZone(Zone zone) {
    _apply(
      _document.copyWith(zones: [..._document.zones, zone]),
      'Add zone',
      selectId: zone.id,
      selectType: EditorSelectionType.zone,
    );
  }

  void moveZone(String id, Vec2 position) {
    final zone = zoneById(id);
    if (zone == null) {
      throw ArgumentError.value(id, 'id', 'no such zone');
    }
    final Zone moved;
    if (zone is CircleZone) {
      moved = zone.movedTo(_clamp(position));
    } else if (zone is PolygonZone) {
      final bounds = zone.bounds;
      var dx = position.x - bounds.center.x;
      var dy = position.y - bounds.center.y;
      dx = _limitShift(dx, bounds.minX, bounds.maxX, _document.width);
      dy = _limitShift(dy, bounds.minY, bounds.maxY, _document.height);
      moved = zone.translatedBy(Vec2(dx, dy));
    } else {
      return;
    }
    _replaceZone(moved, 'Move zone');
  }

  void resizeZone(String id, double radius) {
    final zone = zoneById(id);
    if (zone == null) {
      throw ArgumentError.value(id, 'id', 'no such zone');
    }
    if (zone is! CircleZone) {
      throw ArgumentError.value(id, 'id', 'only circle zones have a radius');
    }
    final clamped = radius.isFinite ? (radius < 0 ? 0.0 : radius) : 0.0;
    if (zone.radius == clamped) return;
    _replaceZone(zone.resized(clamped), 'Resize zone');
  }

  void moveZoneVertex(String id, int index, Vec2 position) {
    final zone = zoneById(id);
    if (zone == null) {
      throw ArgumentError.value(id, 'id', 'no such zone');
    }
    if (zone is! PolygonZone) {
      throw ArgumentError.value(id, 'id', 'only polygon zones have vertices');
    }
    if (index < 0 || index >= zone.points.length) {
      throw RangeError.index(index, zone.points, 'index');
    }
    _replaceZone(zone.withVertex(index, _clamp(position)), 'Move vertex');
  }

  void renameZone(String id, String name) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'name must not be blank');
    }
    final zone = zoneById(id);
    if (zone == null) {
      throw ArgumentError.value(id, 'id', 'no such zone');
    }
    _replaceZone(zone.withName(name.trim()), 'Rename zone');
  }

  void setZoneKind(String id, ZoneKind kind) {
    final zone = zoneById(id);
    if (zone == null) {
      throw ArgumentError.value(id, 'id', 'no such zone');
    }
    if (zone.kind == kind) return;
    _replaceZone(zone.withKind(kind), 'Change zone type');
  }

  void removeZone(String id) {
    if (zoneById(id) == null) return;
    final next = [
      for (final zone in _document.zones)
        if (zone.id != id) zone,
    ];
    _apply(_document.copyWith(zones: next), 'Delete zone');
  }

  void _replaceZone(Zone updated, String label) {
    final next = [
      for (final zone in _document.zones)
        zone.id == updated.id ? updated : zone,
    ];
    _apply(_document.copyWith(zones: next), label);
  }

  void setCruiseSpeed(double metresPerSecond) {
    if (!metresPerSecond.isFinite || metresPerSecond <= 0) {
      throw ArgumentError.value(
        metresPerSecond,
        'metresPerSecond',
        'speed must be positive',
      );
    }
    _apply(
      _document.copyWith(cruiseSpeedMps: metresPerSecond),
      'Change cruise speed',
    );
  }

  void renameDocument(String name) {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(name, 'name', 'name must not be blank');
    }
    _apply(_document.copyWith(name: name.trim()), 'Rename map');
  }

  // ------------------------------------------------------------- selection

  /// Selects the waypoint or zone with [id]; unknown ids clear the selection.
  void select(String? id) {
    if (id == null) {
      clearSelection();
      return;
    }
    if (waypointById(id) != null) {
      _select(id, EditorSelectionType.waypoint);
    } else if (zoneById(id) != null) {
      _select(id, EditorSelectionType.zone);
    } else {
      clearSelection();
    }
  }

  void clearSelection() {
    if (_selectedId == null && _selectionType == EditorSelectionType.none) {
      return;
    }
    _selectedId = null;
    _selectionType = EditorSelectionType.none;
    notifyListeners();
  }

  void _select(String id, EditorSelectionType type) {
    if (_selectedId == id && _selectionType == type) return;
    _selectedId = id;
    _selectionType = type;
    notifyListeners();
  }

  // --------------------------------------------------------------- history

  /// Starts a multi-step edit (a drag) that becomes one undo entry.
  void beginInteraction(String label) {
    if (_interactionStart != null) return;
    _interactionStart = _document;
    _interactionLabel = label;
    _interactionChanged = false;
  }

  /// Finishes the current interaction and pushes one history entry if the
  /// document actually changed.
  void endInteraction() {
    final start = _interactionStart;
    if (start == null) return;
    _interactionStart = null;
    final changed = _interactionChanged || start != _document;
    _interactionChanged = false;
    if (!changed) return;
    _push(_Snapshot(start, _interactionLabel));
    notifyListeners();
  }

  bool undo() {
    if (_undo.isEmpty) return false;
    final entry = _undo.removeLast();
    _redo.add(_Snapshot(_document, entry.label));
    _document = entry.document;
    _pruneSelection();
    notifyListeners();
    return true;
  }

  bool redo() {
    if (_redo.isEmpty) return false;
    final entry = _redo.removeLast();
    _undo.add(_Snapshot(_document, entry.label));
    _document = entry.document;
    _pruneSelection();
    notifyListeners();
    return true;
  }

  void loadDocument(MapDocument document) {
    _document = document;
    _generation++;
    _savedDocument = document;
    _undo.clear();
    _redo.clear();
    _interactionStart = null;
    _interactionChanged = false;
    _selectedId = null;
    _selectionType = EditorSelectionType.none;
    notifyListeners();
  }

  void resetToSample() => loadDocument(MapDocument.sample());

  void clearAll() => loadDocument(MapDocument.empty());

  /// Marks the current document as the one on disk/clipboard.
  void markSaved() {
    if (_savedDocument == _document) return;
    _savedDocument = _document;
    notifyListeners();
  }

  // --------------------------------------------------------------- helpers

  void _apply(
    MapDocument next,
    String label, {
    String? selectId,
    EditorSelectionType? selectType,
  }) {
    if (next == _document) return;
    final before = _document;
    if (_interactionStart != null) {
      _interactionChanged = true;
    } else {
      _push(_Snapshot(before, label));
    }
    _document = next;
    if (selectId != null) {
      _selectedId = selectId;
      _selectionType = selectType ?? EditorSelectionType.none;
    }
    _pruneSelection();
    notifyListeners();
  }

  void _push(_Snapshot snapshot) {
    _undo.add(snapshot);
    if (_undo.length > _undoLimit) _undo.removeAt(0);
    _redo.clear();
  }

  void _pruneSelection() {
    final id = _selectedId;
    if (id == null) {
      _selectionType = EditorSelectionType.none;
      return;
    }
    if (waypointById(id) == null && zoneById(id) == null) {
      _selectedId = null;
      _selectionType = EditorSelectionType.none;
    }
  }

  Vec2 _clamp(Vec2 p) {
    if (!p.x.isFinite || !p.y.isFinite) return Vec2.zero;
    return p.clampRect(0, 0, _document.width, _document.height);
  }

  /// Limits a translation so an axis-aligned box stays inside `0..extent`.
  double _limitShift(double delta, double min, double max, double extent) {
    if (max - min > extent) return delta;
    if (min + delta < 0) return -min;
    if (max + delta > extent) return extent - max;
    return delta;
  }

  String _uniqueId(String prefix) {
    final taken = {
      ..._document.waypoints.map((w) => w.id),
      ..._document.zones.map((z) => z.id),
    };
    var n = 1;
    while (taken.contains('$prefix-$n')) {
      n++;
    }
    return '$prefix-$n';
  }

  String _nextWaypointLabel() {
    var highest = 0;
    final pattern = RegExp(r'^WP-(\d+)$');
    for (final wp in _document.waypoints) {
      final match = pattern.firstMatch(wp.label);
      final number = match == null ? null : int.tryParse(match.group(1)!);
      if (number != null && number > highest) highest = number;
    }
    return 'WP-${highest + 1}';
  }

  String _nextZoneName() {
    final names = _document.zones.map((z) => z.name).toSet();
    var n = 1;
    while (names.contains('Zone $n')) {
      n++;
    }
    return 'Zone $n';
  }
}
