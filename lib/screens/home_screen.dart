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

    // Active hero item matching current category filter
    ContentItem? activeHero;
    if (_activeFilter == 'All') {
      activeHero = series.isNotEmpty ? series.first : (movies.isNotEmpty ? movies.first : null);
    } else if (_activeFilter == 'TV Shows') {
      activeHero = series.isNotEmpty ? series.first : null;
    } else if (_activeFilter == 'Movies') {
      activeHero = movies.isNotEmpty ? movies.first : null;
    } else if (_activeFilter == 'Anime') {
      activeHero = anime.isNotEmpty ? anime.first : null;
    } else if (_activeFilter == 'Sports') {
      activeHero = sports.isNotEmpty ? sports.first : null;
    } else if (_activeFilter == 'Music') {
      activeHero = music.isNotEmpty ? music.first : null;
    } else if (_activeFilter == 'Bengali') {
      activeHero = movies.where((m) => m.language == 'Bengali').firstOrNull ?? (movies.isNotEmpty ? movies.first : null);
    } else if (_activeFilter == 'Hindi') {
      activeHero = series.where((m) => m.language == 'Hindi').firstOrNull ?? (series.isNotEmpty ? series.first : null);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black.withOpacity(0.5),
        elevation: 0,
        titleSpacing: 16,
        title: Row(
          children: [
            // DC Red Logo
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFE50914), Color(0xFFFF3B30)],
                ),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Text(
                'DC',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontSize: 18,
                  letterSpacing: 0.5,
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
          padding: EdgeInsets.zero,
          physics: const BouncingScrollPhysics(),
          children: [
            // Netflix Hero Banner (for any selected filter)
            if (activeHero != null)
              NetflixHero(
                item: activeHero,
                isSaved: storage.isInWatchlist(activeHero.id),
                onPlay: () => _playItem(context, activeHero!),
                onInfo: () => _openDetails(context, activeHero!),
                onMyList: () => storage.toggleWatchlist(activeHero!),
              )
            else
              SizedBox(height: MediaQuery.of(context).padding.top + kToolbarHeight + 16),

            // Continue Watching
            if (storage.history.isNotEmpty && _activeFilter == 'All')
              NetflixRow(
                title: 'Continue Watching for You',
                items: storage.history,
                onTap: (item) => _openDetails(context, item),
              ),

            // Filtered views or Full Home Catalog
            if (_activeFilter == 'All' || _activeFilter == 'Movies') ...[
              NetflixRow(
                title: 'Top 10 Movies in India Today',
                items: movies,
                isTop10: true,
                onTap: (item) => _openDetails(context, item),
              ),
              NetflixRow(
                title: 'Bengali & Regional Cinema',
                items: movies.where((m) => m.language == 'Bengali').toList(),
                onTap: (item) => _openDetails(context, item),
              ),
            ],

            if (_activeFilter == 'All' || _activeFilter == 'TV Shows')
              NetflixRow(
                title: 'Trending Web Series',
                items: series,
                onTap: (item) => _openDetails(context, item),
              ),

            if (_activeFilter == 'All' || _activeFilter == 'Anime')
              NetflixRow(
                title: 'Anime Top Hits',
                items: anime,
                onTap: (item) => _openDetails(context, item),
              ),

            if (_activeFilter == 'All' || _activeFilter == 'Sports')
              NetflixRow(
                title: '🏏 Live Sports & Cricket',
                items: sports,
                onTap: (item) => _openDetails(context, item),
              ),

            if (_activeFilter == 'All' || _activeFilter == 'Music')
              NetflixRow(
                title: '🎵 Live Music & Stations',
                items: music,
                onTap: (item) => _openDetails(context, item),
              ),

            if (_activeFilter == 'All' || _activeFilter == 'Bengali')
              NetflixRow(
                title: 'বাংলা ব্লকবাস্টার্স (Bengali Movies & Series)',
                items: [...movies, ...series].where((m) => m.language == 'Bengali').toList(),
                onTap: (item) => _openDetails(context, item),
              ),

            if (_activeFilter == 'All' || _activeFilter == 'Hindi')
              NetflixRow(
                title: 'হিন্দি মুভি ও সিরিজ (Hindi Blockbusters)',
                items: [...movies, ...series].where((m) => m.language == 'Hindi').toList(),
                onTap: (item) => _openDetails(context, item),
              ),

            if (_activeFilter == 'All')
              NetflixRow(
                title: '📺 Live TV Channels',
                items: liveTv.take(30).toList(),
                onTap: (item) => _openDetails(context, item),
              ),

            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildPill(String label) {
    final isSelected = _activeFilter == label;
    return GestureDetector(
      onTap: () => setState(() => _activeFilter = label),
      child: Container(
        margin: const EdgeInsets.only(right: 8),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
    final url = await providerService.resolveFastestStream(item);
    if (url != null && context.mounted) {
      storage.addToHistory(item);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: item.title,
            streamUrl: url,
            embedUrl: item.embedUrl,
            sources: item.sources,
            isLive: item.isLive,
          ),
        ),
      );
    }
  }
}
