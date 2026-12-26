import { NotFoundError, RateLimitError } from '../domain/errors.js';
import type {
  CatalogQueryFilter,
  CatalogResponseDto,
  EpisodeDto,
  EpisodeRecord,
  FeedItemDto,
  MediaSigner,
  MediaTicketDto,
  MediaTicketRequest,
  MovieDto,
  MovieRecord,
  SeriesDetailDto,
  SeriesRecord,
  SeriesSummaryDto,
} from '../domain/models.js';
import type { SqlCatalogRepository } from '../repositories/SqlCatalogRepository.js';
import type { SqlRateLimiter } from '../repositories/SqlRateLimiter.js';

export interface CatalogServiceOptions {
  presignedTtlSeconds: number;
  dailyTicketLimit: number;
}

export class CatalogService {
  constructor(
    private readonly repository: SqlCatalogRepository,
    private readonly mediaSigner: MediaSigner,
    private readonly rateLimiter: SqlRateLimiter,
    private readonly options: CatalogServiceOptions,
  ) {}

  public async getDiscoveryFeed(): Promise<FeedItemDto[]> {
    const publishedSeries = await this.repository.listPublishedSeries();
    const feedItems: FeedItemDto[] = [];

    for (const series of publishedSeries) {
      const episodes = await this.repository.listEpisodesForSeries(series.id);
      const premiere = episodes.find((ep) => ep.episodeNumber === 1) ?? episodes[0];
      if (!premiere) {
        continue;
      }
      feedItems.push({
        series: await this.toSeriesSummaryDto(series),
        premiereEpisode: await this.toEpisodeDto(premiere),
      });
    }

    return feedItems;
  }

  public async getCatalog(filter?: CatalogQueryFilter): Promise<CatalogResponseDto> {
    const [allSeries, allMovies, filteredSeries, filteredMovies] = await Promise.all([
      this.repository.listPublishedSeries(),
      this.repository.listPublishedMovies(),
      this.repository.listPublishedSeries(filter),
      this.repository.listPublishedMovies(filter),
    ]);

    const genreSet = new Set<string>();
    for (const s of allSeries) {
      for (const g of s.genres) genreSet.add(g);
    }
    for (const m of allMovies) {
      for (const g of m.genres) genreSet.add(g);
    }

    const [seriesDtos, movieDtos] = await Promise.all([
      Promise.all(filteredSeries.map((s) => this.toSeriesSummaryDto(s))),
      Promise.all(filteredMovies.map((m) => this.toMovieDto(m))),
    ]);

    return {
      genres: Array.from(genreSet).sort((a, b) => a.localeCompare(b)),
      featuredSeries: seriesDtos.filter((s) => s.featured),
      featuredMovies: movieDtos.filter((m) => m.featured),
      series: seriesDtos,
      movies: movieDtos,
    };
  }

  public async getSeriesDetail(slug: string): Promise<SeriesDetailDto> {
    const series = await this.repository.getPublishedSeriesBySlug(slug);
    if (!series) {
      throw new NotFoundError(`Series '${slug}' was not found.`);
    }

    const episodes = await this.repository.listEpisodesForSeries(series.id);
    const [summary, episodeDtos] = await Promise.all([
      this.toSeriesSummaryDto(series),
      Promise.all(episodes.map((ep) => this.toEpisodeDto(ep))),
    ]);

    return {
      ...summary,
      episodes: episodeDtos,
    };
  }

  public async getMovieDetail(slug: string): Promise<MovieDto> {
    const movie = await this.repository.getPublishedMovieBySlug(slug);
    if (!movie) {
      throw new NotFoundError(`Movie '${slug}' was not found.`);
    }
    return this.toMovieDto(movie);
  }

