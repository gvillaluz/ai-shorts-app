import 'dart:io';

import 'package:aiflix/app.dart';
import 'package:aiflix/data/local_sqlite_store.dart';
import 'package:aiflix/domain/interfaces/i_catalog_repository.dart';
import 'package:aiflix/domain/interfaces/i_download_manager.dart';
import 'package:aiflix/domain/interfaces/i_local_store.dart';
import 'package:aiflix/domain/interfaces/i_settings_repository.dart';
import 'package:aiflix/domain/models/catalog_models.dart';
import 'package:aiflix/domain/models/local_models.dart';
import 'package:aiflix/presentation/state/app_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class FakeSettingsRepo implements ISettingsRepository {
  ViewerSettings current = const ViewerSettings(
    wifiOnlyDownloads: true,
    subtitlesEnabledByDefault: true,
    apiBaseUrl: 'http://10.0.2.2:8787',
    anonymousDeviceId: 'dev_test_device_01',
  );

  @override
  Future<ViewerSettings> loadSettings() async => current;

  @override
  Future<ViewerSettings> setApiBaseUrl(String apiBaseUrl) async {
    current = current.copyWith(apiBaseUrl: apiBaseUrl);
    return current;
  }

  @override
  Future<ViewerSettings> setSubtitlesEnabledByDefault(bool enabled) async {
    current = current.copyWith(subtitlesEnabledByDefault: enabled);
    return current;
  }

  @override
  Future<ViewerSettings> setWifiOnlyDownloads(bool wifiOnly) async {
    current = current.copyWith(wifiOnlyDownloads: wifiOnly);
    return current;
  }
}

class InMemoryLocalStore implements ILocalStore {
  final Map<String, SeriesDetail> _series = {};
  final Map<String, MovieItem> _movies = {};
  final Map<String, WatchProgressRecord> _progress = {};
  final Map<String, OfflineDownloadRecord> _downloads = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<void> cacheSeriesDetail(SeriesDetail detail) async {
    _series[detail.summary.slug] = detail;
  }

  @override
  Future<SeriesDetail?> getCachedSeriesDetail(String slug) async =>
      _series[slug];

  @override
  Future<List<SeriesDetail>> listCachedSeriesDetails() async =>
      _series.values.toList();

  @override
  Future<void> cacheMovie(MovieItem movie) async {
    _movies[movie.slug] = movie;
  }

  @override
  Future<MovieItem?> getCachedMovie(String slug) async => _movies[slug];

  @override
  Future<List<MovieItem>> listCachedMovies() async => _movies.values.toList();

  @override
  Future<void> saveWatchProgress(WatchProgressRecord record) async {
    _progress[record.targetId] = record;
  }

  @override
  Future<WatchProgressRecord?> getWatchProgress(String targetId) async =>
      _progress[targetId];

  @override
  Future<List<WatchProgressRecord>> listContinueWatching({int limit = 20}) async =>
      _progress.values.where((r) => !r.completed && r.positionSeconds > 2).toList();

  @override
  Future<Set<String>> getCompletedTargetIds() async =>
      _progress.values.where((r) => r.completed).map((r) => r.targetId).toSet();

  @override
  Future<void> upsertDownloadRecord(OfflineDownloadRecord record) async {
    _downloads[record.targetId] = record;
  }

  @override
  Future<OfflineDownloadRecord?> getDownloadRecord(String targetId) async =>
      _downloads[targetId];

  @override
  Future<List<OfflineDownloadRecord>> listDownloadRecords() async =>
      _downloads.values.toList();

  @override
  Future<void> deleteDownloadRecord(String targetId) async {
    _downloads.remove(targetId);
  }

  @override
  Future<void> clearAllDownloadRecords() async {
    _downloads.clear();
  }
}

class FakeCatalogRepo implements ICatalogRepository {
  static const sampleSeries = SeriesSummary(
    id: 'ser_1',
    slug: 'cosmic-paradoxes',
    title: 'Cosmic Paradoxes',
    synopsis: 'A 3-episode vertical AI sci-fi series.',
    genres: ['Sci-Fi', 'Mystery'],
    releaseYear: 2025,
    posterUrl: '',
    totalEpisodes: 3,
    isComplete: true,
    featured: true,
    attribution: AttributionInfo(
      licenseType: 'Public Domain',
      licenseUrl: 'https://commons.wikimedia.org',
      creatorCredit: 'Open AI Studio',
      sourceUrl: 'https://commons.wikimedia.org',
    ),
  );

