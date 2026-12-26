import 'dart:convert';
import 'package:http/http.dart' as http;
import '../domain/interfaces/i_catalog_repository.dart';
import '../domain/interfaces/i_local_store.dart';
import '../domain/interfaces/i_settings_repository.dart';
import '../domain/models/catalog_models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiCatalogRepository implements ICatalogRepository {
  final ISettingsRepository settingsRepository;
  final ILocalStore localStore;
  final http.Client _httpClient;

  ApiCatalogRepository({
    required this.settingsRepository,
    required this.localStore,
    http.Client? httpClient,
  }) : _httpClient = httpClient ?? http.Client();

  Future<Map<String, String>> _headers() async {
    final settings = await settingsRepository.loadSettings();
    return {
      'Accept': 'application/json',
      'Content-Type': 'application/json',
      'X-Device-Id': settings.anonymousDeviceId,
    };
  }

  Future<Uri> _buildUri(String path, [Map<String, String?>? query]) async {
    final settings = await settingsRepository.loadSettings();
    final base = settings.apiBaseUrl.replaceAll(RegExp(r'/+$'), '');
    final parsed = Uri.parse('$base$path');
    if (query == null || query.isEmpty) return parsed;
    final cleanQuery = <String, String>{};
    query.forEach((k, v) {
      if (v != null && v.trim().isNotEmpty) {
        cleanQuery[k] = v.trim();
      }
    });
    return cleanQuery.isEmpty ? parsed : parsed.replace(queryParameters: cleanQuery);
  }

  @override
  Future<List<FeedItem>> fetchDiscoveryFeed() async {
    try {
      final uri = await _buildUri('/v1/feed');
      final response = await _httpClient
          .get(uri, headers: await _headers())
          .timeout(const Duration(seconds: 8));
      _assertSuccess(response);

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      final rawItems = (decoded['items'] as List<dynamic>?) ?? const [];
      return rawItems
          .map((e) => FeedItem.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      // Offline Airplane-Mode fallback: build discovery feed from cached series
      final cachedSeries = await localStore.listCachedSeriesDetails();
      final downloads = await localStore.listDownloadRecords();
      final posterByTarget = {
        for (final d in downloads)
          if (d.localPosterPath != null) d.targetId: d.localPosterPath!,
      };

      final items = <FeedItem>[];
      for (final detail in cachedSeries) {
        if (detail.episodes.isEmpty) continue;
        final ep1 = detail.episodes.first;
        final localPoster = posterByTarget[ep1.id] ?? detail.summary.localPosterPath;
        items.add(
          FeedItem(
            series: detail.summary.copyWith(localPosterPath: localPoster),
            premiereEpisode: ep1.copyWith(localThumbnailPath: localPoster),
          ),
        );
      }
      return items;
    }
  }

  @override
  Future<CatalogData> fetchCatalog({String? genre, String? query}) async {
    try {
      final uri = await _buildUri('/v1/catalog', {'genre': genre, 'q': query});
      final response = await _httpClient
          .get(uri, headers: await _headers())
          .timeout(const Duration(seconds: 8));
      _assertSuccess(response);

      final catalog =
          CatalogData.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
      for (final movie in catalog.movies) {
        await localStore.cacheMovie(movie);
      }
      return catalog;
    } catch (_) {
      return _buildOfflineCatalogSnapshot(genre: genre, query: query);
    }
  }

  Future<CatalogData> _buildOfflineCatalogSnapshot({
    String? genre,
    String? query,
  }) async {
    final cachedSeriesDetails = await localStore.listCachedSeriesDetails();
    final cachedMovies = await localStore.listCachedMovies();
    final downloads = await localStore.listDownloadRecords();

    final posterByTarget = {
      for (final d in downloads)
        if (d.localPosterPath != null) d.targetId: d.localPosterPath!,
    };
    final posterBySeriesSlug = <String, String>{};
    for (final d in downloads) {
      if (d.seriesSlug != null && d.localPosterPath != null) {
        posterBySeriesSlug.putIfAbsent(d.seriesSlug!, () => d.localPosterPath!);
      }
    }

    var seriesList = cachedSeriesDetails
        .map(
          (d) => d.summary.copyWith(
            localPosterPath: posterBySeriesSlug[d.summary.slug] ??
                d.summary.localPosterPath,
          ),
        )
        .toList();

    var movieList = cachedMovies
        .map(
          (m) => m.copyWith(
            localPosterPath: posterByTarget[m.id] ?? m.localPosterPath,
          ),
        )
        .toList();

    final allGenres = <String>{
      for (final s in seriesList) ...s.genres,
      for (final m in movieList) ...m.genres,
    }.toList()
      ..sort();

    if (genre != null && genre.isNotEmpty) {
      final wanted = genre.toLowerCase();
      seriesList = seriesList
          .where((s) => s.genres.any((g) => g.toLowerCase() == wanted))
          .toList();
      movieList = movieList
          .where((m) => m.genres.any((g) => g.toLowerCase() == wanted))
          .toList();
    }

    if (query != null && query.trim().isNotEmpty) {
      final q = query.trim().toLowerCase();
      seriesList = seriesList
          .where(
            (s) =>
                s.title.toLowerCase().contains(q) ||
                s.synopsis.toLowerCase().contains(q),
          )
          .toList();
      movieList = movieList
          .where(
            (m) =>
                m.title.toLowerCase().contains(q) ||
                m.synopsis.toLowerCase().contains(q),
          )
          .toList();
    }

    return CatalogData(
      genres: allGenres,
      featuredSeries: seriesList.where((s) => s.featured).toList(),
      featuredMovies: movieList.where((m) => m.featured).toList(),
      series: seriesList,
      movies: movieList,
      isOfflineSnapshot: true,
    );
  }

  @override
  Future<SeriesDetail> fetchSeriesDetail(String slug) async {
    try {
      final uri = await _buildUri('/v1/series/$slug');
      final response = await _httpClient
          .get(uri, headers: await _headers())
          .timeout(const Duration(seconds: 8));
      _assertSuccess(response);

      final detail = SeriesDetail.fromJson(
        jsonDecode(response.body) as Map<String, dynamic>,
      );
      await localStore.cacheSeriesDetail(detail);
      return detail;
    } catch (e) {
      final cached = await localStore.getCachedSeriesDetail(slug);
      if (cached != null) return cached;
      if (e is ApiException) rethrow;
      throw const ApiException(
        'Unable to load series while offline. Download it over Wi-Fi first.',
      );
    }
  }

  @override
  Future<MovieItem> fetchMovieDetail(String slug) async {
    try {
      final uri = await _buildUri('/v1/movies/$slug');
      final response = await _httpClient
          .get(uri, headers: await _headers())
          .timeout(const Duration(seconds: 8));
      _assertSuccess(response);

      final movie =
          MovieItem.fromJson(jsonDecode(response.body) as Map<String, dynamic>);
      await localStore.cacheMovie(movie);
      return movie;
    } catch (e) {
      final cached = await localStore.getCachedMovie(slug);
      if (cached != null) return cached;
      if (e is ApiException) rethrow;
      throw const ApiException(
        'Unable to load movie while offline. Download it over Wi-Fi first.',
      );
    }
  }

  @override
  Future<MediaTicket> requestMediaTicket({
    required MediaTargetKind targetKind,
    required String targetId,
    required bool isDownload,
  }) async {
    final uri = await _buildUri('/v1/media/ticket');
    final response = await _httpClient
        .post(
          uri,
          headers: await _headers(),
          body: jsonEncode({
            'targetKind': targetKind.name,
            'targetId': targetId,
            'intent': isDownload ? 'download' : 'stream',
          }),
        )
        .timeout(const Duration(seconds: 10));

    _assertSuccess(response);
    return MediaTicket.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  @override
  Future<String?> fetchSubtitleText(String subtitleUrl) async {
    try {
      final res = await _httpClient
          .get(Uri.parse(subtitleUrl))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode == 200) {
        return utf8.decode(res.bodyBytes);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  void _assertSuccess(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return;
    }
    String message = 'Server error (${response.statusCode})';
    try {
      final parsed = jsonDecode(response.body) as Map<String, dynamic>;
      final err = parsed['error'] as Map<String, dynamic>?;
      if (err != null && err['message'] is String) {
        message = err['message'] as String;
      }
    } catch (_) {}
    throw ApiException(message, response.statusCode);
  }
}
