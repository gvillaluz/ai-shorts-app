import 'dart:async';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import '../domain/interfaces/i_catalog_repository.dart';
import '../domain/interfaces/i_download_manager.dart';
import '../domain/interfaces/i_local_store.dart';
import '../domain/interfaces/i_settings_repository.dart';
import '../domain/models/catalog_models.dart';
import '../domain/models/local_models.dart';

class _QueuedAssetMeta {
  final String posterUrl;
  const _QueuedAssetMeta({required this.posterUrl});
}

class OfflineDownloadManager extends ChangeNotifier implements IDownloadManager {
  final ICatalogRepository catalogRepository;
  final ILocalStore localStore;
  final ISettingsRepository settingsRepository;
  final Connectivity _connectivity;
  final http.Client _httpClient;

  final Map<String, OfflineDownloadRecord> _records = {};
  final Map<String, _QueuedAssetMeta> _assetMeta = {};
  final List<String> _queue = [];
  final Set<String> _pausedTargets = {};
  bool _isProcessingQueue = false;
  http.Client? _activeStreamClient;
  String? _activeTargetId;
  Directory? _offlineRootDir;

  OfflineDownloadManager({
    required this.catalogRepository,
    required this.localStore,
    required this.settingsRepository,
    Connectivity? connectivity,
    http.Client? httpClient,
  })  : _connectivity = connectivity ?? Connectivity(),
        _httpClient = httpClient ?? http.Client();

  @override
  Map<String, OfflineDownloadRecord> get recordsByTargetId =>
      Map.unmodifiable(_records);

  @override
  int get totalBytesUsed {
    var sum = 0;
    for (final rec in _records.values) {
      sum += rec.downloadedBytes;
    }
    return sum;
  }

  @override
  Future<void> initialize() async {
    if (!kIsWeb) {
      final supportDir = await getApplicationSupportDirectory();
      _offlineRootDir = Directory(p.join(supportDir.path, 'aiflix_offline'));
      await Directory(p.join(_offlineRootDir!.path, 'videos'))
          .create(recursive: true);
      await Directory(p.join(_offlineRootDir!.path, 'posters'))
          .create(recursive: true);
      await Directory(p.join(_offlineRootDir!.path, 'subtitles'))
          .create(recursive: true);
    }

    final saved = await localStore.listDownloadRecords();
    _records.clear();
    for (final rec in saved) {
      if (!kIsWeb &&
          rec.state == DownloadState.completed &&
          !File(rec.localVideoPath).existsSync()) {
        await localStore.deleteDownloadRecord(rec.targetId);
        continue;
      }
      _records[rec.targetId] = rec;
    }
    notifyListeners();
  }

  @override
  OfflineDownloadRecord? getRecord(String targetId) => _records[targetId];

  @override
  bool isDownloaded(String targetId) {
    final rec = _records[targetId];
    if (rec == null || rec.state != DownloadState.completed) return false;
    if (kIsWeb) return false;
    return File(rec.localVideoPath).existsSync();
  }

  Future<void> _assertNetworkPolicyForDownload() async {
    if (kIsWeb) {
      throw UnsupportedError(
        'In-app offline downloads require the mobile Android or iOS app.',
      );
    }
    final results = await _connectivity.checkConnectivity();
    if (results.isEmpty ||
        (results.length == 1 && results.first == ConnectivityResult.none)) {
      throw StateError(
        'No internet connection. Connect to Wi-Fi to download for offline viewing.',
      );
    }

    final settings = await settingsRepository.loadSettings();
    if (settings.wifiOnlyDownloads) {
      final onUnmetered = results.contains(ConnectivityResult.wifi) ||
          results.contains(ConnectivityResult.ethernet);
      if (!onUnmetered) {
        throw const WifiOnlyBlockedException();
      }
    }
  }

  String _videoPathFor(String targetId) =>
      p.join(_offlineRootDir!.path, 'videos', '$targetId.mp4');

  String _posterPathFor(String targetId) =>
      p.join(_offlineRootDir!.path, 'posters', '$targetId.jpg');

  String _subtitlePathFor(String targetId) =>
      p.join(_offlineRootDir!.path, 'subtitles', '$targetId.vtt');

  @override
  Future<void> enqueueEpisodeDownload({
    required SeriesSummary series,
    required EpisodeItem episode,
  }) async {
    await _assertNetworkPolicyForDownload();
    final existing = _records[episode.id];
    if (existing != null && existing.isReadyOffline) {
      return;
    }

    _assetMeta[episode.id] = _QueuedAssetMeta(
      posterUrl: episode.thumbnailUrl.isNotEmpty
          ? episode.thumbnailUrl
          : series.posterUrl,
    );

    final record = OfflineDownloadRecord(
      targetId: episode.id,
      targetKind: MediaTargetKind.episode,
      seriesSlug: series.slug,
      seriesTitle: series.title,
      episodeNumber: episode.episodeNumber,
      title: episode.title,
      durationSeconds: episode.durationSeconds,
      totalBytes: episode.sizeBytes,
      downloadedBytes: existing?.downloadedBytes ?? 0,
      state: DownloadState.queued,
      localVideoPath: existing?.localVideoPath ?? _videoPathFor(episode.id),
      localPosterPath: existing?.localPosterPath,
      localSubtitlePath: existing?.localSubtitlePath,
      updatedAt: DateTime.now().toUtc(),
    );

    await _saveAndNotify(record);
    _pausedTargets.remove(episode.id);
    if (!_queue.contains(episode.id)) {
      _queue.add(episode.id);
    }
    unawaited(_pumpQueue());
  }

