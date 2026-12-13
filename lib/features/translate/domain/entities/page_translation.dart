/// One piece of text on a page and its translation. The box (around the
/// original lettering) is in fractions of the page (0 at the left/top, 1 at
/// the right/bottom), so it fits the page at any size it is shown.
class TextBlock {
  const TextBlock({
    required this.left,
    required this.top,
    required this.right,
    required this.bottom,
    required this.text,
    this.letterSize,
    this.dark = false,
    this.vertical,
    this.balloon,
    this.background,
    this.flat = false,
  });

  factory TextBlock.fromJson(Map<String, dynamic> json) => TextBlock(
    left: (json['l'] as num).toDouble(),
    top: (json['t'] as num).toDouble(),
    right: (json['r'] as num).toDouble(),
    bottom: (json['b'] as num).toDouble(),
    text: json['text'] as String,
    letterSize: (json['s'] as num?)?.toDouble(),
    dark: json['d'] == true,
    vertical: json['v'] as bool?,
    balloon: switch (json['bl']) {
      [final num l, final num t, final num r, final num b] => (
        left: l.toDouble(),
        top: t.toDouble(),
        right: r.toDouble(),
        bottom: b.toDouble(),
      ),
      _ => null,
    },
    background: json['c'] as int?,
    flat: json['f'] == true,
  );

  final double left;
  final double top;
  final double right;
  final double bottom;

  /// The translated text.
  final String text;

  /// How big the original letters were, in fractions of the page width:
  /// the translation is lettered about as big.
  final double? letterSize;

  /// The original is on a dark background: lettered white on black.
  final bool dark;

  /// The original was written in columns (Japanese, Chinese): its box is a
  /// stack of narrow columns, and the balloon around it wider. Null when
  /// not known (stored before it was).
  final bool? vertical;

  /// The balloon around the original, in fractions of the page as the box
  /// is: the room the translation may take. Null when none was found.
  final ({double left, double top, double right, double bottom})? balloon;

  /// The colour behind the original lettering, ARGB; null when not known
  /// (stored before it was).
  final int? background;

  /// [background] is one flat colour (a balloon), not art: the
  /// translation's box can take it and blend in.
  final bool flat;

  double get width => right - left;
  double get height => bottom - top;

  Map<String, dynamic> toJson() => {
    'l': left,
    't': top,
    'r': right,
    'b': bottom,
    'text': text,
    's': ?letterSize,
    if (dark) 'd': true,
    'v': ?vertical,
    if (balloon case final b?) 'bl': [b.left, b.top, b.right, b.bottom],
    'c': ?background,
    if (flat) 'f': true,
  };

  @override
  String toString() => 'TextBlock($left, $top, $right, $bottom, $text)';
}

/// The translated text of one page.
class PageTranslation {
  const PageTranslation({required this.aspect, required this.blocks});

  factory PageTranslation.fromJson(Map<String, dynamic> json) =>
      PageTranslation(
        aspect: (json['aspect'] as num).toDouble(),
        blocks: [
          for (final b in json['blocks'] as List)
            TextBlock.fromJson(b as Map<String, dynamic>),
        ],
      );

  /// Height over width of the page image, to place [blocks] on it when it
  /// is shown letterboxed (fitted to height).
  final double aspect;

  final List<TextBlock> blocks;

  Map<String, dynamic> toJson() => {
    'aspect': aspect,
    'blocks': [for (final b in blocks) b.toJson()],
  };
}
