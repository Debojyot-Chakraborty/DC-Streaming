import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/content_model.dart';

class StorageService extends ChangeNotifier {
  late SharedPreferences _prefs;
  bool _initialized = false;

  final List<ContentItem> _watchlist = [];
  final List<ContentItem> _history = [];
  final List<ContentItem> _downloads = [];

  List<ContentItem> get watchlist => _watchlist;
  List<ContentItem> get history => _history;
  List<ContentItem> get downloads => _downloads;
  bool get isReady => _initialized;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadFromStorage();
    _initialized = true;
    notifyListeners();
  }

  void _loadFromStorage() {
    // Watchlist
    final wlJson = _prefs.getStringList('chillz_watchlist') ?? [];
    _watchlist.clear();
    for (final s in wlJson) {
      try {
        _watchlist.add(ContentItem.fromJson(jsonDecode(s)));
      } catch (_) {}
    }

    // History
    final hJson = _prefs.getStringList('chillz_history') ?? [];
    _history.clear();
    for (final s in hJson) {
      try {
        _history.add(ContentItem.fromJson(jsonDecode(s)));
      } catch (_) {}
    }

    // Downloads
    final dJson = _prefs.getStringList('chillz_downloads') ?? [];
    _downloads.clear();
    for (final s in dJson) {
      try {
        _downloads.add(ContentItem.fromJson(jsonDecode(s)));
      } catch (_) {}
    }
  }

  bool isInWatchlist(String id) {
    return _watchlist.any((i) => i.id == id);
  }

  Future<void> toggleWatchlist(ContentItem item) async {
    final idx = _watchlist.indexWhere((i) => i.id == item.id);
    if (idx >= 0) {
      _watchlist.removeAt(idx);
    } else {
      _watchlist.insert(0, item);
    }
    await _saveWatchlist();
    notifyListeners();
  }

  Future<void> addToHistory(ContentItem item) async {
    _history.removeWhere((i) => i.id == item.id);
    _history.insert(0, item);
    if (_history.length > 50) {
      _history.removeRange(50, _history.length);
    }
    await _saveHistory();
    notifyListeners();
  }

  Future<void> addDownload(ContentItem item) async {
    _downloads.removeWhere((i) => i.id == item.id);
    _downloads.insert(0, item);
    await _saveDownloads();
    notifyListeners();
  }

  Future<void> removeDownload(String id) async {
    _downloads.removeWhere((i) => i.id == id);
    await _saveDownloads();
    notifyListeners();
  }

  Future<void> _saveWatchlist() async {
    final list = _watchlist.map((i) => jsonEncode(i.toJson())).toList();
    await _prefs.setStringList('chillz_watchlist', list);
  }

  Future<void> _saveHistory() async {
    final list = _history.map((i) => jsonEncode(i.toJson())).toList();
    await _prefs.setStringList('chillz_history', list);
  }

  Future<void> clearHistory() async {
    _history.clear();
    await _saveHistory();
    notifyListeners();
  }

  Future<void> _saveDownloads() async {
    final list = _downloads.map((i) => jsonEncode(i.toJson())).toList();
    await _prefs.setStringList('chillz_downloads', list);
  }

  // Playback resume cache
  int getPlaybackPosition(String contentId) {
    return _prefs.getInt('playback_pos_$contentId') ?? 0;
  }

  Future<void> savePlaybackPosition(String contentId, int seconds) async {
    if (seconds > 5) {
      await _prefs.setInt('playback_pos_$contentId', seconds);
    }
  }

  // User ratings
  double? getUserRating(String contentId) {
    return _prefs.getDouble('user_rating_$contentId');
  }

  Future<void> saveUserRating(String contentId, double rating) async {
    await _prefs.setDouble('user_rating_$contentId', rating);
    notifyListeners();
  }
}