  @override
  Future<void> enqueueCompleteSeriesDownload(SeriesDetail seriesDetail) async {
    await _assertNetworkPolicyForDownload();
    await localStore.cacheSeriesDetail(seriesDetail);

    for (final ep in seriesDetail.episodes) {
      if (isDownloaded(ep.id)) continue;
      await enqueueEpisodeDownload(series: seriesDetail.summary, episode: ep);
    }
  }

  @override
  Future<void> enqueueMovieDownload(MovieItem movie) async {
    await _assertNetworkPolicyForDownload();
    await localStore.cacheMovie(movie);

    final existing = _records[movie.id];
    if (existing != null && existing.isReadyOffline) {
      return;
    }

    _assetMeta[movie.id] = _QueuedAssetMeta(posterUrl: movie.posterUrl);

    final record = OfflineDownloadRecord(
      targetId: movie.id,
      targetKind: MediaTargetKind.movie,
      title: movie.title,
      durationSeconds: movie.durationSeconds,
      totalBytes: movie.sizeBytes,
      downloadedBytes: existing?.downloadedBytes ?? 0,
      state: DownloadState.queued,
      localVideoPath: existing?.localVideoPath ?? _videoPathFor(movie.id),
      localPosterPath: existing?.localPosterPath,
      localSubtitlePath: existing?.localSubtitlePath,
      updatedAt: DateTime.now().toUtc(),
    );

    await _saveAndNotify(record);
    _pausedTargets.remove(movie.id);
    if (!_queue.contains(movie.id)) {
      _queue.add(movie.id);
    }
    unawaited(_pumpQueue());
  }

  @override
  Future<void> pauseDownload(String targetId) async {
    _pausedTargets.add(targetId);
    _queue.remove(targetId);
    if (_activeTargetId == targetId) {
      _activeStreamClient?.close();
    }
    final existing = _records[targetId];
    if (existing != null && existing.state != DownloadState.completed) {
      await _saveAndNotify(
        existing.copyWith(
          state: DownloadState.paused,
          updatedAt: DateTime.now().toUtc(),
        ),
      );
    }
  }

