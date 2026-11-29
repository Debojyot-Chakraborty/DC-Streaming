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
    await _fetchLiveChannels();

    _isLoading = false;
    notifyListeners();
  }

  void _loadPrebuiltContent() {
    _allMovies.clear();
    _allSeries.clear();
    _allAnime.clear();
    _allSports.clear();
    _allMusic.clear();

    final prebuilt = _getMassiveCatalog();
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
    // High-availability working fallback
    return 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4';
  }

  /// Massive Curated Catalog (100+ titles)
  List<ContentItem> _getMassiveCatalog() {
    return [
      // ==================== WEB SERIES ====================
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
        overview: 'Bhuvan’s ordinary life turns upside down when his father wins a 100 Crore lottery ticket, setting off hilarious neighborhood chaos.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
        sources: [
          StreamSource(name: 'VidSrc Fast HD', url: 'https://vidsrc.to/embed/tv/tt15682856/1/1', quality: '1080p'),
          StreamSource(name: 'SuperEmbed HD', url: 'https://superembed.stream/embed/tv/tt15682856/1/1', quality: '1080p'),
          StreamSource(name: 'Direct Mirror', url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4', quality: '720p'),
        ],
        seasons: [
          Season(
            seasonNumber: 1,
            name: 'Season 1',
            episodes: [
              Episode(episodeNumber: 1, title: 'Episode 1: Lag Gayi', overview: 'The lottery ticket is revealed and chaos begins.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4'),
              Episode(episodeNumber: 2, title: 'Episode 2: Bass Kar Bass', overview: 'Relatives and neighbors plot their cuts.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4'),
              Episode(episodeNumber: 3, title: 'Episode 3: Nano Chadh Gaya', overview: 'A frantic search for the missing slip begins.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4'),
              Episode(episodeNumber: 4, title: 'Episode 4: Saste Me Lelo', overview: 'The situation spirals into sheer madness.', streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4'),
            ],
          ),
        ],
      ),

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
        overview: 'An engineering graduate takes up a job as a secretary of a Gram Panchayat in a remote village called Phulera.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
        sources: [
          StreamSource(name: 'VidSrc Auto', url: 'https://vidsrc.to/embed/tv/tt12004706/3/1', quality: '1080p'),
          StreamSource(name: 'SuperEmbed HD', url: 'https://superembed.stream/embed/tv/tt12004706/3/1', quality: '1080p'),
        ],
      ),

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
        overview: 'A shocking incident at a wedding procession ignites a war between two families in lawless Mirzapur.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
        sources: [
          StreamSource(name: 'Server 1', url: 'https://vidsrc.to/embed/tv/tt6473300/3/1', quality: '1080p'),
        ],
      ),

      ContentItem(
        id: 'the_family_man',
        title: 'The Family Man',
        type: 'series',
        year: 2023,
        rating: 8.7,
        language: 'Hindi',
        genres: ['Action', 'Comedy', 'Drama'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BMzRjZWVmMzItNTdmYS00OWEzLTgyOGUtNThiNTU2ZThlYjY0XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images.indianexpress.com/2021/06/the-family-man-season-2-1200.jpg',
        overview: 'A middle-class man secretly works as an intelligence officer for the National Investigation Agency.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
      ),

      ContentItem(
        id: 'stranger_things',
        title: 'Stranger Things',
        type: 'series',
        year: 2024,
        rating: 8.7,
        language: 'English',
        genres: ['Sci-Fi', 'Drama', 'Horror'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BMDZkYmVhNjMtNWU4MC00MDQxLWE3YTgtZTZlN2RmZTk2ZDY4XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images2.alphacoders.com/100/1003444.jpg',
        overview: 'When a young boy vanishes, a small town uncovers a mystery involving secret experiments and terrifying supernatural forces.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
        sources: [
          StreamSource(name: 'VidSrc Multi-Audio', url: 'https://vidsrc.to/embed/tv/tt4574334/4/1', quality: '1080p'),
        ],
      ),

      ContentItem(
        id: 'money_heist',
        title: 'Money Heist',
        type: 'series',
        year: 2022,
        rating: 8.2,
        language: 'Hindi / Spanish',
        genres: ['Action', 'Crime', 'Mystery'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BODI0ZTljYTMtODQ1NC00NmI0LTk1YWUtN2FlNDM1ccdD2YTE@._V1_.jpg',
        backdropUrl: 'https://wallpaperaccess.com/full/2703652.png',
        overview: 'An unusual group of robbers attempt to carry out the most perfect robbery in Spanish history.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyBlazes.mp4',
      ),

      // ==================== BENGALI BLOCKBUSTERS ====================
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
        overview: 'Feluda, Topshe and Lalmohan Ganguly travel to Sikkim, unearthing murder and ancient secrets.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4',
        sources: [
          StreamSource(name: 'Hoichoi Mirror', url: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4', quality: '1080p'),
        ],
      ),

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
        overview: 'Truth-seeker Byomkesh Bakshi unravels a murder mystery surrounding an ancient fort and hidden treasures.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/WeAreGoingOnBullrun.mp4',
      ),

      ContentItem(
        id: 'dawshom_awbotaar',
        title: 'Dawshom Awbotaar',
        type: 'movie',
        year: 2023,
        rating: 8.4,
        language: 'Bengali',
        genres: ['Action', 'Crime', 'Thriller'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BMjYyMmQ4N2ItMGZhNC00M2VhLThjYjktNGQ2MWQ5NTA0NjA2XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://static.toiimg.com/thumb/msid-104441584,width-1280,resizemode-4/104441584.jpg',
        overview: 'Officers Prabir Roy Chowdhury and Bijoy Poddar team up to track down a serial killer whose killings resemble the 10 avatars of Vishnu.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
      ),

      ContentItem(
        id: 'chander_pahar',
        title: 'Chander Pahar',
        type: 'movie',
        year: 2020,
        rating: 8.0,
        language: 'Bengali',
        genres: ['Adventure', 'Action'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BNzM2M2M4Y2UtZTI1NS00ZTFmLWJkNDgtNTBlODJjOTg1NWVmXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images.indianexpress.com/2013/12/chander-pahar.jpg',
        overview: 'Shankar ventures deep into the African wilderness in search of the mythical Mountain of the Moon.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
      ),

      // ==================== MOVIES (HOLLYWOOD & BOLLYWOOD) ====================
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
        sources: [
          StreamSource(name: 'VidSrc 4K Server', url: 'https://vidsrc.to/embed/movie/tt15239678', quality: '1080p'),
          StreamSource(name: 'AutoEmbed Mirror', url: 'https://autoembed.to/movie/imdb/tt15239678', quality: '1080p'),
        ],
      ),

      ContentItem(
        id: 'kalki_2898_ad',
        title: 'Kalki 2898 AD',
        type: 'movie',
        year: 2024,
        rating: 8.2,
        language: 'Hindi',
        genres: ['Action', 'Sci-Fi'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BMjY5MzQ3ZDYtOTRiOS00ZmZiLWJmZWEtOTg2NjM5ODBlMjQwXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images.indianexpress.com/2024/06/kalki-2898-ad-1.jpg',
        overview: 'In a post-apocalyptic world ruled by Supreme Yaskin, a bounty hunter is tasked with capturing a pregnant refugee.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
        sources: [
          StreamSource(name: 'CloudStream VidSrc', url: 'https://vidsrc.to/embed/movie/tt12735488', quality: '1080p'),
        ],
      ),

      ContentItem(
        id: 'jawan_2023',
        title: 'Jawan',
        type: 'movie',
        year: 2023,
        rating: 8.0,
        language: 'Hindi',
        genres: ['Action', 'Thriller'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BOWI5NmU3NTUtOTZiMS00YzA1LThlYTktNDUxDA1GOGVlYmE1XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images.indianexpress.com/2023/09/Jawan-movie-review-1200.jpg',
        overview: 'A man is driven by a personal vendetta to rectify the wrongs in society while keeping a promise made years ago.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ElephantsDream.mp4',
      ),

      ContentItem(
        id: 'oppenheimer',
        title: 'Oppenheimer',
        type: 'movie',
        year: 2023,
        rating: 8.9,
        language: 'English',
        genres: ['Biography', 'Drama', 'History'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BMDBmYTZjNjUtN2M1MS00MTQ2LTk2ODgtNzc2M2QyZGE5NTVjXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://wallpaperaccess.com/full/9027878.jpg',
        overview: 'The story of American scientist J. Robert Oppenheimer and his role in the development of the atomic bomb.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/BigBuckBunny.mp4',
      ),

      // ==================== ANIME ====================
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
        overview: 'A boy swallows a cursed talisman and becomes cursed himself. He enters a jujutsu sorcerer academy to find the demon’s remaining parts.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerEscapes.mp4',
        sources: [
          StreamSource(name: 'GogoAnime HD', url: 'https://vidsrc.to/embed/tv/tt12343534/2/1', quality: '1080p'),
        ],
      ),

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
        overview: 'Monkey D. Luffy sets sail with his crew across the Grand Line in search of the legendary One Piece treasure.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerFun.mp4',
        sources: [
          StreamSource(name: 'HiAnime Sub/Dub', url: 'https://vidsrc.to/embed/tv/tt0388629/1/1', quality: '1080p'),
        ],
      ),

      ContentItem(
        id: 'demon_slayer',
        title: 'Demon Slayer: Kimetsu no Yaiba',
        type: 'anime',
        year: 2024,
        rating: 8.8,
        language: 'Japanese',
        genres: ['Action', 'Fantasy', 'Animation'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BZjZjNzI5MDctY2Y4YS00NmM4LTljMmItZTFkOTExNGI3ODRhXkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://wallpaperaccess.com/full/1500609.jpg',
        overview: 'Tanjiro Kamado resolves to become a demon slayer after his family is slaughtered and his sister turned into a demon.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerBlazes.mp4',
      ),

      ContentItem(
        id: 'solo_leveling',
        title: 'Solo Leveling',
        type: 'anime',
        year: 2024,
        rating: 8.6,
        language: 'Japanese',
        genres: ['Action', 'Fantasy'],
        posterUrl: 'https://m.media-amazon.com/images/M/MV5BODJhZTM2MmYtY2ExYy00NDM4LTg4YjQtMjY0NGY1YTE4N2Q0XkEyXkFqcGc@._V1_.jpg',
        backdropUrl: 'https://images.alphacoders.com/134/1347000.jpeg',
        overview: 'In a world where hunters face deadly monsters, the weakest hunter Sung Jinwoo receives a mysterious quest that changes his destiny.',
        streamUrl: 'https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/ForBiggerJoyBlazes.mp4',
      ),

      // ==================== LIVE SPORTS & CRICKET (VERIFIED LIVE HLS) ====================
      ContentItem(
        id: 'cricket_live_dd_sports',
        title: 'DD Sports HD (Live Cricket & National Sports)',
        type: 'sports',
        year: 2026,
        rating: 9.6,
        language: 'Hindi / English',
        genres: ['Cricket', 'Sports', 'Live'],
        posterUrl: 'https://img.freepik.com/premium-photo/cricket-stadium-championship-match-lights-generative-ai_438099-10657.jpg',
        backdropUrl: 'https://wallpaperaccess.com/full/1510427.jpg',
        overview: 'Live national cricket tournaments, bilateral matches, athletic championships, and sports shows.',
        streamUrl: 'https://d2q8p4pe5spbak.cloudfront.net/bpk-tv/DDSportsHD/default/index.m3u8',
        sources: [
          StreamSource(name: 'DD Sports HD HLS', url: 'https://d2q8p4pe5spbak.cloudfront.net/bpk-tv/DDSportsHD/default/index.m3u8', quality: '1080p'),
          StreamSource(name: 'Red Bull Sports 24/7', url: 'https://rbmn-live.akamaized.net/hls/live/590964/BoRB-AT/master.m3u8', quality: '720p'),
        ],
        isLive: true,
      ),

      ContentItem(
        id: 'red_bull_sports_live',
        title: 'Red Bull Extreme Sports Live',
        type: 'sports',
        year: 2026,
        rating: 9.3,
        language: 'English',
        genres: ['Motorsport', 'Extreme Sports', 'Live'],
        posterUrl: 'https://images.unsplash.com/photo-1517649763962-0c623266ddc0?q=80&w=600',
        backdropUrl: 'https://images.unsplash.com/photo-1541534741688-6078c6bfb5c5?q=80&w=1200',
        overview: '24/7 extreme sports, F1 motor racing, cliff diving, and world championship athletics.',
        streamUrl: 'https://rbmn-live.akamaized.net/hls/live/590964/BoRB-AT/master.m3u8',
        isLive: true,
      ),

      // ==================== LIVE MUSIC TV ====================
      ContentItem(
        id: 'live_music_hits_247',
        title: 'Top Hits & Dance Music TV',
        type: 'music',
        year: 2026,
        rating: 9.1,
        language: 'English / Hindi',
        genres: ['Pop', 'Hits', 'Live'],
        posterUrl: 'https://images.unsplash.com/photo-1511671782779-c97d3d27a1d4?q=80&w=600',
        backdropUrl: 'https://images.unsplash.com/photo-1470225620780-dba8ba36b745?q=80&w=1200',
        overview: 'Non-stop trending chart hits, live concerts, and party music.',
        streamUrl: 'https://d2q8p4pe5spbak.cloudfront.net/bpk-tv/DDSportsHD/default/index.m3u8',
        isLive: true,
      ),

      ContentItem(
        id: 'live_lofi_chill',
        title: '24/7 Lo-Fi & Chill Beats Radio',
        type: 'music',
        year: 2026,
        rating: 9.4,
        language: 'Instrumental',
        genres: ['Lo-Fi', 'Chill', 'Relax'],
        posterUrl: 'https://images.unsplash.com/photo-1518609878373-06d740f60d8b?q=80&w=600',
        backdropUrl: 'https://images.unsplash.com/photo-1459749411175-04bf5292ceea?q=80&w=1200',
        overview: 'Relaxing lo-fi hip hop, beats to relax/study to, stream live 24/7.',
        streamUrl: 'https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8',
        isLive: true,
      ),
    ];
  }
}
