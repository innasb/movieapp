import 'package:dio/dio.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class GifItem {
  final String id;
  final String title;
  final String previewUrl;
  final String url;

  const GifItem({
    required this.id,
    required this.title,
    required this.previewUrl,
    required this.url,
  });
}

class _BuiltInGif {
  final String id;
  final String title;
  final String url;
  final bool isSticker;
  final List<String> tags;

  const _BuiltInGif({
    required this.id,
    required this.title,
    required this.url,
    required this.isSticker,
    required this.tags,
  });
}

/// Fetches trending and searched GIFs & moving Stickers from Tenor or Giphy
/// when `TENOR_API_KEY` or `GIPHY_API_KEY` is set in `.env`, and falls back
/// to a searchable built-in animated GIF/sticker catalog so search always works.
class GifService {
  GifService._();

  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
    ),
  );
  static final Map<String, List<GifItem>> _cache = {};

  static String? get _tenorKey {
    final v = dotenv.env['TENOR_API_KEY']?.trim();
    return (v != null && v.isNotEmpty) ? v : null;
  }

  static String? get _giphyKey {
    final v = dotenv.env['GIPHY_API_KEY']?.trim();
    return (v != null && v.isNotEmpty) ? v : null;
  }

  static Future<List<GifItem>> fetchTrending({
    bool stickersOnly = false,
    int limit = 24,
  }) async {
    return _fetch(query: null, stickersOnly: stickersOnly, limit: limit);
  }

  static Future<List<GifItem>> search(
    String query, {
    bool stickersOnly = false,
    int limit = 24,
  }) async {
    final q = query.trim();
    if (q.isEmpty) {
      return fetchTrending(stickersOnly: stickersOnly, limit: limit);
    }
    return _fetch(query: q, stickersOnly: stickersOnly, limit: limit);
  }

  static Future<List<GifItem>> _fetch({
    required String? query,
    required bool stickersOnly,
    required int limit,
  }) async {
    final cacheKey = '${stickersOnly ? 's' : 'g'}:${query ?? '__trending__'}';
    final cached = _cache[cacheKey];
    if (cached != null && cached.isNotEmpty) return cached;

    // 1. Tenor v2 (if TENOR_API_KEY is configured in .env)
    final tenorKey = _tenorKey;
    if (tenorKey != null) {
      try {
        final endpoint = query == null
            ? 'https://tenor.googleapis.com/v2/featured'
            : 'https://tenor.googleapis.com/v2/search';
        final res = await _dio.get(
          endpoint,
          queryParameters: {
            'key': tenorKey,
            'limit': limit,
            'media_filter': 'tinygif,gif',
            if (stickersOnly) 'searchfilter': 'sticker',
            if (query != null) 'q': query,
          },
        );
        final items = _parseTenorV2(res.data);
        if (items.isNotEmpty) {
          _cache[cacheKey] = items;
          return items;
        }
      } catch (_) {}
    }

    // 2. Giphy (if GIPHY_API_KEY is configured in .env)
    final giphyKey = _giphyKey;
    if (giphyKey != null) {
      try {
        final kind = stickersOnly ? 'stickers' : 'gifs';
        final endpoint = query == null
            ? 'https://api.giphy.com/v1/$kind/trending'
            : 'https://api.giphy.com/v1/$kind/search';
        final res = await _dio.get(
          endpoint,
          queryParameters: {
            'api_key': giphyKey,
            'limit': limit,
            'rating': 'pg-13',
            if (query != null) 'q': query,
          },
        );
        final items = _parseGiphy(res.data);
        if (items.isNotEmpty) {
          _cache[cacheKey] = items;
          return items;
        }
      } catch (_) {}
    }

    // 3. Built-in searchable animated GIF & sticker library (no API key needed)
    return _searchBuiltIn(query, stickersOnly: stickersOnly, limit: limit);
  }

  static List<GifItem> _searchBuiltIn(
    String? query, {
    required bool stickersOnly,
    required int limit,
  }) {
    final q = (query ?? '').trim().toLowerCase();
    final source = stickersOnly
        ? _builtInCatalog.where((e) => e.isSticker)
        : _builtInCatalog;

    final filtered = q.isEmpty
        ? source
        : source.where(
            (e) =>
                e.title.toLowerCase().contains(q) ||
                e.tags.any((t) => t.contains(q) || q.contains(t)),
          );

    return filtered
        .take(limit)
        .map(
          (e) => GifItem(
            id: e.id,
            title: e.title,
            previewUrl: e.url,
            url: e.url,
          ),
        )
        .toList();
  }

  static List<GifItem> _parseTenorV2(dynamic data) {
    if (data is! Map || data['results'] is! List) return const [];
    final items = <GifItem>[];
    for (final raw in data['results'] as List) {
      if (raw is! Map) continue;
      final formats = raw['media_formats'] as Map?;
      if (formats == null) continue;
      final tiny = formats['tinygif'] as Map?;
      final full = formats['gif'] as Map?;
      final preview = tiny?['url']?.toString() ?? full?['url']?.toString();
      final url = full?['url']?.toString() ?? preview;
      if (url == null || preview == null) continue;
      items.add(
        GifItem(
          id: raw['id']?.toString() ?? url,
          title: raw['content_description']?.toString() ?? 'GIF',
          previewUrl: preview,
          url: url,
        ),
      );
    }
    return items;
  }

  static List<GifItem> _parseGiphy(dynamic data) {
    if (data is! Map || data['data'] is! List) return const [];
    final items = <GifItem>[];
    for (final raw in data['data'] as List) {
      if (raw is! Map) continue;
      final images = raw['images'] as Map?;
      if (images == null) continue;
      final fixed = images['fixed_height_small'] as Map? ??
          images['fixed_height'] as Map?;
      final original = images['original'] as Map? ?? fixed;
      final preview = fixed?['url']?.toString() ?? original?['url']?.toString();
      final url = original?['url']?.toString() ?? preview;
      if (url == null || preview == null) continue;
      items.add(
        GifItem(
          id: raw['id']?.toString() ?? url,
          title: raw['title']?.toString() ?? 'GIF',
          previewUrl: preview,
          url: url,
        ),
      );
    }
    return items;
  }

  static const List<_BuiltInGif> _builtInCatalog = [
    // Real Expressive Reaction GIFs (GIFs tab)
    _BuiltInGif(
      id: 'gif_popcorn',
      title: 'Popcorn',
      url: 'https://media0.giphy.com/media/128UMaujdjX7Pi/giphy.gif',
      isSticker: false,
      tags: ['popcorn', 'movie', 'watch', 'drama', 'ready', 'snack', 'michael'],
    ),
    _BuiltInGif(
      id: 'gif_mindblown',
      title: 'Mind Blown',
      url: 'https://media0.giphy.com/media/5aLrlDiJPMPFS/giphy.gif',
      isSticker: false,
      tags: ['mind', 'blown', 'omg', 'wow', 'crazy', 'twist', 'plot'],
    ),
    _BuiltInGif(
      id: 'gif_elmo_fire',
      title: 'Elmo Fire Chaos',
      url: 'https://media0.giphy.com/media/SgyI6LjcH4B1PilMJY/giphy.gif',
      isSticker: false,
      tags: ['fire', 'chaos', 'elmo', 'lit', 'hype', 'burn', 'crazy'],
    ),
    _BuiltInGif(
      id: 'gif_clapping',
      title: 'Applause',
      url: 'https://media3.giphy.com/media/75ZaxapnyMp2w/giphy.gif',
      isSticker: false,
      tags: ['clap', 'applause', 'bravo', 'cinema', 'gg', 'good', 'yes'],
    ),
    _BuiltInGif(
      id: 'gif_pikachu',
      title: 'Shocked Pikachu',
      url: 'https://media.giphy.com/media/CMPorjplUbhr71PPA7/giphy.gif',
      isSticker: false,
      tags: ['shock', 'pikachu', 'omg', 'what', 'surprised', 'wow'],
    ),
    _BuiltInGif(
      id: 'gif_travolta',
      title: 'Confused',
      url: 'https://media.giphy.com/media/h1XpVxoiszxDQ3SE0R/giphy.gif',
      isSticker: false,
      tags: ['confused', 'what', 'where', 'lost', 'travolta', 'huh'],
    ),
    _BuiltInGif(
      id: 'gif_sideeye',
      title: 'Side Eye',
      url: 'https://media.giphy.com/media/wgLOt4eG3uBcdQZLrz/giphy.gif',
      isSticker: false,
      tags: ['sus', 'side', 'eye', 'awkward', 'monkey', 'hmm'],
    ),
    _BuiltInGif(
      id: 'gif_laugh',
      title: 'Laughing',
      url: 'https://media.giphy.com/media/ojmB7lOn3VUU8/giphy.gif',
      isSticker: false,
      tags: ['lol', 'lmao', 'haha', 'laugh', 'funny', 'comedy'],
    ),
    _BuiltInGif(
      id: 'gif_hyped',
      title: 'Excited',
      url: 'https://media.giphy.com/media/9ZMrVii8I17oVC1Xms/giphy.gif',
      isSticker: false,
      tags: ['excited', 'hype', 'happy', 'party', 'yay', 'love'],
    ),
    _BuiltInGif(
      id: 'gif_cry',
      title: 'Crying',
      url: 'https://media.giphy.com/media/d2lcHJTG5Tscg/giphy.gif',
      isSticker: false,
      tags: ['cry', 'sad', 'sob', 'tears', 'emotional', 'nooo'],
    ),
    _BuiltInGif(
      id: 'gif_facepalm',
      title: 'Facepalm',
      url: 'https://media.giphy.com/media/27EhcDHnlkw1O/giphy.gif',
      isSticker: false,
      tags: ['facepalm', 'fail', 'cringe', 'no', 'ugh', 'smh'],
    ),

    // Animated Moving Stickers (Stickers tab)
    _BuiltInGif(
      id: 'lol',
      title: 'Laughing',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f602/512.gif',
      isSticker: true,
      tags: ['lol', 'lmao', 'haha', 'funny', 'laugh', 'joy'],
    ),
    _BuiltInGif(
      id: 'fire',
      title: 'Fire Hype',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f525/512.gif',
      isSticker: true,
      tags: ['fire', 'lit', 'hot', 'hype', 'awesome'],
    ),
    _BuiltInGif(
      id: 'mindblown',
      title: 'Mind Blown',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f92f/512.gif',
      isSticker: true,
      tags: ['mind', 'blown', 'omg', 'wow', 'crazy', 'twist'],
    ),
    _BuiltInGif(
      id: 'heartfire',
      title: 'Love It',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/2764_fe0f_200d_1f525/512.gif',
      isSticker: true,
      tags: ['love', 'heart', 'like', 'romance', 'cute'],
    ),
    _BuiltInGif(
      id: 'sob',
      title: 'Crying',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f62d/512.gif',
      isSticker: true,
      tags: ['cry', 'sad', 'sob', 'tears', 'emotional'],
    ),
    _BuiltInGif(
      id: 'shock',
      title: 'Shocked',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f631/512.gif',
      isSticker: true,
      tags: ['shock', 'scared', 'omg', 'what', 'scream'],
    ),
    _BuiltInGif(
      id: 'popcorn',
      title: 'Popcorn',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f37f/512.gif',
      isSticker: true,
      tags: ['popcorn', 'movie', 'watch', 'snack', 'cinema'],
    ),
    _BuiltInGif(
      id: 'clap',
      title: 'Applause',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f44f/512.gif',
      isSticker: true,
      tags: ['clap', 'bravo', 'applause', 'gg', 'cinema'],
    ),
    _BuiltInGif(
      id: 'shh',
      title: 'No Spoilers',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f92b/512.gif',
      isSticker: true,
      tags: ['shh', 'quiet', 'spoiler', 'secret'],
    ),
    _BuiltInGif(
      id: 'ghost',
      title: 'Spooky',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f47b/512.gif',
      isSticker: true,
      tags: ['ghost', 'spooky', 'scary', 'horror'],
    ),
    _BuiltInGif(
      id: 'thumbsup',
      title: 'Yes / Good',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f44d/512.gif',
      isSticker: true,
      tags: ['yes', 'ok', 'good', 'nice', 'agree'],
    ),
    _BuiltInGif(
      id: 'hundred',
      title: '100%',
      url: 'https://fonts.gstatic.com/s/e/notoemoji/latest/1f4af/512.gif',
      isSticker: true,
      tags: ['100', 'facts', 'true', 'real', 'agree'],
    ),
  ];
}
