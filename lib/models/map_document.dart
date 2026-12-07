import '../geometry/geometry.dart';
import 'vec2.dart';
import 'waypoint.dart';
import 'zone.dart';

/// An immutable snapshot of the whole editable map.
///
/// The document is a plain value object: every edit produces a new instance,
/// which is what makes undo/redo and dirty tracking cheap.
class MapDocument {
  MapDocument({
    required this.name,
    required this.width,
    required this.height,
    required List<Waypoint> waypoints,
    required List<Zone> zones,
    String description = '',
    this.cruiseSpeedMps = defaultCruiseSpeedMps,
  }) : waypoints = List<Waypoint>.unmodifiable(waypoints),
       zones = List<Zone>.unmodifiable(zones),
       description = description.trim() {
    if (name.trim().isEmpty) {
      throw ArgumentError.value(
        name,
        'name',
        'document name must not be empty',
      );
    }
    if (!width.isFinite || width <= 0) {
      throw ArgumentError.value(width, 'width', 'map width must be positive');
    }
    if (!height.isFinite || height <= 0) {
      throw ArgumentError.value(
        height,
        'height',
        'map height must be positive',
      );
    }
    if (!cruiseSpeedMps.isFinite || cruiseSpeedMps <= 0) {
      throw ArgumentError.value(
        cruiseSpeedMps,
        'cruiseSpeedMps',
        'cruise speed must be positive',
      );
    }
    final ids = <String>{};
    for (final wp in this.waypoints) {
      if (!ids.add(wp.id)) {
        throw ArgumentError('duplicate id "${wp.id}"');
      }
      if (wp.position.x < 0 ||
          wp.position.y < 0 ||
          wp.position.x > width ||
          wp.position.y > height) {
        throw ArgumentError(
          'waypoint "${wp.id}" lies outside the ${width}x$height map',
        );
      }
    }
    for (final zone in this.zones) {
      if (!ids.add(zone.id)) {
        throw ArgumentError('duplicate id "${zone.id}"');
      }
    }
  }

  /// Version written to and required from exported files.
  static const int schemaVersion = 1;

  /// Marker so a stray JSON file can be recognised before parsing.
  static const String appTag = 'mission-map-sandbox';

  static const double defaultCruiseSpeedMps = 1.4;

  final String name;
  final String description;
  final double width;
  final double height;
  final double cruiseSpeedMps;
  final List<Waypoint> waypoints;
  final List<Zone> zones;

  /// Fictional world bounds used for clamping and for the “fit” action.
  MapBounds get bounds => MapBounds(0, 0, width, height);

  MapDocument copyWith({
    String? name,
    String? description,
    double? width,
    double? height,
    double? cruiseSpeedMps,
    List<Waypoint>? waypoints,
    List<Zone>? zones,
  }) => MapDocument(
    name: name ?? this.name,
    description: description ?? this.description,
    width: width ?? this.width,
    height: height ?? this.height,
    cruiseSpeedMps: cruiseSpeedMps ?? this.cruiseSpeedMps,
    waypoints: waypoints ?? this.waypoints,
    zones: zones ?? this.zones,
  );

  /// A deliberately ordinary survey scenario in a made-up basin.
  ///
  /// Every name and number is invented; nothing here corresponds to a real
  /// place, route or facility.
  factory MapDocument.sample() => MapDocument(
    name: 'Kestrel Basin — field survey',
    description:
        'Fictional training map used by the sandbox demo. Invented place '
        'names, invented coordinates, no real-world reference.',
    width: 2400,
    height: 1600,
    cruiseSpeedMps: 1.4,
    waypoints: [
      Waypoint(
        id: 'wp-trailhead',
        label: 'Trailhead',
        position: const Vec2(240, 1240),
        note: 'Start; gate code posted at the kiosk.',
      ),
      Waypoint(
        id: 'wp-creek',
        label: 'Creek crossing',
        position: const Vec2(760, 980),
        note: 'Stepping stones, slippery after rain.',
      ),
      Waypoint(
        id: 'wp-bench',
        label: 'Ridge bench',
        position: const Vec2(1240, 660),
        note: 'Collect water sample.',
      ),
      Waypoint(
        id: 'wp-cairn',
        label: 'Survey cairn',
        position: const Vec2(1880, 420),
        note: 'Photo reference, north face.',
      ),
    ],
    zones: [
      CircleZone(
        id: 'zone-training',
        name: 'Training loop',
        kind: ZoneKind.advisory,
        center: const Vec2(900, 900),
        radius: 260,
      ),
      CircleZone(
        id: 'zone-camp',
        name: 'Camp perimeter',
        kind: ZoneKind.restricted,
        center: const Vec2(2000, 1300),
        radius: 180,
      ),
      PolygonZone(
        id: 'zone-meadow',
        name: 'Ridge meadow',
        kind: ZoneKind.protected,
        points: const [
          Vec2(1050, 520),
          Vec2(1500, 470),
          Vec2(1620, 760),
          Vec2(1180, 860),
          Vec2(980, 700),
        ],
      ),
    ],
  );

