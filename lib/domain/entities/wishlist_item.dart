import 'package:equatable/equatable.dart';
import 'movie.dart';
import 'tv_show.dart';

enum WishlistMediaType { movie, tv }

class WishlistItem extends Equatable {
  final int id;
  final WishlistMediaType type;
  final String title;
  final String posterPath;
  final String backdropPath;
  final double voteAverage;
  final String releaseDate;
  final String overview;
  final int? runtime;

  const WishlistItem({
    required this.id,
    required this.type,
    required this.title,
    required this.posterPath,
    required this.backdropPath,
    required this.voteAverage,
    required this.releaseDate,
    this.overview = '',
    this.runtime,
  });

  factory WishlistItem.fromMovie(Movie movie) {
    return WishlistItem(
      id: movie.id,
      type: WishlistMediaType.movie,
      title: movie.title,
      posterPath: movie.posterPath,
      backdropPath: movie.backdropPath,
      voteAverage: movie.voteAverage,
      releaseDate: movie.releaseDate,
      overview: movie.overview,
      runtime: movie.runtime,
    );
  }

  factory WishlistItem.fromTvShow(TvShow show, {String overview = ''}) {
    return WishlistItem(
      id: show.id,
      type: WishlistMediaType.tv,
      title: show.name,
      posterPath: show.posterPath,
      backdropPath: show.backdropPath,
      voteAverage: show.voteAverage,
      releaseDate: show.firstAirDate,
      overview: overview,
    );
  }

  Movie toMovie() {
    return Movie(
      id: id,
      title: title,
      posterPath: posterPath,
      backdropPath: backdropPath,
      voteAverage: voteAverage,
      releaseDate: releaseDate,
      overview: overview,
      runtime: runtime,
    );
  }

  TvShow toTvShow() {
    return TvShow(
      id: id,
      name: title,
      posterPath: posterPath,
      backdropPath: backdropPath,
      voteAverage: voteAverage,
      firstAirDate: releaseDate,
    );
  }

  @override
  List<Object?> get props => [
        id,
        type,
        title,
        posterPath,
        backdropPath,
        voteAverage,
        releaseDate,
        overview,
        runtime,
      ];
}
