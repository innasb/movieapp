import '../../data/datasources/movie_remote_data_source.dart';
import '../repositories/movie_repository.dart';

class GetUpcomingMovies {
  final MovieRepository repository;

  GetUpcomingMovies(this.repository);

  Future<PaginatedMovies> execute({int page = 1}) async {
    return await repository.getUpcomingMovies(page: page);
  }
}
