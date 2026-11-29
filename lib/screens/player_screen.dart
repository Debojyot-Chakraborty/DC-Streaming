import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:video_player/video_player.dart';
import 'package:chewie/chewie.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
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

  // Time & Seeking State
  Duration _currentPosition = Duration.zero;
  Duration _totalDuration = Duration.zero;
  bool _isDraggingSlider = false;
  double _dragSliderValue = 0.0;

  // Playback Resume & Position Tracking
  int _savedResumeSeconds = 0;
  Timer? _positionSyncTimer;

  // Webview Controller
  WebViewController? _webViewController;

  // CloudStream Controls State
  bool _showControls = true;
  Timer? _controlsTimer;
  bool _isPlaying = false;
  String _selectedAudioLanguage = 'Auto / Multi';

  List<StreamSource> get _effectiveSources {
    if (widget.sources.isNotEmpty && widget.sources.length > 1) return widget.sources;
    final defaultSources = [
      StreamSource(name: 'SmashyStream / AnyEmbed (Server 1)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'SuperStream / MultiMovies (Server 2 - Hindi/Multi)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'HDHub4U / 2Embed (Server 3 - Hindi/Dub)', url: widget.embedUrl ?? widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'MovieBox / VidSrc (Server 4)', url: widget.streamUrl, quality: '1080p'),
      StreamSource(name: 'AllMoviesLand / AutoEmbed (Server 5)', url: widget.embedUrl ?? widget.streamUrl, quality: '720p'),
    ];
    if (widget.sources.isNotEmpty) {
      return [widget.sources.first, ...defaultSources.skip(1)];
    }
    return defaultSources;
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

    // Start periodic position sync (for slider & storage)
    _startPositionSyncTimer();

    // Check if URL is an embed webpage or direct video
    if (_isDirectVideo(_activeUrl)) {
      _initNativePlayer(_activeUrl);
    } else {
      _initWebEmbed(_activeUrl);
    }
  }

  bool _isDirectVideo(String url) {
    final u = url.toLowerCase();
    return u.contains('.m3u8') || u.contains('.mp4') || u.contains('.mkv') || u.contains('.webm');
  }

  void _startPositionSyncTimer() {
    _positionSyncTimer?.cancel();
    _positionSyncTimer = Timer.periodic(const Duration(milliseconds: 900), (_) {
      if (!mounted) return;

      // 1. Native player sync
      if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
        final pos = _videoPlayerController!.value.position;
        final dur = _videoPlayerController!.value.duration;
        if (!_isDraggingSlider) {
          setState(() {
            _currentPosition = pos;
            _totalDuration = dur;
            _isPlaying = _videoPlayerController!.value.isPlaying;
          });
        }
        if (pos.inSeconds > 5 && widget.contentId != null) {
          context.read<StorageService>().savePlaybackPosition(widget.contentId!, pos.inSeconds);
        }
      }
      // 2. Webview sync via JavaScript
      else if (_useWebEmbed && _webViewController != null) {
        _webViewController!.runJavaScriptReturningResult('''
          (function() {
            var v = document.querySelector('video');
            if (v && v.duration) {
              return Math.floor(v.currentTime) + ':' + Math.floor(v.duration) + ':' + (!v.paused ? '1' : '0');
            }
            return '';
          })();
        ''').then((res) {
          final str = res.toString().replaceAll('"', '').trim();
          if (str.isNotEmpty && str.contains(':') && mounted) {
            final parts = str.split(':');
            if (parts.length >= 2) {
              final cSec = int.tryParse(parts[0]) ?? 0;
              final tSec = int.tryParse(parts[1]) ?? 0;
              final isPl = parts.length >= 3 ? parts[2] == '1' : true;

              if (!_isDraggingSlider) {
                setState(() {
                  _currentPosition = Duration(seconds: cSec);
                  if (tSec > 0) _totalDuration = Duration(seconds: tSec);
                  _isPlaying = isPl;
                });
              }

              if (cSec > 5 && widget.contentId != null) {
                context.read<StorageService>().savePlaybackPosition(widget.contentId!, cSec);
              }
            }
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

  void _startFailoverWatchdog() {
    _failoverTimer?.cancel();
    // If stream does not start playing within 6.5s, auto failover to next source
    _failoverTimer = Timer(const Duration(milliseconds: 6500), () {
      if (mounted && _isLoading) {
        _autoFailoverToNextSource();
      }
    });
  }

  Future<void> _initNativePlayer(String url) async {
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
        Uri.parse(url),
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
          _totalDuration = _videoPlayerController!.value.duration;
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

  void _injectPurePlayerStyles(WebViewController controller) {
    final resumeSec = _savedResumeSeconds;
    controller.runJavaScript('''
      (function() {
        // 1. Force black screen and eliminate external website chrome while keeping video and play controls intact
        var existing = document.getElementById('dc-pure-style');
        if (!existing) {
          var style = document.createElement('style');
          style.id = 'dc-pure-style';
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

            /* HIDE website clutter, outer menus, banners, footers and ads */
            header, nav, footer, aside, .site-header, .site-footer,
            #vs-bar, .vs-bar, .banner, .ad, [class*="ad-"], [id*="ad-"],
            .watermark, .branding, [class*="watermark"], [class*="branding"] {
              display: none !important;
              opacity: 0 !important;
              visibility: hidden !important;
              pointer-events: none !important;
            }

            /* Video or iframe takes full viewport */
            video, iframe, #player, .player-container, .player, #root, #app {
              position: fixed !important;
              top: 0 !important;
              left: 0 !important;
              width: 100vw !important;
              height: 100vh !important;
              z-index: 10 !important;
              border: none !important;
              background-color: #000000 !important;
            }
            video {
              object-fit: contain !important;
              pointer-events: auto !important;
            }

            /* Ensure big play button remains interactive and visible if present */
            .vjs-big-play-button, .play-btn, .play-button, .plyr__control--overlaid,
            .jw-display-icon-container, .art-icon-play, button[aria-label*="Play"] {
              z-index: 9999 !important;
              pointer-events: auto !important;
              opacity: 1 !important;
              visibility: visible !important;
            }
          `;
          document.head.appendChild(style);
        }

        // 2. Stream Sniffer: Hook fetch, XMLHttpRequest, HTMLMediaElement, and Hls.js
        function notifyStreamUrl(url) {
          if (!url || typeof url !== 'string') return;
          if (url.includes('.m3u8') || (url.includes('.mp4') && !url.includes('blank.mp4')) || url.includes('.mkv')) {
            if (window.DCStreamExtractor) {
              window.DCStreamExtractor.postMessage(url);
            }
          }
        }

        // A. Hook fetch
        try {
          var origFetch = window.fetch;
          if (origFetch && !origFetch._dcHooked) {
            window.fetch = function() {
              try {
                var u = arguments[0];
                if (typeof u === 'string') notifyStreamUrl(u);
                else if (u && u.url) notifyStreamUrl(u.url);
              } catch(e) {}
              return origFetch.apply(this, arguments);
            };
            window.fetch._dcHooked = true;
          }
        } catch(e) {}

        // B. Hook XMLHttpRequest
        try {
          var origOpen = window.XMLHttpRequest.prototype.open;
          if (origOpen && !origOpen._dcHooked) {
            window.XMLHttpRequest.prototype.open = function(method, url) {
              try { if (typeof url === 'string') notifyStreamUrl(url); } catch(e) {}
              return origOpen.apply(this, arguments);
            };
            window.XMLHttpRequest.prototype.open._dcHooked = true;
          }
        } catch(e) {}

        // C. Hook Hls.js
        try {
          if (window.Hls && window.Hls.prototype && !window.Hls.prototype._dcHooked) {
            window.Hls.prototype._dcHooked = true;
            var origLoad = window.Hls.prototype.loadSource;
            window.Hls.prototype.loadSource = function(src) {
              notifyStreamUrl(src);
              return origLoad.apply(this, arguments);
            };
          }
        } catch(e) {}

        // 3. Auto-detect 404 / Media Not Found
        function checkContentError() {
          var text = (document.body ? document.body.innerText : '').toLowerCase();
          if (text.includes('media not found') || text.includes('video not found') || text.includes('file not found') || text.includes('not available') || text.includes('file was deleted') || text.includes('no source')) {
            if (window.DCPlayerBridge) {
              window.DCPlayerBridge.postMessage('FAILOVER');
            }
          }
        }
        setTimeout(checkContentError, 1200);
        setTimeout(checkContentError, 3000);

        // 4. Aggressive Global Playback Trigger
        window.dcStartPlayback = function() {
          // A. Trigger all HTML5 video elements
          var videos = document.querySelectorAll('video');
          videos.forEach(function(v) {
            try {
              if (v.src) notifyStreamUrl(v.src);
              if ($resumeSec > 0 && v.currentTime < 5) {
                v.currentTime = $resumeSec;
              }
              v.muted = false;
              var p = v.play();
              if (p !== undefined) {
                p.catch(function() {
                  // Fallback: start muted to satisfy any audio policy, then unmute
                  v.muted = true;
                  v.play().then(function() {
                    setTimeout(function() { v.muted = false; }, 500);
                  }).catch(function(){});
                });
              }
            } catch(e) {}
          });

          // B. Click any big play buttons, poster overlays, or interactive start buttons
          var playSelectors = [
            '.vjs-big-play-button',
            '.play-btn',
            '.play-button',
            '.plyr__control--overlaid',
            '.jw-display-icon-container',
            '.art-icon-play',
            '.btn-play',
            '#play',
            '#player',
            '#start-btn',
            'button[aria-label*="Play"]',
            'button[aria-label*="play"]',
            'button[title*="Play"]',
            'button[title*="play"]',
            '.vjs-poster',
            'div[class*="play"]',
            'div[class*="Play"]',
            'button'
          ];
          playSelectors.forEach(function(sel) {
            try {
              var elems = document.querySelectorAll(sel);
              elems.forEach(function(el) {
                try {
                  ['pointerdown', 'mousedown', 'pointerup', 'mouseup', 'click'].forEach(function(t) {
                    el.dispatchEvent(new MouseEvent(t, { bubbles: true, cancelable: true, view: window }));
                  });
                  el.click();
                } catch(e) {}
              });
            } catch(e) {}
          });

          // C. Broadcast play command to all child iframes
          var iframes = document.querySelectorAll('iframe');
          iframes.forEach(function(ifr) {
            try {
              ifr.contentWindow.postMessage('{"event":"command","func":"playVideo"}', '*');
              ifr.contentWindow.postMessage('{"action":"play"}', '*');
              ifr.contentWindow.postMessage('play', '*');
            } catch(e) {}
          });
        };

        // Start playback immediately and run periodic checks
        window.dcStartPlayback();
        setTimeout(window.dcStartPlayback, 600);
        setTimeout(window.dcStartPlayback, 1500);
        setTimeout(window.dcStartPlayback, 3000);
      })();
    ''');
  }

  void _initWebEmbed(String url) {
    _startFailoverWatchdog();
    setState(() {
      _useWebEmbed = true;
      _isLoading = true;
      _errorMessage = null;
      _isPlaying = false;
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
      ..addJavaScriptChannel(
        'DCStreamExtractor',
        onMessageReceived: (JavaScriptMessage msg) {
          final directUrl = msg.message.trim();
          if (_isDirectVideo(directUrl) && mounted && _useWebEmbed) {
            // Switch to 100% native player with the extracted direct .m3u8/.mp4 stream!
            _initNativePlayer(directUrl);
          }
        },
      )
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (String url) {
            controller.runJavaScript('''
              window.open = function() { return null; };
              window.alert = function() {};
              window.confirm = function() { return true; };
              window.prompt = function() { return null; };
            ''');
            _injectPurePlayerStyles(controller);
          },
          onPageFinished: (String url) {
            _failoverTimer?.cancel();
            _injectPurePlayerStyles(controller);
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

            // 1. Block external intent, market, play store, app links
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

            // 3. Subframes / iframes: ALWAYS allow so video stream can play
            if (!request.isMainFrame) {
              return NavigationDecision.navigate;
            }

            // 4. Main frame: allow navigations within embed and video domains
            if (target.contains('anyembed') ||
                target.contains('vidsrc') ||
                target.contains('2embed') ||
                target.contains('autoembed') ||
                target.contains('multiembed') ||
                target.contains('123embed') ||
                target.contains('vidlink') ||
                target.contains('smashystream') ||
                target.contains('embed') ||
                target.contains('stream') ||
                target.contains('player') ||
                target.contains('video') ||
                target.contains('cdn') ||
                target.contains('megacloud') ||
                target.contains('vidcloud') ||
                target.contains('rapid-cloud')) {
              return NavigationDecision.navigate;
            }

            return NavigationDecision.prevent;
          },
        ),
      );

    // Unrestricted Media Autoplay without requiring physical user gestures on WebView
    if (controller.platform is AndroidWebViewController) {
      final androidController = controller.platform as AndroidWebViewController;
      androidController.setMediaPlaybackRequiresUserGesture(false);
    }

    controller.loadRequest(Uri.parse(url));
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
        _isPlaying = false;
      });
      _startControlsTimer();
      if (_isDirectVideo(_activeUrl)) {
        _initNativePlayer(_activeUrl);
      } else {
        _initWebEmbed(_activeUrl);
      }
    }
  }

  void _seekRelative(int seconds) {
    _startControlsTimer();
    if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
      final cur = _videoPlayerController!.value.position;
      final target = cur + Duration(seconds: seconds);
      _videoPlayerController!.seekTo(target < Duration.zero ? Duration.zero : target);
    } else if (_useWebEmbed && _webViewController != null) {
      _webViewController!.runJavaScript('''
        (function() {
          var v = document.querySelector('video');
          if (v) {
            v.currentTime += $seconds;
          }
          var isFwd = $seconds > 0;
          var keyName = isFwd ? 'ArrowRight' : 'ArrowLeft';
          var kCode = isFwd ? 39 : 37;
          var altKey = isFwd ? 'l' : 'j';
          var altCode = isFwd ? 76 : 74;

          ['keydown', 'keyup'].forEach(function(t) {
            var ev1 = new KeyboardEvent(t, { key: keyName, code: keyName, keyCode: kCode, which: kCode, bubbles: true, cancelable: true });
            var ev2 = new KeyboardEvent(t, { key: altKey, code: 'Key' + altKey.toUpperCase(), keyCode: altCode, which: altCode, bubbles: true, cancelable: true });
            document.dispatchEvent(ev1);
            window.dispatchEvent(ev1);
            document.dispatchEvent(ev2);
            window.dispatchEvent(ev2);
            if (document.activeElement) {
              document.activeElement.dispatchEvent(ev1);
              document.activeElement.dispatchEvent(ev2);
            }
          });

          var ifrs = document.querySelectorAll('iframe');
          ifrs.forEach(function(f) {
            try {
              f.contentWindow.postMessage({ type: 'key', key: keyName, keyCode: kCode }, '*');
              f.contentWindow.postMessage({ action: isFwd ? 'forward' : 'rewind', value: 10 }, '*');
              f.contentWindow.postMessage(isFwd ? 'forward' : 'backward', '*');
            } catch(e) {}
          });
        })();
      ''');
    }
  }

  void _seekTo(Duration position) {
    _startControlsTimer();
    setState(() => _currentPosition = position);
    if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
      _videoPlayerController!.seekTo(position);
    } else if (_useWebEmbed && _webViewController != null) {
      final sec = position.inSeconds;
      _webViewController!.runJavaScript('''
        (function() {
          var v = document.querySelector('video');
          if (v) {
            v.currentTime = $sec;
          }
        })();
      ''');
    }
  }

  void _togglePlayPause() {
    _startControlsTimer();
    final nextPlaying = !_isPlaying;
    setState(() => _isPlaying = nextPlaying);

    if (_videoPlayerController != null && _videoPlayerController!.value.isInitialized) {
      if (nextPlaying) {
        _videoPlayerController!.play();
      } else {
        _videoPlayerController!.pause();
      }
    } else if (_useWebEmbed && _webViewController != null) {
      if (nextPlaying) {
        _webViewController!.runJavaScript('''
          (function() {
            if (typeof window.dcStartPlayback === 'function') {
              window.dcStartPlayback();
            }
            var v = document.querySelector('video');
            if (v) v.play().catch(function(){});

            ['keydown', 'keyup'].forEach(function(t) {
              var ev = new KeyboardEvent(t, { key: ' ', code: 'Space', keyCode: 32, which: 32, bubbles: true, cancelable: true });
              var evK = new KeyboardEvent(t, { key: 'k', code: 'KeyK', keyCode: 75, which: 75, bubbles: true, cancelable: true });
              document.dispatchEvent(ev);
              window.dispatchEvent(ev);
              document.dispatchEvent(evK);
              window.dispatchEvent(evK);
              if (document.activeElement) {
                document.activeElement.dispatchEvent(ev);
                document.activeElement.dispatchEvent(evK);
              }
            });

            var ifrs = document.querySelectorAll('iframe');
            ifrs.forEach(function(f) {
              try {
                f.contentWindow.postMessage('{"action":"play"}', '*');
                f.contentWindow.postMessage('play', '*');
              } catch(e) {}
            });
          })();
        ''');
      } else {
        _webViewController!.runJavaScript('''
          (function() {
            var vids = document.querySelectorAll('video');
            vids.forEach(function(v) { v.pause(); });

            ['keydown', 'keyup'].forEach(function(t) {
              var ev = new KeyboardEvent(t, { key: ' ', code: 'Space', keyCode: 32, which: 32, bubbles: true, cancelable: true });
              var evK = new KeyboardEvent(t, { key: 'k', code: 'KeyK', keyCode: 75, which: 75, bubbles: true, cancelable: true });
              document.dispatchEvent(ev);
              window.dispatchEvent(ev);
              document.dispatchEvent(evK);
              window.dispatchEvent(evK);
              if (document.activeElement) {
                document.activeElement.dispatchEvent(ev);
                document.activeElement.dispatchEvent(evK);
              }
            });

            var iframes = document.querySelectorAll('iframe');
            iframes.forEach(function(ifr) {
              try {
                ifr.contentWindow.postMessage('{"event":"command","func":"pauseVideo"}', '*');
                ifr.contentWindow.postMessage('{"action":"pause"}', '*');
                ifr.contentWindow.postMessage('pause', '*');
              } catch(e) {}
            });
          })();
        ''');
      }
    }
  }

  void _selectAudioLanguage(String language, String langCode) {
    _startControlsTimer();
    final code = langCode.toLowerCase();
    final sources = _effectiveSources;
    int targetServerIdx = -1;

    // Smart server routing for Audio / Dubbing
    if (code == 'hindi' || code == 'bengali') {
      for (int i = 0; i < sources.length; i++) {
        final sName = sources[i].name.toLowerCase();
        if (sName.contains('hindi') || sName.contains('multimovies') || sName.contains('hdhub4u')) {
          targetServerIdx = i;
          break;
        }
      }
      if (targetServerIdx == -1 && sources.length > 1) {
        targetServerIdx = 1;
      }
    } else if (code == 'japanese') {
      for (int i = 0; i < sources.length; i++) {
        final sName = sources[i].name.toLowerCase();
        if (sName.contains('anyembed') || sName.contains('vidsrc')) {
          targetServerIdx = i;
          break;
        }
      }
    } else if (code == 'english') {
      for (int i = 0; i < sources.length; i++) {
        final sName = sources[i].name.toLowerCase();
        if (sName.contains('vidsrc') || sName.contains('autoembed')) {
          targetServerIdx = i;
          break;
        }
      }
    }

    setState(() {
      _selectedAudioLanguage = language;
      if (targetServerIdx != -1 && targetServerIdx != _activeSourceIndex) {
        _failoverNotice = 'Loading $language Dubbed Stream (${sources[targetServerIdx].name.split(' ').first})...';
      } else {
        _failoverNotice = 'Audio set to: $language';
      }
      _showControls = true;
    });

    Future.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _failoverNotice = null);
    });

    if (targetServerIdx != -1 && targetServerIdx != _activeSourceIndex) {
      _switchSource(targetServerIdx);
    }

    if (_useWebEmbed && _webViewController != null) {
      _webViewController!.runJavaScript('''
        (function() {
          var target = '$code';
          var v = document.querySelector('video');

          // 1. HTML5 native audioTracks
          if (v && v.audioTracks && v.audioTracks.length > 0) {
            for (var i = 0; i < v.audioTracks.length; i++) {
              var track = v.audioTracks[i];
              var label = (track.label || track.language || '').toLowerCase();
              if (label.includes(target) || (target === 'hindi' && (label.includes('hin') || label.includes('dub')))) {
                track.enabled = true;
              } else {
                track.enabled = false;
              }
            }
          }

          // 2. HLS.js audioTrack
          try {
            var player = window.hls || (v && v.__hls);
            if (player && player.audioTracks && player.audioTracks.length > 0) {
              for (var j = 0; j < player.audioTracks.length; j++) {
                var aTrack = player.audioTracks[j];
                var aName = (aTrack.name || aTrack.lang || '').toLowerCase();
                if (aName.includes(target) || (target === 'hindi' && (aName.includes('hin') || aName.includes('dub')))) {
                  player.audioTrack = j;
                  break;
                }
              }
            }
          } catch(e) {}

          // 3. Click matching in-page audio buttons
          var audioBtns = document.querySelectorAll('.audio-track, [data-audio], [data-lang], .vjs-menu-item, button');
          for (var b of audioBtns) {
            var txt = (b.innerText || b.getAttribute('data-lang') || b.getAttribute('data-audio') || '').toLowerCase();
            if (txt.includes(target) || (target === 'hindi' && (txt.includes('hin') || txt.includes('dub')))) {
              b.click();
              break;
            }
          }

          // 4. Post audio language to iframes
          var iframes = document.querySelectorAll('iframe');
          iframes.forEach(function(f) {
            try {
              f.contentWindow.postMessage({ type: 'setAudio', lang: target }, '*');
              f.contentWindow.postMessage('audio:' + target, '*');
            } catch(e) {}
          });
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
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final screenH = MediaQuery.of(ctx).size.height;
        final isLandscape = MediaQuery.of(ctx).orientation == Orientation.landscape;
        final maxSheetH = isLandscape ? screenH * 0.88 : screenH * 0.65;

        return SafeArea(
          child: Container(
            constraints: BoxConstraints(maxHeight: maxSheetH),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscape ? 4 : 8),
                  child: const Row(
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
                const Divider(color: Colors.white12, height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: options.length,
                    itemBuilder: (c, idx) {
                      final opt = options[idx];
                      final isSelected = _selectedAudioLanguage.toLowerCase().contains(opt['code']!);
                      return ListTile(
                        dense: isLandscape,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscape ? 0 : 4),
                        leading: Text(opt['flag']!, style: TextStyle(fontSize: isLandscape ? 18 : 22)),
                        title: Text(
                          opt['title']!,
                          style: TextStyle(
                            color: isSelected ? const Color(0xFFE50914) : Colors.white,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: isLandscape ? 13 : 15,
                          ),
                        ),
                        trailing: isSelected ? const Icon(Icons.check, color: Color(0xFFE50914), size: 20) : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          _selectAudioLanguage(opt['title']!, opt['code']!);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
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
      isScrollControlled: true,
      backgroundColor: const Color(0xFF1E1E1E),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (ctx) {
        final screenH = MediaQuery.of(ctx).size.height;
        final isLandscape = MediaQuery.of(ctx).orientation == Orientation.landscape;
        final maxSheetH = isLandscape ? screenH * 0.88 : screenH * 0.65;

        return SafeArea(
          child: Container(
            constraints: BoxConstraints(maxHeight: maxSheetH),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: const EdgeInsets.symmetric(vertical: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(color: Colors.white24, borderRadius: BorderRadius.circular(2)),
                ),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscape ? 4 : 8),
                  child: const Row(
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
                const Divider(color: Colors.white12, height: 1),
                Flexible(
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: sources.length,
                    itemBuilder: (c, i) {
                      final isSelected = _activeSourceIndex == i;
                      return ListTile(
                        dense: isLandscape,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: isLandscape ? 0 : 4),
                        leading: Icon(
                          Icons.play_circle_fill,
                          color: isSelected ? const Color(0xFFE50914) : Colors.white38,
                          size: isLandscape ? 20 : 24,
                        ),
                        title: Text(
                          sources[i].name,
                          style: TextStyle(
                            color: isSelected ? const Color(0xFFE50914) : Colors.white,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                            fontSize: isLandscape ? 13 : 15,
                          ),
                        ),
                        subtitle: Text(
                          'High Speed 1080p | Auto-Failover Backup',
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: isLandscape ? 10 : 11),
                        ),
                        trailing: isSelected ? const Icon(Icons.check, color: Color(0xFFE50914), size: 20) : null,
                        onTap: () {
                          Navigator.pop(ctx);
                          _switchSource(i);
                        },
                      );
                    },
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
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
    final isCover = _isFillScreen;
    if (_useWebEmbed && _webViewController != null) {
      _webViewController!.runJavaScript('''
        (function() {
          var isFill = $isCover;
          var v = document.querySelector('video');
          if (v) {
            v.style.objectFit = isFill ? 'cover' : 'contain';
          }
          var iframes = document.querySelectorAll('iframe');
          iframes.forEach(function(f) {
            if (isFill) {
              f.style.transform = 'scale(1.35)';
              f.style.transformOrigin = 'center center';
            } else {
              f.style.transform = 'scale(1.0)';
              f.style.transformOrigin = 'center center';
            }
          });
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

  String _formatDuration(Duration d) {
    if (d.inHours > 0) {
      final h = d.inHours;
      final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
      final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
      return '$h:$m:$s';
    } else {
      final m = d.inMinutes.remainder(60).toString().padLeft(2, '0');
      final s = d.inSeconds.remainder(60).toString().padLeft(2, '0');
      return '$m:$s';
    }
  }

  @override
  void dispose() {
    _failoverTimer?.cancel();
    _controlsTimer?.cancel();
    _positionSyncTimer?.cancel();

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
    final totalSec = _totalDuration.inSeconds > 0 ? _totalDuration.inSeconds.toDouble() : 100.0;
    final curSec = _currentPosition.inSeconds.toDouble().clamp(0.0, totalSec);
    final sliderVal = _isDraggingSlider ? _dragSliderValue : curSec;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. VIDEO LAYER (Always pure full screen with zero borders)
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
                      'Extracting high-speed video stream (Zero Ads • Pure Player)...',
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

          // Touch interceptor: when controls are hidden, tapping anywhere reveals controls cleanly!
          // Double-tap left rewinds 10s, double-tap right forwards 10s!
          if (!_showControls)
            Positioned.fill(
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _toggleControls,
                      onDoubleTap: () {
                        _seekRelative(-10);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('⏪ 10 seconds back'), duration: Duration(milliseconds: 600)),
                        );
                      },
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.translucent,
                      onTap: _toggleControls,
                      onDoubleTap: () {
                        _seekRelative(10);
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('⏩ 10 seconds forward'), duration: Duration(milliseconds: 600)),
                        );
                      },
                    ),
                  ),
                ],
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

          // 2. UNIFIED PURE CLOUDSTREAM CONTROLS OVERLAY (Fades out after 4s)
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
                        Color(0xCC000000),
                      ],
                      stops: [0.0, 0.4, 1.0],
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
                                child: const Icon(Icons.replay_10, color: Colors.white, size: 38),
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
                                  size: 44,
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
                                child: const Icon(Icons.forward_10, color: Colors.white, size: 38),
                              ),
                            ),
                          ],
                        ),

                        // Bottom Controls Container: Timeline Scrub Bar + Server & Audio Selectors
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            // 1. Netflix Interactive Progress Scrub Bar
                            if (!widget.isLive)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                child: Row(
                                  children: [
                                    Text(
                                      _formatDuration(_currentPosition),
                                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
                                    ),
                                    Expanded(
                                      child: SliderTheme(
                                        data: SliderTheme.of(context).copyWith(
                                          trackHeight: 3.5,
                                          thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6.5),
                                          activeTrackColor: const Color(0xFFE50914),
                                          inactiveTrackColor: Colors.white24,
                                          thumbColor: const Color(0xFFE50914),
                                          overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                                        ),
                                        child: Slider(
                                          value: sliderVal.clamp(0.0, totalSec),
                                          min: 0.0,
                                          max: totalSec,
                                          onChanged: (val) {
                                            _startControlsTimer();
                                            setState(() {
                                              _isDraggingSlider = true;
                                              _dragSliderValue = val;
                                            });
                                          },
                                          onChangeEnd: (val) {
                                            setState(() => _isDraggingSlider = false);
                                            _seekTo(Duration(seconds: val.toInt()));
                                          },
                                        ),
                                      ),
                                    ),
                                    Text(
                                      _formatDuration(_totalDuration),
                                      style: const TextStyle(color: Colors.white54, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),

                            // 2. Server & Audio Selectors Row
                            Padding(
                              padding: const EdgeInsets.only(left: 16, right: 16, bottom: 8),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  // Servers button
                                  GestureDetector(
                                    onTap: _showServerPicker,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
                                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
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
                                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
