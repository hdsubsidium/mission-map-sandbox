/// Result of an attempted export to the platform's file system.
class SaveOutcome {
  const SaveOutcome({required this.success, required this.message, this.path});

  final bool success;

  /// Short sentence shown in the export dialog.
  final String message;

  /// Absolute path for platforms that write a file, null for downloads.
  final String? path;
}

/// Strips directories and characters that do not belong in a download name.
String safeFileName(String input, {String fallback = 'mission-map.json'}) {
  final base = input.split(RegExp(r'[/\\]')).last.replaceAll('..', '');
  final cleaned = base.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
  final trimmed = cleaned.replaceAll(RegExp(r'^-+|-+$'), '');
  if (trimmed.isEmpty || trimmed == '.json') return fallback;
  return trimmed.toLowerCase().endsWith('.json') ? trimmed : '$trimmed.json';
}
