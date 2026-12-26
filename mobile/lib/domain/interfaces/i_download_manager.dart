import 'package:flutter/foundation.dart';
import '../models/catalog_models.dart';
import '../models/local_models.dart';

class WifiOnlyBlockedException implements Exception {
  final String message;
  const WifiOnlyBlockedException([
    this.message =
        'Wi-Fi Only downloads are active. Connect to Wi-Fi or allow cellular downloads in Settings.',
  ]);

  @override
  String toString() => message;
}

abstract interface class IDownloadManager implements Listenable {
  Map<String, OfflineDownloadRecord> get recordsByTargetId;
  int get totalBytesUsed;

  Future<void> initialize();

  OfflineDownloadRecord? getRecord(String targetId);
  bool isDownloaded(String targetId);

  Future<void> enqueueEpisodeDownload({
    required SeriesSummary series,
    required EpisodeItem episode,
  });

  Future<void> enqueueCompleteSeriesDownload(SeriesDetail seriesDetail);

  Future<void> enqueueMovieDownload(MovieItem movie);

  Future<void> pauseDownload(String targetId);
  Future<void> resumeDownload(String targetId);
  Future<void> deleteDownload(String targetId);
  Future<int> deleteWatchedDownloads();
  Future<void> deleteAllDownloads();
}
