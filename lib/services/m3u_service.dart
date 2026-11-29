import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/content_model.dart';

class M3uService {
  static final RegExp _extInfRegex = RegExp(
    r'#EXTINF:-1\s*(?:tvg-id="([^"]*)")?\s*(?:tvg-name="([^"]*)")?\s*(?:tvg-logo="([^"]*)")?\s*(?:group-title="([^"]*)")?[^,]*,(.*)',
    caseSensitive: false,
  );

  static Future<List<ContentItem>> fetchPlaylist(String url, {String defaultCategory = 'Live TV'}) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'},
      ).timeout(const Duration(seconds: 15));

      if (response.statusCode == 200) {
        return parse(response.body, defaultCategory);
      }
    } catch (_) {}
    return [];
  }

  static List<ContentItem> parse(String content, String defaultCategory) {
    final lines = const LineSplitter().convert(content);
    final List<ContentItem> items = [];
    String? currentTitle;
    String? currentLogo;
    String? currentGroup;

    for (int i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;

      if (line.startsWith('#EXTINF:')) {
        final match = _extInfRegex.firstMatch(line);
        if (match != null) {
          currentLogo = match.group(3);
          currentGroup = match.group(4);
          currentTitle = match.group(5)?.trim();
        } else {
          final parts = line.split(',');
          if (parts.length > 1) {
            currentTitle = parts.sublist(1).join(',').trim();
          }
        }
      } else if (!line.startsWith('#') && line.startsWith(RegExp(r'https?://'))) {
        if (currentTitle != null && currentTitle.isNotEmpty) {
          final group = (currentGroup != null && currentGroup.isNotEmpty)
              ? currentGroup
              : defaultCategory;

          final id = 'iptv_${currentTitle.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]'), '_')}';

          items.add(
            ContentItem(
              id: id,
              title: currentTitle,
              posterUrl: currentLogo,
              backdropUrl: currentLogo,
              type: 'live',
              genres: [group],
              language: 'Live',
              streamUrl: line,
              isLive: true,
              sources: [StreamSource(name: 'Live Stream', url: line, quality: 'Live')],
            ),
          );
        }
        currentTitle = null;
        currentLogo = null;
        currentGroup = null;
      }
    }

    return items;
  }
}
