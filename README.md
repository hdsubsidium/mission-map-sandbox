# mission-map-sandbox

An offline Flutter canvas for editing an invented map: drag waypoints, draw and
reshape area zones, measure the route, and move the whole document in and out
of a local JSON file. The app makes no network calls at runtime — no map tiles,
no accounts. The release web build embeds CanvasKit locally (see the build
command below), so serving the bundle does not fetch anything from a CDN.

> **Educational sandbox.** Every place name, coordinate and zone in this project
> is invented. It is a fictional map-editing exercise, not a real-world
> planning, targeting or navigation tool: there are no real coordinates, no
> live data, no hardware interface, and no targeting or weapon features.

![The macOS build showing the sample map](docs/screenshot.png)

## Features

- **Pan and zoom** an offline fictional map with a hand-written viewport
  transform, so every pixel on screen maps back to exactly one metre coordinate.
- **Draggable waypoints** — add with the toolbar or by double-tapping the
  canvas, drag to move, reorder to change the route, edit labels and notes.
- **Editable zones** — circles with a draggable radius handle and polygons with
  draggable vertices, each classified as advisory, restricted or protected.
- **Live distance and time** — total route length, per-leg lengths, an estimate
  at a configurable cruise speed, and a warning list for zones the route enters
  or crosses.
- **Undo / redo** with drag gestures coalesced into single history entries.
- **Local JSON export / import** — a versioned, pretty-printed file. The web
  build downloads it. On the desktop it writes a collision-safe file under
  `$HOME/Downloads` when that path is writable and reports the absolute path;
  under App Sandbox the write can be redirected or refused, and the dialog
  reports what happened. Import accepts the same text back through a paste
  dialog.
- **No third-party runtime dependencies** — the geometry, viewport, painter,
  state store and JSON codec are all plain Dart against the Flutter SDK and the
  Flutter team's `material_ui` widget library.

## Requirements

- Flutter 3.50 or newer (Dart 3.14), stable channel
- Chrome for the web target, or the Xcode command line tools for the macOS target

## Run it

```sh
flutter pub get

# Web (fastest way to look at it)
flutter run -d chrome

# Desktop
flutter run -d macos

# Checks
flutter analyze
flutter test

# Static production bundle with CanvasKit embedded locally (no CDN fetch)
flutter build web --release --no-web-resources-cdn    # output in build/web
```

## Using the editor

| Action | How |
| --- | --- |
| Add a waypoint | `Add waypoint` in the toolbar (placed at the view centre) or double-tap the canvas |
| Move a waypoint | Drag its numbered marker |
| Reorder the route | Arrow buttons on each row in the inspector's route list |
| Select something | Tap a marker, tap inside a zone, or pick a row in the inspector |
| Add a zone | Circle or pentagon buttons in the toolbar |
| Reshape a zone | Drag the centre handle to move it, the round handle to resize a circle, or any vertex handle on a polygon |
| Change zone type | Type dropdown in the inspector |
| Zoom / fit | `+`, `−` and the fit button, or pinch on a touch screen |
| Undo / redo | Toolbar arrows |
| Save a copy | Export dialog → `Save file` (browser download on web; on desktop writes to the path it reports) or `Copy` for the clipboard. On macOS the sandbox can refuse the write; `Copy` always works |
| Load a copy | Import dialog → paste JSON → `Load` |

The status bar keeps the route length, the estimate, the waypoint/zone counts,
the zone-contact summary and the current zoom visible at all times.

## The JSON file

Export produces a document like this (abridged):

```json
{
  "schemaVersion": 1,
  "app": "mission-map-sandbox",
  "name": "Kestrel Basin — field survey",
  "description": "Fictional training map ...",
  "size": { "width": 2400.0, "height": 1600.0 },
  "cruiseSpeedMps": 1.4,
  "waypoints": [
    {
      "id": "wp-trailhead",
      "label": "Trailhead",
      "position": { "x": 240.0, "y": 1240.0 },
      "note": "Start; gate code posted at the kiosk."
    }
  ],
  "zones": [
    {
      "type": "circle",
      "id": "zone-training",
      "name": "Training loop",
      "kind": "advisory",
      "center": { "x": 900.0, "y": 900.0 },
      "radius": 260.0
    },
    {
      "type": "polygon",
      "id": "zone-meadow",
      "name": "Ridge meadow",
      "kind": "protected",
      "points": [
        { "x": 1050.0, "y": 520.0 },
        { "x": 1500.0, "y": 470.0 },
        { "x": 1620.0, "y": 760.0 }
      ]
    }
  ]
}
```

Import validates rather than trusts: unknown schema versions, duplicate ids,
non-finite coordinates, waypoints outside the map, negative radii and polygons
with fewer than three vertices are all rejected with a message that names the
problem, and the current document is left untouched. Unknown extra keys are
ignored so an older build can still read a file that only adds metadata.

## How it works

- `lib/models/` — immutable value objects (`Vec2`, `Waypoint`, `Zone`,
  `MapDocument`). Every edit produces a new `MapDocument`, which is what makes
  undo, redo and dirty tracking trivial.
