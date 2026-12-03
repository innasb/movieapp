import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:talker_flutter/talker_flutter.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/tv_show.dart';
import '../../domain/usecases/get_trending_tv_shows.dart';
import '../../domain/usecases/get_top_rated_tv_shows.dart';
import '../../domain/usecases/get_tv_categories.dart';
import '../../domain/usecases/get_tv_shows_by_category.dart';
import '../../domain/usecases/search_tv_shows.dart';
import '../../core/utils/error_mapper.dart';
import 'tv_shows_state.dart';

class TvShowsCubit extends Cubit<TvShowsState> {
  final GetTrendingTvShows getTrendingTvShows;
  final GetTopRatedTvShows getTopRatedTvShows;
  final GetTvCategories getTvCategories;
  final GetTvShowsByCategory getTvShowsByCategory;
  final SearchTvShows searchTvShows;
  final Talker talker;

  Timer? _debounce;
  final Map<int, ({List<TvShow> shows, int currentPage, int totalPages})>
      _categoryCache = {};

  TvShowsCubit({
    required this.getTrendingTvShows,
    required this.getTopRatedTvShows,
    required this.getTvCategories,
    required this.getTvShowsByCategory,
    required this.searchTvShows,
    required this.talker,
  }) : super(TvShowsInitial());

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }

  Future<void> loadTvShowsData() async {
    emit(TvShowsLoading());
    _categoryCache.clear();
    try {
      final trendingResult = await getTrendingTvShows.call();
      final topRatedResult = await getTopRatedTvShows.call();
      final categories = await getTvCategories.execute();

      final allCategories = [
        const Category(id: 0, name: 'All TV Shows'),
        ...categories,
      ];

      _categoryCache[0] = (
        shows: trendingResult,
        currentPage: 1,
        totalPages: 1000,
      );

      emit(
        TvShowsLoaded(
          trendingTvShows: trendingResult,
          topRatedTvShows: topRatedResult,
          shows: trendingResult,
          categories: allCategories,
          selectedCategoryId: 0,
          currentPage: 1,
          totalPages: 1000,
        ),
      );
    } catch (e, st) {
      talker.handle(e, st, 'Failed to load tv shows data');
      emit(TvShowsError(ErrorMapper.toUserMessage(e)));
    }
  }

  Future<void> loadTvShowsByCategory(int categoryId) async {
    final currentState = state;
    if (currentState is! TvShowsLoaded) return;

    final cached = _categoryCache[categoryId];
    if (cached != null) {
      emit(
        currentState.copyWith(
          shows: cached.shows,
          selectedCategoryId: categoryId,
          currentPage: cached.currentPage,
          totalPages: cached.totalPages,
          searchQuery: '',
          isSearchMode: false,
        ),
      );
      return;
    }

    emit(
      currentState.copyWith(
        selectedCategoryId: categoryId,
        isCategoryLoading: true,
        searchQuery: '',
        isSearchMode: false,
      ),
    );

    try {
      if (categoryId == 0) {
        final result = await getTrendingTvShows.call();
        _categoryCache[0] = (
          shows: result,
          currentPage: 1,
          totalPages: 1000,
        );
        emit(
          currentState.copyWith(
            shows: result,
            selectedCategoryId: 0,
            currentPage: 1,
            totalPages: 1000,
            isCategoryLoading: false,
            searchQuery: '',
            isSearchMode: false,
          ),
        );
      } else {
        final result = await getTvShowsByCategory.execute(categoryId);
        _categoryCache[categoryId] = (
          shows: result.shows,
          currentPage: 1,
          totalPages: result.totalPages,
        );
        emit(
          currentState.copyWith(
            shows: result.shows,
            selectedCategoryId: categoryId,
            currentPage: 1,
            totalPages: result.totalPages,
            isCategoryLoading: false,
            searchQuery: '',
            isSearchMode: false,
          ),
        );
      }
    } catch (e, st) {
      talker.handle(e, st, 'Failed to load tv shows for category $categoryId');
      emit(currentState.copyWith(isCategoryLoading: false));
    }
  }

  void onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      clearSearch();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _performSearch(query.trim());
    });
  }

  Future<void> _performSearch(String query) async {
    final currentState = state;
    if (currentState is! TvShowsLoaded) return;

    emit(TvShowsLoading());
    try {
      final result = await searchTvShows.call(query);
      emit(
        TvShowsLoaded(
          trendingTvShows: currentState.trendingTvShows,
          topRatedTvShows: currentState.topRatedTvShows,
          shows: result,
          categories: currentState.categories,
          selectedCategoryId: currentState.selectedCategoryId,
          currentPage: 1,
          totalPages: 1000,
          searchQuery: query,
          isSearchMode: true,
        ),
      );
    } catch (e, st) {
      talker.handle(e, st, 'Failed to search tv shows');
      emit(TvShowsError(ErrorMapper.toUserMessage(e)));
    }
  }

  void clearSearch() {
    _debounce?.cancel();
    final currentState = state;
    if (currentState is TvShowsLoaded) {
      loadTvShowsData();
    }
  }

  Future<void> loadMoreTvShows() async {
    final currentState = state;
    if (currentState is! TvShowsLoaded) return;
    if (currentState.isLoadingMore || !currentState.hasMore) return;
    if (!currentState.isSearchMode && currentState.selectedCategoryId == 0) {
      return;
    }

    final nextPage = currentState.currentPage + 1;
    emit(currentState.copyWith(isLoadingMore: true));

    try {
      if (currentState.isSearchMode) {
        final result = await searchTvShows.call(
          currentState.searchQuery,
          page: nextPage,
        );
        emit(
          currentState.copyWith(
            shows: [...currentState.shows, ...result],
            currentPage: nextPage,
            totalPages: 1000,
            isLoadingMore: false,
          ),
        );
      } else {
        final result = await getTvShowsByCategory.execute(
          currentState.selectedCategoryId,
          page: nextPage,
        );
        final updatedShows = [...currentState.shows, ...result.shows];
        _categoryCache[currentState.selectedCategoryId] = (
          shows: updatedShows,
          currentPage: nextPage,
          totalPages: result.totalPages,
        );
        emit(
          currentState.copyWith(
            shows: updatedShows,
            currentPage: nextPage,
            totalPages: result.totalPages,
            isLoadingMore: false,
          ),
        );
      }
    } catch (e, st) {
      talker.handle(e, st, 'Failed to load more tv shows');
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }
}
