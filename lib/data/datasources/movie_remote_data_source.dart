import 'package:talker_flutter/talker_flutter.dart';
import '../../core/network/api_client.dart';
import '../models/movie_model.dart';
import '../models/category_model.dart';
import '../models/movie_detail_model.dart';

/// Result wrapper for paginated movie responses.
class PaginatedMovies {
  final List<MovieModel> movies;
  final int totalPages;

  PaginatedMovies({required this.movies, required this.totalPages});
}

abstract class MovieRemoteDataSource {
  Future<PaginatedMovies> getRecentMovies({int page = 1});
  Future<PaginatedMovies> getTrendingMovies({int page = 1});
  Future<PaginatedMovies> getTopRatedMovies({int page = 1});
  Future<PaginatedMovies> getPopularMovies({int page = 1});
  Future<PaginatedMovies> getUpcomingMovies({int page = 1});
  Future<List<CategoryModel>> getCategories();
  Future<PaginatedMovies> getMoviesByCategory(int categoryId, {int page = 1});
  Future<MovieDetailModel> getMovieDetail(int id);
  Future<PaginatedMovies> searchMovies(String query, {int page = 1});
}

class MovieRemoteDataSourceImpl implements MovieRemoteDataSource {
  final ApiClient apiClient;
  final Talker talker;
  final Map<int, int> _runtimeCache = {};

  MovieRemoteDataSourceImpl(this.apiClient, this.talker);

  Future<List<MovieModel>> _enrichWithRuntimes(List<MovieModel> movies) async {
    final result = List<MovieModel>.from(movies);
    const batchSize = 6;
    for (var i = 0; i < result.length; i += batchSize) {
      final end = (i + batchSize < result.length) ? i + batchSize : result.length;
      final batch = await Future.wait(
        List.generate(end - i, (offset) async {
          final movie = result[i + offset];
          if (movie.runtime != null) return movie;
          final cached = _runtimeCache[movie.id];
          if (cached != null) return movie.copyWith(runtime: cached);
          try {
            final res = await apiClient.get('/movie/${movie.id}');
            final rt = (res.data['runtime'] as num?)?.toInt();
            if (rt != null && rt > 0) {
              _runtimeCache[movie.id] = rt;
              return movie.copyWith(runtime: rt);
            }
          } catch (_) {}
          return movie;
        }),
      );
      for (var offset = 0; offset < batch.length; offset++) {
        result[i + offset] = batch[offset];
      }
    }
    return result;
  }

  @override
  Future<PaginatedMovies> getRecentMovies({int page = 1}) async {
    try {
      final response = await apiClient.get(
        '/movie/now_playing',
        queryParameters: {'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Fetched ${results.length} recent movies (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching recent movies');
      rethrow;
    }
  }

  @override
  Future<PaginatedMovies> getTrendingMovies({int page = 1}) async {
    try {
      final response = await apiClient.get(
        '/trending/movie/week',
        queryParameters: {'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Fetched ${results.length} trending movies (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching trending movies');
      rethrow;
    }
  }

  @override
  Future<PaginatedMovies> getTopRatedMovies({int page = 1}) async {
    try {
      final response = await apiClient.get(
        '/movie/top_rated',
        queryParameters: {'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Fetched ${results.length} top rated movies (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching top rated movies');
      rethrow;
    }
  }

  @override
  Future<PaginatedMovies> getPopularMovies({int page = 1}) async {
    try {
      final response = await apiClient.get(
        '/movie/popular',
        queryParameters: {'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Fetched ${results.length} popular movies (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching popular movies');
      rethrow;
    }
  }

  @override
  Future<PaginatedMovies> getUpcomingMovies({int page = 1}) async {
    try {
      final response = await apiClient.get(
        '/movie/upcoming',
        queryParameters: {'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Fetched ${results.length} upcoming movies (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching upcoming movies');
      rethrow;
    }
  }

  @override
  Future<List<CategoryModel>> getCategories() async {
    try {
      final response = await apiClient.get('/genre/movie/list');
      final List results = response.data['genres'];
      talker.debug('Fetched ${results.length} categories');
      return results.map((e) => CategoryModel.fromJson(e)).toList();
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching categories');
      rethrow;
    }
  }

  @override
  Future<PaginatedMovies> getMoviesByCategory(
    int categoryId, {
    int page = 1,
  }) async {
    try {
      final response = await apiClient.get(
        '/discover/movie',
        queryParameters: {'with_genres': categoryId, 'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Fetched ${results.length} movies for category $categoryId (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching movies by category');
      rethrow;
    }
  }

  @override
  Future<MovieDetailModel> getMovieDetail(int id) async {
    try {
      talker.debug('Fetching details for movie ID: $id');
      final response = await apiClient.get(
        '/movie/$id',
        queryParameters: {'append_to_response': 'videos'},
      );
      final detail = MovieDetailModel.fromJson(response.data);
      if (detail.runtime > 0) {
        _runtimeCache[id] = detail.runtime;
      }
      return detail;
    } catch (e, st) {
      talker.handle(e, st, 'Error fetching movie detail');
      rethrow;
    }
  }

  @override
  Future<PaginatedMovies> searchMovies(String query, {int page = 1}) async {
    try {
      final response = await apiClient.get(
        '/search/movie',
        queryParameters: {'query': query, 'page': page},
      );
      final List results = response.data['results'];
      final int totalPages = response.data['total_pages'] ?? 1;
      talker.debug(
        'Search "$query" returned ${results.length} results (page $page/$totalPages)',
      );
      final movies = await _enrichWithRuntimes(
        results.map((e) => MovieModel.fromJson(e)).toList(),
      );
      return PaginatedMovies(
        movies: movies,
        totalPages: totalPages,
      );
    } catch (e, st) {
      talker.handle(e, st, 'Error searching movies');
      rethrow;
    }
  }
}
