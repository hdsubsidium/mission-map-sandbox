import 'vec2.dart';

/// A named, draggable point on the fictional map.
///
/// Waypoints are ordered: the sequence defines the route whose distance the
/// app reports.
class Waypoint {
  Waypoint({
    required this.id,
    required this.label,
    required this.position,
    String note = '',
  }) : _note = note.trim() {
    if (id.trim().isEmpty) {
      throw ArgumentError.value(id, 'id', 'waypoint id must not be empty');
    }
    if (label.trim().isEmpty) {
      throw ArgumentError.value(
        label,
        'label',
        'waypoint label must not be empty',
      );
    }
  }

  final String id;
  final String label;
  final Vec2 position;
  final String _note;

  String get note => _note;

  Waypoint movedTo(Vec2 position) =>
      Waypoint(id: id, label: label, position: position, note: _note);

  Waypoint renamed(String label) =>
      Waypoint(id: id, label: label, position: position, note: _note);

  Waypoint withNote(String note) =>
      Waypoint(id: id, label: label, position: position, note: note);

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'position': position.toJson(),
    'note': _note,
  };

  factory Waypoint.fromJson(Object? json) {
    if (json is! Map) {
      throw FormatException(
        'waypoint must be an object, got ${json.runtimeType}',
      );
    }
    final id = json['id'];
    if (id is! String || id.trim().isEmpty) {
      throw const FormatException('waypoint requires a non-empty string id');
    }
    final label = json['label'];
    if (label is! String || label.trim().isEmpty) {
      throw FormatException('waypoint "$id" requires a non-empty string label');
    }
    final note = json['note'];
    if (note != null && note is! String) {
      throw FormatException('waypoint "$id" note must be a string');
    }
    final Vec2 position;
    try {
      position = Vec2.fromJson(json['position']);
    } on FormatException catch (error) {
      throw FormatException('waypoint "$id": ${error.message}');
    }
    return Waypoint(
      id: id,
      label: label,
      position: position,
      note: note as String? ?? '',
    );
  }

  @override
  bool operator ==(Object other) =>
      other is Waypoint &&
      other.id == id &&
      other.label == label &&
      other.position == position &&
      other._note == _note;

  @override
  int get hashCode => Object.hash(id, label, position, _note);

  @override
  String toString() => 'Waypoint($id, $label, $position)';
}
