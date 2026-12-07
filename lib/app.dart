import 'package:material_ui/material_ui.dart';

import 'state/map_editor_controller.dart';
import 'state/map_viewport_controller.dart';
import 'ui/map_editor_page.dart';
import 'ui/theme.dart';

/// Root widget. Both controllers are injectable so tests (and future
/// embedding in other shells) can drive the editor directly.
class MissionMapApp extends StatefulWidget {
  const MissionMapApp({super.key, this.controller, this.viewportController});

  final MapEditorController? controller;
  final MapViewportController? viewportController;

  @override
  State<MissionMapApp> createState() => _MissionMapAppState();
}

class _MissionMapAppState extends State<MissionMapApp> {
  late final MapEditorController _controller;
  late final MapViewportController _viewportController;
  late final bool _ownsController;
  late final bool _ownsViewport;

  @override
  void initState() {
    super.initState();
    _ownsController = widget.controller == null;
    _ownsViewport = widget.viewportController == null;
    _controller = widget.controller ?? MapEditorController();
    _viewportController = widget.viewportController ?? MapViewportController();
  }

  @override
  void dispose() {
    if (_ownsController) _controller.dispose();
    if (_ownsViewport) _viewportController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mission Map Sandbox',
      debugShowCheckedModeBanner: false,
      theme: MapTheme.build(),
      home: MapEditorPage(
        controller: _controller,
        viewportController: _viewportController,
      ),
    );
  }
}
