import { Hono } from 'hono';
import { cors } from 'hono/cors';
import { sanitizedErrorHandler } from './middlewares/errorHandler.js';
import { securityHeadersMiddleware } from './middlewares/securityHeaders.js';
import { createAdminRoutes } from './routes/adminRoutes.js';
import { createViewerRoutes } from './routes/viewerRoutes.js';
import type { CatalogService } from './services/CatalogService.js';
import type { CuratorService } from './services/CuratorService.js';

export interface AppDependencies {
  resolveCatalogService: (originHint: string) => CatalogService;
  curatorService: CuratorService;
  getCuratorAdminToken: () => string;
  extraV1Routes?: Array<{ prefix: string; router: Hono }>;
}

export function createApp(deps: AppDependencies): Hono {
  const app = new Hono();

  app.use('*', securityHeadersMiddleware());
  app.use(
    '*',
    cors({
      origin: '*',
      allowMethods: ['GET', 'POST', 'HEAD', 'OPTIONS'],
      allowHeaders: ['Content-Type', 'Authorization', 'X-Device-Id', 'Range'],
      exposeHeaders: ['Accept-Ranges', 'Content-Range', 'Content-Length', 'X-RateLimit-Reset'],
      maxAge: 86400,
    }),
  );

  app.onError(sanitizedErrorHandler);

  app.route('/v1', createViewerRoutes(deps.resolveCatalogService));
  app.route('/v1/admin', createAdminRoutes(deps.curatorService, deps.getCuratorAdminToken));

  if (deps.extraV1Routes) {
    for (const extra of deps.extraV1Routes) {
      app.route(`/v1/${extra.prefix.replace(/^\/+/, '')}`, extra.router);
    }
  }

  app.notFound((c) =>
    c.json(
      {
        error: {
          code: 'NOT_FOUND',
          message: 'Route not found.',
        },
      },
      404,
    ),
  );

  return app;
}