- `lib/geometry/` — polyline length, point-in-polygon, segment intersection,
  point-to-segment distance, bounding boxes, zone-contact analysis and display
  formatting for metres, kilometres, durations and areas.
- `lib/state/viewport.dart` + `lib/state/map_viewport_controller.dart` — the
  pan/zoom transform as a value object (`scale` = screen pixels per metre plus
  an offset). Zooming anchors the map point under the pointer, and `fit` picks
  the largest scale that keeps the whole world visible.
- `lib/state/map_editor_controller.dart` — one `ChangeNotifier` that owns the
  document, the selection, the undo/redo stacks (capped at 50 entries) and an
  interaction mechanism that turns a whole drag into one history entry.
- `lib/ui/` — the editor page, toolbar, status bar and inspector, plus
  `MapCanvas`, which paints the grid, zones and route with a `CustomPainter` and
  layers real widgets on top for waypoint markers and zone handles. Markers are
  widgets so they can be dragged, focused and read by screen readers.
- `lib/services/` — the JSON codec and a conditional-import file saver
  (`dart:io` on the desktop, `dart:js_interop` download on the web, a graceful
  fallback elsewhere).

Hit testing stays deliberately simple: taps resolve against the topmost zone
that contains the point, and the canvas background and the markers are separate
gesture layers so a canvas double-tap never steals a marker drag.

## Project layout

```
lib/
  main.dart, app.dart
  models/        vec2.dart, waypoint.dart, zone.dart, map_document.dart
  geometry/      geometry.dart, route_metrics.dart, zone_contacts.dart,
                 distance_format.dart
  state/         viewport.dart, map_viewport_controller.dart,
                 map_editor_controller.dart
  services/      document_codec.dart, file_save*.dart
  ui/            map_editor_page.dart, theme.dart, widgets/, dialogs/
test/            9 unit suites + 1 widget suite
```

## Tests

`flutter test` runs 237 tests across 9 unit suites and 1 widget suite:

- geometry: vector maths, polyline and segment lengths, point-in-polygon for
  concave shapes, segment intersections, bounds and areas
- models: validation, JSON round trips, duplicate-id and out-of-bounds
  rejection, sample-document sanity
- route metrics: segments, cumulative distances, ETA at different speeds, the
  zero-speed guard
- zone contacts: waypoints inside zones, legs crossing a circle or polygon
  edge, near misses, warning classification
- viewport: transform round trips, anchor-preserving zoom, fit with padding,
  degenerate and zero-size inputs
- codec: pretty, deterministic output; friendly errors for empty, malformed or
  wrong-version files; slugified file names
- file export: collision-free writes into a temporary directory, sanitised
  names, failure reported instead of thrown
- controller: add/move/rename/reorder/delete, clamping, zone editing, selection
  semantics, one-notification-per-edit, undo/redo including drag coalescing and
  the history cap, dirty tracking
- widget: layout at wide and narrow widths, adding and dragging waypoints and
  zone handles, double-tap creation, zone selection, zoom controls that keep
  their transform across a window resize and fit the new canvas size, inspector
  forms, export via a mocked clipboard, and import success/failure paths

GitHub Actions runs `dart format --set-exit-if-changed`, `flutter analyze`,
`flutter test` and `flutter build web --release --no-web-resources-cdn` on every
push to `main` and on pull requests.

## Limitations and future work

- **Import is paste-only.** There is no native file picker; export writes or
  downloads a file, import takes the same text back through the dialog. A
  `file_selector` integration would close that gap.
- **Desktop export is sandbox-dependent.** The macOS runner has App Sandbox
  enabled. `Save file` writes under `$HOME/Downloads` only when that path is
  writable, and reports the absolute path it used; the sandbox may instead
  redirect the home directory into the app container or refuse the write with a
  permission error. The dialog shows the outcome, and `Copy` is the reliable way
  to get the JSON out of a sandboxed desktop build. The web build always
  downloads a file.
- **The web bundle is local but still needs a server.** `flutter build web
  --no-web-resources-cdn` embeds CanvasKit and the engine assets, so a served
  build makes no external requests; like any Flutter web app it does not run
  from `file://`.
- **2-D and fictional.** The map is a flat metre grid with no terrain, altitude,
  projection or real-world reference. It is not a geographic tool.
- **Straight-line distance only.** Route length is the sum of straight legs;
  there is no pathfinding, no obstacle avoidance and no travel model beyond
  distance ÷ cruise speed.
- **Zones do not block editing.** Contact warnings are informational; nothing
  prevents a waypoint being placed inside a restricted zone.
- **No persistence beyond the file.** The document is not stored between
  launches; if the tab closes without exporting, the edits are gone.
- **Polygon editing is vertex-level.** There is no insert/delete-vertex action
  and no self-intersection repair yet.
- **Undo is snapshot-based.** Each entry is a whole document, which is fine for
  hundreds of waypoints but not for very large documents.
- **Not for operational use.** Synthetic data, invented places, no
  certification and no real-world validation.

## License

MIT — see [LICENSE](LICENSE). Copyright (c) 2026 Cem C.
