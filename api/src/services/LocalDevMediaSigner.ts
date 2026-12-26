import type { MediaSigner } from '../domain/models.js';
import { assertSafeObjectKey } from './BackblazeB2MediaSigner.js';

function toHex(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let out = '';
  for (const byte of bytes) {
    out += byte.toString(16).padStart(2, '0');
  }
  return out;
}

async function computeHmacHex(secret: string, payload: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(secret),
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  const sig = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(payload));
  return toHex(sig);
}

export function timingSafeHexEquals(a: string, b: string): boolean {
  if (a.length !== b.length) {
    return false;
  }
  let diff = 0;
  for (let i = 0; i < a.length; i++) {
    diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  }
  return diff === 0;
}

export class LocalDevMediaSigner implements MediaSigner {
  constructor(
    private readonly baseOrigin: string,
    private readonly signingSecret: string,
  ) {}

  public async signReadUrl(objectKey: string, ttlSeconds: number): Promise<string> {
    const safeKey = assertSafeObjectKey(objectKey);
    const expiresEpoch = Math.floor(Date.now() / 1000) + Math.max(60, Math.floor(ttlSeconds));
    const sig = await computeHmacHex(this.signingSecret, `${safeKey}:${expiresEpoch}`);
    const encodedPath = safeKey
      .split('/')
      .map((part) => encodeURIComponent(part))
      .join('/');
    return `${this.baseOrigin.replace(/\/+$/, '')}/v1/dev-media/${encodedPath}?exp=${expiresEpoch}&sig=${sig}`;
  }

  public async verifySignedRequest(objectKey: string, expParam: string, sigParam: string): Promise<boolean> {
    const safeKey = assertSafeObjectKey(objectKey);
    const expiresEpoch = Number(expParam);
    if (!Number.isFinite(expiresEpoch) || expiresEpoch < Math.floor(Date.now() / 1000)) {
      return false;
    }
    const expected = await computeHmacHex(this.signingSecret, `${safeKey}:${expiresEpoch}`);
    return timingSafeHexEquals(expected, sigParam);
  }
}
