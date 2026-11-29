import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/content_model.dart';

class NetflixRow extends StatelessWidget {
  final String title;
  final List<ContentItem> items;
  final ValueChanged<ContentItem> onTap;
  final bool isTop10;

  const NetflixRow({
    super.key,
    required this.title,
    required this.items,
    required this.onTap,
    this.isTop10 = false,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 10),
          child: Text(
            title,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.2,
            ),
          ),
        ),
        SizedBox(
          height: isTop10 ? 190 : 160,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return isTop10
                  ? _buildTop10Item(item, index + 1)
                  : _buildStandardItem(item);
            },
          ),
        ),
      ],
    );
  }

  Widget _buildStandardItem(ContentItem item) {
    return GestureDetector(
      onTap: () => onTap(item),
      child: Container(
        width: 110,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(4),
          color: const Color(0xFF262626),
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
                errorWidget: (_, __, ___) => _buildFallback(item),
              )
            else
              _buildFallback(item),

            // Live badge if applicable
            if (item.isLive)
              Positioned(
                top: 6,
                right: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE50914),
                    borderRadius: BorderRadius.circular(2),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 9,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildTop10Item(ContentItem item, int rank) {
    return GestureDetector(
      onTap: () => onTap(item),
      child: Container(
        width: 150,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        child: Stack(
          alignment: Alignment.bottomRight,
          children: [
            // Giant Rank Number on Left
            Positioned(
              left: 0,
              bottom: -15,
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: 105,
                  fontWeight: FontWeight.w900,
                  color: Colors.white.withOpacity(0.15),
                  letterSpacing: -6,
                ),
              ),
            ),
            // Poster Card on Right
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: 105,
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(4),
                  color: const Color(0xFF262626),
                ),
                clipBehavior: Clip.antiAlias,
                child: item.posterUrl != null && item.posterUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: item.posterUrl!,
                        httpHeaders: const {
                          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
                        },
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _buildFallback(item),
                      )
                    : _buildFallback(item),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFallback(ContentItem item) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2A2A2A), Color(0xFF141414)],
        ),
      ),
      padding: const EdgeInsets.all(8),
      alignment: Alignment.center,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: const BoxDecoration(
              color: Color(0xFFE50914),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.play_arrow, color: Colors.white, size: 20),
          ),
          const SizedBox(height: 8),
          Text(
            item.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }
}
