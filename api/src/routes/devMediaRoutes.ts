import { createReadStream } from 'node:fs';
import { stat } from 'node:fs/promises';
import path from 'node:path';
import { Readable } from 'node:stream';
import { Hono } from 'hono';
import { NotFoundError, UnauthorizedError } from '../domain/errors.js';
import { assertSafeObjectKey } from '../services/BackblazeB2MediaSigner.js';
import { LocalDevMediaSigner } from '../services/LocalDevMediaSigner.js';

function detectContentType(filePath: string): string {
  const ext = path.extname(filePath).toLowerCase();
  switch (ext) {
    case '.mp4':
      return 'video/mp4';
    case '.jpg':
    case '.jpeg':
      return 'image/jpeg';
    case '.png':
      return 'image/png';
    case '.webp':
      return 'image/webp';
    case '.vtt':
      return 'text/vtt; charset=utf-8';
    default:
      return 'application/octet-stream';
  }
}

export function createDevMediaRoutes(mediaRootDir: string, signingSecret: string): Hono {
  const router = new Hono();
  const resolvedRoot = path.resolve(mediaRootDir);
  const verifier = new LocalDevMediaSigner('http://localhost', signingSecret);

  router.on(['GET', 'HEAD'], '/*', async (c) => {
    const rawWildcard = c.req.path.replace(/^\/v1\/dev-media\/+/, '');
    const decodedKey = rawWildcard
      .split('/')
      .map((part) => decodeURIComponent(part))
      .join('/');
    const safeKey = assertSafeObjectKey(decodedKey);

    const exp = c.req.query('exp') ?? '';
    const sig = c.req.query('sig') ?? '';
    const valid = await verifier.verifySignedRequest(safeKey, exp, sig);
    if (!valid) {
      throw new UnauthorizedError('Signed media link is invalid or expired.');
    }

    const fullPath = path.resolve(resolvedRoot, ...safeKey.split('/'));
    if (!fullPath.startsWith(resolvedRoot + path.sep)) {
      throw new UnauthorizedError('Invalid media path.');
    }

    let fileStats;
    try {
      fileStats = await stat(fullPath);
    } catch {
      throw new NotFoundError('Media file not found in local dev storage.');
    }

    if (!fileStats.isFile()) {
      throw new NotFoundError('Media file not found.');
    }

    const totalSize = fileStats.size;
    const contentType = detectContentType(fullPath);
    const rangeHeader = c.req.header('Range');

    if (rangeHeader && rangeHeader.startsWith('bytes=')) {
      const match = /^bytes=(\d*)-(\d*)$/.exec(rangeHeader);
      const [, first, last] = match ?? [];
      const start = first ? Number(first) : Math.max(0, totalSize - Number(last));
      const end = first && last ? Math.min(totalSize - 1, Number(last)) : totalSize - 1;

      if (!Number.isFinite(start) || !Number.isFinite(end) || start < 0 || start > end || start >= totalSize) {
        return c.text('Requested Range Not Satisfiable', 416, {
          'Content-Range': `bytes */${totalSize}`,
        });
      }

      const chunkLength = end - start + 1;
      const headers: Record<string, string> = {
        'Content-Type': contentType,
        'Accept-Ranges': 'bytes',
        'Content-Range': `bytes ${start}-${end}/${totalSize}`,
        'Content-Length': String(chunkLength),
        'Cache-Control': 'private, max-age=3600',
      };

      if (c.req.method === 'HEAD') {
        return new Response(null, { status: 206, headers });
      }

      const nodeStream = createReadStream(fullPath, { start, end });
      const webStream = Readable.toWeb(nodeStream) as ReadableStream;
      return new Response(webStream, { status: 206, headers });
    }

    const headers: Record<string, string> = {
      'Content-Type': contentType,
      'Accept-Ranges': 'bytes',
      'Content-Length': String(totalSize),
      'Cache-Control': 'private, max-age=3600',
    };

    if (c.req.method === 'HEAD') {
      return new Response(null, { status: 200, headers });
    }

    const nodeStream = createReadStream(fullPath);
    const webStream = Readable.toWeb(nodeStream) as ReadableStream;
    return new Response(webStream, { status: 200, headers });
  });

  return router;
}
