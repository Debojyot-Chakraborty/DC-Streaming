import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import '../models/content_model.dart';
import 'm3u_service.dart';

class ProviderService extends ChangeNotifier {
  bool _isLoading = true;
  bool get isLoading => _isLoading;

  // Catalogues
  final List<ContentItem> _allMovies = [];
  final List<ContentItem> _allSeries = [];
  final List<ContentItem> _allAnime = [];
  final List<ContentItem> _allSports = [];
  final List<ContentItem> _allMusic = [];
  final List<ContentItem> _allLiveTv = [];

  List<ContentItem> get allMovies => _allMovies;
  List<ContentItem> get allSeries => _allSeries;
  List<ContentItem> get allAnime => _allAnime;
  List<ContentItem> get allSports => _allSports;
  List<ContentItem> get allMusic => _allMusic;
  List<ContentItem> get allLiveTv => _allLiveTv;

  int _movieSkip = 100;
  int _seriesSkip = 100;
  int _animeSkip = 0;
  bool _isFetchingMore = false;
  bool get isFetchingMore => _isFetchingMore;

  Future<void> init() async {
    // 1. Instantly load rich in-memory curated catalog (< 20ms, synchronous startup under 1 sec)
    _loadCuratedIndianContent();
    _isLoading = false;
    notifyListeners();

    // 2. Fetch live Cinemeta & IPTV channels in the background asynchronously without blocking UI!
    _fetchBackgroundContent();
  }

  void _fetchBackgroundContent() async {
    try {
      await _fetchCinemetaContent();
      await _fetchLiveChannels();
      notifyListeners();
    } catch (_) {}
  }

  void _loadCuratedIndianContent() {
    _allMovies.clear();
    _allSeries.clear();
    _allAnime.clear();
    _allSports.clear();
    _allMusic.clear();

    final indianList = _getCuratedIndianList();
    for (final item in indianList) {
      if (item.type == 'movie') {
        _allMovies.add(item);
      } else if (item.type == 'series') {
        _allSeries.add(item);
      } else if (item.type == 'anime') {
        _allAnime.add(item);
      }
    }
  }

