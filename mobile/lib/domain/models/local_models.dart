import 'catalog_models.dart';

enum DownloadState {
  queued,
  downloading,
  paused,
  completed,
  failed,
}

class OfflineDownloadRecord {
  final String targetId;
  final MediaTargetKind targetKind;
  final String? seriesSlug;
  final String? seriesTitle;
  final int? episodeNumber;
  final String title;
  final int durationSeconds;
  final int totalBytes;
  final int downloadedBytes;
  final DownloadState state;
  final String localVideoPath;
  final MovieItem? savedMovie;
  final String? localPosterPath;
  final String? localSubtitlePath;
  final String? errorMessage;
  final DateTime updatedAt;

  const OfflineDownloadRecord({
    required this.targetId,
    required this.targetKind,
    this.seriesSlug,
    this.seriesTitle,
    this.episodeNumber,
    required this.title,
    required this.durationSeconds,
    required this.totalBytes,
    required this.downloadedBytes,
    required this.state,
    required this.localVideoPath,
    this.savedMovie,
    this.localPosterPath,
    this.localSubtitlePath,
    this.errorMessage,
    required this.updatedAt,
  });

  factory OfflineDownloadRecord.queuedMovie(
    MovieItem movie,
    String videoPath, {
    OfflineDownloadRecord? existing,
  }) {
    return OfflineDownloadRecord(
      savedMovie: movie,
      targetId: movie.id,
      targetKind: MediaTargetKind.movie,
      title: movie.title,
      durationSeconds: movie.durationSeconds,
      totalBytes: movie.sizeBytes,
      downloadedBytes: existing?.downloadedBytes ?? 0,
      state: DownloadState.queued,
      localVideoPath: videoPath,
      localPosterPath: existing?.localPosterPath,
      localSubtitlePath: existing?.localSubtitlePath,
      updatedAt: DateTime.now().toUtc(),
    );
  }

  MovieItem get offlineMovie {
    return savedMovie ??
        MovieItem(
          id: targetId,
          slug: targetId,
          title: title,
          synopsis: 'Saved offline inside AIFlix.',
          genres: const ['Offline'],
          releaseYear: 0,
          durationSeconds: durationSeconds,
          posterUrl: '',
          backdropUrl: '',
          localPosterPath: localPosterPath,
          hasSubtitles: localSubtitlePath != null,
          width: 1920,
          height: 1080,
          sizeBytes: totalBytes,
          featured: false,
          attribution: const AttributionInfo(
            licenseType: '',
            licenseUrl: '',
            creatorCredit: '',
            sourceUrl: '',
          ),
        );
  }

  double get progress {
    if (state == DownloadState.completed) return 1.0;
    if (totalBytes <= 0) return 0.0;
    return (downloadedBytes / totalBytes).clamp(0.0, 1.0);
  }

  bool get isReadyOffline => state == DownloadState.completed;

  OfflineDownloadRecord copyWith({
    int? totalBytes,
    int? downloadedBytes,
    DownloadState? state,
    String? localPosterPath,
    String? localSubtitlePath,
    String? errorMessage,
    DateTime? updatedAt,
  }) {
    return OfflineDownloadRecord(
      targetId: targetId,
      targetKind: targetKind,
      seriesSlug: seriesSlug,
      seriesTitle: seriesTitle,
      episodeNumber: episodeNumber,
      title: title,
      durationSeconds: durationSeconds,
      totalBytes: totalBytes ?? this.totalBytes,
      downloadedBytes: downloadedBytes ?? this.downloadedBytes,
      state: state ?? this.state,
      localVideoPath: localVideoPath,
      savedMovie: savedMovie,
      localPosterPath: localPosterPath ?? this.localPosterPath,
      localSubtitlePath: localSubtitlePath ?? this.localSubtitlePath,
      errorMessage: errorMessage,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}

class WatchProgressRecord {
  final String targetId;
  final MediaTargetKind targetKind;
  final String title;
  final String? seriesSlug;
  final int? episodeNumber;
  final String posterUrl;
  final String? localPosterPath;
  final int positionSeconds;
  final int durationSeconds;
  final bool completed;
  final DateTime updatedAt;

  const WatchProgressRecord({
    required this.targetId,
    required this.targetKind,
    required this.title,
    this.seriesSlug,
    this.episodeNumber,
    required this.posterUrl,
    this.localPosterPath,
    required this.positionSeconds,
    required this.durationSeconds,
    required this.completed,
    required this.updatedAt,
  });

  double get fraction {
    if (durationSeconds <= 0) return 0.0;
    return (positionSeconds / durationSeconds).clamp(0.0, 1.0);
  }
}

class ViewerSettings {
  final bool wifiOnlyDownloads;
  final bool subtitlesEnabledByDefault;
  final String apiBaseUrl;
  final String anonymousDeviceId;

  const ViewerSettings({
    required this.wifiOnlyDownloads,
    required this.subtitlesEnabledByDefault,
    required this.apiBaseUrl,
    required this.anonymousDeviceId,
  });

  ViewerSettings copyWith({
    bool? wifiOnlyDownloads,
    bool? subtitlesEnabledByDefault,
    String? apiBaseUrl,
  }) {
    return ViewerSettings(
      wifiOnlyDownloads: wifiOnlyDownloads ?? this.wifiOnlyDownloads,
      subtitlesEnabledByDefault:
          subtitlesEnabledByDefault ?? this.subtitlesEnabledByDefault,
      apiBaseUrl: apiBaseUrl ?? this.apiBaseUrl,
      anonymousDeviceId: anonymousDeviceId,
    );
  }
}
