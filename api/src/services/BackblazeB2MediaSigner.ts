import { ValidationError } from '../domain/errors.js';
import type { MediaSigner } from '../domain/models.js';

export interface BackblazeB2SignerConfig {
  endpoint: string;
  region: string;
  bucket: string;
  keyId: string;
  applicationKey: string;
}

function toHex(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let out = '';
  for (const byte of bytes) {
    out += byte.toString(16).padStart(2, '0');
  }
  return out;
}

async function sha256Hex(input: string): Promise<string> {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(input));
  return toHex(digest);
}

async function hmacSha256(key: BufferSource, message: string): Promise<ArrayBuffer> {
  const cryptoKey = await crypto.subtle.importKey(
    'raw',
    key,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  return crypto.subtle.sign('HMAC', cryptoKey, new TextEncoder().encode(message));
}

function encodeRfc3986(value: string): string {
  return encodeURIComponent(value).replace(
    /[!'()*]/g,
    (ch) => `%${ch.charCodeAt(0).toString(16).toUpperCase()}`,
  );
}

export function assertSafeObjectKey(objectKey: string): string {
  const trimmed = objectKey.trim().replace(/^\/+/, '');
  if (!trimmed || trimmed.includes('..') || trimmed.includes('\\') || /[\r\n\0]/.test(trimmed)) {
    throw new ValidationError('Invalid storage object key.');
  }
  return trimmed;
}

export class BackblazeB2MediaSigner implements MediaSigner {
  private readonly host: string;
  private readonly origin: string;

  constructor(private readonly config: BackblazeB2SignerConfig) {
    const parsed = new URL(config.endpoint);
    this.host = parsed.host;
    this.origin = parsed.origin;
  }

  public async signReadUrl(objectKey: string, ttlSeconds: number): Promise<string> {
    const safeKey = assertSafeObjectKey(objectKey);
    const boundedTtl = Math.max(60, Math.min(86400, Math.floor(ttlSeconds)));

    const now = new Date();
    const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, '');
    const dateStamp = amzDate.slice(0, 8);
    const credentialScope = `${dateStamp}/${this.config.region}/s3/aws4_request`;

    const encodedPathSegments = [this.config.bucket, ...safeKey.split('/')].map(encodeRfc3986);
    const canonicalUri = `/${encodedPathSegments.join('/')}`;

    const queryPairs: Array<[string, string]> = [
      ['X-Amz-Algorithm', 'AWS4-HMAC-SHA256'],
      ['X-Amz-Credential', `${this.config.keyId}/${credentialScope}`],
      ['X-Amz-Date', amzDate],
      ['X-Amz-Expires', String(boundedTtl)],
      ['X-Amz-SignedHeaders', 'host'],
    ];

    queryPairs.sort(([a], [b]) => (a < b ? -1 : a > b ? 1 : 0));
    const canonicalQueryString = queryPairs
      .map(([k, v]) => `${encodeRfc3986(k)}=${encodeRfc3986(v)}`)
      .join('&');

    const canonicalRequest = [
      'GET',
      canonicalUri,
      canonicalQueryString,
      `host:${this.host}\n`,
      'host',
      'UNSIGNED-PAYLOAD',
    ].join('\n');

    const stringToSign = [
      'AWS4-HMAC-SHA256',
      amzDate,
      credentialScope,
      await sha256Hex(canonicalRequest),
    ].join('\n');

    const kSecret = new TextEncoder().encode(`AWS4${this.config.applicationKey}`) as BufferSource;
    const kDate = await hmacSha256(kSecret, dateStamp);
    const kRegion = await hmacSha256(kDate, this.config.region);
    const kService = await hmacSha256(kRegion, 's3');
    const kSigning = await hmacSha256(kService, 'aws4_request');
    const signature = toHex(await hmacSha256(kSigning, stringToSign));

    return `${this.origin}${canonicalUri}?${canonicalQueryString}&X-Amz-Signature=${signature}`;
  }
}
