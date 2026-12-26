export type PublishStatus = 'draft' | 'published';

export type SqlParam = string | number | null;

export type SqlExecutor = {
  queryAll<TRow>(sql: string, params?: SqlParam[]): Promise<TRow[]>;
  queryFirst<TRow>(sql: string, params?: SqlParam[]): Promise<TRow | null>;
  execute(sql: string, params?: SqlParam[]): Promise<{ changes: number }>;
};

export type MediaSigner = {
  signReadUrl(objectKey: string, ttlSeconds: number): Promise<string>;
};

export type CatalogQueryFilter = {
  genre?: string;
  query?: string;
};

export interface AttributionInfo {
  licenseType: string;
  licenseUrl: string;
  creatorCredit: string;
  sourceUrl: string;
}

export interface SeriesRecord extends AttributionInfo {
  id: string;
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  posterKey: string;
  totalEpisodes: number;
  status: PublishStatus;
  featured: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface EpisodeRecord {
  id: string;
  seriesId: string;
  episodeNumber: number;
  title: string;
  synopsis: string;
  durationSeconds: number;
  videoKey: string;
  thumbnailKey: string;
  subtitleKey: string | null;
  width: number;
  height: number;
  sizeBytes: number;
  createdAt: string;
}

export interface MovieRecord extends AttributionInfo {
  id: string;
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  durationSeconds: number;
  posterKey: string;
  backdropKey: string;
  videoKey: string;
  subtitleKey: string | null;
  width: number;
  height: number;
  sizeBytes: number;
  status: PublishStatus;
  featured: boolean;
  createdAt: string;
  updatedAt: string;
}

export interface EpisodeDto {
  id: string;
  seriesId: string;
  episodeNumber: number;
  title: string;
  synopsis: string;
  durationSeconds: number;
  thumbnailUrl: string;
  hasSubtitles: boolean;
  width: number;
  height: number;
  sizeBytes: number;
}

export interface SeriesSummaryDto extends AttributionInfo {
  id: string;
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  posterUrl: string;
  totalEpisodes: number;
  isComplete: true;
  featured: boolean;
}

export interface SeriesDetailDto extends SeriesSummaryDto {
  episodes: EpisodeDto[];
}

export interface MovieDto extends AttributionInfo {
  id: string;
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  durationSeconds: number;
  posterUrl: string;
  backdropUrl: string;
  hasSubtitles: boolean;
  width: number;
  height: number;
  sizeBytes: number;
  featured: boolean;
}

export interface FeedItemDto {
  series: SeriesSummaryDto;
  premiereEpisode: EpisodeDto;
}

export interface CatalogResponseDto {
  genres: string[];
  featuredSeries: SeriesSummaryDto[];
  featuredMovies: MovieDto[];
  series: SeriesSummaryDto[];
  movies: MovieDto[];
}

export type MediaTargetKind = 'episode' | 'movie';
export type TicketIntent = 'stream' | 'download';

export interface MediaTicketRequest {
  targetKind: MediaTargetKind;
  targetId: string;
  intent: TicketIntent;
}

export interface MediaTicketDto {
  targetKind: MediaTargetKind;
  targetId: string;
  videoUrl: string;
  subtitleUrl: string | null;
  expiresAtUtc: string;
  sizeBytes: number;
  durationSeconds: number;
  remainingDailyTickets: number;
}

export interface UpsertSeriesInput extends AttributionInfo {
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  posterKey: string;
  totalEpisodes: number;
  featured?: boolean;
}

export interface UpsertEpisodeInput {
  episodeNumber: number;
  title: string;
  synopsis?: string;
  durationSeconds: number;
  videoKey: string;
  thumbnailKey: string;
  subtitleKey?: string | null;
  width: number;
  height: number;
  sizeBytes: number;
}

export interface UpsertMovieInput extends AttributionInfo {
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  durationSeconds: number;
  posterKey: string;
  backdropKey: string;
  videoKey: string;
  subtitleKey?: string | null;
  width: number;
  height: number;
  sizeBytes: number;
  status?: PublishStatus;
  featured?: boolean;
}
