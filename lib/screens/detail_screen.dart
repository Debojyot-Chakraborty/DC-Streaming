import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/content_model.dart';
import '../services/storage_service.dart';
import '../services/provider_service.dart';
import '../services/download_service.dart';
import 'player_screen.dart';

class DetailScreen extends StatefulWidget {
  final ContentItem item;

  const DetailScreen({super.key, required this.item});

  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  int _selectedSeasonIndex = 0;
  List<Season>? _dynamicSeasons;
  bool _isLoadingEpisodes = false;

  @override
  void initState() {
    super.initState();
    _dynamicSeasons = widget.item.seasons;
    if (widget.item.type == 'series' || widget.item.type == 'anime') {
      _loadDynamicEpisodes();
    }
  }

  Future<void> _loadDynamicEpisodes() async {
    setState(() => _isLoadingEpisodes = true);
    try {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 5);
      final id = widget.item.id;
      final uri = Uri.parse('https://v3-cinemeta.strem.io/meta/series/$id.json');
      final req = await client.getUrl(uri);
      final resp = await req.close().timeout(const Duration(seconds: 5));
      if (resp.statusCode == 200) {
        final body = await resp.transform(utf8.decoder).join();
        final data = jsonDecode(body);
        final videos = (data['meta']?['videos'] as List?) ?? [];
        if (videos.isNotEmpty) {
          final Map<int, List<Episode>> seasonsMap = {};
          for (final v in videos) {
            final sNum = (v['season'] as num?)?.toInt() ?? 1;
            if (sNum == 0) continue;
            final eNum = (v['episode'] as num?)?.toInt() ?? ((v['number'] as num?)?.toInt() ?? 1);
            final title = v['name'] as String? ?? 'Episode $eNum';
            final desc = v['description'] as String? ?? (v['overview'] as String? ?? '');
            final thumb = v['thumbnail'] as String?;
            final epStreamUrl = 'https://vidsrc.me/embed/tv?imdb=$id&season=$sNum&episode=$eNum';

            seasonsMap.putIfAbsent(sNum, () => []).add(
              Episode(
                episodeNumber: eNum,
                title: title,
                overview: desc.isNotEmpty ? desc : 'Episode $eNum of Season $sNum',
                thumbnail: thumb,
                streamUrl: epStreamUrl,
              ),
            );
          }

          if (seasonsMap.isNotEmpty) {
            final sortedSeasonKeys = seasonsMap.keys.toList()..sort();
            final List<Season> newSeasons = [];
            for (final sKey in sortedSeasonKeys) {
              final epList = seasonsMap[sKey]!;
              epList.sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
              newSeasons.add(
                Season(
                  seasonNumber: sKey,
                  name: 'Season $sKey',
                  episodes: epList,
                ),
              );
            }

            if (mounted) {
              setState(() {
                _dynamicSeasons = newSeasons;
                _isLoadingEpisodes = false;
              });
              return;
            }
          }
        }
      }
    } catch (_) {}

