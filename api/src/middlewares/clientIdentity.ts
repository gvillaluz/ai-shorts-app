import type { Context } from 'hono';

function toHex(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let out = '';
  for (const byte of bytes) {
    out += byte.toString(16).padStart(2, '0');
  }
  return out;
}

export async function deriveAnonymousClientKey(c: Context): Promise<string> {
  const cfIp = c.req.header('CF-Connecting-IP');
  const forwarded = c.req.header('X-Forwarded-For')?.split(',')[0]?.trim();
  const ipPart = cfIp || forwarded || 'local-ip';

  const rawDeviceId = (c.req.header('X-Device-Id') ?? '').trim().slice(0, 64);
  const safeDevicePart = /^[a-zA-Z0-9_-]{8,64}$/.test(rawDeviceId) ? rawDeviceId : 'anon-device';

  const digest = await crypto.subtle.digest(
    'SHA-256',
    new TextEncoder().encode(`aiflix-quota:${ipPart}:${safeDevicePart}`),
  );
  return toHex(digest).slice(0, 32);
}
