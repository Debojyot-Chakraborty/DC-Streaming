class ContentItem {
  final String id;
  final String title;
  final String? posterUrl;
  final String? backdropUrl;
  final String? overview;
  final double? rating;
  final int? year;
  final String type; // 'movie', 'series', 'anime', 'live', 'music', 'sports'
  final List<String> genres;
  final String? language;
  final String? streamUrl;
  final String? embedUrl;
  final List<StreamSource> sources;
  final List<Season>? seasons;
  final bool isLive;

  ContentItem({
    required this.id,
    required this.title,
    this.posterUrl,
    this.backdropUrl,
    this.overview,
    this.rating,
    this.year,
    required this.type,
    this.genres = const [],
    this.language,
    this.streamUrl,
    this.embedUrl,
    this.sources = const [],
    this.seasons,
    this.isLive = false,
  });

  String get deduplicationKey {
    final clean = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
    return '${clean}_${type}_${year ?? 0}';
  }

  factory ContentItem.fromJson(Map<String, dynamic> json) {
    return ContentItem(
      id: json['id'] ?? '',
      title: json['title'] ?? '',
      posterUrl: json['posterUrl'],
      backdropUrl: json['backdropUrl'],
      overview: json['overview'],
      rating: (json['rating'] as num?)?.toDouble(),
      year: json['year'],
      type: json['type'] ?? 'movie',
      genres: (json['genres'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      language: json['language'],
      streamUrl: json['streamUrl'],
      embedUrl: json['embedUrl'],
      isLive: json['isLive'] ?? false,
      sources: (json['sources'] as List<dynamic>?)
              ?.map((s) => StreamSource.fromJson(s as Map<String, dynamic>))
              .toList() ??
          [],
      seasons: (json['seasons'] as List<dynamic>?)
          ?.map((s) => Season.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'posterUrl': posterUrl,
        'backdropUrl': backdropUrl,
        'overview': overview,
        'rating': rating,
        'year': year,
        'type': type,
        'genres': genres,
        'language': language,
        'streamUrl': streamUrl,
        'embedUrl': embedUrl,
        'isLive': isLive,
        'sources': sources.map((s) => s.toJson()).toList(),
        'seasons': seasons?.map((s) => s.toJson()).toList(),
      };
}

class StreamSource {
  final String name;
  final String url;
  final String quality;

  StreamSource({
    required this.name,
    required this.url,
    this.quality = 'Auto',
  });

  factory StreamSource.fromJson(Map<String, dynamic> json) => StreamSource(
        name: json['name'] ?? '',
        url: json['url'] ?? '',
        quality: json['quality'] ?? 'Auto',
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'url': url,
        'quality': quality,
      };
}

class Season {
  final int seasonNumber;
  final String name;
  final List<Episode> episodes;

  Season({
    required this.seasonNumber,
    required this.name,
    required this.episodes,
  });

  factory Season.fromJson(Map<String, dynamic> json) => Season(
        seasonNumber: json['seasonNumber'] ?? 1,
        name: json['name'] ?? 'Season 1',
        episodes: (json['episodes'] as List<dynamic>?)
                ?.map((e) => Episode.fromJson(e as Map<String, dynamic>))
                .toList() ??
            [],
      );

  Map<String, dynamic> toJson() => {
        'seasonNumber': seasonNumber,
        'name': name,
        'episodes': episodes.map((e) => e.toJson()).toList(),
      };
}

class Episode {
  final int episodeNumber;
  final String title;
  final String? overview;
  final String? thumbnail;
  final String streamUrl;

  Episode({
    required this.episodeNumber,
    required this.title,
    this.overview,
    this.thumbnail,
    required this.streamUrl,
  });

  factory Episode.fromJson(Map<String, dynamic> json) => Episode(
        episodeNumber: json['episodeNumber'] ?? 1,
        title: json['title'] ?? 'Episode',
        overview: json['overview'],
        thumbnail: json['thumbnail'],
        streamUrl: json['streamUrl'] ?? '',
      );

  Map<String, dynamic> toJson() => {
        'episodeNumber': episodeNumber,
        'title': title,
        'overview': overview,
        'thumbnail': thumbnail,
        'streamUrl': streamUrl,
      };
}