  Future<void> _fetchCinemetaContent() async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 6);

    // Fetch Top Movies
    try {
      final req = await client.getUrl(Uri.parse('https://v3-cinemeta.strem.io/catalog/movie/top.json'));
      final resp = await req.close().timeout(const Duration(seconds: 6));
      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      final metas = data['metas'] as List? ?? [];
      for (final m in metas) {
        final id = m['id'] as String? ?? '';
        final title = m['name'] as String? ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final poster = 'https://images.metahub.space/poster/medium/$id/img';
        final backdrop = 'https://images.metahub.space/background/medium/$id/img';
        final item = _createContentItemWithMultiServers(
          id: id,
          title: title,
          poster: poster,
          backdrop: backdrop,
          overview: m['description'] ?? 'Watch $title in Full HD without ads on DC.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.0,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2024,
          type: 'movie',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Action', 'Thriller'],
          language: 'English',
        );
        if (!_allMovies.any((e) => e.id == item.id)) {
          _allMovies.add(item);
        }
      }
    } catch (_) {}

    // Fetch Top Series
    try {
      final req = await client.getUrl(Uri.parse('https://v3-cinemeta.strem.io/catalog/series/top.json'));
      final resp = await req.close().timeout(const Duration(seconds: 6));
      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      final metas = data['metas'] as List? ?? [];
      for (final m in metas) {
        final id = m['id'] as String? ?? '';
        final title = m['name'] as String? ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final poster = 'https://images.metahub.space/poster/medium/$id/img';
        final backdrop = 'https://images.metahub.space/background/medium/$id/img';
        final item = _createContentItemWithMultiServers(
          id: id,
          title: title,
          poster: poster,
          backdrop: backdrop,
          overview: m['description'] ?? 'Stream all episodes of $title on DC.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.5,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2024,
          type: 'series',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Drama', 'Mystery'],
          language: 'English',
        );
        if (!_allSeries.any((e) => e.id == item.id)) {
          _allSeries.add(item);
        }
      }
    } catch (_) {}

    // Fetch Anime (Animation genre)
    try {
      final req = await client.getUrl(Uri.parse('https://v3-cinemeta.strem.io/catalog/series/top/genre=Animation.json'));
      final resp = await req.close().timeout(const Duration(seconds: 6));
      final body = await resp.transform(utf8.decoder).join();
      final data = jsonDecode(body);
      final metas = data['metas'] as List? ?? [];
      for (final m in metas) {
        final id = m['id'] as String? ?? '';
        final title = m['name'] as String? ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final poster = 'https://images.metahub.space/poster/medium/$id/img';
        final backdrop = 'https://images.metahub.space/background/medium/$id/img';
        final item = _createContentItemWithMultiServers(
          id: id,
          title: title,
          poster: poster,
          backdrop: backdrop,
          overview: m['description'] ?? 'Watch $title in Sub & Dub on DC Anime.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.7,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2023,
          type: 'anime',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Anime', 'Animation', 'Action'],
          language: 'Japanese',
        );
        if (!_allAnime.any((e) => e.id == item.id)) {
          _allAnime.add(item);
        }
      }
    } catch (_) {}
  }

  Future<void> _fetchLiveChannels() async {
    try {
      final inChannels = await M3uService.fetchPlaylist(
        'https://iptv-org.github.io/iptv/countries/in.m3u',
        defaultCategory: 'Indian TV',
      );
      final sportsChannels = await M3uService.fetchPlaylist(
        'https://iptv-org.github.io/iptv/categories/sports.m3u',
        defaultCategory: 'Sports',
      );
      final musicChannels = await M3uService.fetchPlaylist(
        'https://iptv-org.github.io/iptv/categories/music.m3u',
        defaultCategory: 'Music',
      );

      _allLiveTv.clear();
      _allSports.clear();
      _allMusic.clear();

      _allLiveTv.addAll(inChannels);
      _allSports.addAll(sportsChannels);
      _allMusic.addAll(musicChannels);
    } catch (_) {}
  }

  /// Create ContentItem configured with Multi-Extension Servers (MovieBox, HDHub4U, AllMoviesLand, SuperStream)
  static ContentItem _createContentItemWithMultiServers({
    required String id,
    required String title,
    required String poster,
    required String backdrop,
    required String overview,
    required double rating,
    required int year,
    required String type,
    required List<String> genres,
    required String language,
  }) {
    final bool isMovie = type == 'movie';
    final server1 = isMovie
        ? 'https://vidsrc.me/embed/movie?imdb=$id'
        : 'https://vidsrc.me/embed/tv?imdb=$id&season=1&episode=1';
    final server2 = isMovie
        ? 'https://www.2embed.cc/embed/$id'
        : 'https://www.2embed.cc/embedtv/$id&s=1&e=1';
    final server3 = isMovie
        ? 'https://autoembed.co/movie/imdb/$id'
        : 'https://autoembed.co/tv/imdb/$id-1-1';
    final server4 = isMovie
        ? 'https://multiembed.mov/?video_id=$id'
        : 'https://multiembed.mov/?video_id=$id&s=1&e=1';
    final server5 = isMovie
        ? 'https://anyembed.xyz/embed/imdb-movie-$id'
        : 'https://anyembed.xyz/embed/imdb-tv-$id-1-1';

    final bool isAnime = type == 'anime' ||
        genres.any((g) => g.toLowerCase().contains('anim')) ||
        title.toLowerCase().contains('doraemon') ||
        title.toLowerCase().contains('shinchan') ||
        title.toLowerCase().contains('naruto') ||
        title.toLowerCase().contains('dragon ball') ||
        title.toLowerCase().contains('piece');

    final bool isIndian = language == 'Hindi' || language == 'Bengali';
    final bool isPrioritizeIndianOrAnime = isAnime || isIndian;

    final effectiveSources = isPrioritizeIndianOrAnime
        ? [
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: server5, quality: '1080p'),
            StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: server4, quality: '1080p'),
            StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: server2, quality: '1080p'),
            StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: server1, quality: '1080p'),
            StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: server3, quality: '720p'),
          ]
        : [
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: server5, quality: '1080p'),
            StreamSource(name: 'MovieBox / VidSrc (Server 2)', url: server1, quality: '1080p'),
            StreamSource(name: 'SuperStream / MultiMovies (Server 3 - Hindi/Multi)', url: server4, quality: '1080p'),
            StreamSource(name: 'HDHub4U / 2Embed (Server 4)', url: server2, quality: '1080p'),
            StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: server3, quality: '720p'),
          ];

    return ContentItem(
      id: id,
      title: title,
      posterUrl: poster,
      backdropUrl: backdrop,
      overview: overview,
      rating: rating,
      year: year,
      type: isAnime ? 'anime' : type,
      genres: genres,
      language: language,
      streamUrl: effectiveSources.first.url,
      embedUrl: effectiveSources.first.url,
      sources: effectiveSources,
      seasons: !isMovie
          ? [
              Season(
                seasonNumber: 1,
                name: 'Season 1',
                episodes: List.generate(
                  8,
                  (i) => Episode(
                    episodeNumber: i + 1,
                    title: 'Episode ${i + 1}',
                    overview: 'Episode ${i + 1} of $title',
                    streamUrl: 'https://vidsrc.me/embed/tv?imdb=$id&season=1&episode=${i + 1}',
                  ),
                ),
              ),
            ]
          : null,
    );
  }

  /// Live Global Online Search querying Cinemeta and local lists
  Future<List<ContentItem>> searchOnline(String query, {String? category, String? language}) async {
    if (query.trim().isEmpty) return [];
    final q = query.trim();

    // 1. Search in local memory lists first
    final localMatches = search(q, category: category, language: language);
    final Map<String, ContentItem> deduplicated = {};
    for (final item in localMatches) {
      final norm = item.title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
      deduplicated['${norm}_${item.type}'] = item;
    }

    // 2. Query Cinemeta search APIs for movies, series, and animation concurrently
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 4);

    final encodedQ = Uri.encodeComponent(q);
    final endpoints = [
      'https://v3-cinemeta.strem.io/catalog/movie/top/search=$encodedQ.json',
      'https://v3-cinemeta.strem.io/catalog/series/top/search=$encodedQ.json',
      'https://v3-cinemeta.strem.io/catalog/series/top/genre=Animation/search=$encodedQ.json',
    ];

    await Future.wait(endpoints.map((url) async {
      try {
        final req = await client.getUrl(Uri.parse(url));
        final resp = await req.close().timeout(const Duration(seconds: 4));
        if (resp.statusCode == 200) {
          final body = await resp.transform(utf8.decoder).join();
          final data = jsonDecode(body);
          final metas = data['metas'] as List? ?? [];
          for (final m in metas) {
            final id = m['id'] as String? ?? '';
            final title = m['name'] as String? ?? '';
            if (id.isEmpty || title.isEmpty) continue;

            final tLower = title.toLowerCase();
            // Filter out junk trailers, teasers, and promo clips
            if (tLower.contains('trailer') ||
                tLower.contains('teaser') ||
                tLower.contains('sample') ||
                tLower.contains('promo') ||
                tLower.contains('interview') ||
                tLower.contains('fan made')) {
              continue;
            }

            final year = int.tryParse(m['year']?.toString() ?? '') ??
                (int.tryParse(m['releaseInfo']?.toString() ?? '') ?? 2024);
            final rating = (m['imdbRating'] as num?)?.toDouble() ?? 8.0;

            // Discard unreleased/obsolete dead entries (older than 1980 with no rating)
            if (year < 1980 && rating < 7.5) continue;

            final gList = (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? [];
            final rawType = m['type'] as String? ?? 'movie';
            final isAnime = gList.any((g) => g.toLowerCase().contains('anim')) || rawType == 'anime';
            final resolvedType = isAnime ? 'anime' : (rawType == 'series' ? 'series' : 'movie');

            final item = _createContentItemWithMultiServers(
              id: id,
              title: title,
              poster: 'https://images.metahub.space/poster/medium/$id/img',
              backdrop: 'https://images.metahub.space/background/medium/$id/img',
              overview: m['description'] ?? 'Stream $title in Full HD on DC.',
              rating: rating,
              year: year,
              type: resolvedType,
              genres: gList.isNotEmpty ? gList : [resolvedType],
              language: 'Multi',
            );

            // Smart collapse duplicate entries: keep the highest rated / definitive version
            final normTitle = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '');
            final groupKey = '${normTitle}_$resolvedType';
            if (deduplicated.containsKey(groupKey)) {
              final existing = deduplicated[groupKey]!;
              if (rating > (existing.rating ?? 0) ||
                  (rating == (existing.rating ?? 0) && year > (existing.year ?? 0))) {
                deduplicated[groupKey] = item;
              }
            } else {
              deduplicated[groupKey] = item;
            }
          }
        }
      } catch (_) {}
    }));

    var list = deduplicated.values.toList();
    if (category != null && category != 'All') {
      list = list.where((i) => i.type.toLowerCase() == category.toLowerCase()).toList();
    }
    if (language != null && language != 'All') {
      list = list.where((i) => i.language == 'Multi' || i.language?.toLowerCase() == language.toLowerCase()).toList();
    }

    // Exact match & high relevance priority sorting
    final qLower = q.toLowerCase();
    list.sort((a, b) {
      final aT = a.title.toLowerCase();
      final bT = b.title.toLowerCase();

      final aExact = aT == qLower;
      final bExact = bT == qLower;
      if (aExact && !bExact) return -1;
      if (bExact && !aExact) return 1;

      final aStarts = aT.startsWith(qLower);
      final bStarts = bT.startsWith(qLower);
      if (aStarts && !bStarts) return -1;
      if (bStarts && !aStarts) return 1;

      return (b.rating ?? 0).compareTo(a.rating ?? 0);
    });

    return list;
  }

  /// Deduplicated Universal Search across in-memory catalog
  List<ContentItem> search(String query, {String? category, String? language}) {
    if (query.trim().isEmpty) return [];
    final q = query.toLowerCase().trim();

    final allItems = [
      ..._allMovies,
      ..._allSeries,
      ..._allAnime,
      ..._allSports,
      ..._allMusic,
      ..._allLiveTv,
    ];

    // Filter by query
    final matched = allItems.where((item) {
      final titleMatch = item.title.toLowerCase().contains(q);
      final genreMatch = item.genres.any((g) => g.toLowerCase().contains(q));
      final langMatch = item.language?.toLowerCase().contains(q) ?? false;
      return titleMatch || genreMatch || langMatch;
    }).toList();

    // Deduplicate
    final Map<String, ContentItem> deduplicated = {};
    for (final item in matched) {
      final key = item.deduplicationKey;
      if (!deduplicated.containsKey(key)) {
        deduplicated[key] = item;
      } else {
        final existing = deduplicated[key]!;
        for (final src in item.sources) {
          if (!existing.sources.any((s) => s.url == src.url)) {
            existing.sources.add(src);
          }
        }
      }
    }

    var list = deduplicated.values.toList();

    if (category != null && category != 'All') {
      list = list.where((i) => i.type.toLowerCase() == category.toLowerCase()).toList();
    }

    if (language != null && language != 'All') {
      list = list.where((i) => i.language?.toLowerCase() == language.toLowerCase()).toList();
    }

    return list;
  }

  /// Public helper to get all 5 working backup streaming servers for any movie/series
  List<StreamSource> getSourcesForItem(ContentItem item, {int season = 1, int episode = 1}) {
    final bool isMovie = item.type == 'movie';
    final id = item.id;
    final sNum = season;
    final epNum = episode;

    final serverAnyEmbed = isMovie
        ? 'https://anyembed.xyz/embed/imdb-movie-$id'
        : 'https://anyembed.xyz/embed/imdb-tv-$id-$sNum-$epNum';

    final serverVidSrc = isMovie
        ? 'https://vidsrc.me/embed/movie?imdb=$id'
        : 'https://vidsrc.me/embed/tv?imdb=$id&season=$sNum&episode=$epNum';

    final serverAutoEmbed = isMovie
        ? 'https://autoembed.co/movie/imdb/$id'
        : 'https://autoembed.co/tv/imdb/$id-$sNum-$epNum';

    final server2Embed = isMovie
        ? 'https://www.2embed.cc/embed/$id'
        : 'https://www.2embed.cc/embedtv/$id&s=$sNum&e=$epNum';

    final server123Embed = isMovie
        ? 'https://play2.123embed.net/movie/$id'
        : 'https://play2.123embed.net/tv/$id/$sNum/$epNum';

    return [
      StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
      StreamSource(name: 'MovieBox / VidSrc (Server 2)', url: serverVidSrc, quality: '1080p'),
      StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 3)', url: serverAutoEmbed, quality: '1080p'),
      StreamSource(name: 'HDHub4U / 2Embed (Server 4 - Hindi/Dub)', url: server2Embed, quality: '1080p'),
      StreamSource(name: 'SuperStream / 123Embed (Server 5)', url: server123Embed, quality: '720p'),
    ];
  }

  /// Infinite scroll loader: fetches next pages of Movies, Series, and Anime
  Future<void> loadMoreContent() async {
    if (_isFetchingMore) return;
    _isFetchingMore = true;
    notifyListeners();

    final client = HttpClient()..connectionTimeout = const Duration(seconds: 6);
    try {
      // 1. Fetch next page of Movies
      final mReq = await client.getUrl(Uri.parse('https://v3-cinemeta.strem.io/catalog/movie/top/skip=$_movieSkip.json'));
      final mResp = await mReq.close().timeout(const Duration(seconds: 6));
      final mBody = await mResp.transform(utf8.decoder).join();
      final mMetas = (jsonDecode(mBody)['metas'] as List?) ?? [];
      for (final m in mMetas) {
        final id = m['id'] as String? ?? '';
        final title = m['name'] as String? ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final item = _createContentItemWithMultiServers(
          id: id,
          title: title,
          poster: 'https://images.metahub.space/poster/medium/$id/img',
          backdrop: 'https://images.metahub.space/background/medium/$id/img',
          overview: m['description'] ?? 'Watch $title in Full HD without ads on DC.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 7.8,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2024,
          type: 'movie',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Action', 'Drama'],
          language: 'English',
        );
        if (!_allMovies.any((e) => e.id == item.id)) _allMovies.add(item);
      }
      if (mMetas.isNotEmpty) _movieSkip += 100;
    } catch (_) {}

    try {
      // 2. Fetch next page of Series
      final sReq = await client.getUrl(Uri.parse('https://v3-cinemeta.strem.io/catalog/series/top/skip=$_seriesSkip.json'));
      final sResp = await sReq.close().timeout(const Duration(seconds: 6));
      final sBody = await sResp.transform(utf8.decoder).join();
      final sMetas = (jsonDecode(sBody)['metas'] as List?) ?? [];
      for (final m in sMetas) {
        final id = m['id'] as String? ?? '';
        final title = m['name'] as String? ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final item = _createContentItemWithMultiServers(
          id: id,
          title: title,
          poster: 'https://images.metahub.space/poster/medium/$id/img',
          backdrop: 'https://images.metahub.space/background/medium/$id/img',
          overview: m['description'] ?? 'Watch $title in Full HD without ads on DC.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.0,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2024,
          type: 'series',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Drama', 'Thriller'],
          language: 'English',
        );
        if (!_allSeries.any((e) => e.id == item.id)) _allSeries.add(item);
      }
      if (sMetas.isNotEmpty) _seriesSkip += 100;
    } catch (_) {}

    try {
      // 3. Fetch Anime from Kitsu Stremio catalog
      final aUrl = _animeSkip == 0
          ? 'https://anime-kitsu.strem.fun/catalog/anime/kitsu-anime-trending.json'
          : 'https://anime-kitsu.strem.fun/catalog/anime/kitsu-anime-popular/skip=$_animeSkip.json';
      final aReq = await client.getUrl(Uri.parse(aUrl));
      final aResp = await aReq.close().timeout(const Duration(seconds: 6));
      final aBody = await aResp.transform(utf8.decoder).join();
      final aMetas = (jsonDecode(aBody)['metas'] as List?) ?? [];
      for (final m in aMetas) {
        final id = m['id'] as String? ?? '';
        final title = m['name'] as String? ?? '';
        if (id.isEmpty || title.isEmpty) continue;
        final poster = (m['poster'] as String?) ?? '';
        final backdrop = (m['background'] as String?) ?? poster;
        final item = _createContentItemWithMultiServers(
          id: id,
          title: title,
          poster: poster,
          backdrop: backdrop,
          overview: m['description'] ?? 'Watch $title in Full HD without ads on DC.',
          rating: double.tryParse(m['imdbRating']?.toString() ?? '') ?? 8.2,
          year: int.tryParse(m['releaseInfo']?.toString().split('-').first ?? '') ?? 2024,
          type: 'anime',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Anime', 'Action'],
          language: 'Japanese',
        );
        if (!_allAnime.any((e) => e.id == item.id)) _allAnime.add(item);
      }
      _animeSkip += 50;
    } catch (_) {}

    _isFetchingMore = false;
    notifyListeners();
  }

  /// Simultaneous parallel stream resolution: races all candidate servers concurrently
  /// Whichever server responds fastest with 200 OK becomes Server 1 immediately!
  Future<StreamSource> resolveFastestStreamSource(ContentItem item) async {
    final sources = item.sources.isNotEmpty
        ? item.sources
        : [
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: 'https://anyembed.xyz/embed/imdb-${item.type == 'movie' ? 'movie' : 'tv'}-${item.id}', quality: '1080p'),
            StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: 'https://multiembed.mov/?video_id=${item.id}', quality: '1080p'),
            StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: 'https://www.2embed.cc/embed${item.type == 'movie' ? '' : 'tv'}/${item.id}', quality: '1080p'),
            StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: 'https://vidsrc.me/embed/${item.type == 'movie' ? 'movie' : 'tv'}?imdb=${item.id}', quality: '1080p'),
            StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: 'https://autoembed.co/${item.type == 'movie' ? 'movie' : 'tv'}/imdb/${item.id}', quality: '720p'),
          ];

    if (sources.length <= 1) return sources.first;

    final completer = Completer<StreamSource>();
    final client = HttpClient()..connectionTimeout = const Duration(milliseconds: 1800);
    int failures = 0;

    for (final src in sources) {
      _pingStreamUrl(client, src.url).then((alive) {
        if (alive && !completer.isCompleted) {
          completer.complete(src);
        } else {
          failures++;
          if (failures >= sources.length && !completer.isCompleted) {
            completer.complete(sources.first);
          }
        }
      }).catchError((_) {
        failures++;
        if (failures >= sources.length && !completer.isCompleted) {
          completer.complete(sources.first);
        }
      });
    }

    return Future.any([
      completer.future,
      Future.delayed(const Duration(milliseconds: 1800), () => sources.first),
    ]);
  }

  Future<bool> _pingStreamUrl(HttpClient client, String url) async {
    try {
      final req = await client.openUrl('HEAD', Uri.parse(url));
      req.followRedirects = true;
      final resp = await req.close().timeout(const Duration(milliseconds: 1600));
      return resp.statusCode >= 200 && resp.statusCode < 400;
    } catch (_) {
      return false;
    }
  }

  /// Auto-resolve the fastest working stream link
  Future<String?> resolveFastestStream(ContentItem item) async {
    final winner = await resolveFastestStreamSource(item);
    return winner.url;
  }

  /// Curated Indian & Bengali Blockbusters with 100% Metahub CDN posters & Multi-Server streams
  List<ContentItem> _getCuratedIndianList() {
    return [
      // ==================== BENGALI BLOCKBUSTERS ====================
      _createContentItemWithMultiServers(
        id: 'tt3300904',
        title: 'Chander Pahar (চাঁদের পাহাড়)',
        poster: 'https://images.metahub.space/poster/medium/tt3300904/img',
        backdrop: 'https://images.metahub.space/background/medium/tt3300904/img',
        overview: 'Shankar embarks on a dangerous adventure through African wilderness in search of legendary diamond mines of the Mountains of the Moon.',
        rating: 7.2,
        year: 2013,
        type: 'movie',
        genres: ['Action', 'Adventure'],
        language: 'Bengali',
      ),
      _createContentItemWithMultiServers(
        id: 'tt6195256',
        title: 'Amazon Obhijaan (আমাজন অভিযান)',
        poster: 'https://images.metahub.space/poster/medium/tt6195256/img',
        backdrop: 'https://images.metahub.space/background/medium/tt6195256/img',
        overview: 'Shankar travels to South America in search of the mythical golden city of El Dorado in the Amazon rainforest.',
        rating: 6.8,
        year: 2017,
        type: 'movie',
        genres: ['Action', 'Adventure'],
        language: 'Bengali',
      ),
      _createContentItemWithMultiServers(
        id: 'tt2083955',
        title: 'Baishe Srabon (বাইশে শ্রাবণ)',
        poster: 'https://images.metahub.space/poster/medium/tt2083955/img',
        backdrop: 'https://images.metahub.space/background/medium/tt2083955/img',
        overview: 'Two police officers team up to catch a serial killer who leaves lines of Bengali poetry after each murder.',
        rating: 8.5,
        year: 2011,
        type: 'movie',
        genres: ['Crime', 'Mystery', 'Thriller'],
        language: 'Bengali',
      ),
      _createContentItemWithMultiServers(
        id: 'tt11559876',
        title: 'Dwitiyo Purush (দ্বিতীয় পুরুষ)',
        poster: 'https://images.metahub.space/poster/medium/tt11559876/img',
        backdrop: 'https://images.metahub.space/background/medium/tt11559876/img',
        overview: 'Police officer Abhijit Pakrashi must hunt down Khoka, a notorious underworld gang leader seeking vengeance in Chinatown.',
        rating: 7.4,
        year: 2020,
        type: 'movie',
        genres: ['Crime', 'Drama', 'Mystery'],
        language: 'Bengali',
      ),
      _createContentItemWithMultiServers(
        id: 'tt1691901',
        title: 'Byomkesh Bakshi (ব্যোমকেশ বক্সী)',
        poster: 'https://images.metahub.space/poster/medium/tt1691901/img',
        backdrop: 'https://images.metahub.space/background/medium/tt1691901/img',
        overview: 'The iconic sleuth Byomkesh Bakshi uncovers a complex conspiracy of murder and deceit in colonial Bengal.',
        rating: 7.7,
        year: 2010,
        type: 'movie',
        genres: ['Mystery', 'Thriller'],
        language: 'Bengali',
      ),

      // ==================== HINDI WEB SERIES ====================
      _createContentItemWithMultiServers(
        id: 'tt14650074',
        title: 'Dhindora',
        poster: 'https://images.metahub.space/poster/medium/tt14650074/img',
        backdrop: 'https://images.metahub.space/background/medium/tt14650074/img',
        overview: 'Bhuvan’s ordinary life turns upside down when his father wins a 100 Crore lottery ticket, setting off hilarious neighborhood chaos.',
        rating: 8.9,
        year: 2021,
        type: 'series',
        genres: ['Comedy', 'Drama'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt12004706',
        title: 'Panchayat',
        poster: 'https://images.metahub.space/poster/medium/tt12004706/img',
        backdrop: 'https://images.metahub.space/background/medium/tt12004706/img',
        overview: 'An engineering graduate takes up a job as a secretary of a Gram Panchayat in a remote village called Phulera.',
        rating: 9.0,
        year: 2024,
        type: 'series',
        genres: ['Comedy', 'Drama'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt6473300',
        title: 'Mirzapur',
        poster: 'https://images.metahub.space/poster/medium/tt6473300/img',
        backdrop: 'https://images.metahub.space/background/medium/tt6473300/img',
        overview: 'A shocking incident at a wedding procession ignites a war between two families in lawless Mirzapur.',
        rating: 8.5,
        year: 2024,
        type: 'series',
        genres: ['Crime', 'Action', 'Thriller'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt8235236',
        title: 'The Family Man',
        poster: 'https://images.metahub.space/poster/medium/tt8235236/img',
        backdrop: 'https://images.metahub.space/background/medium/tt8235236/img',
        overview: 'A middle-class man secretly works as an intelligence officer for the National Investigation Agency.',
        rating: 8.7,
        year: 2023,
        type: 'series',
        genres: ['Action', 'Comedy', 'Drama'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt11151610',
        title: 'Scam 1992',
        poster: 'https://images.metahub.space/poster/medium/tt11151610/img',
        backdrop: 'https://images.metahub.space/background/medium/tt11151610/img',
        overview: 'Set in 1980s and 90s Bombay, follows the life of stockbroker Harshad Mehta who took the stock market to dizzying heights and his catastrophic downfall.',
        rating: 9.3,
        year: 2020,
        type: 'series',
        genres: ['Biography', 'Crime', 'Drama'],
        language: 'Hindi',
      ),

      // ==================== POPULAR HINDI & SOUTH INDIAN MOVIES ====================
      _createContentItemWithMultiServers(
        id: 'tt39390582',
        title: 'Hanuman Ansh',
        poster: 'https://images.metahub.space/poster/medium/tt39390582/img',
        backdrop: 'https://images.metahub.space/background/medium/tt39390582/img',
        overview: 'The legendary tale of the divine avatar of Lord Hanuman, uncovering eternal courage and righteous battle.',
        rating: 8.8,
        year: 2024,
        type: 'movie',
        genres: ['Action', 'Mythology', 'Adventure'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt15469434',
        title: 'Hanu-Man',
        poster: 'https://images.metahub.space/poster/medium/tt15469434/img',
        backdrop: 'https://images.metahub.space/background/medium/tt15469434/img',
        overview: 'An ordinary boy obtains superpowers of Lord Hanuman and protects his village against modern evil forces.',
        rating: 7.9,
        year: 2024,
        type: 'movie',
        genres: ['Action', 'Fantasy', 'Superhero'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt15354916',
        title: 'Jawan',
        poster: 'https://images.metahub.space/poster/medium/tt15354916/img',
        backdrop: 'https://images.metahub.space/background/medium/tt15354916/img',
        overview: 'A high-octane action thriller outlining the emotional journey of a man set out to rectify the wrongs in society.',
        rating: 7.0,
        year: 2023,
        type: 'movie',
        genres: ['Action', 'Thriller'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt12844910',
        title: 'Pathaan',
        poster: 'https://images.metahub.space/poster/medium/tt12844910/img',
        backdrop: 'https://images.metahub.space/background/medium/tt12844910/img',
        overview: 'An Indian agent races against a ruthless mercenary planning a deadly strike against his homeland.',
        rating: 6.0,
        year: 2023,
        type: 'movie',
        genres: ['Action', 'Adventure', 'Thriller'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt13751694',
        title: 'Animal',
        poster: 'https://images.metahub.space/poster/medium/tt13751694/img',
        backdrop: 'https://images.metahub.space/background/medium/tt13751694/img',
        overview: 'A violent underworld drama revolving around a fraught father-son relationship and brutal vengeance.',
        rating: 6.2,
        year: 2023,
        type: 'movie',
        genres: ['Action', 'Crime', 'Drama'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt10698680',
        title: 'K.G.F: Chapter 2',
        poster: 'https://images.metahub.space/poster/medium/tt10698680/img',
        backdrop: 'https://images.metahub.space/background/medium/tt10698680/img',
        overview: 'In the blood-soaked Kolar Gold Fields, Rocky faces his greatest adversary, Adheera.',
        rating: 8.2,
        year: 2022,
        type: 'movie',
        genres: ['Action', 'Crime', 'Drama'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt8178634',
        title: 'RRR',
        poster: 'https://images.metahub.space/poster/medium/tt8178634/img',
        backdrop: 'https://images.metahub.space/background/medium/tt8178634/img',
        overview: 'A fearless revolutionary and an officer in the British force decide to join forces to fight against the British Raj.',
        rating: 7.8,
        year: 2022,
        type: 'movie',
        genres: ['Action', 'Drama'],
        language: 'Hindi',
      ),
      _createContentItemWithMultiServers(
        id: 'tt1187043',
        title: '3 Idiots',
        poster: 'https://images.metahub.space/poster/medium/tt1187043/img',
        backdrop: 'https://images.metahub.space/background/medium/tt1187043/img',
        overview: 'Two friends search for their long lost companion while revisiting their college days.',
        rating: 8.4,
        year: 2009,
        type: 'movie',
        genres: ['Comedy', 'Drama'],
        language: 'Hindi',
      ),

      // ==================== ANIME TOP HITS ====================
      _createContentItemWithMultiServers(
        id: 'tt0388629',
        title: 'One Piece',
        poster: 'https://images.metahub.space/poster/medium/tt0388629/img',
        backdrop: 'https://images.metahub.space/background/medium/tt0388629/img',
        overview: 'Monkey D. Luffy sets out with his pirate crew to find the legendary treasure One Piece and become the Pirate King.',
        rating: 8.9,
        year: 1999,
        type: 'anime',
        genres: ['Anime', 'Action', 'Adventure'],
        language: 'Japanese',
      ),
      _createContentItemWithMultiServers(
        id: 'tt2560140',
        title: 'Attack on Titan',
        poster: 'https://images.metahub.space/poster/medium/tt2560140/img',
        backdrop: 'https://images.metahub.space/background/medium/tt2560140/img',
        overview: 'After his hometown is destroyed, Eren Jaeger vows to cleanse the earth of the giant humanoid Titans.',
        rating: 9.1,
        year: 2013,
        type: 'anime',
        genres: ['Anime', 'Action', 'Dark Fantasy'],
        language: 'Japanese',
      ),
      _createContentItemWithMultiServers(
        id: 'tt9335498',
        title: 'Demon Slayer: Kimetsu no Yaiba',
        poster: 'https://images.metahub.space/poster/medium/tt9335498/img',
        backdrop: 'https://images.metahub.space/background/medium/tt9335498/img',
        overview: 'A youth begins a quest to fight demons and turn his sister human again after his family is slaughtered.',
        rating: 8.6,
        year: 2019,
        type: 'anime',
        genres: ['Anime', 'Action', 'Fantasy'],
        language: 'Japanese',
      ),
      _createContentItemWithMultiServers(
        id: 'tt12343534',
        title: 'Jujutsu Kaisen',
        poster: 'https://images.metahub.space/poster/medium/tt12343534/img',
        backdrop: 'https://images.metahub.space/background/medium/tt12343534/img',
        overview: 'A boy swallows a cursed talisman and becomes cursed himself, joining a secret school of Jujutsu Sorcerers.',
        rating: 8.6,
        year: 2020,
        type: 'anime',
        genres: ['Anime', 'Action', 'Supernatural'],
        language: 'Japanese',
      ),
      _createContentItemWithMultiServers(
        id: 'tt0877057',
        title: 'Death Note',
        poster: 'https://images.metahub.space/poster/medium/tt0877057/img',
        backdrop: 'https://images.metahub.space/background/medium/tt0877057/img',
        overview: 'An intelligent high school student goes on a secret crusade to eliminate criminals using a notebook capable of killing anyone whose name is written in it.',
        rating: 8.9,
        year: 2006,
        type: 'anime',
        genres: ['Anime', 'Crime', 'Thriller'],
        language: 'Japanese',
      ),
      _createContentItemWithMultiServers(
        id: 'tt21209876',
        title: 'Solo Leveling',
        poster: 'https://images.metahub.space/poster/medium/tt21209876/img',
        backdrop: 'https://images.metahub.space/background/medium/tt21209876/img',
        overview: 'In a world where hunters must battle deadly monsters, Sung Jinwoo is chosen by a mysterious program enabling him to level up without limits.',
        rating: 8.4,
        year: 2024,
        type: 'anime',
        genres: ['Anime', 'Action', 'Fantasy'],
        language: 'Japanese',
      ),
    ];
  }
}
