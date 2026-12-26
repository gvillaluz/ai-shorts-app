import type {
  CatalogQueryFilter,
  EpisodeRecord,
  MovieRecord,
  PublishStatus,
  SeriesRecord,
  SqlExecutor,
  SqlParam,
  UpsertEpisodeInput,
  UpsertMovieInput,
  UpsertSeriesInput,
} from '../domain/models.js';

interface SeriesRow {
  id: string;
  slug: string;
  title: string;
  synopsis: string;
  genres_json: string;
  release_year: number;
  poster_key: string;
  total_episodes: number;
  status: PublishStatus;
  license_type: string;
  license_url: string;
  creator_credit: string;
  source_url: string;
  featured: number;
  created_at: string;
  updated_at: string;
}

interface EpisodeRow {
  id: string;
  series_id: string;
  episode_number: number;
  title: string;
  synopsis: string;
  duration_seconds: number;
  video_key: string;
  thumbnail_key: string;
  subtitle_key: string | null;
  width: number;
  height: number;
  size_bytes: number;
  created_at: string;
}

interface MovieRow {
  id: string;
  slug: string;
  title: string;
  synopsis: string;
  genres_json: string;
  release_year: number;
  duration_seconds: number;
  poster_key: string;
  backdrop_key: string;
  video_key: string;
  subtitle_key: string | null;
  width: number;
  height: number;
  size_bytes: number;
  status: PublishStatus;
  license_type: string;
  license_url: string;
  creator_credit: string;
  source_url: string;
  featured: number;
  created_at: string;
  updated_at: string;
}

function parseGenres(raw: string): string[] {
  try {
    const parsed = JSON.parse(raw);
    return Array.isArray(parsed) ? parsed.filter((item): item is string => typeof item === 'string') : [];
  } catch {
    return [];
  }
}

