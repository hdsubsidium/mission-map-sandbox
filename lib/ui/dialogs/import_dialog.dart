import 'package:material_ui/material_ui.dart';

import '../../services/document_codec.dart';
import '../../state/map_editor_controller.dart';
import '../theme.dart';

/// Pastes an exported JSON document back into the editor.
///
/// File picking is deliberately out of scope: every platform can paste text,
/// and the export dialog puts the file on the clipboard or disk first.
class ImportDialog extends StatefulWidget {
  const ImportDialog({super.key, required this.controller});

  final MapEditorController controller;

  @override
  State<ImportDialog> createState() => _ImportDialogState();
}

class _ImportDialogState extends State<ImportDialog> {
  final TextEditingController _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _load() {
    try {
      final document = DocumentCodec.decode(_text.text);
      widget.controller.loadDocument(document);
      Navigator.of(context).pop(document.name);
    } on FormatException catch (error) {
      setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Import map'),
      content: SizedBox(
        width: 560,
        height: 380,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Paste a JSON document exported from this app. Importing replaces '
              'the current map — undo is cleared afterwards.',
              style: TextStyle(fontSize: 11, color: MapTheme.mutedInk),
            ),
            const SizedBox(height: 10),
            Expanded(
              child: TextField(
                key: const ValueKey('import-text-field'),
                controller: _text,
                expands: true,
                maxLines: null,
                minLines: null,
                textAlignVertical: TextAlignVertical.top,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  height: 1.35,
                ),
                decoration: const InputDecoration(
                  hintText: '{ "schemaVersion": 1, ... }',
                  contentPadding: EdgeInsets.all(10),
                ),
                onChanged: (_) {
                  if (_error != null) setState(() => _error = null);
                },
              ),
            ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  _error!,
                  key: const ValueKey('import-error'),
                  style: const TextStyle(
                    fontSize: 12,
                    color: MapTheme.restricted,
                  ),
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: const ValueKey('import-cancel-button'),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const ValueKey('import-load-button'),
          onPressed: _load,
          child: const Text('Load'),
        ),
      ],
    );
  }
}
