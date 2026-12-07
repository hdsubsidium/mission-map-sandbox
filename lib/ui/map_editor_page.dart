import 'package:material_ui/material_ui.dart';

import '../state/map_editor_controller.dart';
import '../state/map_viewport_controller.dart';
import 'dialogs/export_dialog.dart';
import 'dialogs/import_dialog.dart';
import 'theme.dart';
import 'widgets/editor_toolbar.dart';
import 'widgets/inspector_panel.dart';
import 'widgets/map_canvas.dart';
import 'widgets/status_bar.dart';

/// Editor shell: toolbar, canvas, inspector and status bar.
class MapEditorPage extends StatefulWidget {
  const MapEditorPage({
    super.key,
    required this.controller,
    required this.viewportController,
  });

  final MapEditorController controller;
  final MapViewportController viewportController;

  @override
  State<MapEditorPage> createState() => _MapEditorPageState();
}

class _MapEditorPageState extends State<MapEditorPage> {
  static const double _wideBreakpoint = 1020;

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([
        widget.controller,
        widget.viewportController,
      ]),
      builder: (context, _) {
        final wide = MediaQuery.sizeOf(context).width >= _wideBreakpoint;
        return Scaffold(
          key: _scaffoldKey,
          appBar: _appBar(wide),
          endDrawer: wide
              ? null
              : Drawer(
                  key: const ValueKey('inspector-drawer'),
                  width: 360,
                  child: SafeArea(
                    child: InspectorPanel(controller: widget.controller),
                  ),
                ),
          body: Column(
            children: [
              EditorToolbar(
                controller: widget.controller,
                viewportController: widget.viewportController,
              ),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: MapCanvas(
                        controller: widget.controller,
                        viewportController: widget.viewportController,
                      ),
                    ),
                    if (wide) InspectorPanel(controller: widget.controller),
                  ],
                ),
              ),
              EditorStatusBar(
                controller: widget.controller,
                viewportController: widget.viewportController,
              ),
            ],
          ),
        );
      },
    );
  }

  AppBar _appBar(bool wide) {
    final dirty = widget.controller.isDirty;
    return AppBar(
      titleSpacing: 16,
      title: Row(
        children: [
          const Icon(Icons.map_outlined, size: 20),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Mission Map Sandbox',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              Text(
                widget.controller.document.name,
                style: const TextStyle(fontSize: 11, color: MapTheme.mutedInk),
              ),
            ],
          ),
          if (dirty)
            Tooltip(
              message: 'Unsaved changes',
              child: Container(
                margin: const EdgeInsets.only(left: 10),
                width: 7,
                height: 7,
                decoration: const BoxDecoration(
                  color: MapTheme.advisory,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
      actions: [
        IconButton(
          key: const ValueKey('export-button'),
          tooltip: 'Export as JSON',
          icon: const Icon(Icons.file_download_outlined, size: 20),
          onPressed: () => _openExport(),
        ),
        IconButton(
          key: const ValueKey('import-button'),
          tooltip: 'Import JSON from the clipboard',
          icon: const Icon(Icons.file_upload_outlined, size: 20),
          onPressed: () => _openImport(),
        ),
        if (!wide)
          IconButton(
            key: const ValueKey('inspector-toggle-button'),
            tooltip: 'Inspector',
            icon: const Icon(Icons.tune, size: 20),
            onPressed: () => _scaffoldKey.currentState?.openEndDrawer(),
          ),
        const SizedBox(width: 4),
      ],
    );
  }

  Future<void> _openExport() async {
    await showDialog<void>(
      context: context,
      builder: (_) => ExportDialog(controller: widget.controller),
    );
  }

  Future<void> _openImport() async {
    final loadedName = await showDialog<String>(
      context: context,
      builder: (_) => ImportDialog(controller: widget.controller),
    );
    if (loadedName == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Loaded "$loadedName"')));
  }
}
