import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'file_save_types.dart';

@JS('document')
external JSObject get _document;

@JS('Blob')
external JSFunction get _blobConstructor;

@JS('URL.createObjectURL')
external String _createObjectUrl(JSObject blob);

@JS('URL.revokeObjectURL')
external void _revokeObjectUrl(String url);

/// Triggers a browser download of [content] as [fileName].
///
/// Implemented with `dart:js_interop` so no deprecated `dart:html` dependency
/// is needed. The export dialog also offers “copy to clipboard” because some
/// browsers block programmatic downloads.
Future<SaveOutcome> saveTextFile({
  required String fileName,
  required String content,
  String? directoryPath,
}) async {
  final name = safeFileName(fileName);
  try {
    final blob = _blobConstructor.callAsConstructor<JSObject>(
      <JSAny>[content.toJS].toJS,
      {'type': 'application/json'}.jsify(),
    );
    final url = _createObjectUrl(blob);
    final anchor = _document.callMethod<JSObject>(
      'createElement'.toJS,
      'a'.toJS,
    );
    anchor.setProperty('href'.toJS, url.toJS);
    anchor.setProperty('download'.toJS, name.toJS);
    anchor.callMethod<JSAny?>('click'.toJS);
    _revokeObjectUrl(url);
    return SaveOutcome(success: true, message: 'Downloaded $name');
  } catch (error) {
    return SaveOutcome(
      success: false,
      message: 'Browser refused the download: $error',
    );
  }
}
