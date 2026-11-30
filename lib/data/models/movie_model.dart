import '../../domain/entities/movie.dart';
import '../../core/utils/config.dart';

class MovieModel extends Movie {
  const MovieModel({
    required super.id,
    required super.title,
    required super.posterPath,
    required super.backdropPath,
    required super.voteAverage,
    required super.releaseDate,
    super.overview,
    super.runtime,
  });

  factory MovieModel.fromJson(Map<String, dynamic> json) {
    return MovieModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? '',
      posterPath: json['poster_path'] != null
          ? '${Config.tmdbImageBaseUrl}${json['poster_path']}'
          : '',
      backdropPath: json['backdrop_path'] != null
          ? '${Config.tmdbImageBaseUrlOrig}${json['backdrop_path']}'
          : '',
      voteAverage: (json['vote_average'] ?? 0.0).toDouble(),
      releaseDate: json['release_date'] ?? '',
      overview: json['overview'] ?? '',
      runtime: (json['runtime'] as num?)?.toInt(),
    );
  }

  MovieModel copyWith({int? runtime}) {
    return MovieModel(
      id: id,
      title: title,
      posterPath: posterPath,
      backdropPath: backdropPath,
      voteAverage: voteAverage,
      releaseDate: releaseDate,
      overview: overview,
      runtime: runtime ?? this.runtime,
    );
  }
}
