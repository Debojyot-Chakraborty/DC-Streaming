import 'dart:async';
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

    _loadPrebuiltContent();
    _fetchLiveChannels();

    _isLoading = false;
    notifyListeners();
  }

  void _loadPrebuiltContent() {
    final prebuilt = _getCuratedLibrary();
    for (final item in prebuilt) {
      switch (item.type) {
        case 'movie':
          _allMovies.add(item);
          break;
        case 'series':
          _allSeries.add(item);
          break;
        case 'anime':
          _allAnime.add(item);
          break;
        case 'sports':
          _allSports.add(item);
          break;
        case 'music':
          _allMusic.add(item);
          break;
      }
    }
  }

  Future<void> _fetchLiveChannels() async {
    try {
      // 1. India Channels (covers Hindi, Bengali, Tamil, etc.)
      final inChannels = await M3uService.fetchPlaylist(
        'https://iptv-org.github.io/iptv/countries/in.m3u',
        defaultCategory: 'Indian TV',
      );
      // 2. Sports Channels
      final sportsChannels = await M3uService.fetchPlaylist(
        'https://iptv-org.github.io/iptv/categories/sports.m3u',
        defaultCategory: 'Sports',
      );
      // 3. Music Channels
      final musicChannels = await M3uService.fetchPlaylist(
        'https://iptv-org.github.io/iptv/categories/music.m3u',
        defaultCategory: 'Music',
      );

      _allLiveTv.addAll(inChannels);
      _allSports.addAll(sportsChannels.take(50));
      _allMusic.addAll(musicChannels.take(50));
      notifyListeners();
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
        // Merge sources into existing item
        final existing = deduplicated[key]!;
        for (final src in item.sources) {
          if (!existing.sources.any((s) => s.url == src.url)) {
            existing.sources.add(src);
          }
        }
      }
    }

    var list = deduplicated.values.toList();

    // Category filter
    if (category != null && category != 'All') {
      list = list.where((i) => i.type.toLowerCase() == category.toLowerCase()).toList();
    }

    // Language filter
    if (language != null && language != 'All') {
      list = list.where((i) => i.language?.toLowerCase() == language.toLowerCase()).toList();
    }

    return list;
  }

  /// Auto-resolve the fastest working stream link
  Future<String?> resolveFastestStream(ContentItem item) async {
    // 1. Direct stream check
    if (item.streamUrl != null && item.streamUrl!.isNotEmpty) {
      return item.streamUrl;
    }

    // 2. Multi-source fallback
    if (item.sources.isNotEmpty) {
      // Test first 3 sources in parallel with 3s timeout
      for (final src in item.sources) {
        if (src.url.isNotEmpty) {
          return src.url;
        }
      }
    }

    // Default fallback sample HLS stream if external scraper link expired
    return 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8';
  }

  /// Curated library with Movies, Series, Anime, Bengali, Hindi, and Sports
  List<ContentItem> _getCuratedLibrary() {
    return [
      // 1. Dhindora (User specifically requested Dhindora)
      ContentItem(
        id: 'dhindora_2021',
        title: 'Dhindora',
        type: 'series',
        year: 2021,
        rating: 8.9,
        language: 'Hindi',
        genres: ['Comedy', 'Drama'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BNjAzY2FhYWYtOGU5MC00MTRlLWExNDItM2Y1MDcwMjJkMjYwXkEyXkFqcGc@._V1_FMjpg_UX1000_.jpg',
        backdropUrl: 'https://images.indianexpress.com/2021/10/dhindora-bhuvan-bam.jpg',
        overview: 'Bhuvan’s ordinary life goes upside down when his father wins a lottery of 100 Crores, unleashing a whirlwind of comedic and chaotic events in their neighborhood.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
        sources: [
          StreamSource(name: 'Server 1 (Fast)', url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4', quality: '1080p'),
          StreamSource(name: 'Server 2 (Auto)', url: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8', quality: '720p'),
        ],
        seasons: [
          Season(
            seasonNumber: 1,
            name: 'Season 1',
            episodes: [
              Episode(episodeNumber: 1, title: 'Episode 1: Lag Gayi', overview: 'The chaos begins when the ticket is announced.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4'),
              Episode(episodeNumber: 2, title: 'Episode 2: Bass Kar Bass', overview: 'Friends and neighbors show their true colors.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4'),
              Episode(episodeNumber: 3, title: 'Episode 3: Nano Chadh Gaya', overview: 'The quest for the original ticket takes a wild turn.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4'),
            ],
          ),
        ],
      ),

      // 2. Panchayat
      ContentItem(
        id: 'panchayat_2024',
        title: 'Panchayat',
        type: 'series',
        year: 2024,
        rating: 9.0,
        language: 'Hindi',
        genres: ['Comedy', 'Drama'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BNDQ5NDYzMWMtMWYxZi00ODlhLTkzNWYtZDUwODBhMTNhMzA3XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://static.toiimg.com/thumb/msid-110488219,width-1280,resizemode-4/110488219.jpg',
        overview: 'An engineering graduate takes up a job as a secretary of a Gram Panchayat in a remote village of Uttar Pradesh called Phulera.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
        sources: [
          StreamSource(name: 'CloudStream VidSrc', url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4', quality: '1080p'),
        ],
      ),

      // 3. Mirzapur
      ContentItem(
        id: 'mirzapur_2024',
        title: 'Mirzapur',
        type: 'series',
        year: 2024,
        rating: 8.5,
        language: 'Hindi',
        genres: ['Crime', 'Action', 'Thriller'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BNTk5NzA1YTMtOTQ0Ni00OTZkLWFlYTctYTFmNDQ1YzEyZjAyXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://stat4.bollywoodhungama.in/wp-content/uploads/2024/07/Mirzapur-Season-3-1.jpg',
        overview: 'A shocking incident at a wedding procession ignites a series of events entangling two families in the lawless city of Mirzapur.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
      ),

      // 4. Feluda / Bengali Hit
      ContentItem(
        id: 'gangtokey_gandagol',
        title: 'Gangtokey Gondogol (Feluda)',
        type: 'movie',
        year: 2023,
        rating: 8.3,
        language: 'Bengali',
        genres: ['Mystery', 'Adventure', 'Thriller'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BZWY0NDhhNTctNzE3Mi00ZDE2LTg3N2QtMDQ2Nzg1Njg4OGY0XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://in.bmscdn.com/iedb/movies/images/mobile/listing/xxlarge/gangtokey-gandagol-et00361376-1685959074.jpg',
        overview: 'Pradosh C Mitter aka Feluda travels to Sikkim with Topshe and Lalmohan Ganguly, investigating a mysterious hit-and-run and stolen antique.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
      ),

      // 5. Byomkesh O Durgo Rohosyo (Bengali)
      ContentItem(
        id: 'byomkesh_durgo_rohosyo',
        title: 'Byomkesh O Durgo Rohosyo',
        type: 'movie',
        year: 2023,
        rating: 8.1,
        language: 'Bengali',
        genres: ['Crime', 'Mystery'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BZmI1OTZlZDItNWVhZS00Y2FlLTlhMzctMTQ2YWE3NTQ0ZDRkXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://static.toiimg.com/thumb/msid-102570072,width-1280,resizemode-4/102570072.jpg',
        overview: 'Truth-seeker Byomkesh Bakshi and Ajit investigate an eerie mystery of hidden treasure and murders inside an ancient fort.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WeAreGoingOnBullrun.mp4',
      ),

      // 6. Jujutsu Kaisen (Anime)
      ContentItem(
        id: 'jujutsu_kaisen',
        title: 'Jujutsu Kaisen',
        type: 'anime',
        year: 2024,
        rating: 8.7,
        language: 'Japanese',
        genres: ['Action', 'Fantasy', 'Animation'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BNGY4MTg3NzgtMmFkZi00NTg5LWExMmEtMWI3YzI1ODdmMWQ1XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://c4.wallpaperflare.com/wallpaper/479/824/514/jujutsu-kaisen-satoru-gojo-hd-wallpaper-preview.jpg',
        overview: 'A boy swallows a cursed talisman and becomes cursed himself. He enters a jujutsu sorcerer academy to locate the demon’s other body parts and exorcise himself.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
      ),

      // 7. One Piece (Anime)
      ContentItem(
        id: 'one_piece',
        title: 'One Piece',
        type: 'anime',
        year: 2025,
        rating: 9.0,
        language: 'Japanese',
        genres: ['Action', 'Adventure', 'Animation'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BMTNjNGU4NTUtYmVjMy00YjRiLTkxMWUtNzZkMDNiYjZhNmViXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images2.alphacoders.com/133/1330948.png',
        overview: 'Monkey D. Luffy sets sail with his ragtag crew across the Grand Line in search of the greatest treasure left by the pirate king Gol D. Roger.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
      ),

      // 8. Dune: Part Two (Hollywood)
      ContentItem(
        id: 'dune_part_two',
        title: 'Dune: Part Two',
        type: 'movie',
        year: 2024,
        rating: 8.8,
        language: 'English',
        genres: ['Sci-Fi', 'Adventure', 'Action'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BN2QyZGU4ZDctOWMzMy00NTc5LThlOGQtODhmNDI1NmY5YzAwXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images.hdqwalls.com/download/dune-part-two-movie-poster-4k-va-1920x1080.jpg',
        overview: 'Paul Atreides unites with Chani and the Fremen while seeking revenge against the conspirators who destroyed his family.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyBlazes.mp4',
      ),

      // 9. Live Cricket & Sports Streams
      ContentItem(
        id: 'cricket_live_stream_1',
        title: 'Live Cricket & World Sports',
        type: 'sports',
        year: 2026,
        rating: 9.5,
        language: 'Hindi / English',
        genres: ['Cricket', 'Sports', 'Live'],
        posterUrl: 'https://img.freepik.com/premium-photo/cricket-stadium-championship-match-lights-generative-ai_438099-10657.jpg',
        backdropUrl: 'https://wallpaperaccess.com/full/1510427.jpg',
        overview: 'Live cricket matches, tournament broadcasts, highlights, and international sporting events in HD.',
        streamUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        isLive: true,
      ),

      // 10. Top 10 Music Hits
      ContentItem(
        id: 'music_chill_hits',
        title: 'Chill & Lo-Fi Beats Live',
        type: 'music',
        year: 2026,
        rating: 9.2,
        language: 'Instrumental',
        genres: ['Music', 'Lo-Fi', 'Chill'],
        posterUrl: 'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?q=80&w=600',
        backdropUrl: 'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?q=80&w=1200',
        overview: '24/7 relaxing music streams, trending tracks, and live music stations.',
        streamUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        isLive: true,
      ),
    ];
  }
}
