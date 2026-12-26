import { mkdirSync, readFileSync, rmSync } from 'node:fs';
import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';
import { buildStorageUploaderFromEnv } from './cli.ts';
import {
  type CuratorManifest,
  type IAdminCatalogSink,
  runManifestIngestion,
} from './ingestManifest.ts';

const currentDir = path.dirname(fileURLToPath(import.meta.url));
const curatorRoot = path.resolve(currentDir, '..');
const repoRoot = path.resolve(curatorRoot, '..', '..');
const apiRoot = path.join(repoRoot, 'api');

async function isApiHealthy(apiBaseUrl: string): Promise<boolean> {
  try {
    const res = await fetch(`${apiBaseUrl.replace(/\/+$/, '')}/v1/health`);
    return res.ok;
  } catch {
    return false;
  }
}

class LocalSqliteAdminSink implements IAdminCatalogSink {
  private readonly db: DatabaseSync;

  constructor(sqlitePath: string, schemaSql: string) {
    this.db = new DatabaseSync(sqlitePath);
    this.db.exec('PRAGMA foreign_keys = ON;');
    this.db.exec(schemaSql);
  }

  public close(): void {
    this.db.close();
  }

  public async purgeCatalog(): Promise<void> {
    this.db.exec('DELETE FROM episodes; DELETE FROM series; DELETE FROM movies;');
  }

  public async upsertSeries(p: Record<string, unknown>): Promise<void> {
    const existing = this.db
      .prepare('SELECT id FROM series WHERE slug = ?')
      .get(String(p.slug)) as { id: string } | undefined;
    const id = existing?.id ?? `ser_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const now = new Date().toISOString();

    this.db
      .prepare(
        `INSERT INTO series (
          id, slug, title, synopsis, genres_json, release_year, poster_key,
          total_episodes, status, license_type, license_url, creator_credit,
          source_url, featured, created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'draft', ?, ?, ?, ?, ?, ?, ?)
        ON CONFLICT(slug) DO UPDATE SET
          title = excluded.title,
          synopsis = excluded.synopsis,
          genres_json = excluded.genres_json,
          release_year = excluded.release_year,
          poster_key = excluded.poster_key,
          total_episodes = excluded.total_episodes,
          status = 'draft',
          license_type = excluded.license_type,
          license_url = excluded.license_url,
          creator_credit = excluded.creator_credit,
          source_url = excluded.source_url,
          featured = excluded.featured,
          updated_at = excluded.updated_at`,
      )
      .run(
        id,
        String(p.slug),
        String(p.title),
        String(p.synopsis),
        JSON.stringify(p.genres ?? []),
        Number(p.releaseYear),
        String(p.posterKey),
        Number(p.totalEpisodes),
        String(p.licenseType),
        String(p.licenseUrl),
        String(p.creatorCredit),
        String(p.sourceUrl ?? ''),
        p.featured ? 1 : 0,
        now,
        now,
      );
  }

  public async upsertEpisode(
    seriesSlug: string,
    p: Record<string, unknown>,
  ): Promise<void> {
    const series = this.db
      .prepare('SELECT id, total_episodes FROM series WHERE slug = ?')
      .get(seriesSlug) as { id: string; total_episodes: number } | undefined;
    if (!series) {
      throw new Error(`Series '${seriesSlug}' not found.`);
    }
    const epNum = Number(p.episodeNumber);
    const existing = this.db
      .prepare('SELECT id FROM episodes WHERE series_id = ? AND episode_number = ?')
      .get(series.id, epNum) as { id: string } | undefined;
    const id = existing?.id ?? `ep_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const now = new Date().toISOString();

    this.db
      .prepare(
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
      )
      .run(
        id,
        series.id,
        epNum,
        String(p.title),
        String(p.synopsis ?? ''),
        Number(p.durationSeconds),
        String(p.videoKey),
        String(p.thumbnailKey),
        p.subtitleKey ? String(p.subtitleKey) : null,
        Number(p.width),
        Number(p.height),
        Number(p.sizeBytes),
        now,
      );
  }

  public async publishSeries(seriesSlug: string): Promise<void> {
    const series = this.db
      .prepare('SELECT id, total_episodes FROM series WHERE slug = ?')
      .get(seriesSlug) as { id: string; total_episodes: number } | undefined;
    if (!series) {
      throw new Error(`Series '${seriesSlug}' not found.`);
    }
    const rows = this.db
      .prepare('SELECT episode_number FROM episodes WHERE series_id = ? ORDER BY episode_number ASC')
      .all(series.id) as Array<{ episode_number: number }>;
    if (rows.length !== Number(series.total_episodes)) {
      throw new Error(
        `Complete Series violation on '${seriesSlug}': expected ${series.total_episodes}, got ${rows.length}.`,
      );
    }
    this.db
      .prepare("UPDATE series SET status = 'published', updated_at = ? WHERE id = ?")
      .run(new Date().toISOString(), series.id);
  }

