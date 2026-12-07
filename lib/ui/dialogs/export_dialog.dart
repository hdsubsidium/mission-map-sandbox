import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../services/document_codec.dart';
import '../../services/file_save.dart';
import '../../state/map_editor_controller.dart';
import '../theme.dart';

typedef SaveFileCallback = Future<SaveOutcome> Function({
  required String fileName,
  required String content,
  String? directoryPath,
});

/// Shows the exported JSON, with clipboard and file actions.
class ExportDialog extends StatefulWidget {
  const ExportDialog({
    super.key,
    required this.controller,
    this.onSave = saveTextFile,
  });

  final MapEditorController controller;
  final SaveFileCallback onSave;

  @override
  State<ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<ExportDialog> {
  String? _status;
  bool _busy = false;

  String get _json => DocumentCodec.encode(widget.controller.document);

  String get _fileName =>
      DocumentCodec.suggestedFileName(widget.controller.document);

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _json));
    if (!mounted) return;
    widget.controller.markSaved();
    setState(() => _status = 'Copied to the clipboard');
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _status = 'Saving…';
    });
    final outcome = await widget.onSave(fileName: _fileName, content: _json);
    if (!mounted) return;
    if (outcome.success) widget.controller.markSaved();
    setState(() {
      _busy = false;
      _status = outcome.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Export map'),
      content: SizedBox(
        width: 560,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$_fileName · ${_json.length} characters',
              style: const TextStyle(fontSize: 11, color: MapTheme.mutedInk),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: MapTheme.paper,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: MapTheme.paperShade),
                ),
                padding: const EdgeInsets.all(10),
                child: SingleChildScrollView(
                  child: Text(
                    _json,
                    key: const ValueKey('export-json'),
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 11,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (_status != null)
              Text(
                _status!,
                key: const ValueKey('export-status'),
                style: const TextStyle(fontSize: 12, color: MapTheme.accent),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('export-close-button'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
        OutlinedButton.icon(
          key: const ValueKey('export-copy-button'),
          onPressed: _copy,
          icon: const Icon(Icons.copy_all_outlined, size: 16),
          label: const Text('Copy'),
        ),
        FilledButton.icon(
          key: const ValueKey('export-save-button'),
          onPressed: _busy ? null : _save,
          icon: const Icon(Icons.download_outlined, size: 16),
          label: const Text('Save file'),
        ),
      ],
    );
  }
}