  /// A blank canvas of the default fictional size.
  factory MapDocument.empty() => MapDocument(
    name: 'Untitled map',
    width: 2400,
    height: 1600,
    waypoints: const [],
    zones: const [],
  );

  Map<String, dynamic> toJson() => {
    'schemaVersion': schemaVersion,
    'app': appTag,
    'name': name,
    'description': description,
    'size': {'width': width, 'height': height},
    'cruiseSpeedMps': cruiseSpeedMps,
    'waypoints': [for (final wp in waypoints) wp.toJson()],
    'zones': [for (final zone in zones) zone.toJson()],
  };

  /// Parses an exported file, throwing [FormatException] with a message that
  /// names the offending field.
  factory MapDocument.fromJson(Object? json) {
    if (json is! Map) {
      throw FormatException(
        'document must be a JSON object, got ${json.runtimeType}',
      );
    }

    final version = json['schemaVersion'];
    if (version is! int) {
      throw const FormatException(
        'missing or non-integer "schemaVersion" (expected 1)',
      );
    }
    if (version != schemaVersion) {
      throw FormatException(
        'unsupported schema version $version (this build reads $schemaVersion)',
      );
    }

    final name = json['name'];
    if (name is! String || name.trim().isEmpty) {
      throw const FormatException(
        'document requires a non-empty string "name"',
      );
    }

    final description = json['description'];
    if (description != null && description is! String) {
      throw const FormatException('"description" must be a string');
    }

    final size = json['size'];
    if (size is! Map) {
      throw const FormatException('"size" must be an object with width/height');
    }
    final width = size['width'];
    final height = size['height'];
    if (width is! num ||
        height is! num ||
        !width.toDouble().isFinite ||
        !height.toDouble().isFinite ||
        width <= 0 ||
        height <= 0) {
      throw const FormatException(
        '"size" requires positive numeric width and height',
      );
    }

    final speed = json['cruiseSpeedMps'] ?? defaultCruiseSpeedMps;
    if (speed is! num || !speed.toDouble().isFinite || speed <= 0) {
      throw const FormatException('"cruiseSpeedMps" must be a positive number');
    }

    final rawWaypoints = json['waypoints'];
    if (rawWaypoints is! List) {
      throw const FormatException('"waypoints" must be a list');
    }
    final rawZones = json['zones'];
    if (rawZones is! List) {
      throw const FormatException('"zones" must be a list');
    }

    final waypoints = <Waypoint>[
      for (final raw in rawWaypoints) Waypoint.fromJson(raw),
    ];
    final zones = <Zone>[for (final raw in rawZones) Zone.parse(raw)];

    final seen = <String>{};
    for (final id in [
      ...waypoints.map((w) => w.id),
      ...zones.map((z) => z.id),
    ]) {
      if (!seen.add(id)) {
        throw FormatException('duplicate id "$id" in document');
      }
    }

    for (final wp in waypoints) {
      if (wp.position.x < 0 ||
          wp.position.y < 0 ||
          wp.position.x > width ||
          wp.position.y > height) {
        throw FormatException(
          'waypoint "${wp.id}" lies outside the ${width}x$height map',
        );
      }
    }

    return MapDocument(
      name: name,
      description: description as String? ?? '',
      width: width.toDouble(),
      height: height.toDouble(),
      cruiseSpeedMps: speed.toDouble(),
      waypoints: waypoints,
      zones: zones,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MapDocument &&
      other.name == name &&
      other.description == description &&
      other.width == width &&
      other.height == height &&
      other.cruiseSpeedMps == cruiseSpeedMps &&
      _listEquals(other.waypoints, waypoints) &&
      _listEquals(other.zones, zones);

  @override
  int get hashCode => Object.hash(
    name,
    description,
    width,
    height,
    cruiseSpeedMps,
    Object.hashAll(waypoints),
    Object.hashAll(zones),
  );

  @override
  String toString() =>
      'MapDocument($name, ${waypoints.length} waypoints, ${zones.length} zones)';
}

bool _listEquals<T>(List<T> a, List<T> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}
