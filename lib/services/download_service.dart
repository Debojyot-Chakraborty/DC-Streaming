import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../models/content_model.dart';
import 'storage_service.dart';

class DownloadTask {
  final ContentItem item;
  double progress;
  String status; // 'downloading', 'completed', 'failed'
  String? localPath;

  DownloadTask({
    required this.item,
    this.progress = 0.0,
    this.status = 'downloading',
    this.localPath,
  });
}

class DownloadService extends ChangeNotifier {
  final Map<String, DownloadTask> _tasks = {};
  Map<String, DownloadTask> get tasks => _tasks;

  Future<void> startAutoDownload(ContentItem item, String streamUrl, StorageService storage) async {
    if (_tasks.containsKey(item.id)) return;

    final task = DownloadTask(item: item, progress: 0.0, status: 'downloading');
    _tasks[item.id] = task;
    notifyListeners();

    try {
      final dir = await getApplicationDocumentsDirectory();
      final saveDir = Directory('${dir.path}/chillz_downloads');
      if (!await saveDir.exists()) {
        await saveDir.create(recursive: true);
      }

      final fileName = '${item.id}_${DateTime.now().millisecondsSinceEpoch}.mp4';
      final file = File('${saveDir.path}/$fileName');

      final request = http.Request('GET', Uri.parse(streamUrl));
      final response = await http.Client().send(request);

      final totalBytes = response.contentLength ?? 0;
      int receivedBytes = 0;
      final sink = file.openWrite();

      await response.stream.listen((chunk) {
        sink.add(chunk);
        receivedBytes += chunk.length;
        if (totalBytes > 0) {
          task.progress = receivedBytes / totalBytes;
          notifyListeners();
        }
      }).asFuture();

      await sink.close();

      task.status = 'completed';
      task.progress = 1.0;
      task.localPath = file.path;

      // Update item with local path
      final offlineItem = ContentItem(
        id: item.id,
        title: item.title,
        posterUrl: item.posterUrl,
        backdropUrl: item.backdropUrl,
        overview: item.overview,
        rating: item.rating,
        year: item.year,
        type: item.type,
        genres: item.genres,
        language: item.language,
        streamUrl: file.path,
        isLive: false,
      );

      await storage.addDownload(offlineItem);
      notifyListeners();
    } catch (e) {
      task.status = 'failed';
      notifyListeners();
    }
  }

  void cancelDownload(String id) {
    _tasks.remove(id);
    notifyListeners();
  }
}
