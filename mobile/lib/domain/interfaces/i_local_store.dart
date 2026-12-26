import '../models/catalog_models.dart';
import '../models/local_models.dart';

abstract interface class ILocalStore {
  Future<void> initialize();

  // Cached catalog metadata for 100% airplane-mode cold start
  Future<void> cacheSeriesDetail(SeriesDetail detail);
  Future<SeriesDetail?> getCachedSeriesDetail(String slug);
  Future<List<SeriesDetail>> listCachedSeriesDetails();

  Future<void> cacheMovie(MovieItem movie);
  Future<MovieItem?> getCachedMovie(String slug);
  Future<List<MovieItem>> listCachedMovies();

  // Watch progress & episode completion checkmarks
  Future<void> saveWatchProgress(WatchProgressRecord record);
  Future<WatchProgressRecord?> getWatchProgress(String targetId);
  Future<List<WatchProgressRecord>> listContinueWatching({int limit = 20});
  Future<Set<String>> getCompletedTargetIds();

  // Offline Download records
  Future<void> upsertDownloadRecord(OfflineDownloadRecord record);
  Future<OfflineDownloadRecord?> getDownloadRecord(String targetId);
  Future<List<OfflineDownloadRecord>> listDownloadRecords();
  Future<void> deleteDownloadRecord(String targetId);
  Future<void> clearAllDownloadRecords();
}
