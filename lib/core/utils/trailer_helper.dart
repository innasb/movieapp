/// Extracts the best YouTube trailer key from a TMDB `videos` JSON payload.
String? extractTrailerKey(Map<String, dynamic> json) {
  final videos = json['videos'];
  if (videos is! Map<String, dynamic>) return null;
  final results = videos['results'];
  if (results is! List) return null;

  final ytVideos = results
      .whereType<Map<String, dynamic>>()
      .where(
        (v) =>
            v['site'] == 'YouTube' &&
            v['key'] is String &&
            (v['key'] as String).isNotEmpty,
      )
      .toList();

  if (ytVideos.isEmpty) return null;

  // Prefer official Trailer > any Trailer > Teaser > any YouTube video
  final officialTrailer = ytVideos.where(
    (v) => v['type'] == 'Trailer' && v['official'] == true,
  );
  if (officialTrailer.isNotEmpty) {
    return officialTrailer.first['key'] as String;
  }

  final anyTrailer = ytVideos.where((v) => v['type'] == 'Trailer');
  if (anyTrailer.isNotEmpty) {
    return anyTrailer.first['key'] as String;
  }

  final teaser = ytVideos.where((v) => v['type'] == 'Teaser');
  if (teaser.isNotEmpty) {
    return teaser.first['key'] as String;
  }

  return ytVideos.first['key'] as String;
}
