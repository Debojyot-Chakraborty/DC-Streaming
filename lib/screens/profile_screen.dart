import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/storage_service.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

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
                    color: const Color(0xFFE50914),
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFE50914).withOpacity(0.3),
                        blurRadius: 16,
                      ),
                    ],
                  ),
                  child: const Center(
                    child: Text(
                      'C',
                      style: TextStyle(color: Colors.white, fontSize: 44, fontWeight: FontWeight.w900),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Debojyoti',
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
            title: 'CloudStream MegaRepo',
            subtitle: 'Movies, Series, Anime Multi-Scrapers (Active)',
          ),
          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'Hindi & Regional Indian CSX',
            subtitle: 'Bollywood, Bengali, South Indian Dubbed (Active)',
          ),
          _buildTile(
            icon: Icons.check_circle,
            iconColor: Colors.green,
            title: 'IPTV-Org Live TV & Sports',
            subtitle: 'Cricket, News, Music & World Channels (Active)',
          ),

          const SizedBox(height: 24),
          const Text(
            'LOCAL PHONE STORAGE',
            style: TextStyle(color: Color(0xFFE50914), fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),

          _buildTile(
            icon: Icons.download_done,
            title: 'Offline Video Downloads',
            subtitle: '${storage.downloads.length} items saved locally on phone',
          ),
          _buildTile(
            icon: Icons.history,
            title: 'Watch History',
            subtitle: '${storage.history.length} items tracked',
          ),
          _buildTile(
            icon: Icons.bookmark,
            title: 'My Watchlist',
            subtitle: '${storage.watchlist.length} titles saved',
          ),

          const SizedBox(height: 24),
          const Text(
            'APP INFORMATION',
            style: TextStyle(color: Colors.white38, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 1.2),
          ),
          const SizedBox(height: 10),
          _buildTile(
            icon: Icons.info_outline,
            title: 'Chillz Stream Version',
            subtitle: 'v1.0.0 (Netflix UI Edition)',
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
      ),
    );
  }
}