  static const sampleEpisode1 = EpisodeItem(
    id: 'ep_1',
    seriesId: 'ser_1',
    episodeNumber: 1,
    title: 'Episode 1: The Cosmic Egg',
    synopsis: 'First vertical chapter.',
    durationSeconds: 45,
    thumbnailUrl: '',
    hasSubtitles: true,
    width: 1080,
    height: 1920,
    sizeBytes: 12000000,
  );

  static const sampleMovie = MovieItem(
    id: 'mov_1',
    slug: 'the-ai-man',
    title: 'The AI Man',
    synopsis: 'A landscape AI homage to silent cinema.',
    genres: ['Comedy', 'Sci-Fi'],
    releaseYear: 2024,
    durationSeconds: 176,
    posterUrl: '',
    backdropUrl: '',
    hasSubtitles: true,
    width: 1280,
    height: 720,
    sizeBytes: 46000000,
    featured: true,
    attribution: AttributionInfo(
      licenseType: 'Public Domain Mark 1.0',
      licenseUrl: 'https://creativecommons.org/publicdomain/mark/1.0/',
      creatorCredit: 'The Cosmic Companion',
      sourceUrl: 'https://archive.org/details/the-ai-man',
    ),
  );

  @override
  Future<CatalogData> fetchCatalog({String? genre, String? query}) async {
    return const CatalogData(
      genres: ['Comedy', 'Mystery', 'Sci-Fi'],
      featuredSeries: [sampleSeries],
      featuredMovies: [sampleMovie],
      series: [sampleSeries],
      movies: [sampleMovie],
    );
  }

  @override
  Future<List<FeedItem>> fetchDiscoveryFeed() async {
    return const [
      FeedItem(series: sampleSeries, premiereEpisode: sampleEpisode1),
    ];
  }

  @override
  Future<MovieItem> fetchMovieDetail(String slug) async => sampleMovie;

  @override
  Future<SeriesDetail> fetchSeriesDetail(String slug) async {
    return const SeriesDetail(
      summary: sampleSeries,
      episodes: [sampleEpisode1],
    );
  }

  @override
  Future<String?> fetchSubtitleText(String subtitleUrl) async => null;

  @override
  Future<MediaTicket> requestMediaTicket({
    required MediaTargetKind targetKind,
    required String targetId,
    required bool isDownload,
  }) async {
    throw UnimplementedError('Network video player skipped in widget test');
  }
}

class FakeDownloadManager extends ChangeNotifier implements IDownloadManager {
  final Map<String, OfflineDownloadRecord> _map = {};

  @override
  Map<String, OfflineDownloadRecord> get recordsByTargetId => _map;

  @override
  int get totalBytesUsed => 0;

  @override
  Future<void> initialize() async {}

  @override
  OfflineDownloadRecord? getRecord(String targetId) => _map[targetId];

  @override
  bool isDownloaded(String targetId) => false;

  @override
  Future<void> enqueueCompleteSeriesDownload(SeriesDetail seriesDetail) async {}

  @override
  Future<void> enqueueEpisodeDownload({
    required SeriesSummary series,
    required EpisodeItem episode,
  }) async {}

  @override
  Future<void> enqueueMovieDownload(MovieItem movie) async {}

  @override
  Future<void> pauseDownload(String targetId) async {}

  @override
  Future<void> resumeDownload(String targetId) async {}

  @override
  Future<void> deleteDownload(String targetId) async {}

  @override
  Future<int> deleteWatchedDownloads() async => 0;

  @override
  Future<void> deleteAllDownloads() async {}
}

final trialMovie = MovieItem.fromJson({
  'id': 'tos',
  'slug': 'tears-of-steel',
  'title': 'Tears of Steel',
  'releaseYear': 2012,
  'creatorCredit': 'Tears of Steel © Blender Foundation | www.tearsofsteel.org',
  'licenseType': 'CC BY 3.0 (transcoded, English SRT converted to WebVTT)',
  'licenseUrl': 'https://creativecommons.org/licenses/by/3.0/',
  'sourceUrl': 'https://mango.blender.org/about/',
});

