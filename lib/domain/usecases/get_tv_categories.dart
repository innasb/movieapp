import '../entities/category.dart';
import '../repositories/tv_repository.dart';

class GetTvCategories {
  final TvRepository repository;

  GetTvCategories(this.repository);

  Future<List<Category>> execute() async {
    return await repository.getTvCategories();
  }
}
