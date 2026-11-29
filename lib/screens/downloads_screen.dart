import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/storage_service.dart';
import 'detail_screen.dart';
import 'player_screen.dart';

class DownloadsScreen extends StatefulWidget {
  final int initialTab;
  const DownloadsScreen({super.key, this.initialTab = 0});

  @override
  State<DownloadsScreen> createState() => _DownloadsScreenState();
}

class _DownloadsScreenState extends State<DownloadsScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this, initialIndex: widget.initialTab);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final storage = context.watch<StorageService>();
    final downloads = storage.downloads;
    final watchlist = storage.watchlist;

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141414),
        elevation: 0,
        title: const Text(
          'Downloads & My List',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22),
        ),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFFE50914),
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white54,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
          tabs: [
            Tab(text: 'Offline Downloads (${downloads.length})'),
            Tab(text: 'My Watchlist (${watchlist.length})'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // 1. Offline Downloads
          downloads.isEmpty
              ? _buildEmptyState(
                  icon: Icons.download_for_offline_outlined,
                  title: 'Never be without DC',
                  subtitle: 'Download shows and movies so you can watch them offline without any internet connection.',
                )
              : ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: downloads.length,
                  itemBuilder: (context, index) {
                    final item = downloads[index];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF262626),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.all(8),
                        leading: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: item.posterUrl != null
                              ? CachedNetworkImage(
                                  imageUrl: item.posterUrl!,
                                  httpHeaders: const {
                                    'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                                  },
                                  width: 60,
                                  height: 80,
                                  fit: BoxFit.cover,
                                  errorWidget: (_, __, ___) => Container(width: 60, height: 80, color: Colors.black26),
                                )
                              : Container(width: 60, height: 80, color: Colors.black26),
                        ),
                        title: Text(
                          item.title,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                        ),
                        subtitle: const Row(
                          children: [
                            Icon(Icons.check_circle, color: Color(0xFFE50914), size: 14),
                            SizedBox(width: 4),
                            Text('Downloaded on Phone', style: TextStyle(color: Colors.white70, fontSize: 12)),
                          ],
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, color: Colors.white70),
                          onPressed: () => storage.removeDownload(item.id),
                        ),
                        onTap: () {
                          // Play offline directly!
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => PlayerScreen(
                                title: item.title,
                                streamUrl: item.streamUrl ?? '',
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),

          // 2. My Watchlist
          watchlist.isEmpty
              ? _buildEmptyState(
                  icon: Icons.bookmark_border,
                  title: 'Your Watchlist is Empty',
                  subtitle: 'Tap "+ My List" on any movie or series to save it here for quick access.',
                )
              : GridView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(12),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    childAspectRatio: 0.65,
                    crossAxisSpacing: 8,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: watchlist.length,
                  itemBuilder: (context, index) {
                    final item = watchlist[index];
                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => DetailScreen(item: item)),
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xFF262626),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: item.posterUrl != null
                            ? CachedNetworkImage(
                                imageUrl: item.posterUrl!,
                                fit: BoxFit.cover,
                                errorWidget: (_, __, ___) => Container(color: const Color(0xFF262626)),
                              )
                            : Container(
                                color: const Color(0xFF262626),
                                alignment: Alignment.center,
                                child: Text(
                                  item.title,
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                                ),
                              ),
                      ),
                    );
                  },
                ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 36),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white12,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: Colors.white70, size: 48),
            ),
            const SizedBox(height: 20),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.white60, fontSize: 13, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
