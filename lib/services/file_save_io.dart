import 'dart:io';

import 'file_save_types.dart';

/// Writes [content] into `directoryPath` (or `$HOME/Downloads`, falling back
/// to the system temp directory) and reports the resulting path.
///
/// Never overwrites: `map.json` becomes `map-2.json` and so on.
///
/// The macOS runner is sandboxed, so the home directory may resolve inside the
/// app container or the write may be refused; callers get the failure message
/// rather than an exception.
Future<SaveOutcome> saveTextFile({
  required String fileName,
  required String content,
  String? directoryPath,
}) async {
  final name = safeFileName(fileName);
  try {
    final directory = Directory(directoryPath ?? defaultExportDirectory());
    if (!directory.existsSync()) {
      await directory.create(recursive: true);
    }
    final file = _uniqueFile(directory, name);
    await file.writeAsString(content, flush: true);
    return SaveOutcome(
      success: true,
      message: 'Saved to ${file.path}',
      path: file.path,
    );
  } on FileSystemException catch (error) {
    return SaveOutcome(
      success: false,
      message:
          'Could not write the file (a desktop sandbox can block the export '
          'folder); use Copy instead. ${error.message}',
    );
  }
}

/// `$HOME/Downloads` when it exists, otherwise the platform temp directory.
///
/// A sandboxed macOS build may see a container-relative home directory, so
/// this is an attempt rather than a promise about the user's Downloads folder.
String defaultExportDirectory() {
  final home = Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    final downloads = Directory('$home/Downloads');
    if (downloads.existsSync()) return downloads.path;
  }
  return Directory.systemTemp.path;
}

File _uniqueFile(Directory directory, String name) {
  final dot = name.lastIndexOf('.');
  final stem = dot <= 0 ? name : name.substring(0, dot);
  final extension = dot <= 0 ? '' : name.substring(dot);

  var candidate = File('${directory.path}/$name');
  var counter = 2;
  while (candidate.existsSync()) {
    candidate = File('${directory.path}/$stem-$counter$extension');
    counter++;
  }
  return candidate;
}
