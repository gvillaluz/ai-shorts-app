import { Hono } from 'hono';
import { z } from 'zod';
import { curatorAuthMiddleware } from '../middlewares/curatorAuth.js';
import { parseJsonBody, parseQueryParams } from '../middlewares/validate.js';
import type { CuratorService } from '../services/CuratorService.js';

const slugSchema = z
  .string()
  .trim()
  .min(2)
  .max(120)
  .regex(/^[a-z0-9]+(?:-[a-z0-9]+)*$/, 'Slug must be lowercase kebab-case.');

const attributionFields = {
  licenseType: z.string().trim().min(2).max(60),
  licenseUrl: z.string().trim().url().max(400),
  creatorCredit: z.string().trim().min(2).max(200),
  sourceUrl: z.string().trim().max(400).default(''),
};

const upsertSeriesSchema = z.object({
  slug: slugSchema,
  title: z.string().trim().min(1).max(160),
  synopsis: z.string().trim().min(1).max(2000),
  genres: z.array(z.string().trim().min(1).max(40)).min(1).max(8),
  releaseYear: z.number().int().min(1900).max(2100),
  posterKey: z.string().trim().min(3).max(300),
  totalEpisodes: z.number().int().min(1).max(500),
  featured: z.boolean().optional(),
  ...attributionFields,
});

const upsertEpisodeSchema = z.object({
  episodeNumber: z.number().int().min(1).max(500),
  title: z.string().trim().min(1).max(160),
  synopsis: z.string().trim().max(1000).optional(),
  durationSeconds: z.number().int().min(1).max(86400),
  videoKey: z.string().trim().min(3).max(300),
  thumbnailKey: z.string().trim().min(3).max(300),
  subtitleKey: z.string().trim().min(3).max(300).nullable().optional(),
  width: z.number().int().min(120).max(7680),
  height: z.number().int().min(120).max(7680),
  sizeBytes: z.number().int().min(1),
});

const upsertMovieSchema = z.object({
  slug: slugSchema,
  title: z.string().trim().min(1).max(160),
  synopsis: z.string().trim().min(1).max(2000),
  genres: z.array(z.string().trim().min(1).max(40)).min(1).max(8),
  releaseYear: z.number().int().min(1900).max(2100),
  durationSeconds: z.number().int().min(1).max(86400),
  posterKey: z.string().trim().min(3).max(300),
  backdropKey: z.string().trim().min(3).max(300),
  videoKey: z.string().trim().min(3).max(300),
  subtitleKey: z.string().trim().min(3).max(300).nullable().optional(),
  width: z.number().int().min(120).max(7680),
  height: z.number().int().min(120).max(7680),
  sizeBytes: z.number().int().min(1),
  status: z.enum(['draft', 'published']).optional(),
  featured: z.boolean().optional(),
  ...attributionFields,
});

export function createAdminRoutes(
  curatorService: CuratorService,
  getExpectedAdminToken: () => string,
): Hono {
  const router = new Hono();

  router.use('*', curatorAuthMiddleware(getExpectedAdminToken));

  router.post('/series', async (c) => {
    const input = await parseJsonBody(c, upsertSeriesSchema);
    const series = await curatorService.upsertSeriesDraft(input);
    return c.json({ series }, 201);
  });

  router.post('/series/:slug/episodes', async (c) => {
    const slug = parseQueryParams(c.req.param('slug'), slugSchema);
    const input = await parseJsonBody(c, upsertEpisodeSchema);
    const episode = await curatorService.upsertSeriesEpisode(slug, input);
    return c.json({ episode }, 201);
  });

  router.post('/series/:slug/publish', async (c) => {
    const slug = parseQueryParams(c.req.param('slug'), slugSchema);
    const series = await curatorService.publishCompleteSeries(slug);
    return c.json({ series });
  });

  router.post('/movies', async (c) => {
    const input = await parseJsonBody(c, upsertMovieSchema);
    const movie = await curatorService.upsertMovie(input);
    return c.json({ movie }, 201);
  });

  router.delete('/catalog', async (c) => {
    await curatorService.purgeAllCatalog();
    return c.json({ purged: true });
  });

  return router;
}
