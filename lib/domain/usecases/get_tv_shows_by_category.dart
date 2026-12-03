import '../entities/tv_show.dart';
import '../repositories/tv_repository.dart';

class GetTvShowsByCategory {
  final TvRepository repository;

  GetTvShowsByCategory(this.repository);

  Future<({List<TvShow> shows, int totalPages})> execute(
    int categoryId, {
    int page = 1,
  }) async {
    return await repository.getTvShowsByCategory(categoryId, page: page);
  }
}
