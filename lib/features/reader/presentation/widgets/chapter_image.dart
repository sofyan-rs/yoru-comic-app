import 'package:yoru/core/constants/texts.dart';
import 'package:yoru/core/presentation/widgets/dotline/dotline.dart';
import 'package:yoru/core/theme/dotline_colors.dart';
import 'package:yoru/core/theme/dotline_text.dart';
import 'package:yoru/core/theme/dotline_tokens.dart';
import 'package:yoru/core/utils/image_support.dart';
import 'package:yoru/core/utils/utils.dart';
import 'package:yoru/features/settings/domain/entities/app_settings.dart';
import 'package:yoru/features/translate/domain/entities/translator_config.dart';
import 'package:yoru/features/translate/presentation/reader_translation.dart';
import 'package:yoru/features/translate/presentation/widgets/translated_page.dart';

import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_cache_manager/flutter_cache_manager.dart';
import 'package:lucide_icons_flutter/lucide_icons_300.dart';
import 'package:yoru/core/network/image_cache.dart';

/// One chapter page. Long press (or right click) to save it.
///
/// The reader loads pages in batches; until [load] is true only the dotted
/// placeholder with the page number shows. A page from the network that
/// fails shows a retry in its place; tapping it loads that page again.
class ChapterImg extends StatefulWidget {
  const ChapterImg({
    super.key,
    required this.chapterImage,
    this.isFile = false,
    required this.page,
    this.load = true,
    this.fit = PageFit.width,
    this.fitHeight,
    this.maxWidth = DotSize.readerMaxWidth,
    this.alignment = Alignment.center,
    this.headers = const {},
    this.onOpenWeb,
    this.translator,
    this.previousPage,
    this.joinPrevious = false,
    this.pageGap = 0,
    this.plainPlaceholder = false,
    @visibleForTesting this.cacheManager,
  });

  /// Loading shows only the page number and progress, without the dots: in
  /// the paged reader they would fill the screen while a page decodes.
  final bool plainPlaceholder;

  /// Translates the page once shown and lays the text over it; null for
  /// none (translation off in the reader's menu).
  final TranslatorConfig? translator;

  /// The page before (URL or file path): its translation is the context.
  final String? previousPage;

  /// Shown right under [previousPage] (the vertical reader): a balloon cut
  /// by the seam between them is translated whole, by this page.
  final bool joinPrevious;

  /// Space above this page, between it and [previousPage].
  final double pageGap;

  /// Opens the chapter on its site; offered on a page in a format this
  /// device cannot show (AVIF before Android 12, on the desktops).
  final VoidCallback? onOpenWeb;

  /// Defaults to [comicImageCache].
  final BaseCacheManager? cacheManager;

  /// Sent with the image request, from [ChapterContent.imageHeaders].
  final Map<String, String> headers;

  /// URL, or a file path when [isFile].
  final String chapterImage;

  /// A page of a downloaded chapter.
  final bool isFile;

  /// 1-based page number, shown while loading.
  final int page;

  /// False keeps the placeholder until the reader reaches this page's batch.
  final bool load;
  final PageFit fit;

  /// Height used with [PageFit.height] in the vertical reader.
  final double? fitHeight;

  /// Widest the page is shown fitted to width (the reader width setting),
  /// so it decodes sharp enough for it.
  final double maxWidth;

  /// Where the image sits in a box wider than it, e.g. against the spine
  /// in a two-page spread.
  final Alignment alignment;

  @override
  State<ChapterImg> createState() => _ChapterImgState();
}

class _ChapterImgState extends State<ChapterImg> {
  /// Bumped by [_retry]: a new key makes the image resolve again.
  int _attempt = 0;

  BaseCacheManager get _cache => widget.cacheManager ?? comicImageCache;

  /// Set when the page failed because it is an AVIF this device cannot
  /// decode: a retry would fail the same way.
  bool _avifUnsupported = false;

  /// The attempt whose failure [_checkFormat] looked at.
  int? _checked;

