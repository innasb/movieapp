import 'package:equatable/equatable.dart';
import '../../domain/entities/movie.dart';
import '../../domain/entities/category.dart';

abstract class HomeState extends Equatable {
  const HomeState();

  @override
  List<Object> get props => [];
}

class HomeInitial extends HomeState {}

class HomeLoading extends HomeState {}

class HomeLoaded extends HomeState {
  final List<Movie> recentMovies;
  final List<Movie> trendingMovies;
  final List<Movie> topRatedMovies;
  final List<Movie> popularMovies;
  final List<Movie> upcomingMovies;
  final List<Movie> movies; // Categories or Search results
  final List<Category> categories;
  final int selectedCategoryId; // 0 means all recent
  final int currentPage;
  final int totalPages;
  final bool isLoadingMore;
  final bool isCategoryLoading;
  final String searchQuery;
  final bool isSearchMode;

  const HomeLoaded({
    required this.recentMovies,
    required this.trendingMovies,
    required this.topRatedMovies,
    this.popularMovies = const [],
    this.upcomingMovies = const [],
    required this.movies,
    required this.categories,
    required this.selectedCategoryId,
    this.currentPage = 1,
    this.totalPages = 1,
    this.isLoadingMore = false,
    this.isCategoryLoading = false,
    this.searchQuery = '',
    this.isSearchMode = false,
  });

  bool get hasMore => currentPage < totalPages;

  HomeLoaded copyWith({
    List<Movie>? recentMovies,
    List<Movie>? trendingMovies,
    List<Movie>? topRatedMovies,
    List<Movie>? popularMovies,
    List<Movie>? upcomingMovies,
    List<Movie>? movies,
    List<Category>? categories,
    int? selectedCategoryId,
    int? currentPage,
    int? totalPages,
    bool? isLoadingMore,
    bool? isCategoryLoading,
    String? searchQuery,
    bool? isSearchMode,
  }) {
    return HomeLoaded(
      recentMovies: recentMovies ?? this.recentMovies,
      trendingMovies: trendingMovies ?? this.trendingMovies,
      topRatedMovies: topRatedMovies ?? this.topRatedMovies,
      popularMovies: popularMovies ?? this.popularMovies,
      upcomingMovies: upcomingMovies ?? this.upcomingMovies,
      movies: movies ?? this.movies,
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
    recentMovies,
    trendingMovies,
    topRatedMovies,
    popularMovies,
    upcomingMovies,
    movies,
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

class HomeError extends HomeState {
  final String message;

  const HomeError(this.message);

  @override
  List<Object> get props => [message];
}
