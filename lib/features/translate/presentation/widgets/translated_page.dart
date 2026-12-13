import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:yoru/core/assets/fonts.gen.dart';
import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/di/injection.dart';
import 'package:yoru/core/error/failures.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/core/utils/utils.dart';
import 'package:yoru/features/translate/domain/entities/page_translation.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/settings/presentation/bloc/settings_cubit.dart';
import 'package:yoru/features/translate/domain/usecases/translate_page.dart';
import 'package:yoru/features/translate/presentation/reader_translation.dart';
import 'package:yoru/features/translate/presentation/translate_font.dart';

/// A shown chapter page ([child]) with its translation laid over it: each
/// block a white box with the translated text, placed where the model
/// found the original. While it runs, or when it failed, a small pill sits
/// at the page's top right; tapping a failed one tries again.
///
/// [child] is the page image as laid out with [fit] and [alignment], so
/// the blocks follow the image inside its box (letterboxed when fitted to
/// height). Without a [config] it is just [child].
class TranslatedPage extends StatefulWidget {
  const TranslatedPage({
    super.key,
    required this.pageId,
    required this.readImage,
    required this.config,
    this.previousPageId,
    this.readPrevious,
    this.seamGap = 0,
    required this.fit,
    required this.alignment,
    required this.child,
  });

  /// URL or file path of the page; the cache key.
  final String pageId;
  final Future<Uint8List> Function() readImage;
  final TranslatorConfig? config;

  /// The page before, whose translation is the context.
  final String? previousPageId;

  /// The page before's image ([TranslatorConfig.joinPages]).
  final Future<Uint8List> Function()? readPrevious;

  /// Space between this page and the one above it: a balloon cut by the
  /// seam reaches that much further up.
  final double seamGap;
  final BoxFit fit;
  final Alignment alignment;
  final Widget child;

  @override
  State<TranslatedPage> createState() => _TranslatedPageState();
}

enum _Status { idle, running, done, failed }

class _TranslatedPageState extends State<TranslatedPage> {
  _Status _status = _Status.idle;
  PageTranslation? _translation;
  String? _error;

  /// Bumped for every run, so a run the page no longer wants is ignored.
  int _run = 0;

  /// Finished translations of any page: one this page still waits for
  /// (its own run's answer lost, say, or started by the prefetch) is read
  /// from the cache.
  StreamSubscription<String>? _finished;
  StreamSubscription<Set<String>>? _again;

  @override
  void initState() {
    super.initState();
    _finished = getIt<TranslatePage>().completed.listen((page) {
      if (page == widget.pageId && _status != _Status.done) _start();
    });
    _again = translatedAgain.stream.listen((pages) {
      if (pages.contains(widget.pageId)) {
        _original = false;
        _start();
      }
    });
    translateWindow.addListener(_windowMoved);
    _start();
  }

  @override
  void dispose() {
    _finished?.cancel();
    _again?.cancel();
    translateWindow.removeListener(_windowMoved);
    super.dispose();
  }

  /// Translates once the reader comes near this page.
  void _windowMoved() {
    if (_status == _Status.idle &&
        _translation == null &&
        translateWindow.value.contains(widget.pageId)) {
      _start();
    }
  }

  @override
  void didUpdateWidget(TranslatedPage old) {
    super.didUpdateWidget(old);
    if (old.config != widget.config || old.pageId != widget.pageId) _start();
  }

  Future<void> _start() async {
    final run = ++_run;
    final config = widget.config;
    _translation = null;
    _error = null;
    if (config == null) {
      _status = _Status.idle;
      return;
    }
    final translate = getIt<TranslatePage>();
    final stored = await translate.cached(widget.pageId, config);
    if (!mounted || run != _run) return;
    if (stored != null) {
      setState(() {
        _translation = stored;
        _status = _Status.done;
      });
      return;
    }
    // Far from the page on screen: nothing until the reader comes near.
    if (!translateWindow.value.contains(widget.pageId)) {
      setState(() => _status = _Status.idle);
      return;
    }
    setState(() => _status = _Status.running);
    if (_aspect == null) unawaited(_measure());
    final result = await translate((
      pageId: widget.pageId,
      readImage: widget.readImage,
      config: config,
      previousPageId: widget.previousPageId,
      readPrevious: widget.readPrevious,
    ));
    if (!mounted || run != _run) return;
    setState(() {
      result.fold(
        (failure) {
          // The chapter's translation was stopped: the page as it is.
          if (failure is CancelledFailure) {
            _status = _Status.idle;
            return;
          }
          _status = _Status.failed;
          _error = failure.message;
        },
        (translation) {
          _status = _Status.done;
          _translation = translation;
        },
      );
    });
  }