Future<void> openOfflineCredits(
  WidgetTester tester, {
  MovieItem? cachedMovie,
  MovieItem? saveMovie,
  bool browse = false,
}) async {
  tester.view.physicalSize = browse
      ? const Size(600, 900)
      : const Size(360, 800);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final downloads = FakeDownloadManager();
  late List<MovieItem> movies;
  await tester.runAsync(() async {
    final dir = await Directory.systemTemp.createTemp('offline-credits');
    final store = LocalSqliteStore(
      customDatabaseFactory: databaseFactoryFfi,
      customDatabasePath: '${dir.path}/viewer.db',
    );
    try {
      await store.initialize();
      if (cachedMovie != null) await store.cacheMovie(cachedMovie);
      final videoPath = '${dir.path}/tos.mp4';
      final record = saveMovie != null
          ? OfflineDownloadRecord.queuedMovie(saveMovie, videoPath)
          : OfflineDownloadRecord(
              targetId: 'tos',
              targetKind: MediaTargetKind.movie,
              title: 'Tears of Steel',
              durationSeconds: 734,
              totalBytes: 366236402,
              downloadedBytes: 0,
              state: DownloadState.queued,
              localVideoPath: videoPath,
              updatedAt: DateTime.utc(2026),
            );
      await store.upsertDownloadRecord(
        record.copyWith(
          downloadedBytes: 366236402,
          state: DownloadState.completed,
        ),
      );
      if (saveMovie != null) {
        await store.cacheMovie(
          MovieItem.fromJson({
            ...FakeCatalogRepo.sampleMovie.toJson(),
            'slug': saveMovie.slug,
          }),
        );
      }
      await store.close();
      if (cachedMovie != null) {
        // Reopen the fixture as a pre-fix v2 database with a legacy cache.
        final db = await databaseFactoryFfi.openDatabase(
          '${dir.path}/viewer.db',
        );
        await db.setVersion(2);
        await db.close();
      }
      await store.initialize();
      movies = await store.listCachedMovies();
      for (final record in await store.listDownloadRecords()) {
        downloads.recordsByTargetId[record.targetId] = record;
      }
    } finally {
      await store.close();
      await dir.delete(recursive: true);
    }
  });
  final catalog = FakeCatalogRepo();
  final controller =
      AppController(
          catalogRepository: catalog,
          localStore: InMemoryLocalStore(),
          downloadManager: downloads,
          settingsRepository: FakeSettingsRepo(),
        )
        ..catalog = await catalog.fetchCatalog()
        ..isBootstrapping = false;
  if (browse) {
    controller.catalog = CatalogData(
      genres: [],
      featuredSeries: [],
      featuredMovies: [],
      series: [],
      movies: movies,
      isOfflineSnapshot: true,
    );
  }
  await tester.pumpWidget(AiFlixApp(controller: controller));
  if (browse) {
    await tester.tap(find.text('Browse'));
    await tester.pumpAndSettle();
    final info = find.byTooltip('Info & License Credits');
    await tester.drag(find.byType(ListView).first, const Offset(0, -320));
    await tester.pumpAndSettle();
    await tester.tap(info);
    await tester.pumpAndSettle();
    return;
  }
  await tester.tap(find.text('Downloads'));
  await tester.pumpAndSettle();
  expect(find.text('Tears of Steel'), findsOneWidget);
  expect(find.byTooltip('Play Offline'), findsOneWidget);
  await tester.tap(find.text('Info & Credits'));
  await tester.pumpAndSettle();
}

