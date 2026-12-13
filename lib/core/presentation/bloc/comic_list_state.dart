import 'package:yoru/core/domain/entities/comic.dart';
import 'package:yoru/core/error/failures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fpdart/fpdart.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'comic_list_state.freezed.dart';

/// State shared by the paginated comic lists (latest, search, explore).
@freezed
sealed class ComicListState with _$ComicListState {
  const factory ComicListState.initial() = ComicListInitial;
  const factory ComicListState.loading() = ComicListLoading;
  const factory ComicListState.loaded({
    required List<Comic> comics,
    @Default(false) bool isLoadMore,

    /// The source has no more pages: the last one brought nothing new, or
    /// failed.
    @Default(false) bool hasReachedEnd,
  }) = ComicListLoaded;
  const factory ComicListState.error({required String message}) =
      ComicListError;
  const factory ComicListState.noInternet() = ComicListNoInternet;
}

typedef ComicPage = Future<Either<Failure, List<Comic>>>;
typedef ComicPageFetcher = ComicPage Function();

/// First-page and next-page loading for blocs that emit [ComicListState].
mixin ComicListLoader<E> on Bloc<E, ComicListState> {
  Future<void> loadFirstPage(
    Emitter<ComicListState> emit,
    ComicPageFetcher fetch,
  ) async {
    emit(const ComicListState.loading());
    final result = await fetch();
    emit(result.fold(_failureState, (c) => ComicListState.loaded(comics: c)));
  }

  /// Appends the next page; ignored until a first page has loaded, while
  /// another page is loading, or once the end was reached.
  ///
  /// A page with nothing new, or one that fails, ends the list and keeps the
  /// comics already loaded; pull to refresh starts again.
  ///
  /// Comics already in the list are skipped: the source orders by last
  /// update, so a comic updated between two page loads shifts onto the next
  /// page and would show twice.
  Future<void> loadNextPage(
    Emitter<ComicListState> emit,
    ComicPageFetcher fetch,
  ) async {
    final current = state;
    if (current is! ComicListLoaded ||
        current.isLoadMore ||
        current.hasReachedEnd) {
      return;
    }

    emit(current.copyWith(isLoadMore: true));
    final result = await fetch();
    emit(
      result.fold(
        (_) => current.copyWith(isLoadMore: false, hasReachedEnd: true),
        (c) {
          final seen = current.comics.map((comic) => comic.slug).toSet();
          final fresh = c.where((comic) => seen.add(comic.slug)).toList();
          return ComicListState.loaded(
            comics: [...current.comics, ...fresh],
            hasReachedEnd: fresh.isEmpty,
          );
        },
      ),
    );
  }

  ComicListState _failureState(Failure failure) => switch (failure) {
    NetworkFailure() => const ComicListState.noInternet(),
    _ => ComicListState.error(message: failure.message),
  };
}