  /// Height over width of the page, read from its file's header while it
  /// is translated, to put the status pill on the page itself.
  double? _aspect;

  Future<void> _measure() async {
    try {
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        await widget.readImage(),
      );
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      final aspect = descriptor.height / descriptor.width;
      descriptor.dispose();
      buffer.dispose();
      if (mounted) setState(() => _aspect = aspect);
    } catch (_) {
      // Unreadable here: the pill shows once the page's translation is in.
    }
  }

  /// Lettering family in use, and the font setting it came from.
  String _family = defaultTranslateFamily;
  String? _fontPath;

  /// Switches to the font at [path] once it is registered.
  void _useFont(String path) {
    _fontPath = path;
    translateFontFamily(path).then((family) {
      if (!mounted || _fontPath != path) return;
      final next = family ?? defaultTranslateFamily;
      if (next != _family) setState(() => _family = next);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (widget.config == null) return widget.child;
    final (uppercase, fontPath, textSize) = context.select(
      (SettingsCubit s) => (
        s.state.translateUppercase,
        s.state.translateFontPath,
        s.state.translateTextSize,
      ),
    );
    if (fontPath != _fontPath) _useFont(fontPath);
    final translation = _translation;
    final aspect = translation?.aspect ?? _aspect;
    final busy = _status == _Status.running || _status == _Status.failed;
    // Not clipped: a balloon cut by the seam is drawn over the page above
    // too (pages below paint over those above).
    return Stack(
      clipBehavior: Clip.none,
      children: [
        widget.child,
        if (aspect != null &&
            (busy || (translation?.blocks.isNotEmpty ?? false)))
          Positioned.fill(
            child: LayoutBuilder(
              builder: (_, constraints) {
                final box = constraints.biggest;
                final image = _imageRect(aspect, box);
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    if (translation != null && !_original)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: _blocks(
                            translation,
                            image,
                            uppercase: uppercase,
                            textSize: textSize,
                          ),
                        ),
                      ),
                    if (busy)
                      // The page's top right, not the box's: a page fitted
                      // to height sits in the middle of a wider box.
                      Positioned(
                        top: image.top + DotSpace.s2,
                        right: box.width - image.right + DotSpace.s2,
                        child: _StatusPill(
                          failed: _status == _Status.failed,
                          error: _error,
                          onRetry: _start,
                        ),
                      )
                    else if (translation != null &&
                        translation.blocks.isNotEmpty)
                      Positioned(
                        top: image.top + DotSpace.s2,
                        right: box.width - image.right + DotSpace.s2,
                        child: _OriginalToggle(
                          original: _original,
                          onTap: () => setState(() => _original = !_original),
                          onLongPress: () {
                            if (widget.config case final config?) {
                              translateAgain([widget.pageId], config);
                            }
                          },
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
      ],
    );
  }

  /// Where an image [aspect] high per width is drawn inside [box].
  Rect _imageRect(double aspect, Size box) {
    final fitted = applyBoxFit(widget.fit, Size(1, aspect), box).destination;
    return widget.alignment.inscribe(fitted, Offset.zero & box);
  }

  Widget _blocks(
    PageTranslation translation,
    Rect image, {
    required bool uppercase,
    required int textSize,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    // Fitting the text measures it many times: done once for a page at a
    // size, not on every rebuild.
    final key = (translation, image, uppercase, textSize, _family, scaler);
    if (key == _laidOutFor && _laidOut != null) return _laidOut!;
    _laidOutFor = key;
    final blocks = translation.blocks;
    final areas = [for (final b in blocks) _area(b, image)];
    final layouts = [
      for (final (i, b) in blocks.indexed)
        _layout(
          b,
          uppercase ? b.text.toUpperCase() : b.text,
          image: image,
          scaler: scaler,
          textSize: textSize,
          // The other blocks' lettering, which this one must not cover
          // when it grows (two balloons side by side).
          avoid: [
            for (final (j, other) in areas.indexed)
              if (j != i) other,
          ],
        ),
    ];
    // Boxes that still cover each other are moved apart, as far as their
    // own lettering lets them.
    final rects = separateBubbles(
      [for (final l in layouts) l.rect],
      [for (final a in areas) a.inflate(2)],
      bounds: image.expandToInclude(
        areas.fold(image, (r, a) => r.expandToInclude(a)),
      ),
    );
    return _laidOut = Stack(
      clipBehavior: Clip.none,
      children: [
        for (final (i, b) in blocks.indexed)
          _place(
            b,
            uppercase ? b.text.toUpperCase() : b.text,
            (
              rect: rects[i],
              fontSize: layouts[i].fontSize,
              padding: layouts[i].padding,
            ),
            balloon: _balloonOf(b, image),
            others: [
              for (final (j, r) in rects.indexed)
                if (j != i) ...[r, areas[j]],
            ],
            scaler: scaler,
          ),
      ],
    );
  }

  /// The page shown as it is, its translation hidden (the page's toggle).
  bool _original = false;

  /// The bubbles last laid out, and what for.
  Widget? _laidOut;
  Object? _laidOutFor;

  /// [block] placed on the [image] rect, as [layoutBubble] lays it out.
  /// [block]'s box (around its original lettering) on the [image] rect.
  Rect _area(TextBlock block, Rect image) {
    final area = _onImage(
      image,
      block.left,
      block.top,
      block.right,
      block.bottom,
    );
    // Cut by the seam: it reaches into the page above, past the gap.
    return block.top < 0
        ? Rect.fromLTRB(
            area.left,
            area.top - widget.seamGap,
            area.right,
            area.bottom,
          )
        : area;
  }

  static Rect _onImage(Rect image, double l, double t, double r, double b) =>
      Rect.fromLTRB(
        image.left + l * image.width,
        image.top + t * image.height,
        image.left + r * image.width,
        image.top + b * image.height,
      );

  /// [block]'s balloon on the [image] rect, when the detector found one.
  static Rect? _balloonOf(TextBlock block, Rect image) =>
      switch (block.balloon) {
        final b? => _onImage(image, b.left, b.top, b.right, b.bottom),
        null => null,
      };

  /// Where [block]'s [text] goes and at what size, by [layoutBubble].
  BubbleLayout _layout(
    TextBlock block,
    String text, {
    required Rect image,
    required TextScaler scaler,
    required int textSize,
    List<Rect> avoid = const [],
  }) {
    final sizes = bubbleFontSizes(
      block.letterSize,
      image.width,
      capHeight: capHeightOf(_family),
      scale: textSize / 100,
    );
    final area = _area(block, image);
    return layoutBubble(
      area,
      text,
      avoid: avoid,
      bounds: image.expandToInclude(area),
      maxFontSize: sizes.max,
      minFontSize: sizes.min,
      scaler: scaler,
      fontFamily: _family,
      // Not stored before: a box much taller than wide is columns.
      vertical: block.vertical ?? area.height >= area.width * 1.5,
      balloon: _balloonOf(block, image),
    );
  }

  /// [block]'s bubble laid out as [layout]: an ellipse in a balloon where
  /// one fits ([bubbleEllipse]), else a rounded box.
  Widget _place(
    TextBlock block,
    String text,
    BubbleLayout layout, {
    required Rect? balloon,
    required List<Rect> others,
    required TextScaler scaler,
  }) {
    final oval = bubbleEllipse(layout.rect, balloon, others);
    return Positioned.fromRect(
      rect: oval ?? layout.rect,
      child: _Bubble(
        oval: oval != null,
        text: text,
        dark: block.dark,
        // The colour behind the letters where it is one flat colour: the
        // box blends into the balloon.
        background: block.flat
            ? switch (block.background) {
                final c? => Color(c),
                null => null,
              }
            : null,
        layout: layout,
        scaler: scaler,
        fontFamily: _family,
      ),
    );
  }
}

/// Where a translated block is drawn and at what text size.
@visibleForTesting
typedef BubbleLayout = ({Rect rect, double fontSize, double padding});

/// Lettering of the translations: [fontFamily] (Patrick Hand SC by default),
/// bold, black. It inherits nothing, so it is drawn exactly as measured
/// (the app theme's letter spacing would widen it and split words).
TextStyle bubbleTextStyle(
  double size, {
  String? fontFamily,
  Color color = const Color(0xFF000000),
}) => TextStyle(
  inherit: false,
  fontFamily: fontFamily ?? defaultTranslateFamily,
  // Letters a font lacks (accents, other scripts) come from these.
  fontFamilyFallback: const [FontFamily.comicNeue, FontFamily.geist],
  // Some bundled lettering fonts come in bold; others (Patrick Hand SC, an
  // imported one) are drawn as they are rather than made bold.
  fontWeight: _boldFonts.contains(fontFamily ?? defaultTranslateFamily)
      ? FontWeight.w700
      : FontWeight.w400,
  fontSize: size,
  height: 1.1,
  letterSpacing: 0,
  wordSpacing: 0,
  color: color,
  decoration: TextDecoration.none,
);

const _boldFonts = {
  FontFamily.komikaHand,
  FontFamily.comicNeue,
  FontFamily.shantellSans,
  FontFamily.shantellSansItalic,
};

/// Largest lettering on a page shown [pageWidth] wide when the original's
/// size is not known: about a comic's usual (2.5 % of the page width), 9
/// to 16.
double bubbleMaxFontSize(double pageWidth) =>
    (pageWidth * 0.025).clamp(_minFontSize, 16.0);

/// Height of the capitals of each bundled lettering font, in ems: sizes
/// are set so the capitals stand as tall as in [defaultTranslateFamily]
/// (Komika Hand's are a quarter taller at one size). Measured from the
/// fonts' `H`; an imported font is taken as [_usualCapHeight].
const _capHeights = <String, double>{
  FontFamily.patrickHandSC: 0.662,
  FontFamily.komikaHand: 0.820,
  FontFamily.comicNeue: 0.675,
  FontFamily.balsamiqSans: 0.716,
  FontFamily.shantellSans: 0.709,
  FontFamily.shantellSansItalic: 0.709,
};
const _usualCapHeight = 0.7;

/// The capitals' height of [family], in ems.
double capHeightOf(String? family) => _capHeights[family] ?? _usualCapHeight;

/// The sizes to letter a translation at, on a page shown [pageWidth]
/// wide: at most as big as the original letters ([letterSize], a fraction
/// of the page width), and down to 70 % of that before the box grows
/// instead; [bubbleMaxFontSize] to 9 when the size is not known. For a
/// font whose capitals are [capHeight] ems tall, so every font's stand as
/// tall; times [scale] (the reader's text size).
({double min, double max}) bubbleFontSizes(
  double? letterSize,
  double pageWidth, {
  double capHeight = 0.662,
  double scale = 1,
}) {
  final fit = _capHeights[defaultTranslateFamily]! / capHeight * scale;
  if (letterSize == null || letterSize <= 0) {
    return (
      min: _minFontSize,
      max: (bubbleMaxFontSize(pageWidth) * fit).clamp(_minFontSize, 20.0),
    );
  }
  // A font draws its letters a little smaller than its size.
  final max = (letterSize * pageWidth * 0.8 * fit).clamp(8.0, 28.0);
  return (min: (max * 0.7).clamp(8.0, max), max: max);
}

/// Smallest size worth reading; below it the bubble grows instead.
const _minFontSize = 9.0;

/// Smallest size in a balloon, before the box leaves it.
const _inBalloonFontSize = 7.0;

/// Share of a balloon's width and height its translation may take: a
/// round balloon's inside, clear of its outline.
const _balloonInside = 0.78;

/// How many times its width the box of vertical writing may grow to,
/// sideways, before its lettering gets smaller than [layoutBubble]'s
/// `minFontSize`: the balloon around a stack of columns is wider than they
/// are.
const _verticalWiden = 1.8;

/// Lays out [text] over [area], the box around the original lettering
/// the OCR found, kept inside [bounds] (the image). In a [balloon] (the one
/// the detector found around it), at the largest size up to [maxFontSize]
/// that fits a box between the lettering's and the balloon's inside
/// ([_balloonInside]), the smallest box that gives it. A box grows as far
/// as it may on every side but the one facing another block of [avoid]
/// (the page's others), where it stops just short of the middle of the gap to its lettering.
/// Otherwise the box a
/// hair larger
/// (so no letter edge shows) at the largest size from [maxFontSize] down to
/// [minFontSize] whose wrapped lines fit without splitting a word; for
/// [vertical] writing (a box of narrow columns in a wider balloon), the box
/// widened just enough, up to [_verticalWiden] times, to letter it at
/// [minFontSize] or more; then smaller, down to 9, rather than covering the
/// balloons next to it; and when even that does not fit, the box grown
/// around its centre just enough to hold the text.
@visibleForTesting
BubbleLayout layoutBubble(
  Rect area,
  String text, {
  required Rect bounds,
  TextScaler scaler = TextScaler.noScaling,
  String? fontFamily,
  double maxFontSize = 18,
  double minFontSize = _minFontSize,
  bool vertical = false,
  Rect? balloon,
  List<Rect> avoid = const [],
}) {
  final letters = area.inflate(2).intersect(bounds);
  double padFor(Rect r) => (r.shortestSide * 0.04).clamp(1.5, 3.0);

  TextPainter paint(double size, double maxWidth) => TextPainter(
    text: TextSpan(
      text: text,
      style: bubbleTextStyle(size, fontFamily: fontFamily),
    ),
    textAlign: TextAlign.center,
    textDirection: TextDirection.ltr,
    textWidthBasis: TextWidthBasis.longestLine,
    textScaler: scaler,
  )..layout(maxWidth: max(maxWidth, 1));

  // The widest word, measured word by word at one size and scaled: the
  // paragraph's own minIntrinsicWidth under-reports it (67 px for a 75 px
  // word in Komika Hand), so a word it says fits gets split.
  const reference = 100.0;
  var widestAtReference = 0.0;
  for (final word in text.split(RegExp(r'\s+'))) {
    if (word.isEmpty) continue;
    final painter = TextPainter(
      text: TextSpan(
        text: word,
        style: bubbleTextStyle(reference, fontFamily: fontFamily),
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    widestAtReference = max(widestAtReference, painter.width);
    painter.dispose();
  }
  double widestWord(double size) => widestAtReference * size / reference;

  bool fits(Rect rect, double size) {
    final inner = rect.deflate(padFor(rect));
    if (inner.width <= 0 || inner.height <= 0) return false;
    // A pixel to spare: drawn at a fractional width, a word that only just
    // fits would be split.
    if (widestWord(size) > inner.width - 1) return false;
    final painter = paint(size, inner.width);
    final ok = painter.height <= inner.height;
    painter.dispose();
    return ok;
  }

  /// The largest size from [floor] up to [maxFontSize] that fits [rect],
  /// or null.
  double? bestSize(Rect rect, double floor) {
    if (fits(rect, maxFontSize)) return maxFontSize;
    if (!fits(rect, floor)) return null;
    var lo = floor;
    var hi = maxFontSize;
    for (var i = 0; i < 8; i++) {
      final mid = (lo + hi) / 2;
      if (fits(rect, mid)) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// [rect] moved inside [bounds] (no bigger than they are).
  Rect within(Rect rect) {
    final r = Rect.fromCenter(
      center: rect.center,
      width: min(rect.width, bounds.width),
      height: min(rect.height, bounds.height),
    );
    return r.shift(
      Offset(
        r.left < bounds.left
            ? bounds.left - r.left
            : r.right > bounds.right
            ? bounds.right - r.right
            : 0,
        r.top < bounds.top
            ? bounds.top - r.top
            : r.bottom > bounds.bottom
            ? bounds.bottom - r.bottom
            : 0,
      ),
    );
  }

  double overlap(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  /// [rect] cut back, on the side facing each block of [avoid] it would
  /// cover more of than the lettering does, to just short of the middle of
  /// the gap between them (that block's box may grow towards this one as
  /// far: two balloons side by side, each growing into the gap, would
  /// cover each other); never into the lettering.
  Rect clip(Rect rect) {
    const gap = 2.0;
    const slack = 4.0;
    var r = rect;
    for (final other in avoid) {
      if (overlap(r, other) <= overlap(letters, other) + 1) continue;
      final cuts = [
        if (other.left >= letters.right - slack)
          Rect.fromLTRB(
            r.left,
            r.top,
            max(letters.right, (letters.right + other.left) / 2 - gap),
            r.bottom,
          ),
        if (other.right <= letters.left + slack)
          Rect.fromLTRB(
            min(letters.left, (other.right + letters.left) / 2 + gap),
            r.top,
            r.right,
            r.bottom,
          ),
        if (other.top >= letters.bottom - slack)
          Rect.fromLTRB(
            r.left,
            r.top,
            r.right,
            max(letters.bottom, (letters.bottom + other.top) / 2 - gap),
          ),
        if (other.bottom <= letters.top + slack)
          Rect.fromLTRB(
            r.left,
            min(letters.top, (other.bottom + letters.top) / 2 + gap),
            r.right,
            r.bottom,
          ),
      ];
      // Over the lettering already: nothing to keep clear of.
      if (cuts.isEmpty) continue;
      // Of the ways to clear it, the one that keeps the most room.
      r = cuts.reduce(
        (a, b) => a.width * a.height >= b.width * b.height ? a : b,
      );
    }
    return r;
  }

  if (balloon != null) {
    final room = clip(
      Rect.fromCenter(
        center: balloon.center,
        width: balloon.width * _balloonInside,
        height: balloon.height * _balloonInside,
      ).expandToInclude(letters).intersect(bounds),
    );
    // Measured as little as it can be: laid out when a page shows, on the
    // UI thread. The full size in the smallest box it fits; else the
    // largest size the room takes, in the smallest box that holds it.
    const steps = 6;
    Rect at(int step) => Rect.lerp(letters, room, step / steps)!;
    for (var step = 0; step <= steps; step++) {
      if (fits(at(step), maxFontSize)) {
        return (
          rect: at(step),
          fontSize: maxFontSize,
          padding: padFor(at(step)),
        );
      }
    }
    // Smaller still before leaving the balloon: a box past its outline
    // covers the art and the balloons around it.
    final size =
        bestSize(room, minFontSize) ??
        bestSize(room, min(minFontSize, _minFontSize)) ??
        bestSize(room, _inBalloonFontSize);
    if (size != null) {
      for (var step = 0; step <= steps; step++) {
        if (step == steps || fits(at(step), size)) {
          return (rect: at(step), fontSize: size, padding: padFor(at(step)));
        }
      }
    }
  }

  final atSize = bestSize(letters, minFontSize);
  if (atSize != null) {
    return (rect: letters, fontSize: atSize, padding: padFor(letters));
  }

  if (vertical && balloon == null) {
    const steps = 6;
    final widest = clip(
      within(
        Rect.fromCenter(
          center: letters.center,
          width: min(letters.width * _verticalWiden, bounds.width),
          height: letters.height,
        ),
      ),
    );
    for (var step = 1; step <= steps; step++) {
      final rect = Rect.lerp(letters, widest, step / steps)!;
      if (bestSize(rect, minFontSize) case final size?) {
        return (rect: rect, fontSize: size, padding: padFor(rect));
      }
    }
  }

  // Smaller than the original letters before a box larger than theirs: a
  // grown box covers the balloons next to it.
  final smallest = min(minFontSize, _minFontSize);
  if (bestSize(letters, smallest) case final size?) {
    return (rect: letters, fontSize: size, padding: padFor(letters));
  }

  // Too small even at the smallest size: grow the box around its centre.
  final padding = padFor(letters);
  final painter = paint(smallest, letters.width - padding * 2);
  final width = max(
    letters.width,
    max(widestWord(smallest), painter.width) + padding * 2 + 2,
  );
  final measured = paint(smallest, width - padding * 2);
  final height = max(letters.height, measured.height + padding * 2);
  painter.dispose();
  measured.dispose();
  final grown = within(
    Rect.fromCenter(center: letters.center, width: width, height: height),
  );
  return (rect: grown, fontSize: smallest, padding: padding);
}

/// [boxes] (each bubble's, over [letters], its original lettering) moved
/// apart where two still cover each other: along the axis they overlap
/// least, each by at most what keeps its own lettering covered (and inside
/// [bounds]), with [gap] between them. Where their lettering itself
/// overlaps, what is left stays.
@visibleForTesting
List<Rect> separateBubbles(
  List<Rect> boxes,
  List<Rect> letters, {
  required Rect bounds,
  double gap = 2,
}) {
  final r = [...boxes];
  for (var pass = 0; pass < 3; pass++) {
    var moved = false;
    for (var i = 0; i < r.length; i++) {
      for (var j = i + 1; j < r.length; j++) {
        final a = r[i], b = r[j];
        final dx = min(a.right, b.right) - max(a.left, b.left);
        final dy = min(a.bottom, b.bottom) - max(a.top, b.top);
        if (dx <= 0 || dy <= 0) continue;
        final la = letters[i], lb = letters[j];
        // Room each may move towards (first) or away from the other.
        final double need, roomA, roomB;
        final Offset dirA;
        if (dx <= dy) {
          need = dx + gap;
          final aLeft = a.center.dx <= b.center.dx;
          dirA = Offset(aLeft ? -1 : 1, 0);
          roomA = aLeft
              ? min(a.right - la.right, a.left - bounds.left)
              : min(la.left - a.left, bounds.right - a.right);
          roomB = aLeft
              ? min(lb.left - b.left, bounds.right - b.right)
              : min(b.right - lb.right, b.left - bounds.left);
        } else {
          need = dy + gap;
          final aAbove = a.center.dy <= b.center.dy;
          dirA = Offset(0, aAbove ? -1 : 1);
          roomA = aAbove
              ? min(a.bottom - la.bottom, a.top - bounds.top)
              : min(la.top - a.top, bounds.bottom - a.bottom);
          roomB = aAbove
              ? min(lb.top - b.top, bounds.bottom - b.bottom)
              : min(b.bottom - lb.bottom, b.top - bounds.top);
        }
        final ra = max(0.0, roomA), rb = max(0.0, roomB);
        if (ra + rb <= 0) continue;
        // Half each, the rest by whichever has room left.
        var da = min(ra, need / 2);
        final db = min(rb, need - da);
        da = min(ra, need - db);
        r[i] = a.shift(dirA * da);
        r[j] = b.shift(-dirA * db);
        moved = true;
      }
    }
    if (!moved) break;
  }
  return r;
}

/// The ellipse to draw [box] (a bubble's, its text inside it) as: around
/// the box's corners, inside [balloon]'s outline, and covering no more of
/// [others] (the other bubbles and their lettering) than the box does.
/// Null without a balloon, or when no such ellipse fits: then the box is
/// drawn rounded.
@visibleForTesting
Rect? bubbleEllipse(Rect box, Rect? balloon, List<Rect> others) {
  if (balloon == null || box.isEmpty) return null;
  // Inside the balloon's outline, which its box goes around.
  final room = balloon.deflate(balloon.shortestSide * 0.04);
  final c = box.center;
  final capA = min(c.dx - room.left, room.right - c.dx);
  final capB = min(c.dy - room.top, room.bottom - c.dy);
  final w = box.width / 2, h = box.height / 2;
  // An ellipse through the box's corners: (w/a)² + (h/b)² = 1; at √2
  // each, its shape follows the box's.
  Rect? fit() {
    var a = min(w * sqrt2, capA);
    if (a > w + 0.5) {
      final b = h / sqrt(1 - (w / a) * (w / a));
      if (b <= capB) {
        return Rect.fromCenter(center: c, width: a * 2, height: b * 2);
      }
    }
    final b = min(h * sqrt2, capB);
    if (b > h + 0.5) {
      a = w / sqrt(1 - (h / b) * (h / b));
      if (a <= capA) {
        return Rect.fromCenter(center: c, width: a * 2, height: b * 2);
      }
    }
    return null;
  }

  final oval = fit();
  if (oval == null) return null;
  double cover(Rect a, Rect b) {
    final i = a.intersect(b);
    return i.width > 0 && i.height > 0 ? i.width * i.height : 0;
  }

  for (final o in others) {
    if (cover(oval, o) > cover(box, o) + 1) return null;
  }
  return oval;
}

/// A bubble (rounded, or an ellipse in a balloon) over the original
/// lettering with the translation in it, laid out by [layoutBubble]: black on white, or white on black over
/// a dark background ([dark]); with [background], in that colour, lettered
/// in black or white, whichever reads on it.
class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    required this.dark,
    required this.layout,
    required this.scaler,
    required this.fontFamily,
    this.background,
    this.oval = false,
  });

  /// Drawn as an ellipse around [layout]'s box, the text in that box.
  final bool oval;
  final String text;
  final bool dark;
  final Color? background;
  final BubbleLayout layout;
  final TextScaler scaler;
  final String fontFamily;

  @override
  Widget build(BuildContext context) {
    final fill =
        background ??
        (dark ? const Color(0xFF000000) : const Color(0xFFFFFFFF));
    final content = Padding(
      padding: EdgeInsets.all(layout.padding),
      child: Center(
        child: Text(
          text,
          textAlign: TextAlign.center,
          textScaler: scaler,
          overflow: TextOverflow.clip,
          style: bubbleTextStyle(
            layout.fontSize,
            fontFamily: fontFamily,
            color: bubbleInk(fill),
          ),
        ),
      ),
    );
    if (oval) {
      return DecoratedBox(
        decoration: ShapeDecoration(color: fill, shape: const OvalBorder()),
        child: OverflowBox(
          minWidth: layout.rect.width,
          maxWidth: layout.rect.width,
          minHeight: layout.rect.height,
          maxHeight: layout.rect.height,
          child: content,
        ),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fill,
        // Rounded, hugging the lettering it covers.
        borderRadius: BorderRadius.circular(layout.rect.shortestSide * 0.3),
      ),
      child: content,
    );
  }
}

/// Lettering that reads on [background]: black, or white on a dark one.
@visibleForTesting
Color bubbleInk(Color background) => background.computeLuminance() > 0.18
    ? const Color(0xFF000000)
    : const Color(0xFFFFFFFF);

/// Small round button on a translated page: shows the page as it is, or
/// its translation again. Half see-through, so it hides little of the art.
class _OriginalToggle extends StatelessWidget {
  const _OriginalToggle({
    required this.original,
    required this.onTap,
    required this.onLongPress,
  });

  final bool original;
  final VoidCallback onTap;

  /// Translates the page again.
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    return GestureDetector(
      onLongPress: onLongPress,
      child: Opacity(
        opacity: original ? 1 : 0.7,
        child: RoundIconButton(
          icon: original ? LucideIcons300.languages : LucideIcons300.image,
          semanticLabel: original
              ? AppText.t.showTranslation
              : AppText.t.showOriginal,
          size: 32,
          iconSize: 16,
          background: original ? c.ink : c.surfaceRaised,
          foreground: original ? c.onInk : c.ink,
          borderColor: original ? c.onInk : c.lineStrong,
          onTap: onTap,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({
    required this.failed,
    required this.error,
    required this.onRetry,
  });

  final bool failed;
  final String? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final pill = Container(
      padding: const EdgeInsets.symmetric(
        horizontal: DotSpace.s3,
        vertical: DotSpace.s2,
      ),
      decoration: BoxDecoration(
        color: c.surfaceRaised,
        borderRadius: BorderRadius.circular(DotRadius.pill),
        border: Border.all(color: c.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (failed)
            Icon(
              LucideIcons300.rotateCw,
              size: DotSize.iconSmall,
              color: c.accent,
            )
          else
            const DotLoader(dots: 3),
          const SizedBox(width: DotSpace.s2),
          Text(
            (failed ? AppText.t.translateFailed : AppText.t.translating)
                .toUpperCase(),
            style: DotlineText.label.copyWith(color: c.ink),
          ),
        ],
      ),
    );
    if (!failed) return pill;
    return Tooltip(
      message: error ?? '',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onRetry,
        onLongPress: error == null
            ? null
            : () => showSnackBar(context: context, message: error!),
        child: pill,
      ),
    );
  }
}
