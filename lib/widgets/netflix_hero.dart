import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../models/content_model.dart';

class NetflixHero extends StatelessWidget {
  final ContentItem item;
  final VoidCallback onPlay;
  final VoidCallback onInfo;
  final VoidCallback onMyList;
  final bool isSaved;

  const NetflixHero({
    super.key,
    required this.item,
    required this.onPlay,
    required this.onInfo,
    required this.onMyList,
    required this.isSaved,
  });

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    final heroHeight = size.height * 0.58;

    return SizedBox(
      height: heroHeight,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Backdrop Image
          if (item.backdropUrl != null || item.posterUrl != null)
            CachedNetworkImage(
              imageUrl: item.backdropUrl ?? item.posterUrl!,
              httpHeaders: const {
                'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36',
              },
              fit: BoxFit.cover,
              errorWidget: (_, __, ___) => Container(color: const Color(0xFF1F1F1F)),
            )
          else
            Container(color: const Color(0xFF1F1F1F)),

          // Netflix Gradient Overlays (Top vignette + Deep bottom fade)
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                stops: [0.0, 0.25, 0.6, 0.85, 1.0],
                colors: [
                  Color(0x99000000),
                  Colors.transparent,
                  Color(0x40141414),
                  Color(0xD9141414),
                  Color(0xFF141414),
                ],
              ),
            ),
          ),

          // Content Details at Bottom
          Positioned(
            bottom: 16,
            left: 20,
            right: 20,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Netflix N badge + Type
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE50914),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: const Text(
                        'DC',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      item.type.toUpperCase(),
                      style: const TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),

                // Giant Title
                Text(
                  item.title,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 6),

                // Genres line
                if (item.genres.isNotEmpty)
                  Text(
                    item.genres.take(4).join('  •  '),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                const SizedBox(height: 16),

                // Action Buttons Row (Play, My List, Info)
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    // My List
                    GestureDetector(
                      onTap: onMyList,
                      child: SizedBox(
                        width: 70,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isSaved ? Icons.check : Icons.add,
                              color: Colors.white,
                              size: 26,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              isSaved ? 'Saved' : 'My List',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Play Button
                    Expanded(
                      child: SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: onPlay,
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
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),

                    // Info Button
                    GestureDetector(
                      onTap: onInfo,
                      child: const SizedBox(
                        width: 70,
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.info_outline, color: Colors.white, size: 26),
                            SizedBox(height: 4),
                            Text(
                              'Info',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
