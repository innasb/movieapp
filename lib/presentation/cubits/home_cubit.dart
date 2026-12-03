import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:talker_flutter/talker_flutter.dart';
import '../../domain/usecases/get_recent_movies.dart';
import '../../domain/usecases/get_trending_movies.dart';
import '../../domain/usecases/get_top_rated_movies.dart';
import '../../domain/usecases/get_popular_movies.dart';
import '../../domain/usecases/get_upcoming_movies.dart';
import '../../domain/usecases/get_categories.dart';
import '../../domain/usecases/get_movies_by_category.dart';
import '../../domain/usecases/search_movies.dart';
import '../../domain/entities/category.dart';
import '../../domain/entities/movie.dart';
import '../../core/utils/error_mapper.dart';
import 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  final GetRecentMovies getRecentMovies;
  final GetTrendingMovies getTrendingMovies;
  final GetTopRatedMovies getTopRatedMovies;
  final GetPopularMovies getPopularMovies;
  final GetUpcomingMovies getUpcomingMovies;
  final GetCategories getCategories;
  final GetMoviesByCategory getMoviesByCategory;
  final SearchMovies searchMovies;
  final Talker talker;

  Timer? _debounce;
  final Map<int, ({List<Movie> movies, int currentPage, int totalPages})>
      _categoryCache = {};

  HomeCubit({
    required this.getRecentMovies,
    required this.getTrendingMovies,
    required this.getTopRatedMovies,
    required this.getPopularMovies,
    required this.getUpcomingMovies,
    required this.getCategories,
    required this.getMoviesByCategory,
    required this.searchMovies,
    required this.talker,
  }) : super(HomeInitial());

  @override
  Future<void> close() {
    _debounce?.cancel();
    return super.close();
  }

  Future<void> loadHomeData() async {
    emit(HomeLoading());
    _categoryCache.clear();
    try {
      final results = await Future.wait([
        getRecentMovies.execute(),
        getTrendingMovies.execute(),
        getTopRatedMovies.execute(),
        getCategories.execute(),
      ]);

      final recentResult = results[0] as dynamic;
      final trendingResult = results[1] as dynamic;
      final topRatedResult = results[2] as dynamic;
      final categories = results[3] as List<Category>;

      // Add 'All' category at index 0
      final allCategory = [
        const Category(id: 0, name: 'All Movies'),
        ...categories,
      ];

      _categoryCache[0] = (
        movies: recentResult.movies,
        currentPage: 1,
        totalPages: recentResult.totalPages,
      );

      emit(
        HomeLoaded(
          recentMovies: recentResult.movies,
          trendingMovies: trendingResult.movies,
          topRatedMovies: topRatedResult.movies,
          movies: recentResult.movies,
          categories: allCategory,
          selectedCategoryId: 0,
          currentPage: 1,
          totalPages: recentResult.totalPages,
        ),
      );
    } catch (e, st) {
      talker.handle(e, st, 'Failed to load home data');
      emit(HomeError(ErrorMapper.toUserMessage(e)));
    }
  }

  Future<void> loadMoviesByCategory(int categoryId) async {
    final currentState = state;
    if (currentState is! HomeLoaded) return;

    final cached = _categoryCache[categoryId];
    if (cached != null) {
      emit(
        currentState.copyWith(
          movies: cached.movies,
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
      final result = categoryId == 0
          ? await getRecentMovies.execute()
          : await getMoviesByCategory.execute(categoryId);

      _categoryCache[categoryId] = (
        movies: result.movies,
        currentPage: 1,
        totalPages: result.totalPages,
      );

      emit(
        currentState.copyWith(
          movies: result.movies,
          selectedCategoryId: categoryId,
          currentPage: 1,
          totalPages: result.totalPages,
          isCategoryLoading: false,
          searchQuery: '',
          isSearchMode: false,
        ),
      );
    } catch (e, st) {
      talker.handle(e, st, 'Failed to load movies for category $categoryId');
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
    if (currentState is! HomeLoaded) return;

    emit(HomeLoading());
    try {
      final result = await searchMovies.execute(query);
      emit(
        HomeLoaded(
          recentMovies: currentState.recentMovies,
          trendingMovies: currentState.trendingMovies,
          topRatedMovies: currentState.topRatedMovies,
          popularMovies: currentState.popularMovies,
          upcomingMovies: currentState.upcomingMovies,
          movies: result.movies,
          categories: currentState.categories,
          selectedCategoryId: currentState.selectedCategoryId,
          currentPage: 1,
          totalPages: result.totalPages,
          searchQuery: query,
          isSearchMode: true,
        ),
      );
    } catch (e, st) {
      talker.handle(e, st, 'Failed to search movies');
      emit(HomeError(ErrorMapper.toUserMessage(e)));
    }
  }

  void clearSearch() {
    _debounce?.cancel();
    final currentState = state;
    if (currentState is HomeLoaded) {
      // Reload current category
      loadMoviesByCategory(currentState.selectedCategoryId);
    }
  }

  Future<void> loadMoreMovies() async {
    final currentState = state;
    if (currentState is! HomeLoaded) return;
    if (currentState.isLoadingMore || !currentState.hasMore) return;

    final nextPage = currentState.currentPage + 1;

    emit(currentState.copyWith(isLoadingMore: true));

    try {
      final result = currentState.isSearchMode
          ? await searchMovies.execute(currentState.searchQuery, page: nextPage)
          : currentState.selectedCategoryId == 0
          ? await getRecentMovies.execute(page: nextPage)
          : await getMoviesByCategory.execute(
              currentState.selectedCategoryId,
              page: nextPage,
            );

      final updatedMovies = [...currentState.movies, ...result.movies];
      if (!currentState.isSearchMode) {
        _categoryCache[currentState.selectedCategoryId] = (
          movies: updatedMovies,
          currentPage: nextPage,
          totalPages: result.totalPages,
        );
      }

      emit(
        currentState.copyWith(
          movies: updatedMovies,
          currentPage: nextPage,
          totalPages: result.totalPages,
          isLoadingMore: false,
        ),
      );
    } catch (e, st) {
      talker.handle(e, st, 'Failed to load more movies');
      emit(currentState.copyWith(isLoadingMore: false));
    }
  }
}
