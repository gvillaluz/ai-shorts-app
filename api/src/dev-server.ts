import { mkdirSync, readFileSync } from 'node:fs';
import path from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';
import { serve } from '@hono/node-server';
import { createApp } from './app.js';
import type { MediaSigner } from './domain/models.js';
import { NodeSqliteExecutor } from './repositories/NodeSqliteExecutor.js';
import { SqlCatalogRepository } from './repositories/SqlCatalogRepository.js';
import { SqlRateLimiter } from './repositories/SqlRateLimiter.js';
import { createDevMediaRoutes } from './routes/devMediaRoutes.js';
import { BackblazeB2MediaSigner } from './services/BackblazeB2MediaSigner.js';
import { CatalogService } from './services/CatalogService.js';
import { CuratorService } from './services/CuratorService.js';
import { LocalDevMediaSigner } from './services/LocalDevMediaSigner.js';

const currentDir = path.dirname(fileURLToPath(import.meta.url));
const apiRoot = path.resolve(currentDir, '..');

const port = Number(process.env.PORT ?? '8787') || 8787;
const storageMode = (process.env.STORAGE_MODE ?? 'local').toLowerCase();
const adminToken = process.env.CURATOR_ADMIN_TOKEN ?? 'dev-curator-token-change-in-prod';
const signingSecret = process.env.LOCAL_SIGNING_SECRET ?? 'aiflix-local-dev-hmac-secret';
const dailyTicketLimit = Number(process.env.DAILY_TICKET_LIMIT ?? '500') || 500;
const presignedTtlSeconds = Number(process.env.PRESIGNED_TTL_SECONDS ?? '7200') || 7200;

const localDataDir = path.resolve(apiRoot, '.local-data');
const localMediaDir = path.resolve(process.env.LOCAL_MEDIA_DIR ?? path.join(apiRoot, '.local-media'));
mkdirSync(localDataDir, { recursive: true });
mkdirSync(localMediaDir, { recursive: true });

const sqlitePath = process.env.SQLITE_PATH ?? path.join(localDataDir, 'aiflix.sqlite');
const migrationSql = readFileSync(
  path.join(apiRoot, 'migrations', '0001_initial_catalog.sql'),
  'utf-8',
);

const rawDb = new DatabaseSync(sqlitePath);
const sqlExecutor = new NodeSqliteExecutor(rawDb);
sqlExecutor.execSchema(migrationSql);

const repository = new SqlCatalogRepository(sqlExecutor);
const rateLimiter = new SqlRateLimiter(sqlExecutor);
const curatorService = new CuratorService(repository);

function createSignerForOrigin(originHint: string): MediaSigner {
  if (storageMode === 'b2') {
    return new BackblazeB2MediaSigner({
      endpoint: process.env.B2_ENDPOINT ?? 'https://s3.us-west-004.backblazeb2.com',
      region: process.env.B2_REGION ?? 'us-west-004',
      bucket: process.env.B2_BUCKET ?? 'aiflix-private-media',
      keyId: process.env.B2_KEY_ID ?? '',
      applicationKey: process.env.B2_APPLICATION_KEY ?? '',
    });
  }
  const baseOrigin = process.env.PUBLIC_BASE_URL ?? originHint;
  return new LocalDevMediaSigner(baseOrigin, signingSecret);
}

const app = createApp({
  resolveCatalogService: (originHint) =>
    new CatalogService(repository, createSignerForOrigin(originHint), rateLimiter, {
      presignedTtlSeconds,
      dailyTicketLimit,
    }),
  curatorService,
  getCuratorAdminToken: () => adminToken,
  extraV1Routes:
    storageMode === 'local'
      ? [{ prefix: 'dev-media', router: createDevMediaRoutes(localMediaDir, signingSecret) }]
      : [],
});

serve({ fetch: app.fetch, port, hostname: '0.0.0.0' }, (info) => {
  console.log(`[AIFlix API] Listening on http://0.0.0.0:${info.port} (storage=${storageMode})`);
  console.log(`[AIFlix API] Android Emulator URL: http://10.0.2.2:${info.port}`);
});
