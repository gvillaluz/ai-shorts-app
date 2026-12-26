import 'dart:convert';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import '../domain/interfaces/i_local_store.dart';
import '../domain/models/catalog_models.dart';
import '../domain/models/local_models.dart';

class LocalSqliteStore implements ILocalStore {
  final DatabaseFactory? customDatabaseFactory;
  final String? customDatabasePath;
  Database? _db;

  LocalSqliteStore({
    this.customDatabaseFactory,
    this.customDatabasePath,
  });

  Database get _database {
    final db = _db;
    if (db == null) {
      throw StateError('LocalSqliteStore has not been initialized.');
    }
    return db;
  }

  @override
  Future<void> initialize() async {
    if (_db != null) return;

    final factory = customDatabaseFactory ?? databaseFactory;
    final dbPath = customDatabasePath ??
        p.join(await factory.getDatabasesPath(), 'aiflix_local_v1.db');

    _db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: 3,
        onUpgrade: (db, oldVersion, _) async {
          if (oldVersion < 2) {
            await db.execute(
              'ALTER TABLE offline_downloads ADD COLUMN movie_json TEXT',
            );
          }
          if (oldVersion < 3) {
            await _cleanLegacyCredits(db, 'cached_movies');
            await _cleanLegacyCredits(db, 'offline_downloads');
          }
        },
        onCreate: (db, _) async {
          await db.execute('''
            CREATE TABLE cached_series (
              slug TEXT PRIMARY KEY,
              detail_json TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE cached_movies (
              slug TEXT PRIMARY KEY,
              movie_json TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE watch_progress (
              target_id TEXT PRIMARY KEY,
              target_kind TEXT NOT NULL,
              title TEXT NOT NULL,
              series_slug TEXT,
              episode_number INTEGER,
              poster_url TEXT NOT NULL,
              local_poster_path TEXT,
              position_seconds INTEGER NOT NULL,
              duration_seconds INTEGER NOT NULL,
              completed INTEGER NOT NULL DEFAULT 0,
              updated_at TEXT NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE offline_downloads (
              target_id TEXT PRIMARY KEY,
              target_kind TEXT NOT NULL,
              series_slug TEXT,
              series_title TEXT,
              episode_number INTEGER,
              title TEXT NOT NULL,
              duration_seconds INTEGER NOT NULL,
              total_bytes INTEGER NOT NULL,
              downloaded_bytes INTEGER NOT NULL,
              state TEXT NOT NULL,
              local_video_path TEXT NOT NULL,
              movie_json TEXT,
              local_poster_path TEXT,
              local_subtitle_path TEXT,
              error_message TEXT,
              updated_at TEXT NOT NULL
            )
          ''');
        },
      ),
    );

    await _recoverMovieMetadata();

    // Transition any interrupted active downloads from a prior app session to paused
    await _database.update(
      'offline_downloads',
      {'state': DownloadState.paused.name},
      where: 'state IN (?, ?)',
      whereArgs: [DownloadState.downloading.name, DownloadState.queued.name],
    );
  }

  // v1 filled each missing field independently. v2 could copy these defaults
  // into saved Movies. Leave new catalog data untouched after this upgrade.
  Future<void> _cleanLegacyCredits(Database db, String table) async {
    final rows = await db.query(table,
        columns: ['rowid', 'movie_json'], where: 'movie_json IS NOT NULL');
    for (final row in rows) {
      final Object? data;
      try {
        data = jsonDecode(row['movie_json'] as String);
      } on FormatException {
        continue;
      }
      if (data is! Map<String, dynamic>) continue;
      final creator = data['creatorCredit'] == 'Open AI Creator';
      final license = data['licenseType'] == 'CC0 / Public Domain';
      if (!creator && !license) continue;
      if (creator) data.remove('creatorCredit');
      if (license) data.remove('licenseType');
      await db.update(table, {'movie_json': jsonEncode(data)},
          where: 'rowid = ?', whereArgs: [row['rowid']]);
    }
  }

  // Older downloads only kept metadata in the replaceable catalog cache.
  Future<void> _recoverMovieMetadata() async {
    final missing = await _database.query(
      'offline_downloads',
      columns: ['target_id'],
      where: 'target_kind = ? AND movie_json IS NULL',
      whereArgs: [MediaTargetKind.movie.name],
    );
    if (missing.isEmpty) return;
    final ids = missing.map((row) => row['target_id']).toSet();
    final cached = await _database.query(
      'cached_movies',
      orderBy: 'updated_at DESC',
    );
    for (final row in cached) {
      if (ids.isEmpty) break;
      final MovieItem movie;
      try {
        final data =
            jsonDecode(row['movie_json'] as String) as Map<String, dynamic>;
        if (!ids.contains(data['id'])) continue;
        movie = MovieItem.fromJson(data);
      } on FormatException {
        continue;
      } on TypeError {
        continue;
      }
      ids.remove(movie.id);
      await _database.update(
        'offline_downloads',
        {'movie_json': jsonEncode(movie.toJson())},
        where: 'target_id = ?',
        whereArgs: [movie.id],
      );
    }
  }

  @override
  Future<void> cacheSeriesDetail(SeriesDetail detail) async {
    await _database.insert(
      'cached_series',
      {
        'slug': detail.summary.slug,
        'detail_json': jsonEncode(detail.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<SeriesDetail?> getCachedSeriesDetail(String slug) async {
    final rows = await _database.query(
      'cached_series',
      where: 'slug = ?',
      whereArgs: [slug],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final decoded =
        jsonDecode(rows.first['detail_json'] as String) as Map<String, dynamic>;
    return SeriesDetail.fromJson(decoded);
  }

  @override
  Future<List<SeriesDetail>> listCachedSeriesDetails() async {
    final rows =
        await _database.query('cached_series', orderBy: 'updated_at DESC');
    return rows.map((row) {
      final decoded =
          jsonDecode(row['detail_json'] as String) as Map<String, dynamic>;
      return SeriesDetail.fromJson(decoded);
    }).toList();
  }

  @override
  Future<void> cacheMovie(MovieItem movie) async {
    await _database.insert(
      'cached_movies',
      {
        'slug': movie.slug,
        'movie_json': jsonEncode(movie.toJson()),
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<MovieItem?> getCachedMovie(String slug) async {
    final rows = await _database.query(
      'cached_movies',
      where: 'slug = ?',
      whereArgs: [slug],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    final decoded =
        jsonDecode(rows.first['movie_json'] as String) as Map<String, dynamic>;
    return MovieItem.fromJson(decoded);
  }

  @override
  Future<List<MovieItem>> listCachedMovies() async {
    final rows =
        await _database.query('cached_movies', orderBy: 'updated_at DESC');
    return rows.map((row) {
      final decoded =
          jsonDecode(row['movie_json'] as String) as Map<String, dynamic>;
      return MovieItem.fromJson(decoded);
    }).toList();
  }

  @override
  Future<void> saveWatchProgress(WatchProgressRecord record) async {
    await _database.insert(
      'watch_progress',
      {
        'target_id': record.targetId,
        'target_kind': record.targetKind.name,
        'title': record.title,
        'series_slug': record.seriesSlug,
        'episode_number': record.episodeNumber,
        'poster_url': record.posterUrl,
        'local_poster_path': record.localPosterPath,
        'position_seconds': record.positionSeconds,
        'duration_seconds': record.durationSeconds,
        'completed': record.completed ? 1 : 0,
        'updated_at': record.updatedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<WatchProgressRecord?> getWatchProgress(String targetId) async {
    final rows = await _database.query(
      'watch_progress',
      where: 'target_id = ?',
      whereArgs: [targetId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapProgressRow(rows.first);
  }

  @override
  Future<List<WatchProgressRecord>> listContinueWatching({int limit = 20}) async {
    final rows = await _database.query(
      'watch_progress',
      where: 'position_seconds > 2 AND completed = 0',
      orderBy: 'updated_at DESC',
      limit: limit,
    );
    return rows.map(_mapProgressRow).toList();
  }

  @override
  Future<Set<String>> getCompletedTargetIds() async {
    final rows = await _database.query(
      'watch_progress',
      columns: ['target_id'],
      where: 'completed = 1',
    );
    return rows.map((r) => r['target_id'] as String).toSet();
  }

  @override
  Future<void> upsertDownloadRecord(OfflineDownloadRecord record) async {
    await _database.insert(
      'offline_downloads',
      {
        'target_id': record.targetId,
        'target_kind': record.targetKind.name,
        'series_slug': record.seriesSlug,
        'series_title': record.seriesTitle,
        'episode_number': record.episodeNumber,
        'title': record.title,
        'duration_seconds': record.durationSeconds,
        'total_bytes': record.totalBytes,
        'downloaded_bytes': record.downloadedBytes,
        'state': record.state.name,
        'local_video_path': record.localVideoPath,
        'movie_json': record.savedMovie == null
            ? null
            : jsonEncode(record.savedMovie!.toJson()),
        'local_poster_path': record.localPosterPath,
        'local_subtitle_path': record.localSubtitlePath,
        'error_message': record.errorMessage,
        'updated_at': record.updatedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  @override
  Future<OfflineDownloadRecord?> getDownloadRecord(String targetId) async {
    final rows = await _database.query(
      'offline_downloads',
      where: 'target_id = ?',
      whereArgs: [targetId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _mapDownloadRow(rows.first);
  }

  @override
  Future<List<OfflineDownloadRecord>> listDownloadRecords() async {
    final rows = await _database.query(
      'offline_downloads',
      orderBy: 'updated_at DESC',
    );
    return rows.map(_mapDownloadRow).toList();
  }

  @override
  Future<void> deleteDownloadRecord(String targetId) async {
    await _database.delete(
      'offline_downloads',
      where: 'target_id = ?',
      whereArgs: [targetId],
    );
  }

  @override
  Future<void> clearAllDownloadRecords() async {
    await _database.delete('offline_downloads');
  }

  WatchProgressRecord _mapProgressRow(Map<String, Object?> row) {
    final kindStr = (row['target_kind'] as String?) ?? 'episode';
    return WatchProgressRecord(
      targetId: row['target_id'] as String,
      targetKind:
          kindStr == 'movie' ? MediaTargetKind.movie : MediaTargetKind.episode,
      title: (row['title'] as String?) ?? '',
      seriesSlug: row['series_slug'] as String?,
      episodeNumber: (row['episode_number'] as num?)?.toInt(),
      posterUrl: (row['poster_url'] as String?) ?? '',
      localPosterPath: row['local_poster_path'] as String?,
      positionSeconds: (row['position_seconds'] as num?)?.toInt() ?? 0,
      durationSeconds: (row['duration_seconds'] as num?)?.toInt() ?? 0,
      completed: ((row['completed'] as num?)?.toInt() ?? 0) == 1,
      updatedAt: DateTime.tryParse((row['updated_at'] as String?) ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  OfflineDownloadRecord _mapDownloadRow(Map<String, Object?> row) {
    final kindStr = (row['target_kind'] as String?) ?? 'episode';
    final stateStr = (row['state'] as String?) ?? DownloadState.paused.name;
    final state = DownloadState.values.firstWhere(
      (s) => s.name == stateStr,
      orElse: () => DownloadState.paused,
    );

    final movieJson = row['movie_json'] as String?;
    return OfflineDownloadRecord(
      savedMovie: movieJson == null
          ? null
          : MovieItem.fromJson(jsonDecode(movieJson) as Map<String, dynamic>),
      targetId: row['target_id'] as String,
      targetKind:
          kindStr == 'movie' ? MediaTargetKind.movie : MediaTargetKind.episode,
      seriesSlug: row['series_slug'] as String?,
      seriesTitle: row['series_title'] as String?,
      episodeNumber: (row['episode_number'] as num?)?.toInt(),
      title: (row['title'] as String?) ?? '',
      durationSeconds: (row['duration_seconds'] as num?)?.toInt() ?? 0,
      totalBytes: (row['total_bytes'] as num?)?.toInt() ?? 0,
      downloadedBytes: (row['downloaded_bytes'] as num?)?.toInt() ?? 0,
      state: state,
      localVideoPath: (row['local_video_path'] as String?) ?? '',
      localPosterPath: row['local_poster_path'] as String?,
      localSubtitlePath: row['local_subtitle_path'] as String?,
      errorMessage: row['error_message'] as String?,
      updatedAt: DateTime.tryParse((row['updated_at'] as String?) ?? '') ??
          DateTime.now().toUtc(),
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }
}
