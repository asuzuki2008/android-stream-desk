/// Portable appearance values sent in the host layout. Older hosts use tiles.
class DeckDesign {
  final String surface;
  final double gap;
  final double radius;

  const DeckDesign({this.surface = 'flat', this.gap = 0, this.radius = 0});

  factory DeckDesign.fromLayout(Object? value) {
    if (value is! Map ||
        value['version'] != 1 ||
        !const ['neon', 'flat', 'raised'].contains(value['surface'])) {
      return const DeckDesign();
    }
    double dimension(String key, double max) {
      final n = value[key];
      return n is num && n.isFinite ? n.clamp(0, max).toDouble() : 0;
    }

    return DeckDesign(
      surface: value['surface'],
      gap: dimension('gap', 16),
      radius: dimension('radius', 24),
    );
  }
}
