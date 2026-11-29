import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' show Rect;

import 'package:yoru/features/translate/data/ocr/text_grouping.dart';

/// Share of a column's height an x must have ink in to be part of a lane.
const _minInk = 0.02;

/// How far from the background's luma a pixel must be to count as ink.
const _inkContrast = 60;

/// A lane under this share of the widest one's width is ruby.
const _rubyWidth = 0.6;

/// Where to cut a box of vertical writing the detector found, given its
/// luma ([width] × [height], row by row): the x ranges, from its left, of
/// the columns in it. Null when it is one column with nothing beside it.
///
/// Ink is what stands out from the box's usual luma (dark on light, or
/// light on dark). Its lanes across the box are columns, or ruby (the
/// reading set beside kanji, under [_rubyWidth] of the widest lane):
/// ruby is left out, since the recognizer mixes it into the column and
/// drops the column's own kana; two columns the detector joined are read
/// apart. Cuts fall in the middle of the gaps between lanes, so lettering
/// set off centre (small kana) stays in its column.
List<(int, int)>? columnCuts(Uint8List luma, int width, int height) {
  if (width < 4 || height < 4) return null;
  final sorted = Uint8List.fromList(luma)..sort();
  final background = sorted[sorted.length ~/ 2];
  final light = background > 128;
  final ink = List<int>.filled(width, 0);
  for (var y = 0; y < height; y++) {
    final row = y * width;
    for (var x = 0; x < width; x++) {
      final v = luma[row + x];
      if (light
          ? v < background - _inkContrast
          : v > background + _inkContrast) {
        ink[x]++;
      }
    }
  }

  final lanes = <List<int>>[];
  final least = height * _minInk;
  for (var x = 0; x < width; x++) {
    if (ink[x] <= least) continue;
    // A gap of one pixel is inside a glyph.
    if (lanes.isNotEmpty && x - lanes.last[1] <= 1) {
      lanes.last[1] = x + 1;
    } else {
      lanes.add([x, x + 1]);
    }
  }
  if (lanes.length < 2) return null;

  var widest = 0;
  for (final l in lanes) {
    if (l[1] - l[0] > widest) widest = l[1] - l[0];
  }
  final cuts = [
    0,
    for (var i = 0; i < lanes.length - 1; i++)
      (lanes[i][1] + lanes[i + 1][0]) ~/ 2,
    width,
  ];
  return [
    for (var i = 0; i < lanes.length; i++)
      if (lanes[i][1] - lanes[i][0] >= widest * _rubyWidth)
        (cuts[i], cuts[i + 1]),
  ];
}

/// [boxes] (lines, columns of vertical writing among them) without a
/// column mostly (over 60 % of it) inside a bigger one: the detector can
/// find a column both alone and in a box of two, which [columnCuts] splits,
/// and the column would be read twice.
List<Rect> distinctColumns(List<Rect> boxes) {
  final order = [...boxes]
    ..sort((a, b) => (b.width * b.height).compareTo(a.width * a.height));
  final kept = <Rect>[];
  for (final box in order) {
    final area = box.width * box.height;
    final repeat =
        isVerticalBox(box) &&
        kept.any((k) {
          if (!isVerticalBox(k)) return false;
          final overlap = box.intersect(k);
          return overlap.width > 0 &&
              overlap.height > 0 &&
              overlap.width * overlap.height > area * 0.6;
        });
    if (!repeat) kept.add(box);
  }
  return kept;
}

/// How much of [text] (a balloon's lettering, as the balloon detector found
/// it) [lines] cover across the way they stack, 0 to 1: along its width
/// for columns of vertical writing (most of [lines] taller than wide),
/// along its height for lines. A column or line the page's detector missed
/// leaves a gap.
double stackCoverage(List<Rect> lines, Rect text) {
  if (lines.isEmpty || text.width <= 0 || text.height <= 0) return 0;
  final vertical = lines.where(isVerticalBox).length * 2 > lines.length;
  final spans = [
    for (final l in lines)
      vertical
          ? (max(l.left, text.left), min(l.right, text.right))
          : (max(l.top, text.top), min(l.bottom, text.bottom)),
  ].where((s) => s.$2 > s.$1).toList()..sort((a, b) => a.$1.compareTo(b.$1));
  var covered = 0.0;
  var end = double.negativeInfinity;
  for (final (from, to) in spans) {
    if (to <= end) continue;
    covered += to - max(from, end);
    end = to;
  }
  return covered / (vertical ? text.width : text.height);
}
