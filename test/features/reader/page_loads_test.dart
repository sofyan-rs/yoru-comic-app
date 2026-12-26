import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:yoru/features/reader/presentation/page_loads.dart';

void main() {
  late List<int> started;
  late Map<int, Completer<void>> running;

  PageLoads loads({int pageCount = 100}) {
    started = [];
    running = {};
    final loads = PageLoads(
      pageCount: pageCount,
      fetch: (page) {
        started.add(page);
        return (running[page] = Completer<void>()).future;
      },
    );
    addTearDown(loads.stop);
    return loads;
  }

  Future<void> finish(int page) async {
    running.remove(page)!.complete();
    await pumpEventQueue();
  }

  test('loads from the page opened at, a few at a time', () async {
    final l = loads()..moveTo(0, now: true);
    expect(started, [0, 1, 2, 3, 4]);
    expect(l.isOpen(4), isTrue);
    expect(l.isOpen(5), isFalse);

    await finish(3);
    expect(started.last, 5);
  });

  test('a jump loads its page at once, not the ones skipped', () async {
    final l = loads()..moveTo(0, now: true);
    // Nothing has finished yet: all the usual downloads are taken.
    l.moveTo(60, now: true);
    expect(started.skip(5), [60, 61, 59]);
    expect(l.isOpen(60), isTrue);

    for (final page in [0, 1, 2, 3]) {
      await finish(page);
    }
    expect(started.skip(8), [62]);
    expect(l.isOpen(30), isFalse);
  });

  test('stops a little ahead of the reader and goes on as it reads', () async {
    final l = loads()..moveTo(0, now: true);
    while (running.isNotEmpty) {
      await finish(running.keys.first);
    }
    expect(started, [for (var i = 0; i <= PageLoads.ahead; i++) i]);

    l.moveTo(1);
    expect(started.last, PageLoads.ahead + 1);
  });

  testWidgets('pages flicked past are not loaded', (tester) async {
    final l = loads()..moveTo(0, now: true);
    for (var page = 10; page <= 40; page++) {
      l.moveTo(page);
      await tester.pump(const Duration(milliseconds: 20));
    }
    expect(started, hasLength(5));

    await tester.pump(PageLoads.settle);
    expect(started.skip(5), [40, 41, 39]);
  });

  test('a failed page does not hold up the others', () async {
    loads().moveTo(0, now: true);
    running.remove(0)!.completeError(Exception('503'));
    await pumpEventQueue();
    expect(started.last, 5);
  });

  test('the end of the chapter loads its last pages', () {
    loads(pageCount: 3).moveTo(3, now: true);
    expect(started, [2, 1, 0]);
  });

  test('stopped, it starts nothing more', () async {
    final l = loads()..moveTo(0, now: true);
    l.stop();
    await finish(0);
    l.moveTo(60, now: true);
    expect(started, hasLength(5));
  });
}