void main() {
  sqfliteFfiInit();

  testWidgets('Saved Movie credits survive catalog replacement and restart', (
    tester,
  ) async {
    await openOfflineCredits(tester, saveMovie: trialMovie);
    expect(find.textContaining('Blender Foundation'), findsOneWidget);
    expect(find.text('https://mango.blender.org/about/'), findsOneWidget);
    expect(
      find.text('https://creativecommons.org/licenses/by/3.0/'),
      findsOneWidget,
    );
    expect(
      find.text('CC BY 3.0 (transcoded, English SRT converted to WebVTT)'),
      findsOneWidget,
    );
  });

  testWidgets('Legacy Movie recovers cached attribution by Movie ID', (
    tester,
  ) async {
    await openOfflineCredits(tester, cachedMovie: trialMovie);
    expect(find.textContaining('Blender Foundation'), findsOneWidget);
    expect(find.text('https://mango.blender.org/about/'), findsOneWidget);
  });

  testWidgets('Incomplete cached credits never imply a creator or license', (
    tester,
  ) async {
    await openOfflineCredits(
      tester,
      cachedMovie: MovieItem.fromJson({
        ...trialMovie.toJson(),
        'creatorCredit': null,
        'licenseType': null,
        'licenseUrl': '',
      }),
    );
    expect(find.text('https://mango.blender.org/about/'), findsOneWidget);
    expect(find.text('Open AI Creator'), findsNothing);
    expect(find.text('CC0 / Public Domain'), findsNothing);
    expect(find.text('Unavailable offline'), findsNWidgets(3));
  });

  for (final tab in ['Browse', 'Downloads']) {
    testWidgets('$tab keeps the CC BY URL without legacy attribution', (
      tester,
    ) async {
      await openOfflineCredits(
        tester,
        browse: tab == 'Browse',
        cachedMovie: MovieItem.fromJson({
          ...trialMovie.toJson(),
          'creatorCredit': 'Open AI Creator',
          'licenseType': 'CC0 / Public Domain',
        }),
      );
      expect(find.text('Open AI Creator'), findsNothing);
      expect(find.text('CC0 / Public Domain'), findsNothing);
      expect(
        find.text('https://creativecommons.org/licenses/by/3.0/'),
        findsOneWidget,
      );
      expect(find.text('https://mango.blender.org/about/'), findsOneWidget);
    });
  }

  testWidgets(
    'Newly saved catalog credits survive even when matching old defaults',
    (tester) async {
      await openOfflineCredits(
        tester,
        saveMovie: MovieItem.fromJson({
          ...trialMovie.toJson(),
          'licenseType': 'CC0 / Public Domain',
          'licenseUrl': 'https://creativecommons.org/publicdomain/zero/1.0/',
        }),
      );
      expect(find.text('CC0 / Public Domain'), findsOneWidget);
      expect(find.textContaining('Blender Foundation'), findsOneWidget);
    },
  );

  testWidgets('Legacy Movie remains playable and labels missing credits', (
    tester,
  ) async {
    await openOfflineCredits(tester);
    expect(find.text('Unavailable offline'), findsNWidgets(4));
    expect(find.text('Open License'), findsNothing);
    expect(find.text('Cached Offline'), findsNothing);
  });

  test(
      'LocalSqliteStore persists offline catalog metadata, watch progress, and download records',
      () async {
    final store = LocalSqliteStore(
      customDatabaseFactory: databaseFactoryFfi,
      customDatabasePath: inMemoryDatabasePath,
    );
    await store.initialize();

    await store.cacheMovie(FakeCatalogRepo.sampleMovie);
    final cachedMovies = await store.listCachedMovies();
    expect(cachedMovies.length, 1);
    expect(cachedMovies.first.title, 'The AI Man');

    await store.saveWatchProgress(
      WatchProgressRecord(
        targetId: 'mov_1',
        targetKind: MediaTargetKind.movie,
        title: 'The AI Man',
        posterUrl: '',
        positionSeconds: 45,
        durationSeconds: 176,
        completed: false,
        updatedAt: DateTime.utc(2026, 12, 26),
      ),
    );
    final cw = await store.listContinueWatching();
    expect(cw.length, 1);
    expect(cw.first.positionSeconds, 45);

    await store.close();
  });

  testWidgets(
      'AIFlix renders 3-tab dark cinema UI, Complete Series & Movies browse, and Wi-Fi Only settings',
      (WidgetTester tester) async {
    final localStore = InMemoryLocalStore();
    final settingsRepo = FakeSettingsRepo();
    final catalogRepo = FakeCatalogRepo();
    final downloadMgr = FakeDownloadManager();

    final controller = AppController(
      catalogRepository: catalogRepo,
      localStore: localStore,
      downloadManager: downloadMgr,
      settingsRepository: settingsRepo,
    );

    controller.catalog = await catalogRepo.fetchCatalog();
    controller.discoveryFeed = await catalogRepo.fetchDiscoveryFeed();
    controller.isBootstrapping = false;

    await tester.pumpWidget(AiFlixApp(controller: controller));
    await tester.pump();

    // Verify 3 bottom tabs exist
    expect(find.text('For You'), findsOneWidget);
    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('Downloads'), findsOneWidget);

    // Switch to Browse tab and verify Complete Series + Movies render
    await tester.tap(find.text('Browse'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Complete AI Series (9:16)'), findsOneWidget);
    expect(find.text('Cosmic Paradoxes'), findsWidgets);

    // Scroll down the lazy ListView on the 600px test viewport to reveal the AI Movies section
    await tester.drag(find.byType(ListView).first, const Offset(0, -360));
    await tester.pump();

    expect(find.text('AI Movies (16:9 Cinema)'), findsOneWidget);
    expect(find.text('The AI Man'), findsWidgets);

    // Switch to Downloads tab and verify default Wi-Fi Only smart downloads banner
    await tester.tap(find.text('Downloads'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Smart Downloads: Wi-Fi Only'), findsOneWidget);

    // Open Settings and toggle Wi-Fi Only off
    await tester.tap(find.text('Settings'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Wi-Fi Only'), findsOneWidget);
    await tester.tap(find.text('Wi-Fi Only'));
    await tester.pump();

    expect(controller.settings.wifiOnlyDownloads, isFalse);
  });
}
