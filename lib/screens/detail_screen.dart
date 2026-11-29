import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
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
    final userRating = storage.getUserRating(widget.item.id);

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
                          Color(0x00000000),
                          Color(0xCC141414),
                          Color(0xFF141414),
                        ],
                      ),
                    ),
                  ),

                  // Center Play Icon on Backdrop
                  Center(
                    child: GestureDetector(
                      onTap: () => _playContent(context),
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.65),
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white38, width: 2),
                        ),
                        child: const Icon(Icons.play_arrow, color: Colors.white, size: 42),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Metadata & Controls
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
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Tags: Year, Rating, HD, Language
                  Row(
                    children: [
                      if (widget.item.year != null) ...[
                        Text(
                          widget.item.year.toString(),
                          style: const TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold),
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

                  // Download Options Button (Grey)
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: ElevatedButton.icon(
                      onPressed: () => _showDownloadOptionsModal(context, seasonsToUse),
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

                  // Action Icons Row: My List, Rate, Share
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
                      GestureDetector(
                        onTap: () => _showRatingDialog(context),
                        child: Column(
                          children: [
                            Icon(
                              userRating != null ? Icons.thumb_up : Icons.thumb_up_alt_outlined,
                              color: userRating != null ? const Color(0xFFE50914) : Colors.white,
                              size: 26,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              userRating != null ? 'Rated ★${userRating.toInt()}' : 'Rate',
                              style: TextStyle(
                                color: userRating != null ? const Color(0xFFE50914) : Colors.white70,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _shareContent(),
                        child: const Column(
                          children: [
                            Icon(Icons.share_outlined, color: Colors.white, size: 26),
                            const SizedBox(height: 6),
                            Text('Share', style: TextStyle(color: Colors.white70, fontSize: 11)),
                          ],
                        ),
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
                        // Netflix Bottom-Sheet Season Trigger
                        if (seasonsToUse.length > 1)
                          InkWell(
                            onTap: () => _showNetflixSeasonPicker(context, seasonsToUse),
                            borderRadius: BorderRadius.circular(6),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: const Color(0xFF262626),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: Colors.white24),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    currentSeason.name,
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(Icons.keyboard_arrow_down, color: Colors.white70, size: 18),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 14),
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

  // --- Netflix-Style Smooth Bottom-Sheet Season Picker ---
  void _showNetflixSeasonPicker(BuildContext context, List<Season> seasons) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.white30,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                child: Text(
                  'Select Season',
                  style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
              const Divider(color: Colors.white12),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: seasons.length,
                  itemBuilder: (ctx, idx) {
                    final s = seasons[idx];
                    final isSelected = idx == _selectedSeasonIndex;
                    return ListTile(
                      title: Text(
                        s.name,
                        style: TextStyle(
                          color: isSelected ? const Color(0xFFE50914) : Colors.white,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          fontSize: 16,
                        ),
                      ),
                      subtitle: Text(
                        '${s.episodes.length} Episodes',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                      trailing: isSelected ? const Icon(Icons.check, color: Color(0xFFE50914)) : null,
                      onTap: () {
                        setState(() => _selectedSeasonIndex = idx);
                        Navigator.pop(ctx);
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  // --- Interactive 5-Star Rating Dialog ---
  void _showRatingDialog(BuildContext context) {
    final storage = context.read<StorageService>();
    double currentRating = storage.getUserRating(widget.item.id) ?? (widget.item.rating != null ? (widget.item.rating! / 2).clamp(1.0, 5.0) : 5.0);

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              backgroundColor: const Color(0xFF222222),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              title: Text(
                'Rate "${widget.item.title}"',
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'What do you think of this title?',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(5, (index) {
                      final starVal = index + 1;
                      return IconButton(
                        icon: Icon(
                          starVal <= currentRating ? Icons.star : Icons.star_border,
                          color: const Color(0xFFE50914),
                          size: 36,
                        ),
                        onPressed: () {
                          setDialogState(() => currentRating = starVal.toDouble());
                        },
                      );
                    }),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${currentRating.toInt()} / 5 Stars',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE50914),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                  ),
                  onPressed: () async {
                    await storage.saveUserRating(widget.item.id, currentRating);
                    if (ctx.mounted) Navigator.pop(ctx);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Saved rating: ★ ${currentRating.toInt()} / 5 for "${widget.item.title}"'),
                          backgroundColor: const Color(0xFFE50914),
                        ),
                      );
                    }
                  },
                  child: const Text('Save Rating', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ],
            );
          },
        );
      },
    );
  }

  // --- Share Content Function ---
  void _shareContent() {
    final title = widget.item.title;
    final year = widget.item.year ?? 2024;
    final rating = widget.item.rating != null ? widget.item.rating!.toStringAsFixed(1) : '8.5';
    final desc = widget.item.overview ?? 'Stream now on DC.';
    
    Share.share(
      '🎬 Watch "$title" ($year) on DC Streaming App!\n'
      '⭐ Rating: $rating/10\n'
      '📝 $desc\n\n'
      '📥 Download DC App (Free & Open Source): https://github.com/Debojyot-Chakraborty/DC-Streaming/releases/latest\n'
      '🔥 Unlimited Movies, TV Shows & Anime in Full HD without subscriptions!',
      subject: 'Watch $title on DC Streaming',
    );
  }

  // --- Download Options Bottom-Sheet Modal ---
  void _showDownloadOptionsModal(BuildContext context, List<Season>? seasons) {
    String selectedLanguage = 'Hindi Dubbed';
    String selectedQuality = '1080p Full HD';
    final hasEpisodes = seasons != null && seasons.isNotEmpty;
    final episodes = hasEpisodes ? (_selectedSeasonIndex < seasons.length ? seasons[_selectedSeasonIndex].episodes : seasons.first.episodes) : <Episode>[];
    final selectedEpIndices = <int>{};
    for (int i = 0; i < episodes.length; i++) {
      selectedEpIndices.add(i);
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.75),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Download "${widget.item.title}"',
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  // Audio Language Selector
                  const Text('Audio Language', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['Hindi Dubbed', 'English', 'Bengali', 'Japanese'].map((lang) {
                      final isSel = selectedLanguage == lang;
                      return ChoiceChip(
                        label: Text(lang, style: TextStyle(color: isSel ? Colors.white : Colors.white70, fontSize: 12)),
                        selected: isSel,
                        selectedColor: const Color(0xFFE50914),
                        backgroundColor: const Color(0xFF2B2B2B),
                        onSelected: (val) => setModalState(() => selectedLanguage = lang),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // Quality Selector
                  const Text('Quality', style: TextStyle(color: Colors.white70, fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: ['1080p Full HD', '720p HD', '480p Data Saver'].map((q) {
                      final isSel = selectedQuality == q;
                      return ChoiceChip(
                        label: Text(q, style: TextStyle(color: isSel ? Colors.white : Colors.white70, fontSize: 12)),
                        selected: isSel,
                        selectedColor: const Color(0xFFE50914),
                        backgroundColor: const Color(0xFF2B2B2B),
                        onSelected: (val) => setModalState(() => selectedQuality = q),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),

                  // If series, show episode checklist with Select All / Clear All
                  if (hasEpisodes && episodes.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Select Episodes (${selectedEpIndices.length}/${episodes.length})', style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.bold)),
                        TextButton(
                          onPressed: () {
                            setModalState(() {
                              if (selectedEpIndices.length == episodes.length) {
                                selectedEpIndices.clear();
                              } else {
                                selectedEpIndices.clear();
                                for (int i = 0; i < episodes.length; i++) {
                                  selectedEpIndices.add(i);
                                }
                              }
                            });
                          },
                          child: Text(selectedEpIndices.length == episodes.length ? 'Clear All' : 'Select All', style: const TextStyle(color: Color(0xFFE50914))),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white12),
                    Flexible(
                      child: ListView.builder(
                        shrinkWrap: true,
                        itemCount: episodes.length,
                        itemBuilder: (ctx, idx) {
                          final ep = episodes[idx];
                          final isChecked = selectedEpIndices.contains(idx);
                          return CheckboxListTile(
                            activeColor: const Color(0xFFE50914),
                            checkColor: Colors.white,
                            contentPadding: EdgeInsets.zero,
                            title: Text('Ep ${ep.episodeNumber}: ${ep.title}', style: const TextStyle(color: Colors.white, fontSize: 14)),
                            value: isChecked,
                            onChanged: (val) {
                              setModalState(() {
                                if (val == true) {
                                  selectedEpIndices.add(idx);
                                } else {
                                  selectedEpIndices.remove(idx);
                                }
                              });
                            },
                          );
                        },
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),

                  // Start Download Button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE50914),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                      ),
                      onPressed: () {
                        Navigator.pop(ctx);
                        _startDownloadWithPreferences(context, selectedLanguage, selectedQuality, hasEpisodes ? selectedEpIndices.length : 1);
                      },
                      icon: const Icon(Icons.download, color: Colors.white),
                      label: Text(
                        hasEpisodes ? 'Download ${selectedEpIndices.length} Episodes' : 'Start Download ($selectedQuality)',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  void _startDownloadWithPreferences(BuildContext context, String lang, String quality, int count) async {
    final providerService = context.read<ProviderService>();
    final downloadService = context.read<DownloadService>();
    final storage = context.read<StorageService>();

    final source = await providerService.resolveFastestStreamSource(widget.item);
    if (context.mounted) {
      downloadService.startAutoDownload(widget.item, source.url, storage);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Starting download for "${widget.item.title}" ($lang - $quality)'),
          backgroundColor: const Color(0xFFE50914),
          duration: const Duration(seconds: 3),
        ),
      );
    }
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
    final isIndian = widget.item.language == 'Hindi' || widget.item.language == 'Bengali';
    final isPrioritizeIndianOrAnime = isAnime || isIndian;

    final serverAnyEmbed = 'https://anyembed.xyz/embed/imdb-tv-$id-$sNum-$epNum';
    final serverVidSrc = 'https://vidsrc.me/embed/tv?imdb=$id&season=$sNum&episode=$epNum';
    final server2Embed = 'https://www.2embed.cc/embedtv/$id&s=$sNum&e=$epNum';
    final serverAutoEmbed = 'https://autoembed.co/tv/imdb/$id-$sNum-$epNum';
    final serverMultiEmbed = 'https://multiembed.mov/?video_id=$id&s=$sNum&e=$epNum';

    final episodeSources = isPrioritizeIndianOrAnime
        ? [
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
            StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
            StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: server2Embed, quality: '1080p'),
            StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: serverVidSrc, quality: '1080p'),
            StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
          ]
        : [
            StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
            StreamSource(name: 'MovieBox / VidSrc (Server 2)', url: serverVidSrc, quality: '1080p'),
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
              contentId: '${widget.item.id}_s${sNum}_e$epNum',
              title: '${widget.item.title} - S$sNum E$epNum: ${ep.title}',
              streamUrl: primaryUrl,
              embedUrl: primaryUrl,
              sources: episodeSources,
              isLive: false,
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 14),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: const Color(0xFF1E1E1E),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: Stack(
                children: [
                  if (ep.thumbnail != null || widget.item.backdropUrl != null || widget.item.posterUrl != null)
                    CachedNetworkImage(
                      imageUrl: ep.thumbnail ?? (widget.item.backdropUrl ?? widget.item.posterUrl!),
                      width: 100,
                      height: 60,
                      fit: BoxFit.cover,
                      errorWidget: (_, __, ___) => Container(
                        width: 100,
                        height: 60,
                        color: Colors.black38,
                        child: const Icon(Icons.movie, color: Colors.white24),
                      ),
                    )
                  else
                    const Center(
                      child: Icon(Icons.play_circle_outline, color: Colors.white, size: 36),
                    ),
                  Container(
                    width: 100,
                    height: 60,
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

        final isIndian = widget.item.language == 'Hindi' || widget.item.language == 'Bengali';
        final isPrioritizeIndianOrAnime = isAnime || isIndian;

        sources = isPrioritizeIndianOrAnime
            ? [
                StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
                StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
                StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: server2Embed, quality: '1080p'),
                StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: serverVidSrc, quality: '1080p'),
                StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
              ]
            : [
                StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: serverAnyEmbed, quality: '1080p'),
                StreamSource(name: 'MovieBox / VidSrc (Server 2)', url: serverVidSrc, quality: '1080p'),
                StreamSource(name: 'SuperStream / MultiMovies (Server 3 - Hindi/Multi)', url: serverMultiEmbed, quality: '1080p'),
                StreamSource(name: 'HDHub4U / 2Embed (Server 4)', url: server2Embed, quality: '1080p'),
                StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: serverAutoEmbed, quality: '720p'),
              ];
        url = sources.first.url;
      }
    }

    if (url == null) {
      final winner = await providerService.resolveFastestStreamSource(widget.item);
      url = winner.url;
      if (sources.isEmpty) sources = providerService.getSourcesForItem(widget.item);
    }

    if (context.mounted) {
      storage.addToHistory(widget.item);
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PlayerScreen(
            contentId: widget.item.id,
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
}