  /// After a failure: whether the page is an AVIF this device cannot show.
  Future<void> _checkFormat() async {
    if (_checked == _attempt) return;
    _checked = _attempt;
    if (await avifSupported()) return;
    try {
      final file = widget.isFile
          ? File(widget.chapterImage)
          : (await _cache.getFileFromCache(widget.chapterImage))?.file;
      if (file == null) return;
      final head = await file
          .openRead(0, 12)
          .fold<List<int>>([], (all, chunk) => all..addAll(chunk));
      if (isAvif(Uint8List.fromList(head)) && mounted) {
        setState(() => _avifUnsupported = true);
      }
    } catch (_) {
      // Not stored: a download that failed, not a format.
    }
  }

  /// Drops the failed page from the memory cache (which keeps the failed
  /// stream under the same key, resized as in [build]) and from the disk
  /// cache, then rebuilds the image so it is requested again.
  Future<void> _retry(int? cacheWidth, int? cacheHeight) async {
    final url = widget.chapterImage;
    await ResizeImage.resizeIfNeeded(
      cacheWidth,
      cacheHeight,
      CachedNetworkImageProvider(url, cacheKey: url, cacheManager: _cache),
    ).evict();
    try {
      await _cache.removeFile(url);
    } catch (_) {
      // Nothing stored for it.
    }
    if (mounted) setState(() => _attempt++);
  }

  /// The page's bytes: the file, or the copy the image cache keeps.
  Future<Uint8List> _readImage() async {
    if (widget.isFile) return File(widget.chapterImage).readAsBytes();
    final cached = await _cache.getFileFromCache(widget.chapterImage);
    final file =
        cached?.file ??
        await _cache.getSingleFile(
          widget.chapterImage,
          key: widget.chapterImage,
          headers: widget.headers,
        );
    return file.readAsBytes();
  }

  /// [image] (the laid-out page) with its translation over it.
  Widget _translated(Widget image, BoxFit fit) => widget.translator == null
      ? image
      : TranslatedPage(
          pageId: widget.chapterImage,
          readImage: _readImage,
          config: widget.translator,
          previousPageId: widget.previousPage,
          readPrevious: switch (widget.previousPage) {
            final previous? when widget.joinPrevious => () => readPage(
              previous,
              isFile: widget.isFile,
              headers: widget.headers,
            ),
            _ => null,
          },
          seamGap: widget.pageGap,
          fit: fit,
          alignment: widget.alignment,
          child: image,
        );

