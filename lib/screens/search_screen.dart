import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../services/provider_service.dart';
import '../models/content_model.dart';
import 'detail_screen.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});

  @override
  State<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends State<SearchScreen> {
  final TextEditingController _controller = TextEditingController();
  String _selectedCategory = 'All';
  String _selectedLanguage = 'All';

  final List<String> _categories = ['All', 'movie', 'series', 'anime', 'sports', 'music', 'live'];
  final List<String> _languages = ['All', 'Hindi', 'Bengali', 'English', 'Japanese'];

  Timer? _debounce;
  bool _isSearchingOnline = false;
  List<ContentItem> _onlineResults = [];

  void _onQueryChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _isSearchingOnline = false;
        _onlineResults = [];
      });
      return;
    }

    final providerService = context.read<ProviderService>();
    _debounce = Timer(const Duration(milliseconds: 300), () async {
      setState(() => _isSearchingOnline = true);
      final res = await providerService.searchOnline(
        query,
        category: _selectedCategory,
        language: _selectedLanguage,
      );
      if (mounted) {
        setState(() {
          _isSearchingOnline = false;
          _onlineResults = res;
        });
      }
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final providerService = context.watch<ProviderService>();
    final localResults = providerService.search(
      _controller.text,
      category: _selectedCategory,
      language: _selectedLanguage,
    );

    // Merge online results and local results seamlessly
    final Map<String, ContentItem> mergedMap = {};
    for (final item in _onlineResults) {
      mergedMap[item.deduplicationKey] = item;
    }
    for (final item in localResults) {
      if (!mergedMap.containsKey(item.deduplicationKey)) {
        mergedMap[item.deduplicationKey] = item;
      }
    }
    final results = mergedMap.values.toList();

    // Exact Match & Relevance Sorting (Prioritizes exact query match like Doraemon, Akka, etc.)
    final queryText = _controller.text.toLowerCase().trim();
    if (queryText.isNotEmpty) {
      results.sort((a, b) {
        final aT = a.title.toLowerCase().trim();
        final bT = b.title.toLowerCase().trim();

        // 1. Exact match gets highest priority (e.g. "doraemon" == "doraemon")
        final aExact = aT == queryText;
        final bExact = bT == queryText;
        if (aExact && !bExact) return -1;
        if (bExact && !aExact) return 1;

        // 2. Starts with query (e.g. "doraemon: ..." starts with "doraemon")
        final aStarts = aT.startsWith(queryText);
        final bStarts = bT.startsWith(queryText);
        if (aStarts && !bStarts) return -1;
        if (bStarts && !aStarts) return 1;

        // 3. Contains as a word
        final aWords = aT.split(RegExp(r'\s+'));
        final bWords = bT.split(RegExp(r'\s+'));
        final aHasWord = aWords.contains(queryText);
        final bHasWord = bWords.contains(queryText);
        if (aHasWord && !bHasWord) return -1;
        if (bHasWord && !aHasWord) return 1;

        // 4. Fallback to rating
        return (b.rating ?? 0).compareTo(a.rating ?? 0);
      });
    }

    return Scaffold(
      backgroundColor: const Color(0xFF141414),
      body: SafeArea(
        child: Column(
          children: [
            // Netflix Search Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              color: const Color(0xFF1E1E1E),
              child: Row(
                children: [
                  const Icon(Icons.search, color: Colors.white70),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onChanged: _onQueryChanged,
                      autofocus: false,
                      style: const TextStyle(color: Colors.white, fontSize: 16),
                      decoration: const InputDecoration(
                        hintText: 'Search any movie, anime, channel (e.g. Hanuman)...',
                        hintStyle: TextStyle(color: Colors.white38),
                        border: InputBorder.none,
                        isDense: true,
                      ),
                    ),
                  ),
                  if (_isSearchingOnline)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFFE50914)),
                    )
                  else if (_controller.text.isNotEmpty)
                    GestureDetector(
                      onTap: () {
                        _controller.clear();
                        _onQueryChanged('');
                      },
                      child: const Icon(Icons.close, color: Colors.white70, size: 20),
                    ),
                ],
              ),
            ),

            // Filter Bars: Category Pills + Language Dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(
                children: [
                  // Categories horizontal scroll
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      physics: const BouncingScrollPhysics(),
                      child: Row(
                        children: _categories.map((cat) {
                          final label = cat == 'All'
                              ? 'All'
                              : (cat == 'live' ? 'Live TV' : '${cat[0].toUpperCase()}${cat.substring(1)}');
                          final isSelected = _selectedCategory == cat;
                          return GestureDetector(
                            onTap: () {
                              setState(() => _selectedCategory = cat);
                              _onQueryChanged(_controller.text);
                            },
                            child: Container(
                              margin: const EdgeInsets.only(right: 8),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              decoration: BoxDecoration(
                                color: isSelected ? const Color(0xFFE50914) : Colors.white12,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Text(
                                label,
                                style: TextStyle(
                                  color: isSelected ? Colors.white : Colors.white70,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ),

                  // Language Dropdown
                  Container(
                    margin: const EdgeInsets.only(left: 8),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    decoration: BoxDecoration(
                      color: Colors.white12,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: DropdownButton<String>(
                      value: _selectedLanguage,
                      dropdownColor: const Color(0xFF262626),
                      underline: const SizedBox.shrink(),
                      icon: const Icon(Icons.arrow_drop_down, color: Colors.white70, size: 18),
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      items: _languages.map((l) => DropdownMenuItem(value: l, child: Text(l))).toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() => _selectedLanguage = val);
                          _onQueryChanged(_controller.text);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),

            // Search Results or Popular Searches
            Expanded(
              child: _controller.text.trim().isEmpty
                  ? _buildPopularSearches(providerService)
                  : _buildResultsGrid(results),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPopularSearches(ProviderService providerService) {
    final popular = [
      ...providerService.allSeries.take(4),
      ...providerService.allMovies.take(4),
      ...providerService.allAnime.take(4),
    ];

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      children: [
        const Text(
          'Recommended & Popular',
          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 12),
        ...popular.map((item) => Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: const Color(0xFF262626),
                borderRadius: BorderRadius.circular(4),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                leading: ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: item.posterUrl != null
                      ? CachedNetworkImage(
                          imageUrl: item.posterUrl!,
                          httpHeaders: const {
                            'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                          },
                          width: 50,
                          height: 60,
                          fit: BoxFit.cover,
                          errorWidget: (_, __, ___) => Container(width: 50, height: 60, color: Colors.black26),
                        )
                      : Container(width: 50, height: 60, color: Colors.black26),
                ),
                title: Text(
                  item.title,
                  style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 14),
                ),
                subtitle: Text(
                  '${item.type.toUpperCase()} • ${item.year ?? 2024}',
                  style: const TextStyle(color: Colors.white38, fontSize: 12),
                ),
                trailing: const Icon(Icons.play_circle_outline, color: Colors.white70, size: 28),
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => DetailScreen(item: item)),
                ),
              ),
            )),
      ],
    );
  }

  Widget _buildResultsGrid(List<ContentItem> results) {
    if (results.isEmpty && !_isSearchingOnline) {
      return const Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search_off, color: Colors.white38, size: 54),
            SizedBox(height: 12),
            Text(
              'No matches found. Try searching another title.',
              style: TextStyle(color: Colors.white70, fontSize: 15),
            ),
          ],
        ),
      );
    }

    return GridView.builder(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.all(12),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        childAspectRatio: 0.65,
        crossAxisSpacing: 8,
        mainAxisSpacing: 10,
      ),
      itemCount: results.length,
      itemBuilder: (context, index) {
        final item = results[index];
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
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (item.posterUrl != null && item.posterUrl!.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: item.posterUrl!,
                    httpHeaders: const {
                      'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                    },
                    fit: BoxFit.cover,
                    errorWidget: (_, __, ___) => Container(
                      color: const Color(0xFF262626),
                      padding: const EdgeInsets.all(6),
                      alignment: Alignment.center,
                      child: Text(
                        item.title,
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                  )
                else
                  Container(
                    color: const Color(0xFF262626),
                    padding: const EdgeInsets.all(6),
                    alignment: Alignment.center,
                    child: Text(
                      item.title,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
