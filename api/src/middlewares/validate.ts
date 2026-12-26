import type { Context } from 'hono';
import type { z } from 'zod';
import { ValidationError } from '../domain/errors.js';

export async function parseJsonBody<T>(
  c: Context,
  schema: z.ZodType<T, z.ZodTypeDef, unknown>,
): Promise<T> {
  let raw: unknown;
  try {
    raw = await c.req.json();
  } catch {
    throw new ValidationError('Request body must be valid JSON.');
  }

  const parsed = schema.safeParse(raw);
  if (!parsed.success) {
    const firstIssue = parsed.error.issues[0];
    const path = firstIssue?.path.length ? `${firstIssue.path.join('.')}: ` : '';
    throw new ValidationError(`${path}${firstIssue?.message ?? 'Invalid request payload.'}`);
  }
  return parsed.data;
}

export function parseQueryParams<T>(
  raw: unknown,
  schema: z.ZodType<T, z.ZodTypeDef, unknown>,
): T {
  const parsed = schema.safeParse(raw);
  if (!parsed.success) {
    const firstIssue = parsed.error.issues[0];
    throw new ValidationError(firstIssue?.message ?? 'Invalid query parameters.');
  }
  return parsed.data;
}
