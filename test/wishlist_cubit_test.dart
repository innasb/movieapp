import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:watchy/core/services/wishlist_service.dart';
import 'package:watchy/domain/entities/movie.dart';
import 'package:watchy/domain/entities/tv_show.dart';
import 'package:watchy/domain/entities/wishlist_item.dart';
import 'package:watchy/presentation/cubits/wishlist_cubit.dart';

void main() {
  const sampleMovie = Movie(
    id: 101,
    title: 'Inception',
    posterPath: 'https://image.tmdb.org/t/p/w500/poster1.jpg',
    backdropPath: 'https://image.tmdb.org/t/p/original/backdrop1.jpg',
    voteAverage: 8.8,
    releaseDate: '2010-07-16',
    overview: 'A thief who steals corporate secrets...',
    runtime: 148,
  );

  const sampleTvShow = TvShow(
    id: 101,
    name: 'Breaking Bad',
    posterPath: 'https://image.tmdb.org/t/p/w500/tv1.jpg',
    backdropPath: 'https://image.tmdb.org/t/p/original/tv_bg1.jpg',
    voteAverage: 9.5,
    firstAirDate: '2008-01-20',
  );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('WishlistCubit handles both movies and TV shows with persistence',
      () async {
    final prefs = await SharedPreferences.getInstance();
    final service = WishlistService(prefs);
    final cubit = WishlistCubit(service);

    final movieItem = WishlistItem.fromMovie(sampleMovie);
    final tvItem = WishlistItem.fromTvShow(sampleTvShow);

    expect(cubit.state.items, isEmpty);

    // Add movie and TV show (even with same numeric id)
    await cubit.toggleWishlist(movieItem);
    await cubit.toggleWishlist(tvItem);

    expect(cubit.state.items, [tvItem, movieItem]);
    expect(
      cubit.state.isWishlisted(101, type: WishlistMediaType.movie),
      isTrue,
    );
    expect(
      cubit.state.isWishlisted(101, type: WishlistMediaType.tv),
      isTrue,
    );

    // Reload from SharedPreferences to verify persistence
    final reloadedCubit = WishlistCubit(WishlistService(prefs));
    expect(reloadedCubit.state.items, [tvItem, movieItem]);

    // Remove only the movie; TV show remains
    await cubit.removeFromWishlist(101, type: WishlistMediaType.movie);
    expect(cubit.state.items, [tvItem]);
    expect(
      cubit.state.isWishlisted(101, type: WishlistMediaType.movie),
      isFalse,
    );
    expect(
      cubit.state.isWishlisted(101, type: WishlistMediaType.tv),
      isTrue,
    );

    // Clear wishlist
    await cubit.clearWishlist();
    expect(cubit.state.items, isEmpty);
    expect(service.getWishlist(), isEmpty);

    await cubit.close();
    await reloadedCubit.close();
  });
}
