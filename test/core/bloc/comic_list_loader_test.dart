import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';
import 'package:yoru/core/domain/entities/comic.dart';
import 'package:yoru/core/error/failures.dart';
import 'package:yoru/core/presentation/bloc/comic_list_state.dart';

Comic _comic(String slug) => Comic(
  title: slug,
  coverImg: '',
  slug: slug,
  type: '',
  completed: false,
  rating: '',
  latestChapter: '',
);

List<Comic> _page(int n) => [for (var i = 0; i < 3; i++) _comic('p$n-$i')];

/// Asks for page [page]; page 1 loads the list from the top.
final class _Page {
  const _Page(this.page);
  final int page;
}

/// Serves [pages] by number; a page it lacks is empty.
class _Loader extends Bloc<_Page, ComicListState>
    with ComicListLoader<_Page> {
  _Loader(this.pages) : super(const ComicListState.initial()) {
    on<_Page>((event, emit) {
      ComicPage fetch() async => pages[event.page] ?? right(const []);
      return event.page == 1
          ? loadFirstPage(emit, fetch)
          : loadNextPage(emit, fetch);
    });
  }

  final Map<int, Either<Failure, List<Comic>>> pages;

  /// Loads pages 1 to [last] in turn and returns the state after them.
  Future<ComicListLoaded> loadUpTo(int last) async {
    for (var n = 1; n <= last; n++) {
      add(_Page(n));
      await stream.firstWhere((s) => s is ComicListLoaded && !s.isLoadMore);
    }
    return state as ComicListLoaded;
  }
}

void main() {
  test('loads past page 10', () async {
    final loader = _Loader({for (var n = 1; n <= 15; n++) n: right(_page(n))});
    final state = await loader.loadUpTo(15);
    expect(state.comics, hasLength(45));
    expect(state.hasReachedEnd, isFalse);
  });

  test('an empty page ends the list', () async {
    final state = await _Loader({1: right(_page(1))}).loadUpTo(2);
    expect(state.comics, hasLength(3));
    expect(state.hasReachedEnd, isTrue);
  });

  test('a page of repeats ends the list', () async {
    final loader = _Loader({1: right(_page(1)), 2: right(_page(1))});
    expect((await loader.loadUpTo(2)).hasReachedEnd, isTrue);
  });

  test('a failing next page keeps the comics loaded', () async {
    final loader = _Loader({
      1: right(_page(1)),
      2: left(const ServerFailure('404')),
    });
    final state = await loader.loadUpTo(2);
    expect(state.comics, hasLength(3));
    expect(state.hasReachedEnd, isTrue);
  });
}
