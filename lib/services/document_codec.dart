import 'dart:convert';

import '../geometry/distance_format.dart';
import '../geometry/route_metrics.dart';
import '../models/map_document.dart';

/// Text (de)serialisation for the local JSON save format.
///
/// The format is intentionally boring: a versioned object, indented for humans,
/// with no absolute paths, timestamps or device identifiers inside.
class DocumentCodec {
  const DocumentCodec._();

  /// Files above this size are rejected before parsing.
  static const int maxBytes = 2 * 1024 * 1024;

  static String encode(MapDocument document) =>
      const JsonEncoder.withIndent('  ').convert(document.toJson());

  /// Parses exported text, translating every failure into a
  /// user-presentable [FormatException].
  static MapDocument decode(String source) {
    final trimmed = source.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Document is empty');
    }
    if (trimmed.length > maxBytes) {
      throw const FormatException('Document is larger than 2 MB');
    }
    Object? parsed;
    try {
      parsed = jsonDecode(trimmed);
    } on FormatException catch (error) {
      throw FormatException('File is not valid JSON: ${error.message}');
    }
    if (parsed is! Map) {
      throw const FormatException(
        'Document must be a JSON object with a "schemaVersion" field',
      );
    }
    return MapDocument.fromJson(parsed);
  }

  /// `kestrel-basin-field-survey.json` — safe to use as a download name.
  static String suggestedFileName(MapDocument document) {
    final slug = _slugify(document.name);
    return '${slug.isEmpty ? 'mission-map' : slug}.json';
  }

  /// Human-readable route summary embedded in the export dialog.
  static String encodeSummary(MapDocument document) {
    final metrics = RouteMetrics.fromWaypoints(
      document.waypoints,
      cruiseSpeedMps: document.cruiseSpeedMps,
    );
    final buffer = StringBuffer()
      ..writeln(document.name)
      ..writeln(
        '${document.waypoints.length} waypoints · '
        '${document.zones.length} zones · '
        '${formatDistance(metrics.totalDistance)} route',
      );
    for (final segment in metrics.segments) {
      buffer.writeln('  ${segment.label}  ${formatDistance(segment.length)}');
    }
    buffer.write(
      'Total ${formatDistance(metrics.totalDistance)} · '
      'estimate ${formatDuration(metrics.estimatedDuration)} '
      'at ${document.cruiseSpeedMps.toStringAsFixed(1)} m/s',
    );
    return buffer.toString();
  }

  static String _slugify(String input) {
    const replacements = {
      'ä': 'a',
      'å': 'a',
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ı': 'i',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ø': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
      'ñ': 'n',
      'ş': 's',
      'ğ': 'g',
      'ß': 'ss',
    };
    final lower = input.toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lower.runes) {
      final char = String.fromCharCode(rune);
      final mapped = replacements[char] ?? char;
      final isAlphanumeric = RegExp(r'^[a-z0-9]$').hasMatch(mapped);
      if (isAlphanumeric) {
        buffer.write(mapped);
      } else {
        buffer.write('-');
      }
    }
    return buffer
        .toString()
        .replaceAll(RegExp('-+'), '-')
        .replaceAll(RegExp(r'^-|-$'), '');
  }
}
