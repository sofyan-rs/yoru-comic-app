import 'dart:typed_data';
import 'dart:ui';

/// What lies behind the letters of a line: its usual brightness, colour,
/// and whether it is one flat colour (a balloon) rather than art, a
/// gradient or screentone.
typedef Background = ({int luma, Color color, bool flat});

/// How far (in luma) from the usual one a sample still counts as the
/// background.
const _near = 28;

/// Share of the samples that must be near the usual luma for the
/// background to be flat: letter strokes are the rest, about a quarter of
/// a line's box at most.
const _flatShare = 0.6;

/// The background of [box] in [rgba] (RGBA, [width] × [height]), sampled
/// over a grid inside it. Letter strokes are thin, so most of a line's box
/// is its balloon or panel: the median luma is the background's, and its
/// colour the per-channel median of the samples near it (a mean leans
/// toward the letters' soft edges). A ring outside the box would
/// land on the art around a small balloon instead.
Background sampleBackground(Uint8List rgba, int width, int height, Rect box) {
  const columns = 24;
  const rows = 8;
  final lumas = Int32List(columns * rows);
  final offsets = Int32List(columns * rows);
  var n = 0;
  for (var row = 0; row < rows; row++) {
    for (var column = 0; column < columns; column++) {
      final x = box.left + box.width * (column + 0.5) / columns;
      final y = box.top + box.height * (row + 0.5) / rows;
      final px = x.round().clamp(0, width - 1);
      final py = y.round().clamp(0, height - 1);
      final i = (py * width + px) * 4;
      offsets[n] = i;
      lumas[n] =
          (rgba[i] * 299 + rgba[i + 1] * 587 + rgba[i + 2] * 114) ~/ 1000;
      n++;
    }
  }
  final sorted = Int32List.fromList(lumas)..sort();
  final luma = sorted[n ~/ 2];
  final r = <int>[], g = <int>[], b = <int>[];
  for (var k = 0; k < n; k++) {
    if ((lumas[k] - luma).abs() > _near) continue;
    final i = offsets[k];
    r.add(rgba[i]);
    g.add(rgba[i + 1]);
    b.add(rgba[i + 2]);
  }
  final near = r.length;
  int median(List<int> values) => (values..sort())[values.length ~/ 2];
  return (
    luma: luma,
    color: Color.fromARGB(255, median(r), median(g), median(b)),
    flat: near >= n * _flatShare,
  );
}