function mapSeriesRow(row: SeriesRow): SeriesRecord {
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    synopsis: row.synopsis,
    genres: parseGenres(row.genres_json),
    releaseYear: Number(row.release_year),
    posterKey: row.poster_key,
    totalEpisodes: Number(row.total_episodes),
    status: row.status,
    licenseType: row.license_type,
    licenseUrl: row.license_url,
    creatorCredit: row.creator_credit,
    sourceUrl: row.source_url,
    featured: Number(row.featured) === 1,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function mapEpisodeRow(row: EpisodeRow): EpisodeRecord {
  return {
    id: row.id,
    seriesId: row.series_id,
    episodeNumber: Number(row.episode_number),
    title: row.title,
    synopsis: row.synopsis,
    durationSeconds: Number(row.duration_seconds),
    videoKey: row.video_key,
    thumbnailKey: row.thumbnail_key,
    subtitleKey: row.subtitle_key ?? null,
    width: Number(row.width),
    height: Number(row.height),
    sizeBytes: Number(row.size_bytes),
    createdAt: row.created_at,
  };
}

function mapMovieRow(row: MovieRow): MovieRecord {
  return {
    id: row.id,
    slug: row.slug,
    title: row.title,
    synopsis: row.synopsis,
    genres: parseGenres(row.genres_json),
    releaseYear: Number(row.release_year),
    durationSeconds: Number(row.duration_seconds),
    posterKey: row.poster_key,
    backdropKey: row.backdrop_key,
    videoKey: row.video_key,
    subtitleKey: row.subtitle_key ?? null,
    width: Number(row.width),
    height: Number(row.height),
    sizeBytes: Number(row.size_bytes),
    status: row.status,
    licenseType: row.license_type,
    licenseUrl: row.license_url,
    creatorCredit: row.creator_credit,
    sourceUrl: row.source_url,
    featured: Number(row.featured) === 1,
    createdAt: row.created_at,
    updatedAt: row.updated_at,
  };
}

function matchesFilter(
  item: { title: string; synopsis: string; genres: string[] },
  filter?: CatalogQueryFilter,
): boolean {
  if (!filter) {
    return true;
  }
  if (filter.genre) {
    const wanted = filter.genre.trim().toLowerCase();
    if (wanted && !item.genres.some((g) => g.toLowerCase() === wanted)) {
      return false;
    }
  }
  if (filter.query) {
    const needle = filter.query.trim().toLowerCase();
    if (
      needle &&
      !item.title.toLowerCase().includes(needle) &&
      !item.synopsis.toLowerCase().includes(needle) &&
      !item.genres.some((g) => g.toLowerCase().includes(needle))
    ) {
      return false;
    }
  }
  return true;
}

export class SqlCatalogRepository {
  constructor(private readonly sql: SqlExecutor) {}

  public async listPublishedSeries(filter?: CatalogQueryFilter): Promise<SeriesRecord[]> {
    const rows = await this.sql.queryAll<SeriesRow>(
      `SELECT * FROM series WHERE status = 'published' ORDER BY featured DESC, created_at DESC`,
    );
    return rows.map(mapSeriesRow).filter((item) => matchesFilter(item, filter));
  }

  public async getPublishedSeriesBySlug(slug: string): Promise<SeriesRecord | null> {
    const row = await this.sql.queryFirst<SeriesRow>(
      `SELECT * FROM series WHERE slug = ? AND status = 'published'`,
      [slug],
    );
    return row ? mapSeriesRow(row) : null;
  }

  public async getSeriesById(seriesId: string): Promise<SeriesRecord | null> {
    const row = await this.sql.queryFirst<SeriesRow>(`SELECT * FROM series WHERE id = ?`, [seriesId]);
    return row ? mapSeriesRow(row) : null;
  }

  public async getSeriesBySlugAnyStatus(slug: string): Promise<SeriesRecord | null> {
    const row = await this.sql.queryFirst<SeriesRow>(`SELECT * FROM series WHERE slug = ?`, [slug]);
    return row ? mapSeriesRow(row) : null;
  }

  public async listEpisodesForSeries(seriesId: string): Promise<EpisodeRecord[]> {
    const rows = await this.sql.queryAll<EpisodeRow>(
      `SELECT * FROM episodes WHERE series_id = ? ORDER BY episode_number ASC`,
      [seriesId],
    );
    return rows.map(mapEpisodeRow);
  }

  public async getEpisodeById(episodeId: string): Promise<EpisodeRecord | null> {
    const row = await this.sql.queryFirst<EpisodeRow>(`SELECT * FROM episodes WHERE id = ?`, [episodeId]);
    return row ? mapEpisodeRow(row) : null;
  }

  public async listPublishedMovies(filter?: CatalogQueryFilter): Promise<MovieRecord[]> {
    const rows = await this.sql.queryAll<MovieRow>(
      `SELECT * FROM movies WHERE status = 'published' ORDER BY featured DESC, created_at DESC`,
    );
    return rows.map(mapMovieRow).filter((item) => matchesFilter(item, filter));
  }

  public async getPublishedMovieBySlug(slug: string): Promise<MovieRecord | null> {
    const row = await this.sql.queryFirst<MovieRow>(
      `SELECT * FROM movies WHERE slug = ? AND status = 'published'`,
      [slug],
    );
    return row ? mapMovieRow(row) : null;
  }

  public async getMovieById(movieId: string): Promise<MovieRecord | null> {
    const row = await this.sql.queryFirst<MovieRow>(`SELECT * FROM movies WHERE id = ?`, [movieId]);
    return row ? mapMovieRow(row) : null;
  }

  public async upsertSeries(input: UpsertSeriesInput): Promise<SeriesRecord> {
    const existing = await this.getSeriesBySlugAnyStatus(input.slug);
    const id = existing?.id ?? `ser_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const now = new Date().toISOString();
    const nextStatus: PublishStatus =
      existing && existing.status === 'published' && existing.totalEpisodes === input.totalEpisodes
        ? 'published'
        : 'draft';

    const params: SqlParam[] = [
      id,
      input.slug,
      input.title,
      input.synopsis,
      JSON.stringify(input.genres),
      input.releaseYear,
      input.posterKey,
      input.totalEpisodes,
      nextStatus,
      input.licenseType,
      input.licenseUrl,
      input.creatorCredit,
      input.sourceUrl,
      input.featured ? 1 : 0,
      now,
      now,
    ];

    await this.sql.execute(
      `INSERT INTO series (
        id, slug, title, synopsis, genres_json, release_year, poster_key,
        total_episodes, status, license_type, license_url, creator_credit,
        source_url, featured, created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(slug) DO UPDATE SET
        title = excluded.title,
        synopsis = excluded.synopsis,
        genres_json = excluded.genres_json,
        release_year = excluded.release_year,
        poster_key = excluded.poster_key,
        total_episodes = excluded.total_episodes,
        status = excluded.status,
        license_type = excluded.license_type,
        license_url = excluded.license_url,
        creator_credit = excluded.creator_credit,
        source_url = excluded.source_url,
        featured = excluded.featured,
        updated_at = excluded.updated_at`,
      params,
    );

    const saved = await this.getSeriesBySlugAnyStatus(input.slug);
    if (!saved) {
      throw new Error('Failed to read back upserted series.');
    }
    return saved;
  }

  public async upsertEpisode(seriesId: string, input: UpsertEpisodeInput): Promise<EpisodeRecord> {
    const existing = await this.sql.queryFirst<EpisodeRow>(
      `SELECT * FROM episodes WHERE series_id = ? AND episode_number = ?`,
      [seriesId, input.episodeNumber],
    );
    const id = existing?.id ?? `ep_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const now = new Date().toISOString();

    await this.sql.execute(
      `INSERT INTO episodes (
        id, series_id, episode_number, title, synopsis, duration_seconds,
        video_key, thumbnail_key, subtitle_key, width, height, size_bytes, created_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(series_id, episode_number) DO UPDATE SET
        title = excluded.title,
        synopsis = excluded.synopsis,
        duration_seconds = excluded.duration_seconds,
        video_key = excluded.video_key,
        thumbnail_key = excluded.thumbnail_key,
        subtitle_key = excluded.subtitle_key,
        width = excluded.width,
        height = excluded.height,
        size_bytes = excluded.size_bytes`,
      [
        id,
        seriesId,
        input.episodeNumber,
        input.title,
        input.synopsis ?? '',
        input.durationSeconds,
        input.videoKey,
        input.thumbnailKey,
        input.subtitleKey ?? null,
        input.width,
        input.height,
        input.sizeBytes,
        now,
      ],
    );

    const saved = await this.sql.queryFirst<EpisodeRow>(
      `SELECT * FROM episodes WHERE series_id = ? AND episode_number = ?`,
      [seriesId, input.episodeNumber],
    );
    if (!saved) {
      throw new Error('Failed to read back upserted episode.');
    }
    return mapEpisodeRow(saved);
  }

  public async setSeriesStatus(seriesId: string, status: PublishStatus): Promise<void> {
    await this.sql.execute(`UPDATE series SET status = ?, updated_at = ? WHERE id = ?`, [
      status,
      new Date().toISOString(),
      seriesId,
    ]);
  }

  public async purgeAllCatalog(): Promise<void> {
    await this.sql.execute(`DELETE FROM episodes`);
    await this.sql.execute(`DELETE FROM series`);
    await this.sql.execute(`DELETE FROM movies`);
  }

  public async upsertMovie(input: UpsertMovieInput): Promise<MovieRecord> {
    const existing = await this.sql.queryFirst<MovieRow>(`SELECT * FROM movies WHERE slug = ?`, [
      input.slug,
    ]);
    const id = existing?.id ?? `mov_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const now = new Date().toISOString();
    const status: PublishStatus = input.status ?? 'published';

    await this.sql.execute(
      `INSERT INTO movies (
        id, slug, title, synopsis, genres_json, release_year, duration_seconds,
        poster_key, backdrop_key, video_key, subtitle_key, width, height, size_bytes,
        status, license_type, license_url, creator_credit, source_url, featured,
        created_at, updated_at
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
      ON CONFLICT(slug) DO UPDATE SET
        title = excluded.title,
        synopsis = excluded.synopsis,
        genres_json = excluded.genres_json,
        release_year = excluded.release_year,
        duration_seconds = excluded.duration_seconds,
        poster_key = excluded.poster_key,
        backdrop_key = excluded.backdrop_key,
        video_key = excluded.video_key,
        subtitle_key = excluded.subtitle_key,
        width = excluded.width,
        height = excluded.height,
        size_bytes = excluded.size_bytes,
        status = excluded.status,
        license_type = excluded.license_type,
        license_url = excluded.license_url,
        creator_credit = excluded.creator_credit,
        source_url = excluded.source_url,
        featured = excluded.featured,
        updated_at = excluded.updated_at`,
      [
        id,
        input.slug,
        input.title,
        input.synopsis,
        JSON.stringify(input.genres),
        input.releaseYear,
        input.durationSeconds,
        input.posterKey,
        input.backdropKey,
        input.videoKey,
        input.subtitleKey ?? null,
        input.width,
        input.height,
        input.sizeBytes,
        status,
        input.licenseType,
        input.licenseUrl,
        input.creatorCredit,
        input.sourceUrl,
        input.featured ? 1 : 0,
        now,
        now,
      ],
    );

    const saved = await this.sql.queryFirst<MovieRow>(`SELECT * FROM movies WHERE slug = ?`, [input.slug]);
    if (!saved) {
      throw new Error('Failed to read back upserted movie.');
    }
    return mapMovieRow(saved);
  }
}
