import type { MiddlewareHandler } from 'hono';
import { UnauthorizedError } from '../domain/errors.js';

async function sha256Bytes(value: string): Promise<Uint8Array> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value));
  return new Uint8Array(digest);
}

async function constantTimeStringEquals(expected: string, actual: string): Promise<boolean> {
  if (!expected || !actual) {
    return false;
  }
  const [a, b] = await Promise.all([sha256Bytes(expected), sha256Bytes(actual)]);
  let diff = expected.length ^ actual.length;
  for (let i = 0; i < a.length; i++) {
    diff |= (a[i] ?? 0) ^ (b[i] ?? 0);
  }
  return diff === 0;
}

export function curatorAuthMiddleware(getExpectedToken: () => string): MiddlewareHandler {
  return async (c, next) => {
    const expectedToken = getExpectedToken().trim();
    if (!expectedToken) {
      throw new UnauthorizedError('Curator admin endpoint is disabled.');
    }

    const authHeader = c.req.header('Authorization') ?? '';
    const prefix = 'Bearer ';
    if (!authHeader.startsWith(prefix)) {
      throw new UnauthorizedError('Valid Bearer token is required.');
    }

    const providedToken = authHeader.slice(prefix.length).trim();
    const isValid = await constantTimeStringEquals(expectedToken, providedToken);
    if (!isValid) {
      throw new UnauthorizedError('Invalid Curator credentials.');
    }

    await next();
  };
}
