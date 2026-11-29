import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/content_model.dart';

class PlayerScreen extends StatefulWidget {
  final String title;
  final String streamUrl;
  final String? embedUrl;
  final List<StreamSource> sources;
  final bool isLive;

  const PlayerScreen({
    super.key,
    required this.title,
    required this.streamUrl,
    this.embedUrl,
    this.sources = const [],
    this.isLive = false,
  });

  @override
  State<PlayerScreen> createState() => _PlayerScreenState();
}

class _PlayerScreenState extends State<PlayerScreen> {
  // Player Engines
  bool _useWebEmbed = false;
  late String _activeUrl;
  int _activeSourceIndex = 0;

  // Native Player
  VideoPlayerController? _videoPlayerController;
  ChewieController? _chewieController;
  bool _isLoading = true;
  String? _errorMessage;
  bool _isFillScreen = false;

  // Webview Controller
  WebViewController? _webViewController;

  List<StreamSource> get _effectiveSources {
    if (widget.sources.isNotEmpty) return widget.sources;
    return [
      StreamSource(name: 'MovieBox / VidSrc (Server 1)', url: widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'HDHub4U / 2Embed (Server 2)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 3)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
    ];
  }

  @override
  void initState() {
    super.initState();
    _activeUrl = widget.streamUrl;

    // Set immersive mode
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // Check if URL is an embed webpage or direct video
    if (_isWebPage(_activeUrl)) {
      _initWebEmbed(_activeUrl);
    } else {
      _initNativePlayer();
    }
  }

  bool _isWebPage(String url) {
    return url.contains('vidsrc') ||
        url.contains('2embed') ||
        url.contains('autoembed') ||
        url.contains('multiembed') ||
        url.contains('embed') ||
        url.contains('smashy') ||
        url.contains('youtube.com') ||
        url.contains('.html') ||
        (!url.contains('.m3u8') && !url.contains('.mp4') && !url.contains('.mkv') && !url.contains('.webm'));
  }

  Future<void> _initNativePlayer() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _useWebEmbed = false;
    });

    try {
      _chewieController?.dispose();
      await _videoPlayerController?.dispose();

      _videoPlayerController = VideoPlayerController.networkUrl(
        Uri.parse(_activeUrl),
        httpHeaders: const {
          'User-Agent': 'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36',
          'Referer': 'https://google.com',
          'Origin': 'https://google.com',
        },
      );

      await _videoPlayerController!.initialize();

      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: true,
        looping: widget.isLive,
        isLive: widget.isLive,
        allowFullScreen: true,
        allowMuting: true,
        showControls: true,
        materialProgressColors: ChewieProgressColors(
          playedColor: const Color(0xFFE50914),
          handleColor: const Color(0xFFE50914),
          bufferedColor: Colors.white24,
          backgroundColor: Colors.white10,
        ),
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    } catch (e) {
      // Auto-failover to Web Embed Scraper Engine
      if (mounted) {
        _tryNextSourceOrEmbed();
      }
    }
  }

  void _tryNextSourceOrEmbed() {
    final sources = _effectiveSources;
    if (_activeSourceIndex + 1 < sources.length) {
      _switchSource(_activeSourceIndex + 1);
    } else {
      final fallback = widget.embedUrl ?? 'https://vidsrc.me/embed/movie?imdb=tt0848228';
      _initWebEmbed(fallback);
    }
  }

  void _initWebEmbed(String url) {
    setState(() {
      _useWebEmbed = true;
      _isLoading = false;
      _errorMessage = null;
    });

    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent('Mozilla/5.0 (Linux; Android 13; SM-S908B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36')
      ..setNavigationDelegate(
        NavigationDelegate(
          onWebResourceError: (WebResourceError error) {
            // Auto failover on main frame failure
            if (error.isForMainFrame ?? false) {
              if (mounted && _activeSourceIndex + 1 < _effectiveSources.length) {
                _switchSource(_activeSourceIndex + 1);
              }
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            final target = request.url.toLowerCase();
            // Allow streaming domains
            if (target.contains('vidsrc') ||
                target.contains('2embed') ||
                target.contains('autoembed') ||
                target.contains('multiembed') ||
                target.contains('embed') ||
                target.contains('stream') ||
                target.contains('m3u8') ||
                target.contains('mp4') ||
                target.contains('googlevideo') ||
                target.contains('cloudflare') ||
                target.contains('cdn') ||
                target.contains('akamai') ||
                target.contains('blob:') ||
                target.contains('data:')) {
              return NavigationDecision.navigate;
            }

            // Block external ad popups and redirects
            if (target.contains('doubleclick') ||
                target.contains('pop') ||
                target.contains('bet') ||
                target.contains('ad') ||
                target.contains('track') ||
                target.contains('redirect') ||
                target.contains('play.google.com') ||
                target.contains('telegram')) {
              return NavigationDecision.prevent;
            }

            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(url));

    _webViewController = controller;
  }

  void _switchSource(int index) {
    final sources = _effectiveSources;
    if (index >= 0 && index < sources.length) {
      setState(() {
        _activeSourceIndex = index;
        _activeUrl = sources[index].url;
      });
      if (_isWebPage(_activeUrl)) {
        _initWebEmbed(_activeUrl);
      } else {
        _initNativePlayer();
      }
    }
  }

  void _toggleFillScreen() {
    setState(() {
      _isFillScreen = !_isFillScreen;
    });
  }

  void _toggleOrientation() {
    final orientation = MediaQuery.of(context).orientation;
    if (orientation == Orientation.landscape) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.portraitUp,
      ]);
    } else {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  @override
  void dispose() {
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.portraitUp,
      DeviceOrientation.portraitDown,
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

    _chewieController?.dispose();
    _videoPlayerController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sources = _effectiveSources;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. VIDEO LAYER (Native or Web Embed)
          if (_isLoading)
            const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(color: Color(0xFFE50914)),
                  SizedBox(height: 16),
                  Text('Resolving fastest CloudStream extension...', style: TextStyle(color: Colors.white70, fontSize: 14)),
                ],
              ),
            )
          else if (_useWebEmbed && _webViewController != null)
            SafeArea(
              child: WebViewWidget(controller: _webViewController!),
            )
          else if (_chewieController != null)
            Center(
              child: _isFillScreen
                  ? SizedBox.expand(
                      child: FittedBox(
                        fit: BoxFit.cover,
                        child: SizedBox(
                          width: _videoPlayerController!.value.size.width > 0
                              ? _videoPlayerController!.value.size.width
                              : 1920,
                          height: _videoPlayerController!.value.size.height > 0
                              ? _videoPlayerController!.value.size.height
                              : 1080,
                          child: Chewie(controller: _chewieController!),
                        ),
                      ),
                    )
                  : Chewie(controller: _chewieController!),
            )
          else if (_errorMessage != null)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.error_outline, color: Color(0xFFE50914), size: 48),
                  const SizedBox(height: 12),
                  Text(_errorMessage!, style: const TextStyle(color: Colors.white, fontSize: 16)),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFE50914)),
                    child: const Text('Back to Movies', style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ),

          // 2. TOP BAR CONTROLS OVERLAY
          Positioned(
            top: 12,
            left: 12,
            right: 12,
            child: SafeArea(
              child: Row(
                children: [
                  // Back button
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_back, color: Colors.white, size: 22),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // Title
                  Expanded(
                    child: Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        shadows: [Shadow(color: Colors.black, blurRadius: 6)],
                      ),
                    ),
                  ),

                  // Fill / Fit Aspect Ratio Toggle
                  GestureDetector(
                    onTap: _toggleFillScreen,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isFillScreen ? Icons.fullscreen_exit : Icons.fullscreen,
                            color: Colors.white,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            _isFillScreen ? 'FIT' : 'FILL',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Orientation switch
                  GestureDetector(
                    onTap: _toggleOrientation,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.screen_rotation, color: Colors.white, size: 18),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Server Selector Popup
                  PopupMenuButton<int>(
                    color: const Color(0xFF262626),
                    icon: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE50914),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        children: [
                          Icon(Icons.dns, color: Colors.white, size: 14),
                          SizedBox(width: 4),
                          Text('Servers', style: TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                    onSelected: (idx) {
                      _switchSource(idx);
                    },
                    itemBuilder: (ctx) {
                      final items = <PopupMenuEntry<int>>[];
                      for (int i = 0; i < sources.length; i++) {
                        items.add(PopupMenuItem(
                          value: i,
                          child: Text(
                            sources[i].name,
                            style: TextStyle(
                              color: _activeSourceIndex == i ? const Color(0xFFE50914) : Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ));
                      }
                      return items;
                    },
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
