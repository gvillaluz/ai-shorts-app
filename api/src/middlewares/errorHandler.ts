import type { ErrorHandler } from 'hono';
import type { ContentfulStatusCode } from 'hono/utils/http-status';
import { AppError, RateLimitError } from '../domain/errors.js';

export const sanitizedErrorHandler: ErrorHandler = (err, c) => {
  if (err instanceof RateLimitError) {
    c.header('X-RateLimit-Reset', err.resetAtUtc);
    return c.json(
      {
        error: {
          code: err.code,
          message: err.message,
          resetAtUtc: err.resetAtUtc,
        },
      },
      429,
    );
  }

  if (err instanceof AppError) {
    return c.json(
      {
        error: {
          code: err.code,
          message: err.message,
        },
      },
      err.statusCode as ContentfulStatusCode,
    );
  }

  console.error('[AIFlix API] Unhandled internal error:', err instanceof Error ? err.name : 'UnknownError');
  return c.json(
    {
      error: {
        code: 'INTERNAL_ERROR',
        message: 'An unexpected error occurred.',
      },
    },
    500,
  );
};