  @override
  Future<void> resumeDownload(String targetId) async {
    await _assertNetworkPolicyForDownload();
    final existing = _records[targetId];
    if (existing == null || existing.state == DownloadState.completed) return;

    _pausedTargets.remove(targetId);
    await _saveAndNotify(
      existing.copyWith(
        state: DownloadState.queued,
        errorMessage: null,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    if (!_queue.contains(targetId)) {
      _queue.add(targetId);
    }
    unawaited(_pumpQueue());
  }

  @override
  Future<void> deleteDownload(String targetId) async {
    await pauseDownload(targetId);
    final existing = _records.remove(targetId);
    await localStore.deleteDownloadRecord(targetId);
    if (existing != null && !kIsWeb) {
      await _safeDeleteFile(existing.localVideoPath);
      await _safeDeleteFile(existing.localPosterPath);
      await _safeDeleteFile(existing.localSubtitlePath);
    }
    notifyListeners();
  }

  @override
  Future<int> deleteWatchedDownloads() async {
    final completedIds = await localStore.getCompletedTargetIds();
    final toDelete = _records.keys.where(completedIds.contains).toList();
    for (final id in toDelete) {
      await deleteDownload(id);
    }
    return toDelete.length;
  }

  @override
  Future<void> deleteAllDownloads() async {
    final ids = _records.keys.toList();
    for (final id in ids) {
      await pauseDownload(id);
    }
    for (final rec in _records.values) {
      if (!kIsWeb) {
        await _safeDeleteFile(rec.localVideoPath);
        await _safeDeleteFile(rec.localPosterPath);
        await _safeDeleteFile(rec.localSubtitlePath);
      }
    }
    _records.clear();
    await localStore.clearAllDownloadRecords();
    notifyListeners();
  }

  Future<void> _pumpQueue() async {
    if (_isProcessingQueue) return;
    _isProcessingQueue = true;

    try {
      while (_queue.isNotEmpty) {
        final targetId = _queue.removeAt(0);
        if (_pausedTargets.contains(targetId)) continue;
        final current = _records[targetId];
        if (current == null || current.state == DownloadState.completed) continue;

        await _downloadSingleItem(current);
      }
    } finally {
      _isProcessingQueue = false;
      _activeTargetId = null;
      _activeStreamClient = null;
    }
  }

  Future<void> _downloadSingleItem(OfflineDownloadRecord initial) async {
    _activeTargetId = initial.targetId;
    final streamClient = http.Client();
    _activeStreamClient = streamClient;

    try {
      await _assertNetworkPolicyForDownload();

      final ticket = await catalogRepository.requestMediaTicket(
        targetKind: initial.targetKind,
        targetId: initial.targetId,
        isDownload: true,
      );

      String? localPoster = initial.localPosterPath;
      final posterUrl = _assetMeta[initial.targetId]?.posterUrl;
      if ((localPoster == null || !File(localPoster).existsSync()) &&
          posterUrl != null &&
          posterUrl.isNotEmpty) {
        localPoster = await _tryCacheSidecarFile(
          posterUrl,
          _posterPathFor(initial.targetId),
        );
      }

      String? localSubtitle = initial.localSubtitlePath;
      if (ticket.subtitleUrl != null && ticket.subtitleUrl!.isNotEmpty) {
        localSubtitle = await _tryCacheSidecarFile(
          ticket.subtitleUrl!,
          _subtitlePathFor(initial.targetId),
        );
      }

      final videoFile = File(initial.localVideoPath);
      await videoFile.parent.create(recursive: true);
      var existingBytes = videoFile.existsSync() ? videoFile.lengthSync() : 0;

      final req = http.Request('GET', Uri.parse(ticket.videoUrl));
      if (existingBytes > 0) {
        req.headers['Range'] = 'bytes=$existingBytes-';
      }

      final response = await streamClient.send(req);
      if (response.statusCode != 200 && response.statusCode != 206) {
        throw HttpException(
          'Download failed with HTTP ${response.statusCode}',
        );
      }

      final isPartial = response.statusCode == 206;
      if (!isPartial) {
        existingBytes = 0;
      }

      final contentLength = response.contentLength ?? 0;
      final expectedTotal = contentLength > 0
          ? existingBytes + contentLength
          : (ticket.sizeBytes > 0 ? ticket.sizeBytes : initial.totalBytes);

      var runningBytes = existingBytes;
      var working = initial.copyWith(
        state: DownloadState.downloading,
        totalBytes: expectedTotal,
        downloadedBytes: runningBytes,
        localPosterPath: localPoster,
        localSubtitlePath: localSubtitle,
        errorMessage: null,
        updatedAt: DateTime.now().toUtc(),
      );
      await _saveAndNotify(working);

      final sink = videoFile.openWrite(
        mode: isPartial ? FileMode.append : FileMode.write,
      );

      var lastNotifiedAt = DateTime.now();
      try {
        await for (final chunk in response.stream) {
          if (_pausedTargets.contains(initial.targetId)) {
            await sink.flush();
            await sink.close();
            return;
          }
          sink.add(chunk);
          runningBytes += chunk.length;

          final now = DateTime.now();
          if (now.difference(lastNotifiedAt).inMilliseconds >= 220) {
            lastNotifiedAt = now;
            working = working.copyWith(
              downloadedBytes: runningBytes,
              updatedAt: now.toUtc(),
            );
            _records[working.targetId] = working;
            notifyListeners();
          }
        }
        await sink.flush();
      } finally {
        await sink.close();
      }

      if (_pausedTargets.contains(initial.targetId)) {
        return;
      }

      final completedRecord = working.copyWith(
        downloadedBytes: runningBytes,
        totalBytes: runningBytes > 0 ? runningBytes : expectedTotal,
        state: DownloadState.completed,
        errorMessage: null,
        updatedAt: DateTime.now().toUtc(),
      );
      await _saveAndNotify(completedRecord);
    } catch (err) {
      if (_pausedTargets.contains(initial.targetId)) {
        return;
      }
      final currentBytes = File(initial.localVideoPath).existsSync()
          ? File(initial.localVideoPath).lengthSync()
          : initial.downloadedBytes;
      final failed = (_records[initial.targetId] ?? initial).copyWith(
        downloadedBytes: currentBytes,
        state: err is WifiOnlyBlockedException
            ? DownloadState.paused
            : DownloadState.failed,
        errorMessage: err.toString(),
        updatedAt: DateTime.now().toUtc(),
      );
      await _saveAndNotify(failed);
    } finally {
      streamClient.close();
    }
  }

  Future<String?> _tryCacheSidecarFile(String url, String destPath) async {
    try {
      final res =
          await _httpClient.get(Uri.parse(url)).timeout(const Duration(seconds: 8));
      if (res.statusCode == 200 && res.bodyBytes.isNotEmpty) {
        final file = File(destPath);
        await file.parent.create(recursive: true);
        await file.writeAsBytes(res.bodyBytes, flush: true);
        return destPath;
      }
    } catch (_) {}
    return null;
  }

  Future<void> _saveAndNotify(OfflineDownloadRecord record) async {
    _records[record.targetId] = record;
    await localStore.upsertDownloadRecord(record);
    notifyListeners();
  }

  Future<void> _safeDeleteFile(String? filePath) async {
    if (filePath == null || filePath.isEmpty) return;
    try {
      final f = File(filePath);
      if (await f.exists()) {
        await f.delete();
      }
    } catch (_) {}
  }
}
