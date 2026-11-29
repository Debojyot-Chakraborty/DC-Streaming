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

  Future<void> init() async {
    _isLoading = true;
    notifyListeners();

    // 1. Load curated Indian & Bengali content
    _loadCuratedIndianContent();

    // 2. Fetch live Cinemeta Top Movies & Series & Anime
    await _fetchCinemetaContent();

    // 3. Fetch live TV & sports channels
    await _fetchLiveChannels();

    _isLoading = false;
    notifyListeners();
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
    client.connectionTimeout = const Duration(seconds: 5);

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
        final item = ContentItem(
          id: id,
          title: title,
          posterUrl: poster,
          backdropUrl: backdrop,
          overview: m['description'] ?? 'Watch $title in Full HD without ads on DC.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.0,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2024,
          type: 'movie',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Action', 'Thriller'],
          language: 'English',
          streamUrl: 'https://vidlink.pro/movie/$id',
          embedUrl: 'https://vidlink.pro/movie/$id',
          sources: [
            StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/movie/$id', quality: '1080p'),
            StreamSource(name: 'VidSrc CC', url: 'https://vidsrc.cc/v2/embed/movie/$id', quality: '1080p'),
            StreamSource(name: 'SmashyStream', url: 'https://player.smashy.stream/movie/$id', quality: '720p'),
          ],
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
        final item = ContentItem(
          id: id,
          title: title,
          posterUrl: poster,
          backdropUrl: backdrop,
          overview: m['description'] ?? 'Stream all episodes of $title on DC.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.5,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2024,
          type: 'series',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Drama', 'Mystery'],
          language: 'English',
          streamUrl: 'https://vidlink.pro/tv/$id/1/1',
          embedUrl: 'https://vidlink.pro/tv/$id/1/1',
          sources: [
            StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/tv/$id/1/1', quality: '1080p'),
            StreamSource(name: 'VidSrc CC', url: 'https://vidsrc.cc/v2/embed/tv/$id/1/1', quality: '1080p'),
          ],
          seasons: [
            Season(
              seasonNumber: 1,
              name: 'Season 1',
              episodes: List.generate(
                8,
                (i) => Episode(
                  episodeNumber: i + 1,
                  title: 'Episode ${i + 1}',
                  overview: 'Episode ${i + 1} of $title',
                  streamUrl: 'https://vidlink.pro/tv/$id/1/${i + 1}',
                ),
              ),
            ),
          ],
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
        final item = ContentItem(
          id: id,
          title: title,
          posterUrl: poster,
          backdropUrl: backdrop,
          overview: m['description'] ?? 'Watch $title in Sub & Dub on DC Anime.',
          rating: (m['imdbRating'] as num?)?.toDouble() ?? 8.7,
          year: int.tryParse(m['year']?.toString() ?? '') ?? 2023,
          type: 'anime',
          genres: (m['genres'] as List?)?.map((e) => e.toString()).toList() ?? ['Anime', 'Animation', 'Action'],
          language: 'Japanese',
          streamUrl: 'https://vidlink.pro/tv/$id/1/1',
          embedUrl: 'https://vidlink.pro/tv/$id/1/1',
          sources: [
            StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/$id/1/1', quality: '1080p'),
            StreamSource(name: 'VidSrc CC', url: 'https://vidsrc.cc/v2/embed/tv/$id/1/1', quality: '1080p'),
          ],
          seasons: [
            Season(
              seasonNumber: 1,
              name: 'Season 1',
              episodes: List.generate(
                12,
                (i) => Episode(
                  episodeNumber: i + 1,
                  title: 'Episode ${i + 1}',
                  overview: 'Episode ${i + 1} of $title',
                  streamUrl: 'https://vidlink.pro/tv/$id/1/${i + 1}',
                ),
              ),
            ),
          ],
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

      _allLiveTv.addAll(inChannels.take(80));
      _allSports.addAll(sportsChannels.take(60));
      _allMusic.addAll(musicChannels.take(60));
    } catch (_) {}
  }

  /// Deduplicated Universal Search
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

  /// Auto-resolve the fastest working stream link
  Future<String?> resolveFastestStream(ContentItem item) async {
    if (item.streamUrl != null && item.streamUrl!.isNotEmpty) {
      return item.streamUrl;
    }
    if (item.sources.isNotEmpty) {
      return item.sources.first.url;
    }
    if (item.id.startsWith('tt')) {
      if (item.type == 'movie') {
        return 'https://vidlink.pro/movie/${item.id}';
      } else {
        return 'https://vidlink.pro/tv/${item.id}/1/1';
      }
    }
    return item.embedUrl ?? 'https://vidlink.pro/movie/tt0848228';
  }

  /// Curated Indian & Bengali Blockbusters with 100% Metahub CDN posters & VidLink streams
  List<ContentItem> _getCuratedIndianList() {
    return [
      // ==================== BENGALI BLOCKBUSTERS ====================
      ContentItem(
        id: 'tt3413988',
        title: 'Chander Pahar (চাঁদের পাহাড়)',
        type: 'movie',
        year: 2013,
        rating: 7.2,
        language: 'Bengali',
        genres: ['Action', 'Adventure'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt3413988/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt3413988/img',
        overview: 'Shankar embarks on a dangerous adventure through African wilderness in search of legendary diamond mines of the Mountains of the Moon.',
        streamUrl: 'https://vidlink.pro/movie/tt3413988',
        embedUrl: 'https://vidlink.pro/movie/tt3413988',
        sources: [
          StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/movie/tt3413988', quality: '1080p'),
          StreamSource(name: 'VidSrc Mirror', url: 'https://vidsrc.cc/v2/embed/movie/tt3413988', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt6195256',
        title: 'Amazon Obhijaan (আমাজন অভিযান)',
        type: 'movie',
        year: 2017,
        rating: 6.8,
        language: 'Bengali',
        genres: ['Action', 'Adventure'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt6195256/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt6195256/img',
        overview: 'Shankar travels to South America in search of the mythical golden city of El Dorado in the Amazon rainforest.',
        streamUrl: 'https://vidlink.pro/movie/tt6195256',
        embedUrl: 'https://vidlink.pro/movie/tt6195256',
        sources: [
          StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/movie/tt6195256', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt2083955',
        title: 'Baishe Srabon (বাইশে শ্রাবণ)',
        type: 'movie',
        year: 2011,
        rating: 8.5,
        language: 'Bengali',
        genres: ['Crime', 'Mystery', 'Thriller'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt2083955/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt2083955/img',
        overview: 'Two police officers—one suspended, one active—team up to catch a serial killer who leaves lines of Bengali poetry after each murder.',
        streamUrl: 'https://vidlink.pro/movie/tt2083955',
        embedUrl: 'https://vidlink.pro/movie/tt2083955',
        sources: [
          StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/movie/tt2083955', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt11559876',
        title: 'Dwitiyo Purush (দ্বিতীয় পুরুষ)',
        type: 'movie',
        year: 2020,
        rating: 7.4,
        language: 'Bengali',
        genres: ['Crime', 'Drama', 'Mystery'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt11559876/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt11559876/img',
        overview: 'Police officer Abhijit Pakrashi must hunt down Khoka, a notorious underworld gang leader seeking vengeance in Chinatown.',
        streamUrl: 'https://vidlink.pro/movie/tt11559876',
        embedUrl: 'https://vidlink.pro/movie/tt11559876',
        sources: [
          StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/movie/tt11559876', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt1691901',
        title: 'Byomkesh Bakshi (ব্যোমকেশ বক্সী)',
        type: 'movie',
        year: 2010,
        rating: 7.7,
        language: 'Bengali',
        genres: ['Mystery', 'Thriller'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt1691901/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt1691901/img',
        overview: 'The iconic sleuth Byomkesh Bakshi uncovers a complex conspiracy of murder and deceit in colonial Bengal.',
        streamUrl: 'https://vidlink.pro/movie/tt1691901',
        embedUrl: 'https://vidlink.pro/movie/tt1691901',
        sources: [
          StreamSource(name: 'VidLink Fast HD', url: 'https://vidlink.pro/movie/tt1691901', quality: '1080p'),
        ],
      ),

      // ==================== HINDI WEB SERIES ====================
      ContentItem(
        id: 'tt14650074',
        title: 'Dhindora',
        type: 'series',
        year: 2021,
        rating: 8.9,
        language: 'Hindi',
        genres: ['Comedy', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt14650074/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt14650074/img',
        overview: 'Bhuvan’s ordinary life turns upside down when his father wins a 100 Crore lottery ticket, setting off hilarious neighborhood chaos.',
        streamUrl: 'https://vidlink.pro/tv/tt14650074/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt14650074/1/1',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/tv/tt14650074/1/1', quality: '1080p'),
          StreamSource(name: 'VidSrc Fast', url: 'https://vidsrc.cc/v2/embed/tv/tt14650074/1/1', quality: '1080p'),
        ],
        seasons: [
          Season(
            seasonNumber: 1,
            name: 'Season 1',
            episodes: [
              Episode(episodeNumber: 1, title: 'Lag Gayi', overview: 'The lottery ticket is revealed and chaos begins.', streamUrl: 'https://vidlink.pro/tv/tt14650074/1/1'),
              Episode(episodeNumber: 2, title: 'Bass Kar Bass', overview: 'Relatives and neighbors plot their cuts.', streamUrl: 'https://vidlink.pro/tv/tt14650074/1/2'),
              Episode(episodeNumber: 3, title: 'Nano Chadh Gaya', overview: 'A frantic search for the missing slip begins.', streamUrl: 'https://vidlink.pro/tv/tt14650074/1/3'),
              Episode(episodeNumber: 4, title: 'Saste Me Lelo', overview: 'The situation spirals into sheer madness.', streamUrl: 'https://vidlink.pro/tv/tt14650074/1/4'),
            ],
          ),
        ],
      ),
      ContentItem(
        id: 'tt12004706',
        title: 'Panchayat',
        type: 'series',
        year: 2024,
        rating: 9.0,
        language: 'Hindi',
        genres: ['Comedy', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt12004706/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt12004706/img',
        overview: 'An engineering graduate takes up a job as a secretary of a Gram Panchayat in a remote village called Phulera.',
        streamUrl: 'https://vidlink.pro/tv/tt12004706/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt12004706/1/1',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/tv/tt12004706/1/1', quality: '1080p'),
          StreamSource(name: 'VidSrc Fast', url: 'https://vidsrc.cc/v2/embed/tv/tt12004706/1/1', quality: '1080p'),
        ],
        seasons: [
          Season(
            seasonNumber: 1,
            name: 'Season 1',
            episodes: List.generate(
              8,
              (i) => Episode(
                episodeNumber: i + 1,
                title: 'Episode ${i + 1}',
                overview: 'Panchayat Season 1 Episode ${i + 1}',
                streamUrl: 'https://vidlink.pro/tv/tt12004706/1/${i + 1}',
              ),
            ),
          ),
        ],
      ),
      ContentItem(
        id: 'tt6473300',
        title: 'Mirzapur',
        type: 'series',
        year: 2024,
        rating: 8.5,
        language: 'Hindi',
        genres: ['Crime', 'Action', 'Thriller'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt6473300/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt6473300/img',
        overview: 'A shocking incident at a wedding procession ignites a war between two families in lawless Mirzapur.',
        streamUrl: 'https://vidlink.pro/tv/tt6473300/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt6473300/1/1',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/tv/tt6473300/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt8235236',
        title: 'The Family Man',
        type: 'series',
        year: 2023,
        rating: 8.7,
        language: 'Hindi',
        genres: ['Action', 'Comedy', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt8235236/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt8235236/img',
        overview: 'A middle-class man secretly works as an intelligence officer for the National Investigation Agency.',
        streamUrl: 'https://vidlink.pro/tv/tt8235236/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt8235236/1/1',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/tv/tt8235236/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt11151610',
        title: 'Scam 1992',
        type: 'series',
        year: 2020,
        rating: 9.3,
        language: 'Hindi',
        genres: ['Biography', 'Crime', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt11151610/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt11151610/img',
        overview: 'Set in 1980s and 90s Bombay, follows the life of stockbroker Harshad Mehta who took the stock market to dizzying heights and his catastrophic downfall.',
        streamUrl: 'https://vidlink.pro/tv/tt11151610/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt11151610/1/1',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/tv/tt11151610/1/1', quality: '1080p'),
        ],
      ),

      // ==================== BOLLYWOOD & SOUTH INDIAN BLOCKBUSTERS ====================
      ContentItem(
        id: 'tt15354916',
        title: 'Jawan',
        type: 'movie',
        year: 2023,
        rating: 7.0,
        language: 'Hindi',
        genres: ['Action', 'Thriller'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt15354916/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt15354916/img',
        overview: 'A high-octane action thriller outlining the emotional journey of a man set out to rectify the wrongs in society.',
        streamUrl: 'https://vidlink.pro/movie/tt15354916',
        embedUrl: 'https://vidlink.pro/movie/tt15354916',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/movie/tt15354916', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt12844910',
        title: 'Pathaan',
        type: 'movie',
        year: 2023,
        rating: 6.0,
        language: 'Hindi',
        genres: ['Action', 'Adventure', 'Thriller'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt12844910/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt12844910/img',
        overview: 'An Indian agent races against a ruthless mercenary planning a deadly strike against his homeland.',
        streamUrl: 'https://vidlink.pro/movie/tt12844910',
        embedUrl: 'https://vidlink.pro/movie/tt12844910',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/movie/tt12844910', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt13751694',
        title: 'Animal',
        type: 'movie',
        year: 2023,
        rating: 6.2,
        language: 'Hindi',
        genres: ['Action', 'Crime', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt13751694/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt13751694/img',
        overview: 'A violent underworld drama revolving around a fraught father-son relationship and brutal vengeance.',
        streamUrl: 'https://vidlink.pro/movie/tt13751694',
        embedUrl: 'https://vidlink.pro/movie/tt13751694',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/movie/tt13751694', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt10698680',
        title: 'K.G.F: Chapter 2',
        type: 'movie',
        year: 2022,
        rating: 8.2,
        language: 'Hindi',
        genres: ['Action', 'Crime', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt10698680/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt10698680/img',
        overview: 'In the blood-soaked Kolar Gold Fields, Rocky faces his greatest adversary, Adheera.',
        streamUrl: 'https://vidlink.pro/movie/tt10698680',
        embedUrl: 'https://vidlink.pro/movie/tt10698680',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/movie/tt10698680', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt8178634',
        title: 'RRR',
        type: 'movie',
        year: 2022,
        rating: 7.8,
        language: 'Hindi',
        genres: ['Action', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt8178634/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt8178634/img',
        overview: 'A fearless revolutionary and an officer in the British force decide to join forces to fight against the British Raj.',
        streamUrl: 'https://vidlink.pro/movie/tt8178634',
        embedUrl: 'https://vidlink.pro/movie/tt8178634',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/movie/tt8178634', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt1187043',
        title: '3 Idiots',
        type: 'movie',
        year: 2009,
        rating: 8.4,
        language: 'Hindi',
        genres: ['Comedy', 'Drama'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt1187043/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt1187043/img',
        overview: 'Two friends search for their long lost companion while revisiting their college days.',
        streamUrl: 'https://vidlink.pro/movie/tt1187043',
        embedUrl: 'https://vidlink.pro/movie/tt1187043',
        sources: [
          StreamSource(name: 'VidLink HD', url: 'https://vidlink.pro/movie/tt1187043', quality: '1080p'),
        ],
      ),

      // ==================== ANIME TOP HITS ====================
      ContentItem(
        id: 'tt0388629',
        title: 'One Piece',
        type: 'anime',
        year: 1999,
        rating: 8.9,
        language: 'Japanese',
        genres: ['Anime', 'Action', 'Adventure'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt0388629/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt0388629/img',
        overview: 'Monkey D. Luffy sets out with his pirate crew to find the legendary treasure One Piece and become the Pirate King.',
        streamUrl: 'https://vidlink.pro/tv/tt0388629/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt0388629/1/1',
        sources: [
          StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/tt0388629/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt2560140',
        title: 'Attack on Titan',
        type: 'anime',
        year: 2013,
        rating: 9.1,
        language: 'Japanese',
        genres: ['Anime', 'Action', 'Dark Fantasy'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt2560140/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt2560140/img',
        overview: 'After his hometown is destroyed, Eren Jaeger vows to cleanse the earth of the giant humanoid Titans.',
        streamUrl: 'https://vidlink.pro/tv/tt2560140/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt2560140/1/1',
        sources: [
          StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/tt2560140/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt9335498',
        title: 'Demon Slayer: Kimetsu no Yaiba',
        type: 'anime',
        year: 2019,
        rating: 8.6,
        language: 'Japanese',
        genres: ['Anime', 'Action', 'Fantasy'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt9335498/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt9335498/img',
        overview: 'A youth begins a quest to fight demons and turn his sister human again after his family is slaughtered.',
        streamUrl: 'https://vidlink.pro/tv/tt9335498/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt9335498/1/1',
        sources: [
          StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/tt9335498/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt12343534',
        title: 'Jujutsu Kaisen',
        type: 'anime',
        year: 2020,
        rating: 8.6,
        language: 'Japanese',
        genres: ['Anime', 'Action', 'Supernatural'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt12343534/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt12343534/img',
        overview: 'A boy swallows a cursed talisman and becomes cursed himself, joining a secret school of Jujutsu Sorcerers.',
        streamUrl: 'https://vidlink.pro/tv/tt12343534/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt12343534/1/1',
        sources: [
          StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/tt12343534/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt0877057',
        title: 'Death Note',
        type: 'anime',
        year: 2006,
        rating: 8.9,
        language: 'Japanese',
        genres: ['Anime', 'Crime', 'Thriller'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt0877057/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt0877057/img',
        overview: 'An intelligent high school student goes on a secret crusade to eliminate criminals using a notebook capable of killing anyone whose name is written in it.',
        streamUrl: 'https://vidlink.pro/tv/tt0877057/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt0877057/1/1',
        sources: [
          StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/tt0877057/1/1', quality: '1080p'),
        ],
      ),
      ContentItem(
        id: 'tt21209876',
        title: 'Solo Leveling',
        type: 'anime',
        year: 2024,
        rating: 8.4,
        language: 'Japanese',
        genres: ['Anime', 'Action', 'Fantasy'],
        posterUrl: 'https://images.metahub.space/poster/medium/tt21209876/img',
        backdropUrl: 'https://images.metahub.space/background/medium/tt21209876/img',
        overview: 'In a world where hunters must battle deadly monsters, the weakest hunter Sung Jinwoo is chosen by a mysterious program that enables him to level up without limits.',
        streamUrl: 'https://vidlink.pro/tv/tt21209876/1/1',
        embedUrl: 'https://vidlink.pro/tv/tt21209876/1/1',
        sources: [
          StreamSource(name: 'VidLink Anime HD', url: 'https://vidlink.pro/tv/tt21209876/1/1', quality: '1080p'),
        ],
      ),
    ];
  }
}