    if (mounted) {
      setState(() => _isLoadingEpisodes = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storage = context.watch<StorageService>();
    final downloadService = context.watch<DownloadService>();
    final isSaved = storage.isInWatchlist(widget.item.id);
    final downloadTask = downloadService.tasks[widget.item.id];

    final seasonsToUse = _dynamicSeasons ?? widget.item.seasons;
    final hasSeasons = seasonsToUse != null && seasonsToUse.isNotEmpty;
    final currentSeason = hasSeasons
        ? (_selectedSeasonIndex < seasonsToUse.length ? seasonsToUse[_selectedSeasonIndex] : seasonsToUse.first)
        : null;

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Netflix Backdrop Header
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: const Color(0xFF141414),
            leading: IconButton(
              icon: Container(
                padding: const EdgeInsets.all(6),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
              ),
              onPressed: () => Navigator.pop(context),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  if (widget.item.backdropUrl != null || widget.item.posterUrl != null)
                    CachedNetworkImage(
                      imageUrl: widget.item.backdropUrl ?? widget.item.posterUrl!,
                      httpHeaders: const {
                        'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                      },
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(color: const Color(0xFF262626)),
                    )
                  else
                    Container(color: const Color(0xFF262626)),

                  // Gradient
                  Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: [0.0, 0.4, 0.8, 1.0],
                        colors: [
                          Color(0x66000000),
                          Colors.transparent,
                          Color(0xCC141414),
                          Color(0xFF141414),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Content Information
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title
                  Text(
                    widget.item.title,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Metadata tags
                  Row(
                    children: [
                      if (widget.item.year != null) ...[
                        Text(
                          '${widget.item.year}',
                          style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: const Text(
                          '16+',
                          style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                        ),
                      ),
                      const SizedBox(width: 10),
                      if (widget.item.rating != null) ...[
                        const Icon(Icons.star, color: Color(0xFFE50914), size: 14),
                        const SizedBox(width: 4),
                        Text(
                          widget.item.rating!.toStringAsFixed(1),
                          style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(width: 10),
                      ],
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.white38),
                          borderRadius: BorderRadius.circular(2),
                        ),
                        child: Text(
                          'HD',
                          style: TextStyle(color: Colors.white.withOpacity(0.9), fontSize: 10, fontWeight: FontWeight.bold),
                        ),
                      ),
                      if (widget.item.language != null) ...[
                        const SizedBox(width: 10),
                        Text(
                          widget.item.language!,
                          style: const TextStyle(color: Colors.white70, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Play Button (White)
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _playContent(context),
                      icon: const Icon(Icons.play_arrow, color: Colors.black, size: 28),
                      label: const Text(
                        'Play',
                        style: TextStyle(
                          color: Colors.black,
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Automatic Download Button (Grey)
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _autoDownload(context),
                      icon: downloadTask != null && downloadTask.status == 'downloading'
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                            )
                          : Icon(
                              downloadTask?.status == 'completed' ? Icons.download_done : Icons.download,
                              color: Colors.white,
                              size: 22,
                            ),
                      label: Text(
                        downloadTask != null && downloadTask.status == 'downloading'
                            ? 'Downloading ${(downloadTask.progress * 100).toInt()}%'
                            : (downloadTask?.status == 'completed' ? 'Downloaded' : 'Download'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2B2B2B),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Synopsis
                  if (widget.item.overview != null)
                    Text(
                      widget.item.overview!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  const SizedBox(height: 20),

                  // Action Icons Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      GestureDetector(
                        onTap: () => storage.toggleWatchlist(widget.item),
                        child: Column(
                          children: [
                            Icon(isSaved ? Icons.check : Icons.add, color: Colors.white, size: 26),
                            const SizedBox(height: 6),
                            Text(isSaved ? 'Saved' : 'My List', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
                      ),
                      const Column(
                        children: [
                          Icon(Icons.thumb_up_alt_outlined, color: Colors.white, size: 26),
                          SizedBox(height: 6),
                          Text('Rate', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                      const Column(
                        children: [
                          Icon(Icons.share_outlined, color: Colors.white, size: 26),
                          SizedBox(height: 6),
                          Text('Share', style: TextStyle(color: Colors.white70, fontSize: 11)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  const Divider(color: Colors.white12),

                  // Episode List if Series
                  if (hasSeasons && currentSeason != null) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            const Text(
                              'Episodes',
                              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            if (_isLoadingEpisodes) ...[
                              const SizedBox(width: 10),
                              const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE50914)),
                              ),
                            ],
                          ],
                        ),
                        if (seasonsToUse.length > 1)
                          DropdownButton<int>(
                            value: _selectedSeasonIndex < seasonsToUse.length ? _selectedSeasonIndex : 0,
                            dropdownColor: const Color(0xFF262626),
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                            items: List.generate(
                              seasonsToUse.length,
                              (i) => DropdownMenuItem(
                                value: i,
                                child: Text(seasonsToUse[i].name),
                              ),
                            ),
                            onChanged: (val) {
                              if (val != null) setState(() => _selectedSeasonIndex = val);
                            },
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    ...currentSeason.episodes.map((ep) => _buildEpisodeTile(context, ep, currentSeason.seasonNumber)),
                  ],

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEpisodeTile(BuildContext context, Episode ep, int seasonNumber) {
    final sNum = seasonNumber;
    final epNum = ep.episodeNumber;
    final id = widget.item.id;
    final isAnime = widget.item.type == 'anime' ||
        widget.item.genres.any((g) => g.toLowerCase().contains('anim')) ||
        widget.item.title.toLowerCase().contains('doraemon') ||
        widget.item.title.toLowerCase().contains('shinchan') ||
        widget.item.title.toLowerCase().contains('naruto') ||
        widget.item.title.toLowerCase().contains('dragon ball') ||
        widget.item.title.toLowerCase().contains('piece');

    final serverAnyEmbed = 'https://anyembed.xyz/embed/imdb-tv-$id-$sNum-$epNum';
    final serverVidSrc = 'https://vidsrc.me/embed/tv?imdb=$id&season=$sNum&episode=$epNum';
    final server2Embed = 'https://www.2embed.cc/embedtv/$id&s=$sNum&e=$epNum';
    final serverAutoEmbed = 'https://autoembed.co/tv/imdb/$id-$sNum-$epNum';
    final serverMultiEmbed = 'https://multiembed.mov/?video_id=$id&s=$sNum&e=$epNum';

    final episodeSources = isAnime
        ? [
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
            StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
            StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: server2Embed, quality: '1080p'),
            StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: serverVidSrc, quality: '1080p'),
            StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
          ]
        : [
            StreamSource(name: 'MovieBox / VidSrc (Server 1)', url: serverVidSrc, quality: '1080p'),
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 2)', url: serverAnyEmbed, quality: '1080p'),
            StreamSource(name: 'SuperStream / MultiMovies (Server 3 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
            StreamSource(name: 'HDHub4U / 2Embed (Server 4)', url: server2Embed, quality: '1080p'),
            StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
          ];

    final primaryUrl = episodeSources.first.url;

    return GestureDetector(
      onTap: () {
        context.read<StorageService>().addToHistory(widget.item);
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PlayerScreen(
              title: '${widget.item.title} - S$sNum E$epNum: ${ep.title}',
              streamUrl: primaryUrl,
              embedUrl: primaryUrl,
              sources: episodeSources,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 16),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Thumbnail with Play overlay
            Container(
              width: 120,
              height: 70,
              decoration: BoxDecoration(
                color: const Color(0xFF262626),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (ep.thumbnail != null)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: CachedNetworkImage(
                        imageUrl: ep.thumbnail!,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => const Center(
                          child: Icon(Icons.play_circle_outline, color: Colors.white, size: 36),
                        ),
                      ),
                    )
                  else
                    const Center(
                      child: Icon(Icons.play_circle_outline, color: Colors.white, size: 36),
                    ),
                  Container(
                    color: Colors.black26,
                    child: const Center(
                      child: Icon(Icons.play_circle_filled, color: Colors.white70, size: 28),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${ep.episodeNumber}. ${ep.title}',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  if (ep.overview != null && ep.overview!.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      ep.overview!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _playContent(BuildContext context) async {
    final providerService = context.read<ProviderService>();
    final storage = context.read<StorageService>();

    final isAnime = widget.item.type == 'anime' ||
        widget.item.genres.any((g) => g.toLowerCase().contains('anim')) ||
        widget.item.title.toLowerCase().contains('doraemon') ||
        widget.item.title.toLowerCase().contains('shinchan') ||
        widget.item.title.toLowerCase().contains('naruto') ||
        widget.item.title.toLowerCase().contains('dragon ball') ||
        widget.item.title.toLowerCase().contains('piece');
    final hasSeasons = (_dynamicSeasons != null && _dynamicSeasons!.isNotEmpty) ||
        (widget.item.seasons != null && widget.item.seasons!.isNotEmpty);

    String? url;
    List<StreamSource> sources = widget.item.sources;

    if (hasSeasons) {
      final sList = _dynamicSeasons ?? widget.item.seasons!;
      final s = sList.first;
      final ep = s.episodes.isNotEmpty ? s.episodes.first : null;
      if (ep != null) {
        final id = widget.item.id;
        final sNum = s.seasonNumber;
        final epNum = ep.episodeNumber;
        final serverAnyEmbed = 'https://anyembed.xyz/embed/imdb-tv-$id-$sNum-$epNum';
        final serverVidSrc = 'https://vidsrc.me/embed/tv?imdb=$id&season=$sNum&episode=$epNum';
        final server2Embed = 'https://www.2embed.cc/embedtv/$id&s=$sNum&e=$epNum';
        final serverAutoEmbed = 'https://autoembed.co/tv/imdb/$id-$sNum-$epNum';
        final serverMultiEmbed = 'https://multiembed.mov/?video_id=$id&s=$sNum&e=$epNum';

        sources = isAnime
            ? [
                StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
                StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
                StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: server2Embed, quality: '1080p'),
                StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: serverVidSrc, quality: '1080p'),
                StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
              ]
            : [
                StreamSource(name: 'MovieBox / VidSrc (Server 1)', url: serverVidSrc, quality: '1080p'),
                StreamSource(name: 'SmashyStream / AnyEmbed (Server 2)', url: serverAnyEmbed, quality: '1080p'),
                StreamSource(name: 'SuperStream / MultiMovies (Server 3 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
                StreamSource(name: 'HDHub4U / 2Embed (Server 4)', url: server2Embed, quality: '1080p'),
                StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
              ];
        url = sources.first.url;
      }
    }

    url ??= await providerService.resolveFastestStream(widget.item);
    if (url != null && context.mounted) {
      storage.addToHistory(widget.item);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            title: widget.item.title,
            streamUrl: url!,
            embedUrl: url,
            sources: sources,
            isLive: widget.item.isLive,
          ),
        ),
      );
    }
  }

  void _autoDownload(BuildContext context) async {
    final providerService = context.read<ProviderService>();
    final downloadService = context.read<DownloadService>();
    final storage = context.read<StorageService>();

    final url = await providerService.resolveFastestStream(widget.item);
    if (url != null && context.mounted) {
      downloadService.startAutoDownload(widget.item, url, storage);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Downloading "${widget.item.title}" to device...'),
          backgroundColor: const Color(0xFFE50914),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }
}
