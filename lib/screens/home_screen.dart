import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/provider_service.dart';
import '../services/storage_service.dart';
import '../models/content_model.dart';
import '../widgets/netflix_hero.dart';
import '../widgets/netflix_row.dart';
import 'detail_screen.dart';
import 'player_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _activeFilter = 'All';
  String _activeProvider = 'All Providers';
  int _heroCycleIndex = 0;
  final ScrollController _scrollController = ScrollController();

  List<String> _getProvidersForCategory(String category) {
    switch (category) {
      case 'Anime':
        return ['All Providers', 'Kitsu Anime', 'AniList', 'Hindi Dubbed Anime', 'GogoAnime'];
      case 'Movies':
        return ['All Providers', 'MegaRepo', 'CineMeta', 'HDHub4U', 'MovieBox', 'Bollywood/Hindi'];
      case 'TV Shows':
        return ['All Providers', 'CineMeta Series', 'SuperStream', 'Indian Web Series'];
      case 'Sports':
        return ['All Providers', 'Live Cricket', 'Football & Sports', 'IPTV Sports'];
      case 'Music':
        return ['All Providers', '24/7 Music TV', 'Bollywood Hits', 'Global MTV'];
      case 'Bengali':
        return ['All Providers', 'Bengali Cinema', 'Hoichoi / Bangla', 'Bangla Live TV'];
      case 'Hindi':
        return ['All Providers', 'Bollywood / Hindi', 'HDHub4U Hindi', 'Hindi Web Series'];
      default:
        return ['All Providers', 'MegaRepo', 'PhisherRepo', 'Hexated', 'CSX (Indian)'];
    }
  }

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  void _onScroll() {
    if (_scrollController.position.pixels >= _scrollController.position.maxScrollExtent - 500) {
      context.read<ProviderService>().loadMoreContent();
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final providerService = context.watch<ProviderService>();
    final storage = context.watch<StorageService>();

    if (providerService.isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF141414),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFFE50914)),
        ),
      );
    }

    final movies = providerService.allMovies;
    final series = providerService.allSeries;
    final anime = providerService.allAnime;
    final sports = providerService.allSports;
    final music = providerService.allMusic;
    final liveTv = providerService.allLiveTv;

    // Filter candidate items for the hero banner
    List<ContentItem> candidateHeroes = [];
    if (_activeFilter == 'All') {
      candidateHeroes = [...series, ...movies, ...anime];
    } else if (_activeFilter == 'TV Shows') {
      candidateHeroes = series;
    } else if (_activeFilter == 'Movies') {
      candidateHeroes = movies;
    } else if (_activeFilter == 'Anime') {
      candidateHeroes = anime;
    } else if (_activeFilter == 'Sports') {
      candidateHeroes = sports;
    } else if (_activeFilter == 'Music') {
      candidateHeroes = music;
    } else if (_activeFilter == 'Bengali') {
      candidateHeroes = [...movies, ...series].where((m) => m.language == 'Bengali').toList();
    } else if (_activeFilter == 'Hindi') {
      candidateHeroes = [...movies, ...series].where((m) => m.language == 'Hindi').toList();
    }

    ContentItem? activeHero = candidateHeroes.isNotEmpty
        ? candidateHeroes[_heroCycleIndex % candidateHeroes.length]
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withOpacity(0.6),
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            // DC App Icon
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(
                'assets/dc_logo.png',
                width: 36,
                height: 36,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE50914),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Text('DC', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Quick Filter Pills
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const BouncingScrollPhysics(),
                child: Row(
                  children: [
                    _buildPill('All'),
                    _buildPill('TV Shows'),
                    _buildPill('Movies'),
                    _buildPill('Anime'),
                    _buildPill('Sports'),
                    _buildPill('Music'),
                    _buildPill('Bengali'),
                    _buildPill('Hindi'),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
      body: RefreshIndicator(
        color: const Color(0xFFE50914),
        onRefresh: () => providerService.init(),
        child: ListView(
          controller: _scrollController,
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(),
          children: [
            // Dynamic Netflix Hero Banner
            if (activeHero != null)
              NetflixHero(
                item: activeHero,
                isSaved: storage.isInWatchlist(activeHero.id),
                onPlay: () => _playItem(context, activeHero),
                onInfo: () => _openDetails(context, activeHero),
                onMyList: () => storage.toggleWatchlist(activeHero),
              )
            else
              SizedBox(height: MediaQuery.of(context).padding.top + kToolbarHeight + 16),

            // Category-Specific Pre-Installed Provider Selector Bar
            _buildProviderBar(),

            // Continue Watching for You
            if (storage.history.isNotEmpty && _activeFilter == 'All')
              NetflixRow(
                title: 'Continue Watching for You',
                items: storage.history,
                onTap: (item) => _openDetails(context, item),
              ),

            // --- ALL VIEW ---
            if (_activeFilter == 'All') ...[
              NetflixRow(
                title: 'Top 10 in India Today',
                items: movies,
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Trending Web Series',
                items: series,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'বাংলা ব্লকবাস্টার্স (Bengali Movies & Shows)',
                items: [...movies, ...series].where((m) => m.language == 'Bengali').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'হিন্দি মুভি ও সিরিজ (Hindi Blockbusters)',
                items: [...movies, ...series].where((m) => m.language == 'Hindi').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Anime Top Hits',
                items: anime,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: '🏏 Live Sports & Cricket',
                items: sports,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: '🎵 Live Music & Stations',
                items: music,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: '📺 Live TV Channels',
                items: liveTv.take(30).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- TV SHOWS VIEW ---
            if (_activeFilter == 'TV Shows') ...[
              NetflixRow(
                title: 'Trending Web Series',
                items: series,
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Critically Acclaimed Dramas',
                items: series.where((s) => s.genres.any((g) => g.contains('Drama') || g.contains('Crime'))).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Indian Comedy & Slice of Life',
                items: series.where((s) => s.genres.contains('Comedy') || s.language == 'Hindi').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Popular Bengali Web Series',
                items: series.where((s) => s.language == 'Bengali').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'All Time Classics & Mini Series',
                items: series.reversed.toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- MOVIES VIEW ---
            if (_activeFilter == 'Movies') ...[
              NetflixRow(
                title: 'Top 10 Movies in India Today',
                items: movies,
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'High-Octane Action & Thrillers',
                items: movies.where((m) => m.genres.any((g) => g.contains('Action') || g.contains('Thriller'))).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Bengali Cinema & Blockbusters',
                items: movies.where((m) => m.language == 'Bengali').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Bollywood & Hindi Cinema',
                items: movies.where((m) => m.language == 'Hindi').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Sci-Fi & Hollywood Favorites',
                items: movies.where((m) => m.genres.contains('Sci-Fi') || m.genres.contains('Adventure')).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- ANIME VIEW ---
            if (_activeFilter == 'Anime') ...[
              NetflixRow(
                title: 'Anime Top Hits in India',
                items: anime,
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'All-Time Nostalgia Hits (Doraemon, Shinchan)',
                items: anime.where((a) => a.title.toLowerCase().contains('doraemon') || a.title.toLowerCase().contains('shinchan')).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Shonen Action & Battles',
                items: anime.where((a) => a.title.toLowerCase().contains('naruto') || a.title.toLowerCase().contains('dragon') || a.title.toLowerCase().contains('piece') || a.title.toLowerCase().contains('jujutsu') || a.title.toLowerCase().contains('slayer')).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Dark Fantasy & Supernatural Thrillers',
                items: anime.where((a) => a.title.toLowerCase().contains('death') || a.title.toLowerCase().contains('solo') || a.title.toLowerCase().contains('titan')).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'More Anime Releases',
                items: anime.reversed.toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- SPORTS VIEW ---
            if (_activeFilter == 'Sports') ...[
              NetflixRow(
                title: '🏏 Live Cricket & Tournaments',
                items: sports.where((s) => s.title.toLowerCase().contains('cricket') || s.title.toLowerCase().contains('ipl') || s.title.toLowerCase().contains('star') || s.title.toLowerCase().contains('sports')).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: '⚽ Football & World Sports',
                items: sports.where((s) => s.title.toLowerCase().contains('football') || s.title.toLowerCase().contains('fifa') || s.title.toLowerCase().contains('sony')).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'All Sports Channels',
                items: sports,
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- MUSIC VIEW ---
            if (_activeFilter == 'Music') ...[
              NetflixRow(
                title: '🎵 24/7 Live Music Channels',
                items: music,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Top Hits & Chartbusters',
                items: music.reversed.toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- BENGALI VIEW ---
            if (_activeFilter == 'Bengali') ...[
              NetflixRow(
                title: 'বাংলা ব্লকবাস্টার সিনেমা (Bengali Blockbusters)',
                items: movies.where((m) => m.language == 'Bengali').toList(),
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'বাংলা ওয়েব সিরিজ (Bengali Web Series)',
                items: series.where((s) => s.language == 'Bengali').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'গোয়েন্দা ও সাসপেন্স থ্রিলার (Byomkesh & Feluda Special)',
                items: [...movies, ...series].where((m) => m.language == 'Bengali' && (m.genres.contains('Thriller') || m.genres.contains('Mystery') || m.title.toLowerCase().contains('byomkesh'))).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'পপুলার বাংলা ড্রামা (Popular Bengali Drama)',
                items: [...movies, ...series].where((m) => m.language == 'Bengali').toList().reversed.toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            // --- HINDI VIEW ---
            if (_activeFilter == 'Hindi') ...[
              NetflixRow(
                title: 'হিন্দি সুপারহিট সিনেমা (Hindi Blockbusters)',
                items: movies.where((m) => m.language == 'Hindi').toList(),
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'জনপ্রিয় হিন্দি সিরিজ (Trending Hindi Web Series)',
                items: series.where((s) => s.language == 'Hindi').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'ক্রাইম ও থ্রিলার সিরিজ (Crime & Thriller Series)',
                items: series.where((s) => s.language == 'Hindi' && (s.genres.contains('Crime') || s.genres.contains('Thriller'))).toList(),
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'বলিউড এন্টারটেইনমেন্ট (Bollywood Entertainment)',
                items: [...movies, ...series].where((m) => m.language == 'Hindi').toList().reversed.toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildProviderBar() {
    final providers = _getProvidersForCategory(_activeFilter);
    return Container(
      margin: const EdgeInsets.only(top: 10, bottom: 6),
      height: 36,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        itemCount: providers.length,
        itemBuilder: (context, index) {
          final prov = providers[index];
          final isSelected = _activeProvider == prov;
          return GestureDetector(
            onTap: () {
              setState(() {
                _activeProvider = prov;
                _heroCycleIndex++;
              });
            },
            child: Container(
              margin: const EdgeInsets.only(right: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFE50914) : const Color(0xFF222222),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: isSelected ? const Color(0xFFE50914) : Colors.white24,
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.extension,
                    size: 13,
                    color: isSelected ? Colors.white : Colors.white60,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    prov,
                    style: TextStyle(
                      color: isSelected ? Colors.white : Colors.white70,
                      fontSize: 12,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildPill(String label) {
    final isSelected = _activeFilter == label;
    return GestureDetector(
      onTap: () {
        setState(() {
          if (_activeFilter == label) {
            _heroCycleIndex++;
          } else {
            _activeFilter = label;
            _activeProvider = 'All Providers';
            _heroCycleIndex = 0;
          }
        });
      },
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.white12,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  void _openDetails(BuildContext context, ContentItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => DetailScreen(item: item)),
    );
  }

  void _playItem(BuildContext context, ContentItem item) async {
    final providerService = context.read<ProviderService>();
    final storage = context.read<StorageService>();
    final source = await providerService.resolveFastestStreamSource(item);
    final allSources = item.sources.isNotEmpty ? item.sources : providerService.getSourcesForItem(item);
    if (context.mounted) {
      storage.addToHistory(item);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            contentId: item.id,
            title: item.title,
            streamUrl: source.url,
            embedUrl: item.embedUrl ?? source.url,
            sources: allSources,
            isLive: item.isLive,
          ),
        ),
      );
    }
  }
}
