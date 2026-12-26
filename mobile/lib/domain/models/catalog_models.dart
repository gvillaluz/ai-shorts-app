class AttributionInfo {
  final String licenseType;
  final String licenseUrl;
  final String creatorCredit;
  final String sourceUrl;

  const AttributionInfo({
    required this.licenseType,
    required this.licenseUrl,
    required this.creatorCredit,
    required this.sourceUrl,
  });

  factory AttributionInfo.fromJson(Map<String, dynamic> json) {
    return AttributionInfo(
      licenseType: (json['licenseType'] as String?) ?? 'CC0 / Public Domain',
      licenseUrl: (json['licenseUrl'] as String?) ?? '',
      creatorCredit: (json['creatorCredit'] as String?) ?? 'Open AI Creator',
      sourceUrl: (json['sourceUrl'] as String?) ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'licenseType': licenseType,
        'licenseUrl': licenseUrl,
        'creatorCredit': creatorCredit,
        'sourceUrl': sourceUrl,
      };
}

class EpisodeItem {
  final String id;
  final String seriesId;
  final int episodeNumber;
  final String title;
  final String synopsis;
  final int durationSeconds;
  final String thumbnailUrl;
  final String? localThumbnailPath;
  final bool hasSubtitles;
  final int width;
  final int height;
  final int sizeBytes;

  const EpisodeItem({
    required this.id,
    required this.seriesId,
    required this.episodeNumber,
    required this.title,
    required this.synopsis,
    required this.durationSeconds,
    required this.thumbnailUrl,
    this.localThumbnailPath,
    required this.hasSubtitles,
    required this.width,
    required this.height,
    required this.sizeBytes,
  });

  factory EpisodeItem.fromJson(Map<String, dynamic> json) {
    return EpisodeItem(
      id: json['id'] as String,
      seriesId: json['seriesId'] as String,
      episodeNumber: (json['episodeNumber'] as num).toInt(),
      title: (json['title'] as String?) ?? 'Episode',
      synopsis: (json['synopsis'] as String?) ?? '',
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      thumbnailUrl: (json['thumbnailUrl'] as String?) ?? '',
      localThumbnailPath: json['localThumbnailPath'] as String?,
      hasSubtitles: (json['hasSubtitles'] as bool?) ?? false,
      width: (json['width'] as num?)?.toInt() ?? 1080,
      height: (json['height'] as num?)?.toInt() ?? 1920,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'seriesId': seriesId,
        'episodeNumber': episodeNumber,
        'title': title,
        'synopsis': synopsis,
        'durationSeconds': durationSeconds,
        'thumbnailUrl': thumbnailUrl,
        'localThumbnailPath': localThumbnailPath,
        'hasSubtitles': hasSubtitles,
        'width': width,
        'height': height,
        'sizeBytes': sizeBytes,
      };

  EpisodeItem copyWith({String? localThumbnailPath}) {
    return EpisodeItem(
      id: id,
      seriesId: seriesId,
      episodeNumber: episodeNumber,
      title: title,
      synopsis: synopsis,
      durationSeconds: durationSeconds,
      thumbnailUrl: thumbnailUrl,
      localThumbnailPath: localThumbnailPath ?? this.localThumbnailPath,
      hasSubtitles: hasSubtitles,
      width: width,
      height: height,
      sizeBytes: sizeBytes,
    );
  }
}

class SeriesSummary {
  final String id;
  final String slug;
  final String title;
  final String synopsis;
  final List<String> genres;
  final int releaseYear;
  final String posterUrl;
  final String? localPosterPath;
  final int totalEpisodes;
  final bool isComplete;
  final bool featured;
  final AttributionInfo attribution;

  const SeriesSummary({
    required this.id,
    required this.slug,
    required this.title,
    required this.synopsis,
    required this.genres,
    required this.releaseYear,
    required this.posterUrl,
    this.localPosterPath,
    required this.totalEpisodes,
    required this.isComplete,
    required this.featured,
    required this.attribution,
  });

  factory SeriesSummary.fromJson(Map<String, dynamic> json) {
    final rawGenres = (json['genres'] as List<dynamic>?) ?? const [];
    return SeriesSummary(
      id: json['id'] as String,
      slug: json['slug'] as String,
      title: json['title'] as String,
      synopsis: (json['synopsis'] as String?) ?? '',
      genres: rawGenres.map((e) => e.toString()).toList(),
      releaseYear: (json['releaseYear'] as num?)?.toInt() ?? 2025,
      posterUrl: (json['posterUrl'] as String?) ?? '',
      localPosterPath: json['localPosterPath'] as String?,
      totalEpisodes: (json['totalEpisodes'] as num?)?.toInt() ?? 1,
      isComplete: (json['isComplete'] as bool?) ?? true,
      featured: (json['featured'] as bool?) ?? false,
      attribution: AttributionInfo.fromJson(json),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'title': title,
        'synopsis': synopsis,
        'genres': genres,
        'releaseYear': releaseYear,
        'posterUrl': posterUrl,
        'localPosterPath': localPosterPath,
        'totalEpisodes': totalEpisodes,
        'isComplete': isComplete,
        'featured': featured,
        ...attribution.toJson(),
      };

  SeriesSummary copyWith({String? localPosterPath}) {
    return SeriesSummary(
      id: id,
      slug: slug,
      title: title,
      synopsis: synopsis,
      genres: genres,
      releaseYear: releaseYear,
      posterUrl: posterUrl,
      localPosterPath: localPosterPath ?? this.localPosterPath,
      totalEpisodes: totalEpisodes,
      isComplete: isComplete,
      featured: featured,
      attribution: attribution,
    );
  }
}

class SeriesDetail {
  final SeriesSummary summary;
  final List<EpisodeItem> episodes;

  const SeriesDetail({
    required this.summary,
    required this.episodes,
  });

  factory SeriesDetail.fromJson(Map<String, dynamic> json) {
    final rawEpisodes = (json['episodes'] as List<dynamic>?) ?? const [];
    final sorted = rawEpisodes
        .map((e) => EpisodeItem.fromJson(e as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.episodeNumber.compareTo(b.episodeNumber));
    return SeriesDetail(
      summary: SeriesSummary.fromJson(json),
      episodes: sorted,
    );
  }

  Map<String, dynamic> toJson() => {
        ...summary.toJson(),
        'episodes': episodes.map((e) => e.toJson()).toList(),
      };
}

class MovieItem {
  final String id;
  final String slug;
  final String title;
  final String synopsis;
  final List<String> genres;
  final int releaseYear;
  final int durationSeconds;
  final String posterUrl;
  final String backdropUrl;
  final String? localPosterPath;
  final bool hasSubtitles;
  final int width;
  final int height;
  final int sizeBytes;
  final bool featured;
  final AttributionInfo attribution;

  const MovieItem({
    required this.id,
    required this.slug,
    required this.title,
    required this.synopsis,
    required this.genres,
    required this.releaseYear,
    required this.durationSeconds,
    required this.posterUrl,
    required this.backdropUrl,
    this.localPosterPath,
    required this.hasSubtitles,
    required this.width,
    required this.height,
    required this.sizeBytes,
    required this.featured,
    required this.attribution,
  });

  factory MovieItem.fromJson(Map<String, dynamic> json) {
    final rawGenres = (json['genres'] as List<dynamic>?) ?? const [];
    return MovieItem(
      id: json['id'] as String,
      slug: json['slug'] as String,
      title: json['title'] as String,
      synopsis: (json['synopsis'] as String?) ?? '',
      genres: rawGenres.map((e) => e.toString()).toList(),
      releaseYear: (json['releaseYear'] as num?)?.toInt() ?? 2025,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
      posterUrl: (json['posterUrl'] as String?) ?? '',
      backdropUrl: (json['backdropUrl'] as String?) ?? '',
      localPosterPath: json['localPosterPath'] as String?,
      hasSubtitles: (json['hasSubtitles'] as bool?) ?? false,
      width: (json['width'] as num?)?.toInt() ?? 1920,
      height: (json['height'] as num?)?.toInt() ?? 1080,
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      featured: (json['featured'] as bool?) ?? false,
      attribution: AttributionInfo.fromJson(json),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'slug': slug,
        'title': title,
        'synopsis': synopsis,
        'genres': genres,
        'releaseYear': releaseYear,
        'durationSeconds': durationSeconds,
        'posterUrl': posterUrl,
        'backdropUrl': backdropUrl,
        'localPosterPath': localPosterPath,
        'hasSubtitles': hasSubtitles,
        'width': width,
        'height': height,
        'sizeBytes': sizeBytes,
        'featured': featured,
        ...attribution.toJson(),
      };

  MovieItem copyWith({String? localPosterPath}) {
    return MovieItem(
      id: id,
      slug: slug,
      title: title,
      synopsis: synopsis,
      genres: genres,
      releaseYear: releaseYear,
      durationSeconds: durationSeconds,
      posterUrl: posterUrl,
      backdropUrl: backdropUrl,
      localPosterPath: localPosterPath ?? this.localPosterPath,
      hasSubtitles: hasSubtitles,
      width: width,
      height: height,
      sizeBytes: sizeBytes,
      featured: featured,
      attribution: attribution,
    );
  }
}

class FeedItem {
  final SeriesSummary series;
  final EpisodeItem premiereEpisode;

  const FeedItem({
    required this.series,
    required this.premiereEpisode,
  });

  factory FeedItem.fromJson(Map<String, dynamic> json) {
    return FeedItem(
      series: SeriesSummary.fromJson(json['series'] as Map<String, dynamic>),
      premiereEpisode:
          EpisodeItem.fromJson(json['premiereEpisode'] as Map<String, dynamic>),
    );
  }
}

class CatalogData {
  final List<String> genres;
  final List<SeriesSummary> featuredSeries;
  final List<MovieItem> featuredMovies;
  final List<SeriesSummary> series;
  final List<MovieItem> movies;
  final bool isOfflineSnapshot;

  const CatalogData({
    required this.genres,
    required this.featuredSeries,
    required this.featuredMovies,
    required this.series,
    required this.movies,
    this.isOfflineSnapshot = false,
  });

  factory CatalogData.fromJson(Map<String, dynamic> json) {
    List<T> parseList<T>(String key, T Function(Map<String, dynamic>) mapper) {
      final raw = (json[key] as List<dynamic>?) ?? const [];
      return raw.map((e) => mapper(e as Map<String, dynamic>)).toList();
    }

    return CatalogData(
      genres: ((json['genres'] as List<dynamic>?) ?? const [])
          .map((e) => e.toString())
          .toList(),
      featuredSeries: parseList('featuredSeries', SeriesSummary.fromJson),
      featuredMovies: parseList('featuredMovies', MovieItem.fromJson),
      series: parseList('series', SeriesSummary.fromJson),
      movies: parseList('movies', MovieItem.fromJson),
    );
  }
}

enum MediaTargetKind { episode, movie }

class MediaTicket {
  final MediaTargetKind targetKind;
  final String targetId;
  final String videoUrl;
  final String? subtitleUrl;
  final String expiresAtUtc;
  final int sizeBytes;
  final int durationSeconds;

  const MediaTicket({
    required this.targetKind,
    required this.targetId,
    required this.videoUrl,
    this.subtitleUrl,
    required this.expiresAtUtc,
    required this.sizeBytes,
    required this.durationSeconds,
  });

  factory MediaTicket.fromJson(Map<String, dynamic> json) {
    final kindStr = (json['targetKind'] as String?) ?? 'episode';
    return MediaTicket(
      targetKind:
          kindStr == 'movie' ? MediaTargetKind.movie : MediaTargetKind.episode,
      targetId: json['targetId'] as String,
      videoUrl: json['videoUrl'] as String,
      subtitleUrl: json['subtitleUrl'] as String?,
      expiresAtUtc: (json['expiresAtUtc'] as String?) ?? '',
      sizeBytes: (json['sizeBytes'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['durationSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}
