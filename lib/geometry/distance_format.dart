/// Number formatting shared by the UI and the exported summaries.
///
/// All strings are deliberately lossy for display: they never claim more
/// precision than the fictional canvas can support.
String formatDistance(double metres) {
  if (metres.isNaN || metres.isInfinite) return '—';
  if (metres <= 0) return '0 m';
  if (metres < 1000) return '${metres.round()} m';
  final km = metres / 1000;
  if (km < 10) return '${km.toStringAsFixed(2)} km';
  return '${km.toStringAsFixed(1)} km';
}

/// Renders a duration as `45 s`, `1 min 30 s`, `1 h 05 min`.
///
/// A null duration (for example when the cruise speed is zero) renders as an
/// em dash.
String formatDuration(Duration? duration) {
  if (duration == null || duration.isNegative) return '—';
  final total = duration.inSeconds;
  if (total < 60) return '$total s';
  final minutes = duration.inMinutes;
  if (minutes < 60) {
    final seconds = total % 60;
    if (seconds == 0) return '$minutes min';
    return '$minutes min $seconds s';
  }
  final hours = duration.inHours;
  final remainder = duration.inMinutes % 60;
  if (remainder == 0) return '$hours h';
  return '$hours h ${remainder.toString().padLeft(2, '0')} min';
}

/// `123.5, -7.9` — one decimal is enough for a fictional metre grid.
String formatCoordinate(double x, double y) =>
    '${x.toStringAsFixed(1)}, ${y.toStringAsFixed(1)}';

/// Square metres below one hectare, hectares above it.
String formatArea(double squareMetres) {
  if (squareMetres.isNaN || squareMetres.isInfinite || squareMetres < 0) {
    return '—';
  }
  if (squareMetres < 10000) return '${squareMetres.round()} m²';
  final hectares = squareMetres / 10000;
  return '${hectares.toStringAsFixed(2)} ha';
}

/// Clamps a zoom scale factor to `[min, max]`, falling back to [min] for
/// non-finite values.
double stableZoom(double scale, {double min = 0.2, double max = 6.0}) {
  if (!scale.isFinite) return min;
  return scale.clamp(min, max).toDouble();
}
