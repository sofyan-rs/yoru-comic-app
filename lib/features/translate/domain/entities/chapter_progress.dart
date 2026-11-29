/// How far translating a whole chapter has got.
class ChapterProgress {
  const ChapterProgress({
    required this.total,
    this.done = 0,
    this.failed = 0,
    this.finished = false,
    this.cancelled = false,
    this.error,
  });

  /// Pages of the chapter.
  final int total;

  /// Pages translated (stored ones included).
  final int done;

  /// Pages that could not be translated.
  final int failed;

  /// Nothing is left to do: every page is done or failed, or it was
  /// [cancelled].
  final bool finished;

  final bool cancelled;

  /// Why the last page that failed did.
  final String? error;

  ChapterProgress copyWith({
    int? done,
    int? failed,
    bool? finished,
    bool? cancelled,
    String? error,
  }) => ChapterProgress(
    total: total,
    done: done ?? this.done,
    failed: failed ?? this.failed,
    finished: finished ?? this.finished,
    cancelled: cancelled ?? this.cancelled,
    error: error ?? this.error,
  );

  @override
  bool operator ==(Object other) =>
      other is ChapterProgress &&
      other.total == total &&
      other.done == done &&
      other.failed == failed &&
      other.finished == finished &&
      other.cancelled == cancelled &&
      other.error == error;

  @override
  int get hashCode => Object.hash(total, done, failed, finished, cancelled);

  @override
  String toString() =>
      'ChapterProgress($done/$total, failed $failed'
      '${finished ? ', finished' : ''}${cancelled ? ', cancelled' : ''})';
}

/// A chapter being translated (`TranslationRepository.translateChapter`).
abstract interface class ChapterRun {
  /// The chapter's pages (ids) in reading order.
  List<String> get pages;

  ChapterProgress get progress;

  /// [progress] each time it changes; closes when the run ends.
  Stream<ChapterProgress> get changes;

  /// Translates from [page] (an index into [pages]) on next: the reader
  /// went there.
  void focus(int page);

  /// Stops: pages not started are left untranslated (their waiters get a
  /// `CancelledFailure`); requests already sent still finish and are
  /// stored.
  void cancel();
}
