import 'file_save_types.dart';

/// Fallback for platforms without `dart:io` or a browser download API.
Future<SaveOutcome> saveTextFile({
  required String fileName,
  required String content,
  String? directoryPath,
}) async => const SaveOutcome(
  success: false,
  message: 'Saving files is not supported here; copy the JSON instead.',
);
