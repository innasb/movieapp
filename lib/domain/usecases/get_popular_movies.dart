import '../../data/datasources/movie_remote_data_source.dart';
import '../repositories/movie_repository.dart';

class GetPopularMovies {
  final MovieRepository repository;

  GetPopularMovies(this.repository);

  Future<PaginatedMovies> execute({int page = 1}) async {
    return await repository.getPopularMovies(page: page);
  }
}
