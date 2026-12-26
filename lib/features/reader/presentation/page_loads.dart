import 'dart:async';

import 'package:flutter/foundation.dart';

/// Which pages of a chapter load, and in what order: the page being read
/// first, then the ones beside it, then those ahead. A jump (the page
/// meter, a long scroll) moves the order along with it, so the page landed
/// on does not wait for the ones skipped; those load once read near.
///
/// Notifies when a page opens ([isOpen]).
class PageLoads extends ChangeNotifier {
  PageLoads({required this.pageCount, required this.fetch});

  final int pageCount;

  /// Downloads a page. Its failure counts as done: the page shows its own
  /// retry.
  final Future<void> Function(int page) fetch;

  /// Pages kept loaded ahead of the one read, and behind it.
  static const ahead = 9;
  static const behind = 3;

  /// Downloads at a time. Started ones cannot be stopped, so few are, and
  /// the pages on screen ([_urgent]) may go over [parallel], up to
  /// [parallelUrgent]: a jump then starts at once. Both stay under the image
  /// cache's own limit (10), past which it queues in order of asking.
  static const parallel = 5;
  static const parallelUrgent = 8;

  /// The page read and one either side may all be on screen.
  static const _urgent = 3;

  /// How long the reader stays on a page not open yet before it loads:
  /// pages flicked past take no download from the one landed on.
  static const settle = Duration(milliseconds: 120);

  final _open = <int>{};
  var _allOpen = false;
  var _running = 0;
  var _page = 0;
  var _stopped = false;
  Timer? _settling;

  /// Whether [page] may show its image; until then it is a placeholder.
  bool isOpen(int page) => _allOpen || _open.contains(page);

  /// Opens every page without fetching any: they are on the device, or each
  /// loads as it comes on screen.
  void openAll() {
    _allOpen = true;
    notifyListeners();
  }

  /// The reader is on [page] (the page count is the chapter's end). [now]
  /// skips the wait of [settle], for a jump straight to it.
  void moveTo(int page, {bool now = false}) {
    if (_stopped || _allOpen) return;
    _page = page;
    _settling?.cancel();
    if (now || page >= pageCount || isOpen(page)) {
      _settling = null;
      _pump();
    } else {
      _settling = Timer(settle, () {
        _settling = null;
        _pump();
      });
    }
  }

  /// Starts no more downloads.
  void stop() {
    _stopped = true;
    _settling?.cancel();
  }

  /// Pages to load around [_page], most wanted first.
  Iterable<int> get _wanted => [
    _page,
    _page + 1,
    _page - 1,
    for (var i = 2; i <= ahead; i++) _page + i,
    for (var i = 2; i <= behind; i++) _page - i,
  ];

  void _pump() {
    if (_stopped || _settling != null) return;
    var opened = false;
    for (final (rank, page) in _wanted.indexed) {
      if (_running >= (rank < _urgent ? parallelUrgent : parallel)) break;
      if (page < 0 || page >= pageCount || !_open.add(page)) continue;
      opened = true;
      _running++;
      unawaited(_run(page));
    }
    if (opened) notifyListeners();
  }

  Future<void> _run(int page) async {
    try {
      await fetch(page);
    } catch (_) {
      // Shown on the page itself.
    }
    _running--;
    _pump();
  }
}