  public async upsertMovie(p: Record<string, unknown>): Promise<void> {
    const existing = this.db
      .prepare('SELECT id FROM movies WHERE slug = ?')
      .get(String(p.slug)) as { id: string } | undefined;
    const id = existing?.id ?? `mov_${crypto.randomUUID().replace(/-/g, '').slice(0, 16)}`;
    const now = new Date().toISOString();

    this.db
      .prepare(
        `INSERT INTO movies (
          id, slug, title, synopsis, genres_json, release_year, duration_seconds,
          poster_key, backdrop_key, video_key, subtitle_key, width, height, size_bytes,
          status, license_type, license_url, creator_credit, source_url, featured,
          created_at, updated_at
        ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, 'published', ?, ?, ?, ?, ?, ?, ?)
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
          status = 'published',
          license_type = excluded.license_type,
          license_url = excluded.license_url,
          creator_credit = excluded.creator_credit,
          source_url = excluded.source_url,
          featured = excluded.featured,
          updated_at = excluded.updated_at`,
      )
      .run(
        id,
        String(p.slug),
        String(p.title),
        String(p.synopsis),
        JSON.stringify(p.genres ?? []),
        Number(p.releaseYear),
        Number(p.durationSeconds),
        String(p.posterKey),
        String(p.backdropKey),
        String(p.videoKey),
        p.subtitleKey ? String(p.subtitleKey) : null,
        Number(p.width),
        Number(p.height),
        Number(p.sizeBytes),
        String(p.licenseType),
        String(p.licenseUrl),
        String(p.creatorCredit),
        String(p.sourceUrl ?? ''),
        p.featured ? 1 : 0,
        now,
        now,
      );
  }
}

async function main(): Promise<void> {
  const apiBaseUrl = process.env.API_BASE_URL ?? 'http://127.0.0.1:8787';
  const curatorAdminToken =
    process.env.CURATOR_ADMIN_TOKEN ?? 'dev-curator-token-change-in-prod';
  const purgeExisting = (process.env.PURGE_EXISTING ?? 'true').toLowerCase() !== 'false';
  const storageMode = (process.env.STORAGE_MODE ?? 'local').toLowerCase();
  const manifestPath = path.join(curatorRoot, 'manifests', 'open-license-seed.json');

  const rawJson = await readFile(manifestPath, 'utf-8');
  const manifest = JSON.parse(rawJson) as CuratorManifest;
  const uploader = buildStorageUploaderFromEnv();

  if (purgeExisting && storageMode === 'local') {
    const localMediaRoot = process.env.LOCAL_MEDIA_DIR ?? path.join(apiRoot, '.local-media');
    rmSync(path.join(localMediaRoot, 'series'), { recursive: true, force: true });
    rmSync(path.join(localMediaRoot, 'movies'), { recursive: true, force: true });
    mkdirSync(localMediaRoot, { recursive: true });
  }

  const isLocalHost = /^http:\/\/(127\.0\.0\.1|localhost):8787/i.test(apiBaseUrl);
  const remoteOrRunning = await isApiHealthy(apiBaseUrl);
  let directSink: LocalSqliteAdminSink | null = null;

  if (isLocalHost || !remoteOrRunning) {
    const localDataDir = path.join(apiRoot, '.local-data');
    mkdirSync(localDataDir, { recursive: true });
    const sqlitePath = path.join(localDataDir, 'aiflix.sqlite');
    const schemaSql = readFileSync(
      path.join(apiRoot, 'migrations', '0001_initial_catalog.sql'),
      'utf-8',
    );
    console.log(`[Seed] Writing catalog directly to local SQLite (${sqlitePath})...`);
    directSink = new LocalSqliteAdminSink(sqlitePath, schemaSql);
  }

  try {
    await runManifestIngestion(manifest, {
      cacheDir: path.join(curatorRoot, '.cache'),
      workDir: path.join(curatorRoot, '.work'),
      uploader,
      apiBaseUrl,
      curatorAdminToken,
      customSink: directSink ?? undefined,
      purgeExisting,
    });
    console.log('\n[Seed] Story-driven AI Drama Series & Movies seeded successfully!');
  } finally {
    directSink?.close();
  }
}

main().catch((err) => {
  console.error('[Seed] Fatal error:', err instanceof Error ? err.message : err);
  process.exit(1);
});
