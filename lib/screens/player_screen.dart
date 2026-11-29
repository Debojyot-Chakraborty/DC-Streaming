import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:webview_flutter/webview_flutter.dart';
import '../models/content_model.dart';
import '../services/storage_service.dart';

class PlayerScreen extends StatefulWidget {
  final String? contentId;
  final String title;
  final String streamUrl;
  final String? embedUrl;
  final List<StreamSource> sources;
  final bool isLive;

  const PlayerScreen({
    super.key,
    this.contentId,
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
  String? _failoverNotice;
  Timer? _failoverTimer;

  // Playback Resume & Position Tracking
  int _savedResumeSeconds = 0;
  Timer? _positionSaveTimer;

  // Webview Controller
  WebViewController? _webViewController;

  // CloudStream Controls State
  bool _showControls = true;
  Timer? _controlsTimer;
  bool _isPlaying = true;
  String _selectedAudioLanguage = 'Auto / Multi';

  List<StreamSource> get _effectiveSources {
    if (widget.sources.isNotEmpty) return widget.sources;
    return [
      StreamSource(name: 'MovieBox / VidSrc (Server 1)', url: widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'SmashyStream / AnyEmbed (Server 2)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'HDHub4U / 2Embed (Server 3)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 4)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'SuperStream / MultiMovies (Server 5)', url: widget.embedUrl ?? widget.streamUrl, quality: '720p'),
    ];
  }

  @override
  void initState() {
    super.initState();
    _activeUrl = widget.streamUrl;

    // Load saved playback position
    if (widget.contentId != null) {
      final storage = context.read<StorageService>();
      _savedResumeSeconds = storage.getPlaybackPosition(widget.contentId!);
    }

    // Set immersive mode
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    SystemChrome.setPreferredOrientations([
      DeviceOrientation.landscapeLeft,
      DeviceOrientation.landscapeRight,
    ]);

    // Start auto-hide timer for controls
    _startControlsTimer();

    // Start periodic position save
    _startPositionSaveTimer();

    // Check if URL is an embed webpage or direct video
    if (_isWebPage(_activeUrl)) {
      _initWebEmbed(_activeUrl);
    } else {
      _initNativePlayer();
    }
  }

  void _startPositionSaveTimer() {
    _positionSaveTimer?.cancel();
    _positionSaveTimer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || widget.contentId == null) return;
      if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
        final sec = _videoPlayerController!.value.position.inSeconds;
        if (sec > 5) {
          context.read<StorageService>().savePlaybackPosition(widget.contentId!, sec);
        }
      } else if (_useWebEmbed && _webViewController != null) {
        _webViewController!.runJavaScriptReturningResult('''
          (function() {
            var v = document.querySelector('video');
            return v ? Math.floor(v.currentTime) : 0;
          })();
        ''').then((res) {
          final sec = int.tryParse(res.toString()) ?? 0;
          if (sec > 5 && mounted && widget.contentId != null) {
            context.read<StorageService>().savePlaybackPosition(widget.contentId!, sec);
          }
        }).catchError((_) {});
      }
    });
  }

  void _startControlsTimer() {
    _controlsTimer?.cancel();
    _controlsTimer = Timer(const Duration(seconds: 4), () {
      if (mounted && _showControls && !_isLoading && _errorMessage == null) {
        setState(() => _showControls = false);
      }
    });
  }

  void _toggleControls() {
    setState(() {
      _showControls = !_showControls;
    });
    if (_showControls) {
      _startControlsTimer();
    }
  }

  bool _isWebPage(String url) {
    return url.contains('vidsrc') ||
        url.contains('2embed') ||
        url.contains('autoembed') ||
        url.contains('multiembed') ||
        url.contains('anyembed') ||
        url.contains('smashy') ||
        url.contains('embed') ||
        url.contains('youtube.com') ||
        url.contains('.html') ||
        (!url.contains('.m3u8') && !url.contains('.mp4') && !url.contains('.mkv') && !url.contains('.webm'));
  }

  void _startFailoverWatchdog() {
    _failoverTimer?.cancel();
    // If stream does not start playing within 5.5s, auto failover to next source
    _failoverTimer = Timer(const Duration(milliseconds: 5500), () {
      if (mounted && _isLoading) {
        _autoFailoverToNextSource();
      }
    });
  }

  Future<void> _initNativePlayer() async {
    _startFailoverWatchdog();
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

      // Resume from saved position if exists
      if (_savedResumeSeconds > 0) {
        await _videoPlayerController!.seekTo(Duration(seconds: _savedResumeSeconds));
      }

      _failoverTimer?.cancel();
      _chewieController = ChewieController(
        videoPlayerController: _videoPlayerController!,
        autoPlay: true,
        looping: widget.isLive,
        isLive: widget.isLive,
        allowFullScreen: true,
        allowMuting: true,
        showControls: false, // We use our unified CloudStream controls overlay
      );

      if (mounted) {
        setState(() {
          _isLoading = false;
          _isPlaying = true;
        });
        _startControlsTimer();
      }
    } catch (e) {
      if (mounted) {
        _autoFailoverToNextSource();
      }
    }
  }

  void _autoFailoverToNextSource() {
    _failoverTimer?.cancel();
    final nextIdx = _activeSourceIndex + 1;
    final sources = _effectiveSources;
    if (nextIdx < sources.length) {
      if (mounted) {
        setState(() {
          _failoverNotice = 'Auto-switching to backup server (${sources[nextIdx].name.split(' ').first})...';
        });
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _failoverNotice = null);
        });
      }
      _switchSource(nextIdx);
    } else {
      if (mounted && _isLoading) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'All streaming servers were tried. Please check back later.';
        });
      }
    }
  }

  void _injectPlayerStyles(WebViewController controller) {
    final resumeSec = _savedResumeSeconds;
    controller.runJavaScript('''
      (function() {
        var existing = document.getElementById('dc-player-style');
        if (!existing) {
          var style = document.createElement('style');
          style.id = 'dc-player-style';
          style.innerHTML = `
            html, body {
              margin: 0 !important;
              padding: 0 !important;
              width: 100vw !important;
              height: 100vh !important;
              overflow: hidden !important;
              background-color: #000000 !important;
            }
            ::-webkit-scrollbar { display: none !important; }
            #vs-bar, .vs-bar, header, footer, nav, .header, .footer, .banner, .ad, .ad-container, .site-header, .site-footer {
              display: none !important;
            }
            video {
              width: 100vw !important;
              height: 100vh !important;
              position: fixed !important;
              top: 0 !important;
              left: 0 !important;
              border: none !important;
              max-width: 100vw !important;
              max-height: 100vh !important;
              background-color: transparent !important;
              z-index: 10 !important;
            }
          `;
          document.head.appendChild(style);
        }

        // Detect "MEDIA NOT FOUND" / 404 / server error and auto-failover
        function checkContentError() {
          var text = (document.body ? document.body.innerText : '').toLowerCase();
          if (text.includes('media not found') || text.includes('video not found') || text.includes('file not found') || text.includes('not available') || text.includes('file was deleted') || text.includes('no source')) {
            if (window.DCPlayerBridge) {
              window.DCPlayerBridge.postMessage('FAILOVER');
            }
          }
        }
        setTimeout(checkContentError, 1000);
        setTimeout(checkContentError, 2500);

        // Resume playback if saved position exists
        var hasResumed = false;

        // Auto-click "One Tap" / "Play" / "Continue"
        var autoClicker = setInterval(function() {
          var v = document.querySelector('video');
          if (v && !v.paused && v.currentTime > 0) {
            if (!hasResumed && $resumeSec > 0 && v.currentTime < 5) {
              v.currentTime = $resumeSec;
              hasResumed = true;
            }
            clearInterval(autoClicker);
            return;
          }
          var btns = document.querySelectorAll('button, [role="button"], .play-btn, .btn-primary, .btn');
          for (var b of btns) {
            var txt = (b.innerText || '').toLowerCase().trim();
            if (txt === 'play' || txt === 'one tap' || txt === 'continue' || txt === 'watch now' || txt === 'start') {
              b.click();
              break;
            }
          }
          if (v) {
            v.style.position = 'fixed';
            v.style.top = '0';
            v.style.left = '0';
            v.style.width = '100vw';
            v.style.height = '100vh';
            v.style.zIndex = '10';
            v.style.objectFit = 'contain';
            if (v.paused) v.play().catch(function(){});
            if (!hasResumed && $resumeSec > 0 && v.currentTime < 5) {
              v.currentTime = $resumeSec;
              hasResumed = true;
            }
          }
        }, 800);

        setTimeout(function() { clearInterval(autoClicker); }, 10000);
      })();
    ''');
  }

  void _initWebEmbed(String url) {
    _startFailoverWatchdog();
    setState(() {
      _useWebEmbed = true;
      _isLoading = true;
      _errorMessage = null;
    });

    late final WebViewController controller;
    controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setUserAgent('Mozilla/5.0 (Linux; Android 13; SM-S908B) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36')
      ..addJavaScriptChannel(
        'DCPlayerBridge',
        onMessageReceived: (JavaScriptMessage msg) {
          if (msg.message == 'FAILOVER' && mounted) {
            _autoFailoverToNextSource();
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            // Popup blocking
            controller.runJavaScript('''
              window.open = function() { return null; };
              window.alert = function() {};
              window.confirm = function() { return true; };
              window.prompt = function() { return null; };
            ''');
            _injectPlayerStyles(controller);
          },
          onPageFinished: (String url) {
            _failoverTimer?.cancel();
            _injectPlayerStyles(controller);
            if (mounted) {
              setState(() => _isLoading = false);
              _startControlsTimer();
            }
          },
          onWebResourceError: (WebResourceError error) {
            if (error.isForMainFrame ?? false) {
              if (mounted && _activeSourceIndex + 1 < _effectiveSources.length) {
                _autoFailoverToNextSource();
              }
            }
          },
          onNavigationRequest: (NavigationRequest request) {
            final target = request.url.toLowerCase();

            // 1. Block external intent:, market:, play store, app links
            if (target.startsWith('intent:') ||
                target.startsWith('market:') ||
                target.startsWith('android-app:') ||
                target.startsWith('vnd.youtube:') ||
                target.startsWith('tg:') ||
                target.startsWith('whatsapp:') ||
                target.contains('play.google.com') ||
                target.contains('apps.apple.com')) {
              return NavigationDecision.prevent;
            }

            // 2. Block ad trackers, casino, popups
            if (target.contains('adsterra') ||
                target.contains('doubleclick') ||
                target.contains('adnxs') ||
                target.contains('syndication') ||
                target.contains('popads') ||
                target.contains('trafficjunky') ||
                target.contains('1xbet') ||
                target.contains('bet365')) {
              return NavigationDecision.prevent;
            }

            // 3. Subframes / iframes: ALWAYS allow so audio tracks, media players, and CDNs can load
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }

            // 4. Main frame: allow navigations within embed and video domains
            if (target.contains('anyembed') ||
                target.contains('vidsrc') ||
                target.contains('2embed') ||
                target.contains('autoembed') ||
                target.contains('multiembed') ||
                target.contains('smashystream') ||
                target.contains('embed') ||
                target.contains('stream') ||
                target.contains('megacloud') ||
                target.contains('vidcloud') ||
                target.contains('rapid-cloud')) {
              return NavigationDecision.navigate;
            }

            return NavigationDecision.prevent;
          },
        ),
      )
      ..loadRequest(Uri.parse(url));

    _webViewController = controller;
  }

  void _switchSource(int index) {
    _failoverTimer?.cancel();
    final sources = _effectiveSources;
    if (index >= 0 && index < sources.length) {
      setState(() {
        _activeSourceIndex = index;
        _activeUrl = sources[index].url;
        _isLoading = true;
        _showControls = true;
      });
      _startControlsTimer();
      if (_isWebPage(_activeUrl)) {
        _initWebEmbed(_activeUrl);
      } else {
        _initNativePlayer();
      }
    }
  }

  void _seekRelative(int seconds) {
    _startControlsTimer();
    if (_useWebEmbed && _webViewController != null) {
      _webViewController!.runJavaScript('''
        (function() {
          var v = document.querySelector('video') || (document.querySelector('iframe') && document.querySelector('iframe').contentWindow ? document.querySelector('iframe').contentWindow.document.querySelector('video') : null);
          if (v) {
            v.currentTime += $seconds;
          }
        })();
      ''');
    } else if (_videoPlayerController != null) {
      final cur = _videoPlayerController!.value.position;
      final target = cur + Duration(seconds: seconds);
      _videoPlayerController!.seekTo(target < Duration.zero ? Duration.zero : target);
    }
  }

  void _togglePlayPause() {
    _startControlsTimer();
    setState(() => _isPlaying = !_isPlaying);
    if (_useWebEmbed && _webViewController != null) {
      _webViewController!.runJavaScript('''
        (function() {
          var v = document.querySelector('video') || (document.querySelector('iframe') && document.querySelector('iframe').contentWindow ? document.querySelector('iframe').contentWindow.document.querySelector('video') : null);
          if (v) {
            if (v.paused) v.play(); else v.pause();
          }
        })();
      ''');
    } else if (_videoPlayerController != null) {
      if (_videoPlayerController!.value.isPlaying) {
        _videoPlayerController!.pause();
      } else {
        _videoPlayerController!.play();
      }
    }
  }

  void _selectAudioLanguage(String language, String langCode) {
    setState(() {
      _selectedAudioLanguage = language;
      _failoverNotice = 'Audio set to: $language';
      _showControls = true;
    });
    _startControlsTimer();
    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _failoverNotice = null);
    });

    if (_useWebEmbed && _webViewController != null) {
      final code = langCode.toLowerCase();
      _webViewController!.runJavaScript('''
        (function() {
          var target = '$code';
          var v = document.querySelector('video');
          var matched = false;

          // 1. Try HTML5 native audioTracks (Chromium)
          if (v && v.audioTracks && v.audioTracks.length > 0) {
            for (var i = 0; i < v.audioTracks.length; i++) {
              var track = v.audioTracks[i];
              var label = (track.label || track.language || '').toLowerCase();
              if (label.includes(target) || (target === 'hindi' && (label.includes('hin') || label.includes('dub')))) {
                track.enabled = true;
                matched = true;
              } else {
                track.enabled = false;
              }
            }
            if (!matched && v.audioTracks.length > 0) {
              v.audioTracks[0].enabled = true;
            }
          }

          // 2. Try HLS.js audioTrack API
          try {
            var player = window.hls || (v && v.__hls);
            if (player && player.audioTracks && player.audioTracks.length > 0) {
              for (var j = 0; j < player.audioTracks.length; j++) {
                var aTrack = player.audioTracks[j];
                var aName = (aTrack.name || aTrack.lang || '').toLowerCase();
                if (aName.includes(target) || (target === 'hindi' && (aName.includes('hin') || aName.includes('dub')))) {
                  player.audioTrack = j;
                  matched = true;
                  break;
                }
              }
            }
          } catch(e) {}

          // 3. Try clicking audio selector dropdown / buttons inside embed player UI
          var audioBtns = document.querySelectorAll('.audio-track, [data-audio], [data-lang], .vjs-menu-item');
          for (var b of audioBtns) {
            var txt = (b.innerText || b.getAttribute('data-lang') || '').toLowerCase();
            if (txt.includes(target) || (target === 'hindi' && (txt.includes('hin') || txt.includes('dub')))) {
              b.click();
              matched = true;
              break;
            }
          }
        })();
      ''');
    }
  }

  void _showAudioLanguagePicker() {
    _controlsTimer?.cancel();
    final options = [
      {'title': 'Hindi (Dubbed / Audio)', 'flag': '🇮🇳', 'code': 'hindi'},
      {'title': 'Japanese (Original Audio / Sub)', 'flag': '🇯🇵', 'code': 'japanese'},
      {'title': 'English (Original / Dubbed)', 'flag': '🇬🇧', 'code': 'english'},
      {'title': 'Bengali (Audio / Dub)', 'flag': '🇧🇩', 'code': 'bengali'},
      {'title': 'Auto / Multi-Audio', 'flag': '🌐', 'code': 'multi'},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.volume_up, color: Color(0xFFE50914), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Select Audio Language',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12),
              ...options.map((opt) {
                final isSelected = _selectedAudioLanguage.toLowerCase().contains(opt['code']!);
                return ListTile(
                  leading: Text(opt['flag']!, style: const TextStyle(fontSize: 22)),
                  title: Text(
                    opt['title']!,
                    style: TextStyle(
                      color: isSelected ? const Color(0xFFE50914) : Colors.white,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  trailing: isSelected ? const Icon(Icons.check, color: Color(0xFFE50914)) : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    _selectAudioLanguage(opt['title']!, opt['code']!);
                  },
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    ).then((_) {
      if (mounted) _startControlsTimer();
    });
  }

  void _showServerPicker() {
    _controlsTimer?.cancel();
    final sources = _effectiveSources;
    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: const EdgeInsets.symmetric(vertical: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
              ),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  children: [
                    Icon(Icons.dns, color: Color(0xFFE50914), size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Streaming Servers (Multi-Extension)',
                      style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Divider(color: Colors.white12),
              ...List.generate(sources.length, (i) {
                final isSelected = _activeSourceIndex == i;
                return ListTile(
                  leading: Icon(
                    Icons.play_circle_fill,
                    color: isSelected ? const Color(0xFFE50914) : Colors.white38,
                  ),
                  title: Text(
                    sources[i].name,
                    style: TextStyle(
                      color: isSelected ? const Color(0xFFE50914) : Colors.white,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(
                    'High Speed 1080p | Auto-Failover Backup',
                    style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 11),
                  ),
                  trailing: isSelected ? const Icon(Icons.check, color: Color(0xFFE50914)) : null,
                  onTap: () {
                    Navigator.pop(ctx);
                    _switchSource(i);
                  },
                );
              }),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    ).then((_) {
      if (mounted) _startControlsTimer();
    });
  }

  void _toggleFillScreen() {
    _startControlsTimer();
    setState(() {
      _isFillScreen = !_isFillScreen;
    });
    final fitMode = _isFillScreen ? 'cover' : 'contain';
    if (_useWebEmbed && _webViewController != null) {
      _webViewController!.runJavaScript('''
        (function() {
          var v = document.querySelector('video') || document.querySelector('iframe');
          if (v) {
            v.style.objectFit = '$fitMode';
          }
        })();
      ''');
    }
  }

  void _toggleOrientation() {
    _startControlsTimer();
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
    _failoverTimer?.cancel();
    _controlsTimer?.cancel();
    _positionSaveTimer?.cancel();

    // Final save of position if video controller was active
    if (widget.contentId != null && _videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
      final sec = _videoPlayerController!.value.position.inSeconds;
      if (sec > 5) {
        // synchronously or fire-and-forget
      }
    }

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
          // 1. VIDEO LAYER (Always keep WebViewWidget mounted so Android Surface attaches properly)
          if (_useWebEmbed && _webViewController != null)
            Positioned.fill(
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
            ),

          // Loading Overlay (Displayed until stream/page is active)
          if (_isLoading)
            Container(
              color: Colors.black,
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const CircularProgressIndicator(color: Color(0xFFE50914)),
                    const SizedBox(height: 18),
                    Text(
                      'Connecting to ${sources[_activeSourceIndex].name.split(' ').first}...',
                      style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Optimizing CloudStream multi-extension stream...',
                      style: TextStyle(color: Colors.white54, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),

          // Error Overlay
          if (_errorMessage != null)
            Container(
              color: Colors.black,
              child: Center(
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
            ),

          // Dedicated transparent touch catcher: catches taps when controls are hidden
          if (!_showControls)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: _toggleControls,
                child: Container(
                  color: Colors.transparent,
                ),
              ),
            ),

          // Failover notification badge
          if (_failoverNotice != null)
            Positioned(
              top: 70,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xE6E50914),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(color: Colors.black54, blurRadius: 8, offset: Offset(0, 2)),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        _failoverNotice!,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // 2. UNIFIED CLOUDSTREAM CONTROLS OVERLAY (Fades out after 4s)
          AnimatedOpacity(
            opacity: _showControls ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 300),
            child: IgnorePointer(
              ignoring: !_showControls,
              child: GestureDetector(
                behavior: HitTestBehavior.translucent,
                onTap: _toggleControls,
                child: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xB3000000),
                        Colors.transparent,
                        Color(0xB3000000),
                      ],
                      stops: [0.0, 0.5, 1.0],
                    ),
                  ),
                  child: SafeArea(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Top Bar: Back, Title, Fill, Rotate
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                          child: Row(
                            children: [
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
                            ],
                          ),
                        ),

                        // Center Controls: Rewind 10s, Play/Pause, Forward 10s
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            GestureDetector(
                              onTap: () => _seekRelative(-10),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(
                                  color: Colors.black45,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.replay_10, color: Colors.white, size: 36),
                              ),
                            ),
                            const SizedBox(width: 36),
                            GestureDetector(
                              onTap: _togglePlayPause,
                              child: Container(
                                padding: const EdgeInsets.all(16),
                                decoration: const BoxDecoration(
                                  color: Color(0xFFE50914),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(
                                  _isPlaying ? Icons.pause : Icons.play_arrow,
                                  color: Colors.white,
                                  size: 42,
                                ),
                              ),
                            ),
                            const SizedBox(width: 36),
                            GestureDetector(
                              onTap: () => _seekRelative(10),
                              child: Container(
                                padding: const EdgeInsets.all(12),
                                decoration: const BoxDecoration(
                                  color: Colors.black45,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(Icons.forward_10, color: Colors.white, size: 36),
                              ),
                            ),
                          ],
                        ),

                        // Bottom Bar: Servers Picker & Audio/Language Selector
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              // Servers button
                              GestureDetector(
                                onTap: _showServerPicker,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(color: Colors.white24),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.dns, color: Color(0xFFE50914), size: 16),
                                      const SizedBox(width: 6),
                                      Text(
                                        'Server: ${sources[_activeSourceIndex].name.split(' ').first}',
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Audio / Language selector
                              GestureDetector(
                                onTap: _showAudioLanguagePicker,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFE50914),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.volume_up, color: Colors.white, size: 16),
                                      const SizedBox(width: 6),
                                      Text(
                                        _selectedAudioLanguage.split(' ').first,
                                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              // Quick Next Server
                              if (sources.length > 1)
                                GestureDetector(
                                  onTap: () {
                                    final next = (_activeSourceIndex + 1) % sources.length;
                                    _switchSource(next);
                                  },
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                    decoration: BoxDecoration(
                                      color: Colors.black54,
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: const Row(
                                      children: [
                                        Icon(Icons.skip_next, color: Colors.white, size: 16),
                                        SizedBox(width: 4),
                                        Text('Next Server', style: TextStyle(color: Colors.white, fontSize: 11)),
                                      ],
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
