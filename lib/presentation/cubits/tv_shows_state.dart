import 'package:equatable/equatable.dart';
import '../../domain/entities/tv_show.dart';
import '../../domain/entities/category.dart';

abstract class TvShowsState extends Equatable {
  const TvShowsState();

  @override
  List<Object> get props => [];
}

class TvShowsInitial extends TvShowsState {}

class TvShowsLoading extends TvShowsState {}

class TvShowsLoaded extends TvShowsState {
  final List<TvShow> trendingTvShows;
  final List<TvShow> topRatedTvShows;
  final List<TvShow> shows; // Category or Search results
  final List<Category> categories;
  final int selectedCategoryId; // 0 means all TV shows
  final int currentPage;
  final int totalPages;
  final bool isLoadingMore;
  final bool isCategoryLoading;
  final String searchQuery;
  final bool isSearchMode;

  const TvShowsLoaded({
    required this.trendingTvShows,
    required this.topRatedTvShows,
    required this.shows,
    this.categories = const [],
    this.selectedCategoryId = 0,
    this.currentPage = 1,
    this.totalPages = 1,
    this.isLoadingMore = false,
    this.isCategoryLoading = false,
    this.searchQuery = '',
    this.isSearchMode = false,
  });

  bool get hasMore => currentPage < totalPages;

  TvShowsLoaded copyWith({
    List<TvShow>? trendingTvShows,
    List<TvShow>? topRatedTvShows,
    List<TvShow>? shows,
    List<Category>? categories,
    int? selectedCategoryId,
    int? currentPage,
    int? totalPages,
    bool? isLoadingMore,
    bool? isCategoryLoading,
    String? searchQuery,
    bool? isSearchMode,
  }) {
    return TvShowsLoaded(
      trendingTvShows: trendingTvShows ?? this.trendingTvShows,
      topRatedTvShows: topRatedTvShows ?? this.topRatedTvShows,
      shows: shows ?? this.shows,
      categories: categories ?? this.categories,
      selectedCategoryId: selectedCategoryId ?? this.selectedCategoryId,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      isCategoryLoading: isCategoryLoading ?? this.isCategoryLoading,
      searchQuery: searchQuery ?? this.searchQuery,
      isSearchMode: isSearchMode ?? this.isSearchMode,
    );
  }

  @override
  List<Object> get props => [
    trendingTvShows,
    topRatedTvShows,
    shows,
    categories,
    selectedCategoryId,
    currentPage,
    totalPages,
    isLoadingMore,
    isCategoryLoading,
    searchQuery,
    isSearchMode,
  ];
}

class TvShowsError extends TvShowsState {
  final String message;

  const TvShowsError(this.message);

  @override
  List<Object> get props => [message];
}