  public async issueMediaTicket(
    request: MediaTicketRequest,
    clientKey: string,
  ): Promise<MediaTicketDto> {
    let videoKey: string;
    let subtitleKey: string | null;
    let sizeBytes: number;
    let durationSeconds: number;

    if (request.targetKind === 'episode') {
      const episode = await this.repository.getEpisodeById(request.targetId);
      if (!episode) {
        throw new NotFoundError('Requested episode does not exist.');
      }
      const parentSeries = await this.repository.getSeriesById(episode.seriesId);
      if (!parentSeries || parentSeries.status !== 'published') {
        throw new NotFoundError('Requested series is not available.');
      }
      videoKey = episode.videoKey;
      subtitleKey = episode.subtitleKey;
      sizeBytes = episode.sizeBytes;
      durationSeconds = episode.durationSeconds;
    } else {
      const movie = await this.repository.getMovieById(request.targetId);
      if (!movie || movie.status !== 'published') {
        throw new NotFoundError('Requested movie does not exist.');
      }
      videoKey = movie.videoKey;
      subtitleKey = movie.subtitleKey;
      sizeBytes = movie.sizeBytes;
      durationSeconds = movie.durationSeconds;
    }

    const quota = await this.rateLimiter.consumeTicket(clientKey, this.options.dailyTicketLimit);
    if (!quota.allowed) {
      throw new RateLimitError(
        'Daily playback and download quota reached for this connection. Please try again tomorrow.',
        quota.resetAtUtc,
      );
    }

    const ttl = this.options.presignedTtlSeconds;
    const [videoUrl, subtitleUrl] = await Promise.all([
      this.mediaSigner.signReadUrl(videoKey, ttl),
      subtitleKey ? this.mediaSigner.signReadUrl(subtitleKey, ttl) : Promise.resolve(null),
    ]);

    return {
      targetKind: request.targetKind,
      targetId: request.targetId,
      videoUrl,
      subtitleUrl,
      expiresAtUtc: new Date(Date.now() + ttl * 1000).toISOString(),
      sizeBytes,
      durationSeconds,
      remainingDailyTickets: quota.remaining,
    };
  }

  private async toSeriesSummaryDto(series: SeriesRecord): Promise<SeriesSummaryDto> {
    const posterUrl = await this.mediaSigner.signReadUrl(
      series.posterKey,
      this.options.presignedTtlSeconds,
    );
    return {
      id: series.id,
      slug: series.slug,
      title: series.title,
      synopsis: series.synopsis,
      genres: series.genres,
      releaseYear: series.releaseYear,
      posterUrl,
      totalEpisodes: series.totalEpisodes,
      isComplete: true,
      featured: series.featured,
      licenseType: series.licenseType,
      licenseUrl: series.licenseUrl,
      creatorCredit: series.creatorCredit,
      sourceUrl: series.sourceUrl,
    };
  }

  private async toEpisodeDto(episode: EpisodeRecord): Promise<EpisodeDto> {
    const thumbnailUrl = await this.mediaSigner.signReadUrl(
      episode.thumbnailKey,
      this.options.presignedTtlSeconds,
    );
    return {
      id: episode.id,
      seriesId: episode.seriesId,
      episodeNumber: episode.episodeNumber,
      title: episode.title,
      synopsis: episode.synopsis,
      durationSeconds: episode.durationSeconds,
      thumbnailUrl,
      hasSubtitles: Boolean(episode.subtitleKey),
      width: episode.width,
      height: episode.height,
      sizeBytes: episode.sizeBytes,
    };
  }

  private async toMovieDto(movie: MovieRecord): Promise<MovieDto> {
    const [posterUrl, backdropUrl] = await Promise.all([
      this.mediaSigner.signReadUrl(movie.posterKey, this.options.presignedTtlSeconds),
      this.mediaSigner.signReadUrl(movie.backdropKey, this.options.presignedTtlSeconds),
    ]);
    return {
      id: movie.id,
      slug: movie.slug,
      title: movie.title,
      synopsis: movie.synopsis,
      genres: movie.genres,
      releaseYear: movie.releaseYear,
      durationSeconds: movie.durationSeconds,
      posterUrl,
      backdropUrl,
      hasSubtitles: Boolean(movie.subtitleKey),
      width: movie.width,
      height: movie.height,
      sizeBytes: movie.sizeBytes,
      featured: movie.featured,
      licenseType: movie.licenseType,
      licenseUrl: movie.licenseUrl,
      creatorCredit: movie.creatorCredit,
      sourceUrl: movie.sourceUrl,
    };
  }
}
