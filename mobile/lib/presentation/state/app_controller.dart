import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import '../../domain/interfaces/i_catalog_repository.dart';
import '../../domain/interfaces/i_download_manager.dart';
import '../../domain/interfaces/i_local_store.dart';
import '../../domain/interfaces/i_settings_repository.dart';
import '../../domain/models/catalog_models.dart';
import '../../domain/models/local_models.dart';

class AppController extends ChangeNotifier {
  final ICatalogRepository catalogRepository;
  final ILocalStore localStore;
  final IDownloadManager downloadManager;
  final ISettingsRepository settingsRepository;
  final Connectivity _connectivity;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  int currentTabIndex = 0;
  bool isBootstrapping = true;
  bool isRefreshingCatalog = false;
  bool isOfflineConnection = false;
  String? errorBanner;

  ViewerSettings settings = const ViewerSettings(
    wifiOnlyDownloads: true,
    subtitlesEnabledByDefault: true,
    apiBaseUrl: 'http://10.0.2.2:8787',
    anonymousDeviceId: 'dev_init',
  );

  List<FeedItem> discoveryFeed = const [];
  CatalogData catalog = const CatalogData(
    genres: [],
    featuredSeries: [],
    featuredMovies: [],
    series: [],
    movies: [],
  );
  String? selectedGenre;
  String searchQuery = '';

  List<WatchProgressRecord> continueWatching = const [];
  Set<String> completedTargetIds = const {};

  AppController({
    required this.catalogRepository,
    required this.localStore,
    required this.downloadManager,
    required this.settingsRepository,
    Connectivity? connectivity,
  }) : _connectivity = connectivity ?? Connectivity();

  Future<void> initialize() async {
    isBootstrapping = true;
    notifyListeners();

    await localStore.initialize();
    settings = await settingsRepository.loadSettings();
    await downloadManager.initialize();
    downloadManager.addListener(_onDownloadsChanged);

    await _checkConnectivityState();
    _connectivitySub =
        _connectivity.onConnectivityChanged.listen(_handleConnectivityUpdate);

    await refreshLocalWatchState();

    // Airplane-Mode Cold Start: if offline and user already has Offline Downloads,
    // land directly on the Downloads & Library tab!
    if (isOfflineConnection && downloadManager.recordsByTargetId.isNotEmpty) {
      currentTabIndex = 2;
    }

    await refreshCatalogAndFeed();

    isBootstrapping = false;
    notifyListeners();
  }

  void _onDownloadsChanged() {
    notifyListeners();
  }

  Future<void> _checkConnectivityState() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _applyConnectivityResults(results);
    } catch (_) {
      isOfflineConnection = false;
    }
  }

  void _handleConnectivityUpdate(List<ConnectivityResult> results) {
    final wasOffline = isOfflineConnection;
    _applyConnectivityResults(results);
    if (wasOffline && !isOfflineConnection) {
      unawaited(refreshCatalogAndFeed());
    }
    notifyListeners();
  }

  void _applyConnectivityResults(List<ConnectivityResult> results) {
    isOfflineConnection = results.isEmpty ||
        (results.length == 1 && results.first == ConnectivityResult.none);
  }

  void setTab(int index) {
    if (currentTabIndex == index) return;
    currentTabIndex = index;
    notifyListeners();
  }

  Future<void> refreshCatalogAndFeed() async {
    isRefreshingCatalog = true;
    errorBanner = null;
    notifyListeners();

    try {
      final results = await Future.wait([
        catalogRepository.fetchDiscoveryFeed(),
        catalogRepository.fetchCatalog(
          genre: selectedGenre,
          query: searchQuery,
        ),
      ]);
      discoveryFeed = results[0] as List<FeedItem>;
      catalog = results[1] as CatalogData;
    } catch (e) {
      errorBanner = e.toString();
    } finally {
      isRefreshingCatalog = false;
      notifyListeners();
    }
  }

  Future<void> applyBrowseFilters({String? genre, String? query}) async {
    selectedGenre = genre;
    if (query != null) {
      searchQuery = query;
    }
    isRefreshingCatalog = true;
    notifyListeners();

    try {
      catalog = await catalogRepository.fetchCatalog(
        genre: selectedGenre,
        query: searchQuery,
      );
    } catch (e) {
      errorBanner = e.toString();
    } finally {
      isRefreshingCatalog = false;
      notifyListeners();
    }
  }

  Future<void> refreshLocalWatchState() async {
    continueWatching = await localStore.listContinueWatching();
    completedTargetIds = await localStore.getCompletedTargetIds();
    notifyListeners();
  }

  Future<void> recordPlaybackProgress({
    required String targetId,
    required MediaTargetKind targetKind,
    required String title,
    String? seriesSlug,
    int? episodeNumber,
    required String posterUrl,
    String? localPosterPath,
    required int positionSeconds,
    required int durationSeconds,
    bool forceCompleted = false,
  }) async {
    final isComplete = forceCompleted ||
        (durationSeconds > 5 && positionSeconds >= durationSeconds - 3);
    await localStore.saveWatchProgress(
      WatchProgressRecord(
        targetId: targetId,
        targetKind: targetKind,
        title: title,
        seriesSlug: seriesSlug,
        episodeNumber: episodeNumber,
        posterUrl: posterUrl,
        localPosterPath: localPosterPath,
        positionSeconds: positionSeconds,
        durationSeconds: durationSeconds,
        completed: isComplete,
        updatedAt: DateTime.now().toUtc(),
      ),
    );
    await refreshLocalWatchState();
  }

  Future<void> updateWifiOnlyDownloads(bool wifiOnly) async {
    settings = await settingsRepository.setWifiOnlyDownloads(wifiOnly);
    notifyListeners();
  }

  Future<void> updateSubtitlesDefault(bool enabled) async {
    settings = await settingsRepository.setSubtitlesEnabledByDefault(enabled);
    notifyListeners();
  }

  Future<void> updateApiBaseUrl(String url) async {
    settings = await settingsRepository.setApiBaseUrl(url);
    notifyListeners();
    await refreshCatalogAndFeed();
  }

  @override
  void dispose() {
    _connectivitySub?.cancel();
    downloadManager.removeListener(_onDownloadsChanged);
    super.dispose();
  }
}
