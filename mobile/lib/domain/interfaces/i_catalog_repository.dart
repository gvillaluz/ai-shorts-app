import '../models/catalog_models.dart';

abstract interface class ICatalogRepository {
  Future<List<FeedItem>> fetchDiscoveryFeed();
  Future<CatalogData> fetchCatalog({String? genre, String? query});
  Future<SeriesDetail> fetchSeriesDetail(String slug);
  Future<MovieItem> fetchMovieDetail(String slug);
  Future<MediaTicket> requestMediaTicket({
    required MediaTargetKind targetKind,
    required String targetId,
    required bool isDownload,
  });
  Future<String?> fetchSubtitleText(String subtitleUrl);
}
