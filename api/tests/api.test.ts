import { mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';
import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { createApp } from '../src/app.js';
import { NodeSqliteExecutor } from '../src/repositories/NodeSqliteExecutor.js';
import { SqlCatalogRepository } from '../src/repositories/SqlCatalogRepository.js';
import { SqlRateLimiter } from '../src/repositories/SqlRateLimiter.js';
import { createDevMediaRoutes } from '../src/routes/devMediaRoutes.js';
import { BackblazeB2MediaSigner } from '../src/services/BackblazeB2MediaSigner.js';
import { CatalogService } from '../src/services/CatalogService.js';
import { CuratorService } from '../src/services/CuratorService.js';
import { LocalDevMediaSigner } from '../src/services/LocalDevMediaSigner.js';

const currentDir = path.dirname(fileURLToPath(import.meta.url));
const migrationSql = readFileSync(
  path.resolve(currentDir, '..', 'migrations', '0001_initial_catalog.sql'),
  'utf-8',
);

describe('AIFlix Hono Catalog & Media Signing API', () => {
  let tempDir: string;
  let db: DatabaseSync;
  const adminToken = 'test-secret-curator-token-123';
  const localSecret = 'test-hmac-secret-456';

  beforeEach(() => {
    tempDir = mkdtempSync(path.join(tmpdir(), 'aiflix-api-test-'));
    db = new DatabaseSync(':memory:');
  });

  afterEach(() => {
    db.close();
    rmSync(tempDir, { recursive: true, force: true });
  });

  function buildTestApp(dailyTicketLimit = 5) {
    const sql = new NodeSqliteExecutor(db);
    sql.execSchema(migrationSql);
    const repository = new SqlCatalogRepository(sql);
    const rateLimiter = new SqlRateLimiter(sql);
    const curatorService = new CuratorService(repository);

    return createApp({
      resolveCatalogService: (originHint) =>
        new CatalogService(
          repository,
          new LocalDevMediaSigner(originHint, localSecret),
          rateLimiter,
          { presignedTtlSeconds: 7200, dailyTicketLimit },
        ),
      curatorService,
      getCuratorAdminToken: () => adminToken,
      extraV1Routes: [
        { prefix: 'dev-media', router: createDevMediaRoutes(tempDir, localSecret) },
      ],
    });
  }

  it('rejects unauthenticated or invalid Curator admin requests and applies security headers', async () => {
    const app = buildTestApp();

    const noAuth = await app.request('http://localhost:8787/v1/admin/movies', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({}),
    });

    expect(noAuth.status).toBe(401);
    expect(noAuth.headers.get('X-Content-Type-Options')).toBe('nosniff');
    expect(noAuth.headers.get('X-Frame-Options')).toBe('DENY');

    const badAuth = await app.request('http://localhost:8787/v1/admin/movies', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: 'Bearer wrong-token',
      },
      body: JSON.stringify({}),
    });
    expect(badAuth.status).toBe(401);
  });

  it('enforces the Complete Series invariant before making a Series visible to Viewers', async () => {
    const app = buildTestApp();
    const authHeaders = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${adminToken}`,
    };

    const createSeriesRes = await app.request('http://10.0.2.2:8787/v1/admin/series', {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        slug: 'neon-orbit',
        title: 'Neon Orbit',
        synopsis: 'An AI orbital mystery in three chapters.',
        genres: ['Sci-Fi', 'Thriller'],
        releaseYear: 2026,
        posterKey: 'series/neon-orbit/poster.jpg',
        totalEpisodes: 2,
        featured: true,
        licenseType: 'CC-BY 4.0',
        licenseUrl: 'https://creativecommons.org/licenses/by/4.0/',
        creatorCredit: 'Studio Synth',
        sourceUrl: 'https://archive.org/details/neon-orbit',
      }),
    });
    expect(createSeriesRes.status).toBe(201);

    // Upload only Episode 1 of 2
    const ep1Res = await app.request('http://10.0.2.2:8787/v1/admin/series/neon-orbit/episodes', {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        episodeNumber: 1,
        title: 'Episode 1: Signal',
        synopsis: 'First transmission.',
        durationSeconds: 65,
        videoKey: 'series/neon-orbit/ep-01.mp4',
        thumbnailKey: 'series/neon-orbit/ep-01.jpg',
        subtitleKey: 'series/neon-orbit/ep-01.vtt',
        width: 1080,
        height: 1920,
        sizeBytes: 12_500_000,
      }),
    });
    expect(ep1Res.status).toBe(201);

    // Draft series must NOT appear in Viewer feed or catalog yet
    const emptyFeed = (await (await app.request('http://10.0.2.2:8787/v1/feed')).json()) as {
      items: unknown[];
    };
    expect(emptyFeed.items).toHaveLength(0);

    // Publishing while Episode 2 is missing must fail with 409 INCOMPLETE_SERIES
    const prematurePublish = await app.request(
      'http://10.0.2.2:8787/v1/admin/series/neon-orbit/publish',
      { method: 'POST', headers: authHeaders },
    );
    expect(prematurePublish.status).toBe(409);
    const errBody = (await prematurePublish.json()) as { error: { code: string } };
    expect(errBody.error.code).toBe('INCOMPLETE_SERIES');

    // Add Episode 2 and publish
    const ep2Res = await app.request('http://10.0.2.2:8787/v1/admin/series/neon-orbit/episodes', {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        episodeNumber: 2,
        title: 'Episode 2: Horizon Finale',
        durationSeconds: 78,
        videoKey: 'series/neon-orbit/ep-02.mp4',
        thumbnailKey: 'series/neon-orbit/ep-02.jpg',
        width: 1080,
        height: 1920,
        sizeBytes: 14_200_000,
      }),
    });
    expect(ep2Res.status).toBe(201);

    const publishRes = await app.request(
      'http://10.0.2.2:8787/v1/admin/series/neon-orbit/publish',
      { method: 'POST', headers: authHeaders },
    );
    expect(publishRes.status).toBe(200);

    // Feed must now expose Neon Orbit with 10.0.2.2-origin signed URLs!
    const feedRes = await app.request('http://10.0.2.2:8787/v1/feed', {
      headers: { Host: '10.0.2.2:8787' },
    });
    const feedBody = (await feedRes.json()) as {
      items: Array<{
        series: { isComplete: boolean; posterUrl: string };
        premiereEpisode: { episodeNumber: number };
      }>;
    };
    expect(feedBody.items).toHaveLength(1);
    expect(feedBody.items[0]?.series.isComplete).toBe(true);
    expect(feedBody.items[0]?.series.posterUrl).toContain('http://10.0.2.2:8787/v1/dev-media/');
    expect(feedBody.items[0]?.premiereEpisode.episodeNumber).toBe(1);
  });

  it('streams HTTP 206 Range bytes for signed media tickets and enforces daily rate limits', async () => {
    const app = buildTestApp(2);
    const authHeaders = {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${adminToken}`,
    };

    const sampleBytes = Buffer.from('0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ');
    writeFileSync(path.join(tempDir, 'movie.mp4'), sampleBytes);
    writeFileSync(path.join(tempDir, 'movie.vtt'), 'WEBVTT\n\n00:00.000 --> 00:05.000\nHello AI\n');
    writeFileSync(path.join(tempDir, 'poster.jpg'), 'jpg');

    const createMovie = await app.request('http://localhost:8787/v1/admin/movies', {
      method: 'POST',
      headers: authHeaders,
      body: JSON.stringify({
        slug: 'synthetic-dawn',
        title: 'Synthetic Dawn',
        synopsis: 'A widescreen AI short film.',
        genres: ['Sci-Fi'],
        releaseYear: 2026,
        durationSeconds: 420,
        posterKey: 'poster.jpg',
        backdropKey: 'poster.jpg',
        videoKey: 'movie.mp4',
        subtitleKey: 'movie.vtt',
        width: 1920,
        height: 1080,
        sizeBytes: sampleBytes.length,
        featured: true,
        licenseType: 'CC0 1.0',
        licenseUrl: 'https://creativecommons.org/publicdomain/zero/1.0/',
        creatorCredit: 'Open AI Cinema',
        sourceUrl: 'https://archive.org/details/synthetic-dawn',
      }),
    });
    expect(createMovie.status).toBe(201);
    const { movie } = (await createMovie.json()) as { movie: { id: string } };

    // Issue ticket #1
    const ticketRes1 = await app.request('http://localhost:8787/v1/media/ticket', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Device-Id': 'device_test_12345' },
      body: JSON.stringify({ targetKind: 'movie', targetId: movie.id, intent: 'download' }),
    });
    expect(ticketRes1.status).toBe(200);
    const ticket1 = (await ticketRes1.json()) as {
      remainingDailyTickets: number;
      subtitleUrl: string;
      videoUrl: string;
    };
    expect(ticket1.remainingDailyTickets).toBe(1);
    expect(ticket1.subtitleUrl).toContain('/v1/dev-media/movie.vtt');

    // Fetch partial bytes (HTTP Range request for scrubbing / resumable offline download)
    const rangeRes = await app.request(ticket1.videoUrl, {
      headers: { Range: 'bytes=10-15' },
    });
    expect(rangeRes.status).toBe(206);
    expect(rangeRes.headers.get('Content-Range')).toBe(`bytes 10-15/${sampleBytes.length}`);
    const tail = await app.request(ticket1.videoUrl, { headers: { Range: 'bytes=-5' } });
    expect(tail.status).toBe(206);
    expect(Buffer.from(await tail.arrayBuffer())).toEqual(sampleBytes.subarray(-5));
    for (const range of ['bytes=-0', 'bytes=-', 'bytes=1.5-4']) {
      const invalid = await app.request(ticket1.videoUrl, { headers: { Range: range } });
      expect(invalid.status).toBe(416);
    }
    expect(await rangeRes.text()).toBe('ABCDEF');

    // Issue ticket #2 (reaches daily limit of 2)
    const ticketRes2 = await app.request('http://localhost:8787/v1/media/ticket', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Device-Id': 'device_test_12345' },
      body: JSON.stringify({ targetKind: 'movie', targetId: movie.id, intent: 'stream' }),
    });
    expect(ticketRes2.status).toBe(200);

    // Ticket #3 must be rate-limited (429)
    const ticketRes3 = await app.request('http://localhost:8787/v1/media/ticket', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json', 'X-Device-Id': 'device_test_12345' },
      body: JSON.stringify({ targetKind: 'movie', targetId: movie.id, intent: 'stream' }),
    });
    expect(ticketRes3.status).toBe(429);
  });

  it('generates valid AWS SigV4 presigned URLs for private Backblaze B2 buckets', async () => {
    const signer = new BackblazeB2MediaSigner({
      endpoint: 'https://s3.us-west-004.backblazeb2.com',
      region: 'us-west-004',
      bucket: 'aiflix-private',
      keyId: '004keyid123',
      applicationKey: 'secretappkey456',
    });

    const url = await signer.signReadUrl('series/neon-orbit/ep-01.mp4', 7200);
    const parsed = new URL(url);

    expect(parsed.origin).toBe('https://s3.us-west-004.backblazeb2.com');
    expect(parsed.pathname).toBe('/aiflix-private/series/neon-orbit/ep-01.mp4');
    expect(parsed.searchParams.get('X-Amz-Algorithm')).toBe('AWS4-HMAC-SHA256');
    expect(parsed.searchParams.get('X-Amz-Expires')).toBe('7200');
    expect(parsed.searchParams.get('X-Amz-Signature')).toMatch(/^[0-9a-f]{64}$/);

    await expect(signer.signReadUrl('../secret.txt', 7200)).rejects.toThrow();
  });
});
