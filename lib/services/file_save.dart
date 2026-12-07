/// Platform-appropriate file export.
///
/// * native (io): writes into `$HOME/Downloads` when that path is writable,
///   otherwise the system temp directory, with collision-safe names
/// * web: triggers a browser download
/// * anything else: returns an unsupported result and the UI falls back to
///   the clipboard
library;

export 'file_save_types.dart';
export 'file_save_stub.dart'
    if (dart.library.io) 'file_save_io.dart'
    if (dart.library.html) 'file_save_web.dart';