  void _showSaveSheet(BuildContext context) {
    showDotSheet<void>(
      context: context,
      builder: (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ActionSheetHeader(
            icon: LucideIcons300.image,
            title: AppText.t.saveImg,
            subtitle: '${AppText.t.pageShort} ${widget.page}',
          ),
          const SizedBox(height: DotSpace.s5),
          DotButton(
            label: AppText.t.saveImg,
            leading: LucideIcons300.download,
            onTap: () {
              Navigator.of(sheetContext).pop();
              saveImg(
                context: context,
                img: widget.chapterImage,
                headers: widget.headers,
                cache: _cache,
              );
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Dotline.of(context);
    final label = Text(
      '${AppText.t.pageShort} ${widget.page}'.toUpperCase(),
      style: DotlineText.data.copyWith(color: c.inkFaint),
    );

    // [progress] is null while queued, then 0..1 once downloading (or -1 when
    // the server sends no content length).
    Widget placeholder({double? progress}) => SizedBox(
      height: widget.fitHeight ?? 480,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (!widget.plainPlaceholder) const _PageDots(),
          Center(
            child: progress == null
                ? label
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      label,
                      const SizedBox(height: DotSpace.s3),
                      const DotLoader(),
                      if (progress >= 0) ...[
                        const SizedBox(height: DotSpace.s2),
                        Text(
                          '${(progress * 100).round()}%',
                          style: DotlineText.data.copyWith(color: c.inkFaint),
                        ),
                      ],
                    ],
                  ),
          ),
        ],
      ),
    );

    // Fitted to width, a page shown once keeps its height for good: its
    // image can leave the memory cache, and while it decodes again a 480
    // placeholder would make everything below (or above, scrolling up) jump.
    final byWidth = widget.fit == PageFit.width;
    Widget sized(Widget child) => LayoutBuilder(
      builder: (_, constraints) {
        final aspect = byWidth ? _pageAspects[widget.chapterImage] : null;
        return SizedBox(
          height: aspect == null || !constraints.hasBoundedWidth
              ? null
              : constraints.maxWidth * aspect,
          child: child,
        );
      },
    );

    if (!widget.load) return sized(placeholder());

    // Decode at screen size instead of the source size; webtoon pages can be
    // thousands of pixels tall and take tens of MB each at full resolution.
    final (cacheWidth, cacheHeight) = _decodeSize(
      context,
      fit: widget.fit,
      fitHeight: widget.fitHeight,
      maxWidth: widget.maxWidth,
    );
    final boxFit = widget.fit == PageFit.height
        ? BoxFit.contain
        : BoxFit.fitWidth;
    // Same height as [placeholder], so the list does not jump when a page
    // fails or is retried.
    Widget error() => SizedBox(
      height: widget.fitHeight ?? 480,
      child: Center(
        child: Icon(LucideIcons300.image, color: c.inkFaint, size: 32),
      ),
    );

    // A page this device cannot decode: retrying would not help.
    Widget unsupported() => SizedBox(
      height: widget.fitHeight ?? 480,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const _PageDots(),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: DotSpace.s5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  label,
                  const SizedBox(height: DotSpace.s3),
                  Icon(LucideIcons300.imageOff, color: c.inkFaint, size: 32),
                  const SizedBox(height: DotSpace.s2),
                  Text(
                    AppText.t.avifNotSupported,
                    textAlign: TextAlign.center,
                    style: DotlineText.data.copyWith(color: c.inkFaint),
                  ),
                  if (widget.onOpenWeb case final open?) ...[
                    const SizedBox(height: DotSpace.s4),
                    DotButton.outline(
                      label: AppText.t.openInBrowser,
                      leading: LucideIcons300.globe,
                      size: DotButtonSize.medium,
                      expand: false,
                      onTap: open,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );

    // A failed network page: tap anywhere on it (or the button) to retry.
    Widget retry() => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _retry(cacheWidth, cacheHeight),
      child: SizedBox(
        height: widget.fitHeight ?? 480,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const _PageDots(),
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  label,
                  const SizedBox(height: DotSpace.s3),
                  Icon(LucideIcons300.imageOff, color: c.inkFaint, size: 32),
                  const SizedBox(height: DotSpace.s2),
                  Text(
                    AppText.t.pageNotLoaded,
                    style: DotlineText.data.copyWith(color: c.inkFaint),
                  ),
                  const SizedBox(height: DotSpace.s4),
                  DotButton.outline(
                    label: AppText.t.retry,
                    leading: LucideIcons300.rotateCw,
                    size: DotButtonSize.medium,
                    expand: false,
                    onTap: () => _retry(cacheWidth, cacheHeight),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    void measured(Size size) {
      if (byWidth) rememberPageAspect(widget.chapterImage, size);
    }

    final Widget image = widget.isFile
        ? Image.file(
            File(widget.chapterImage),
            width: double.infinity,
            height: widget.fitHeight,
            cacheWidth: cacheWidth,
            cacheHeight: cacheHeight,
            fit: boxFit,
            alignment: widget.alignment,
            frameBuilder: (_, child, frame, sync) => frame == null && !sync
                ? placeholder()
                : _translated(
                    _ReportSize(onSize: measured, child: child),
                    boxFit,
                  ),
            errorBuilder: (_, _, _) {
              unawaited(_checkFormat());
              return _avifUnsupported ? unsupported() : error();
            },
          )
        : CachedNetworkImage(
            key: ValueKey(_attempt),
            cacheManager: _cache,
            cacheKey: widget.chapterImage,
            imageUrl: widget.chapterImage,
            httpHeaders: widget.headers,
            width: double.infinity,
            height: widget.fitHeight,
            memCacheWidth: cacheWidth,
            memCacheHeight: cacheHeight,
            fit: boxFit,
            alignment: widget.alignment,
            imageBuilder: (_, provider) => _translated(
              _ReportSize(
                onSize: measured,
                child: Image(
                  image: provider,
                  width: double.infinity,
                  height: widget.fitHeight,
                  fit: boxFit,
                  alignment: widget.alignment,
                ),
              ),
              boxFit,
            ),
            fadeInDuration: DotMotion.press,
            progressIndicatorBuilder: (_, _, p) =>
                placeholder(progress: p.progress ?? -1),
            errorWidget: (_, _, _) {
              unawaited(_checkFormat());
              return _avifUnsupported ? unsupported() : retry();
            },
          );

    return GestureDetector(
      onLongPress: () => _showSaveSheet(context),
      onSecondaryTap: () => _showSaveSheet(context),
      child: sized(image),
    );
  }
}

/// The dot grid of a page not shown yet, straight on the reader's
/// background rather than in a raised box.
class _PageDots extends StatelessWidget {
  const _PageDots();

  @override
  Widget build(BuildContext context) =>
      const DotGridPlaceholder(background: Colors.transparent);
}

/// The size a page is decoded at (width, height; null leaves that side to
/// the image's shape), as [ChapterImg] does.
(int?, int?) _decodeSize(
  BuildContext context, {
  required PageFit fit,
  required double? fitHeight,
  required double maxWidth,
}) {
  final dpr = MediaQuery.devicePixelRatioOf(context);
  final pageWidth = min(MediaQuery.sizeOf(context).width, maxWidth);
  return (
    fit == PageFit.width ? (pageWidth * dpr).round() : null,
    fit == PageFit.height && fitHeight != null
        ? (fitHeight * dpr).round()
        : null,
  );
}

/// Decodes a page into the memory cache under the same key [ChapterImg]
/// uses for it, so it shows at once when turned to instead of decoding
/// (behind its placeholder) as the page slides in. Failures are ignored:
/// the page shows its own error when reached.
Future<void> precachePage(
  BuildContext context, {
  required String image,
  required bool isFile,
  Map<String, String> headers = const {},
  required PageFit fit,
  double? fitHeight,
  required double maxWidth,
  @visibleForTesting BaseCacheManager? cacheManager,
}) {
  final (cacheWidth, cacheHeight) = _decodeSize(
    context,
    fit: fit,
    fitHeight: fitHeight,
    maxWidth: maxWidth,
  );
  final ImageProvider provider = isFile
      ? FileImage(File(image))
      : CachedNetworkImageProvider(
          image,
          cacheKey: image,
          headers: headers,
          cacheManager: cacheManager ?? comicImageCache,
        );
  return precacheImage(
    ResizeImage.resizeIfNeeded(cacheWidth, cacheHeight, provider),
    context,
    onError: (_, _) {},
  );
}

/// Height over width of pages seen this session, by URL or file path, so a
/// page keeps its height while its image decodes again (see
/// [ChapterImg]). The oldest go first past [_maxPageAspects].
final _pageAspects = <String, double>{};
const _maxPageAspects = 4000;

@visibleForTesting
double? pageAspectOf(String image) => _pageAspects[image];

/// Records the shape of [image] from the [size] it was laid out at.
@visibleForTesting
void rememberPageAspect(String image, Size size) {
  if (size.width <= 0 || size.height <= 0) return;
  _pageAspects.remove(image);
  _pageAspects[image] = size.height / size.width;
  if (_pageAspects.length > _maxPageAspects) {
    _pageAspects.remove(_pageAspects.keys.first);
  }
}

/// Reports the size [child] was laid out at.
class _ReportSize extends SingleChildRenderObjectWidget {
  const _ReportSize({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderReportSize(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderReportSize renderObject,
  ) => renderObject.onSize = onSize;
}

class _RenderReportSize extends RenderProxyBox {
  _RenderReportSize(this.onSize);

  ValueChanged<Size> onSize;

  @override
  void performLayout() {
    super.performLayout();
    onSize(size);
  }
}
