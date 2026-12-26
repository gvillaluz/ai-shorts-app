import { Hono } from 'hono';
import { z } from 'zod';
import { deriveAnonymousClientKey } from '../middlewares/clientIdentity.js';
import { parseJsonBody, parseQueryParams } from '../middlewares/validate.js';
import type { CatalogService } from '../services/CatalogService.js';

const catalogQuerySchema = z.object({
  genre: z.string().trim().max(40).optional(),
  q: z.string().trim().max(100).optional(),
});

const slugParamSchema = z
  .string()
  .trim()
  .min(1)
  .max(120)
  .regex(/^[a-z0-9-]+$/, 'Invalid title slug format.');

const mediaTicketSchema = z.object({
  targetKind: z.enum(['episode', 'movie']),
  targetId: z.string().trim().min(3).max(80),
  intent: z.enum(['stream', 'download']).default('stream'),
});

export function createViewerRoutes(resolveCatalogService: (originHint: string) => CatalogService): Hono {
  const router = new Hono();

  function getOriginHint(c: { req: { url: string; header: (name: string) => string | undefined } }): string {
    const url = new URL(c.req.url);
    const hostHeader = c.req.header('Host');
    if (hostHeader && /^[a-zA-Z0-9.:-]+$/.test(hostHeader)) {
      return `${url.protocol}//${hostHeader}`;
    }
    return url.origin;
  }

  router.get('/health', (c) => {
    return c.json({ status: 'ok', service: 'aiflix-api' });
  });

  router.get('/feed', async (c) => {
    const service = resolveCatalogService(getOriginHint(c));
    const items = await service.getDiscoveryFeed();
    return c.json({ items });
  });

  router.get('/catalog', async (c) => {
    const service = resolveCatalogService(getOriginHint(c));
    const query = parseQueryParams(
      { genre: c.req.query('genre'), q: c.req.query('q') },
      catalogQuerySchema,
    );
    const catalog = await service.getCatalog({
      genre: query.genre,
      query: query.q,
    });
    return c.json(catalog);
  });

  router.get('/series/:slug', async (c) => {
    const service = resolveCatalogService(getOriginHint(c));
    const slug = parseQueryParams(c.req.param('slug'), slugParamSchema);
    const detail = await service.getSeriesDetail(slug);
    return c.json(detail);
  });

  router.get('/movies/:slug', async (c) => {
    const service = resolveCatalogService(getOriginHint(c));
    const slug = parseQueryParams(c.req.param('slug'), slugParamSchema);
    const movie = await service.getMovieDetail(slug);
    return c.json(movie);
  });

  router.post('/media/ticket', async (c) => {
    const service = resolveCatalogService(getOriginHint(c));
    const payload = await parseJsonBody(c, mediaTicketSchema);
    const clientKey = await deriveAnonymousClientKey(c);
    const ticket = await service.issueMediaTicket(payload, clientKey);
    return c.json(ticket);
  });

  return router;
}
