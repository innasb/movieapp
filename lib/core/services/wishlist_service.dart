import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../../domain/entities/wishlist_item.dart';

class WishlistService {
  final SharedPreferences _prefs;
  static const String _key = 'wishlist_movies';

  WishlistService(this._prefs);

  List<WishlistItem> getWishlist() {
    final raw = _prefs.getString(_key);
    if (raw == null || raw.isEmpty) return [];
    try {
      final List<dynamic> decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .map((item) => _itemFromStorageJson(item as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  Future<void> saveWishlist(List<WishlistItem> items) async {
    final encoded = jsonEncode(items.map(_itemToStorageJson).toList());
    await _prefs.setString(_key, encoded);
  }

  static WishlistItem _itemFromStorageJson(Map<String, dynamic> json) {
    final typeStr = json['type'] as String? ?? 'movie';
    final type =
        typeStr == 'tv' ? WishlistMediaType.tv : WishlistMediaType.movie;
    return WishlistItem(
      id: (json['id'] as num?)?.toInt() ?? 0,
      type: type,
      title: json['title'] as String? ?? '',
      posterPath: json['posterPath'] as String? ?? '',
      backdropPath: json['backdropPath'] as String? ?? '',
      voteAverage: (json['voteAverage'] as num?)?.toDouble() ?? 0.0,
      releaseDate: json['releaseDate'] as String? ?? '',
      overview: json['overview'] as String? ?? '',
      runtime: (json['runtime'] as num?)?.toInt(),
    );
  }

  static Map<String, dynamic> _itemToStorageJson(WishlistItem item) {
    return {
      'id': item.id,
      'type': item.type == WishlistMediaType.tv ? 'tv' : 'movie',
      'title': item.title,
      'posterPath': item.posterPath,
      'backdropPath': item.backdropPath,
      'voteAverage': item.voteAverage,
      'releaseDate': item.releaseDate,
      'overview': item.overview,
      'runtime': item.runtime,
    };
  }
}
