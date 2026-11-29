import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/storage_service.dart';
import '../services/update_service.dart';
import 'downloads_screen.dart';
import 'detail_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  bool _isCheckingUpdate = false;

  Future<void> _checkUpdate(BuildContext context) async {
    setState(() => _isCheckingUpdate = true);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Checking GitHub for DC updates...'),
        duration: Duration(seconds: 2),
        backgroundColor: Color(0xFF262626),
      ),
    );

    final updateInfo = await UpdateService.checkForUpdate();
    if (!mounted) return;
    setState(() => _isCheckingUpdate = false);

    if (updateInfo != null && updateInfo['hasUpdate'] == true) {
      UpdateService.promptUpdate(context, updateInfo);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You are on the latest version of DC (v${UpdateService.currentVersion})!'),
          backgroundColor: Color(0xFFE50914),
          duration: Duration(seconds: 3),
        ),
      );
    }
  }

  void _showHistorySheet(BuildContext context, StorageService storage) {
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1F1F1F),
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final history = storage.history;
            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Watch History',
                        style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w900),
                      ),
                      if (history.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            storage.clearHistory();
                            setSheetState(() {});
                            Navigator.pop(ctx);
                          },
                          icon: const Icon(Icons.delete_sweep, color: Color(0xFFE50914), size: 18),
                          label: const Text('Clear All', style: TextStyle(color: Color(0xFFE50914))),
                        ),
                    ],
                  ),
                  const Divider(color: Colors.white12),
                  if (history.isEmpty)
                    const Expanded(
                      child: Center(
                        child: Text(
                          'No watch history yet.\nStart streaming any movie or series!',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.white54, fontSize: 14),
                        ),
                      ),
                    )
                  else
                    Expanded(
                      child: ListView.builder(
                        physics: const BouncingScrollPhysics(),
                        itemCount: history.length,
                        itemBuilder: (ctx, i) {
                          final item = history[i];
                          return ListTile(
                            contentPadding: const EdgeInsets.symmetric(vertical: 4),
                            leading: Container(
                              width: 50,
                              height: 50,
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Icon(Icons.play_circle_fill, color: Color(0xFFE50914)),
                            ),
                            title: Text(item.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                            subtitle: Text(item.type.toUpperCase(), style: const TextStyle(color: Colors.white38, fontSize: 11)),
                            trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
                            onTap: () {
                              Navigator.pop(ctx);
                              Navigator.push(
                                context,
                                MaterialPageRoute(builder: (_) => DetailScreen(item: item)),
                              );
                            },
                          );
                        },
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

  @override
  Widget build(BuildContext context) {
    final storage = context.watch<StorageService>();

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      appBar: AppBar(
        backgroundColor: const Color(0xFF141414),
        elevation: 0,
        title: const Text(
          'My Profile & Settings',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900, fontSize: 22),
        ),
      ),
      body: ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          // Netflix Profile Card
          Center(
            child: Column(
              children: [
                Container(
                  width: 80,
                  height: 80,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFE50914).withOpacity(0.35),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.asset(
                    'assets/dc_logo.png',
                    fit: BoxFit.cover,
                    errorBuilder: (context, error, stackTrace) => Container(
                      color: const Color(0xFFE50914),
                      child: const Center(
                        child: Text(
                          'DC',
                          style: TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w900),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'DC Member',
                  style: TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'All-in-One Personal Streamer',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 30),

          // Section Header: Pre-installed Repositories
          const Text(
            'BUILT-IN EXTENSIONS (HARDCODED)',
            style: TextStyle(color: Color(0xFFE50914), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),

          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'MovieBox & SuperStream',
            subtitle: 'Direct high-speed streams, movies & series (Active)',
          ),
          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'HDHub4U & HDMovies2 & AllMoviesLand',
            subtitle: 'Bollywood, Dual Audio, Hindi Dubbed 1080p (Active)',
          ),
          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'AnimeDekho & AnimeSalt & AnimeVortex',
            subtitle: 'Global & Hindi Subbed/Dubbed Anime (Active)',
          ),
          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'MoviesDrive & CineFreak & DudeFilms',
            subtitle: 'Regional Bengali & Multi-Audio Movies (Active)',
          ),
          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'Live Sports & CricyFi & JioTV IPTV',
            subtitle: 'Cricket, Football, News & Entertainment (Active)',
          ),

          const SizedBox(height: 24),
          const Text(
            'LOCAL PHONE STORAGE & LIBRARY',
            style: TextStyle(color: Color(0xFFE50914), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),

          _buildTile(
            icon: Icons.download_done,
            iconColor: const Color(0xFFE50914),
            title: 'Offline Video Downloads',
            subtitle: '${storage.downloads.length} items saved locally on phone',
            trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DownloadsScreen(initialTab: 0)),
              );
            },
          ),
          _buildTile(
            icon: Icons.bookmark,
            iconColor: Colors.amber,
            title: 'My Watchlist',
            subtitle: '${storage.watchlist.length} titles saved',
            trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const DownloadsScreen(initialTab: 1)),
              );
            },
          ),
          _buildTile(
            icon: Icons.history,
            iconColor: Colors.blueAccent,
            title: 'Watch History',
            subtitle: '${storage.history.length} items tracked (Tap to view/clear)',
            trailing: const Icon(Icons.arrow_forward_ios, color: Colors.white38, size: 14),
            onTap: () => _showHistorySheet(context, storage),
          ),

          const SizedBox(height: 24),
          const Text(
            'APP INFORMATION & UPDATES',
            style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),

          _buildTile(
            icon: _isCheckingUpdate ? Icons.hourglass_top : Icons.system_update_alt,
            iconColor: const Color(0xFFE50914),
            title: 'Check for Updates (OTA)',
            subtitle: _isCheckingUpdate ? 'Checking GitHub Releases...' : 'Tap to check latest GitHub APK release',
            trailing: _isCheckingUpdate
                ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE50914)))
                : const Icon(Icons.refresh, color: Colors.white38, size: 18),
            onTap: _isCheckingUpdate ? null : () => _checkUpdate(context),
          ),
          _buildTile(
            icon: Icons.info_outline,
            title: 'DC Version',
            subtitle: 'v${UpdateService.currentVersion} (Netflix UI Edition)',
          ),
          _buildTile(
            icon: Icons.speed,
            title: 'Auto-Stream Resolution',
            subtitle: 'First-fastest server auto-selection enabled',
          ),
          const SizedBox(height: 40),
        ],
      ),
    );
  }

  Widget _buildTile({
    required IconData icon,
    Color iconColor = Colors.white70,
    required String title,
    required String subtitle,
    Widget? trailing,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(6),
      ),
      child: ListTile(
        leading: Icon(icon, color: iconColor),
        title: Text(title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        trailing: trailing,
        onTap: onTap,
      ),
    );
  }
}
