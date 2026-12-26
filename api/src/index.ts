import { createApp } from './app.js';
import { D1SqlExecutor } from './repositories/D1SqlExecutor.js';
import { SqlCatalogRepository } from './repositories/SqlCatalogRepository.js';
import { SqlRateLimiter } from './repositories/SqlRateLimiter.js';
import { BackblazeB2MediaSigner } from './services/BackblazeB2MediaSigner.js';
import { CatalogService } from './services/CatalogService.js';
import { CuratorService } from './services/CuratorService.js';

export interface WorkerEnv {
  DB: D1Database;
  B2_ENDPOINT: string;
  B2_REGION: string;
  B2_BUCKET: string;
  B2_KEY_ID: string;
  B2_APPLICATION_KEY: string;
  CURATOR_ADMIN_TOKEN: string;
  DAILY_TICKET_LIMIT?: string;
  PRESIGNED_TTL_SECONDS?: string;
}

export default {
  async fetch(request: Request, env: WorkerEnv, ctx: ExecutionContext): Promise<Response> {
    const sql = new D1SqlExecutor(env.DB);
    const repository = new SqlCatalogRepository(sql);
    const rateLimiter = new SqlRateLimiter(sql);

    const mediaSigner = new BackblazeB2MediaSigner({
      endpoint: env.B2_ENDPOINT,
      region: env.B2_REGION,
      bucket: env.B2_BUCKET,
      keyId: env.B2_KEY_ID,
      applicationKey: env.B2_APPLICATION_KEY,
    });

    const catalogService = new CatalogService(repository, mediaSigner, rateLimiter, {
      presignedTtlSeconds: Number(env.PRESIGNED_TTL_SECONDS ?? '7200') || 7200,
      dailyTicketLimit: Number(env.DAILY_TICKET_LIMIT ?? '300') || 300,
    });

    const curatorService = new CuratorService(repository);

    const app = createApp({
      resolveCatalogService: () => catalogService,
      curatorService,
      getCuratorAdminToken: () => env.CURATOR_ADMIN_TOKEN ?? '',
    });

    return app.fetch(request, env, ctx);
  },
};
