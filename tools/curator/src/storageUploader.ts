import { copyFile, mkdir, readFile } from 'node:fs/promises';
import path from 'node:path';

export interface IStorageUploader {
  uploadFile(localPath: string, objectKey: string, contentType: string): Promise<void>;
}

export class LocalStorageUploader implements IStorageUploader {
  private readonly localMediaRoot: string;

  constructor(localMediaRoot: string) {
    this.localMediaRoot = localMediaRoot;
  }

  public async uploadFile(localPath: string, objectKey: string): Promise<void> {
    const safeKey = objectKey.replace(/^\/+/, '');
    if (!safeKey || safeKey.includes('..')) {
      throw new Error(`Unsafe object key: ${objectKey}`);
    }
    const targetPath = path.resolve(this.localMediaRoot, ...safeKey.split('/'));
    await mkdir(path.dirname(targetPath), { recursive: true });
    await copyFile(localPath, targetPath);
  }
}

export interface B2UploadConfig {
  endpoint: string;
  region: string;
  bucket: string;
  keyId: string;
  applicationKey: string;
}

function toHex(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let out = '';
  for (const b of bytes) out += b.toString(16).padStart(2, '0');
  return out;
}

async function sha256HexBytes(data: Uint8Array): Promise<string> {
  return toHex(await crypto.subtle.digest('SHA-256', data));
}

async function hmacSha256(key: ArrayBuffer | Uint8Array, msg: string): Promise<ArrayBuffer> {
  const cryptoKey = await crypto.subtle.importKey(
    'raw',
    key,
    { name: 'HMAC', hash: 'SHA-256' },
    false,
    ['sign'],
  );
  return crypto.subtle.sign('HMAC', cryptoKey, new TextEncoder().encode(msg));
}

function encodeRfc3986(v: string): string {
  return encodeURIComponent(v).replace(
    /[!'()*]/g,
    (c) => `%${c.charCodeAt(0).toString(16).toUpperCase()}`,
  );
}

export class BackblazeB2StorageUploader implements IStorageUploader {
  private readonly config: B2UploadConfig;
  private readonly host: string;
  private readonly origin: string;

  constructor(config: B2UploadConfig) {
    this.config = config;
    const parsed = new URL(config.endpoint);
    this.host = parsed.host;
    this.origin = parsed.origin;
  }

  public async uploadFile(
    localPath: string,
    objectKey: string,
    contentType: string,
  ): Promise<void> {
    const safeKey = objectKey.replace(/^\/+/, '');
    if (!safeKey || safeKey.includes('..')) {
      throw new Error(`Unsafe object key: ${objectKey}`);
    }

    const body = await readFile(localPath);
    const payloadHash = await sha256HexBytes(body);
    const now = new Date();
    const amzDate = now.toISOString().replace(/[:-]|\.\d{3}/g, '');
    const dateStamp = amzDate.slice(0, 8);
    const scope = `${dateStamp}/${this.config.region}/s3/aws4_request`;

    const canonicalUri = `/${[this.config.bucket, ...safeKey.split('/')].map(encodeRfc3986).join('/')}`;
    const canonicalHeaders = [
      `content-type:${contentType}`,
      `host:${this.host}`,
      `x-amz-content-sha256:${payloadHash}`,
      `x-amz-date:${amzDate}`,
    ].join('\n');
    const signedHeaders = 'content-type;host;x-amz-content-sha256;x-amz-date';

    const canonicalRequest = [
      'PUT',
      canonicalUri,
      '',
      `${canonicalHeaders}\n`,
      signedHeaders,
      payloadHash,
    ].join('\n');

    const reqHash = await sha256HexBytes(new TextEncoder().encode(canonicalRequest));
    const stringToSign = ['AWS4-HMAC-SHA256', amzDate, scope, reqHash].join('\n');

    const kSecret = new TextEncoder().encode(`AWS4${this.config.applicationKey}`);
    const kDate = await hmacSha256(kSecret, dateStamp);
    const kRegion = await hmacSha256(kDate, this.config.region);
    const kService = await hmacSha256(kRegion, 's3');
    const kSigning = await hmacSha256(kService, 'aws4_request');
    const signature = toHex(await hmacSha256(kSigning, stringToSign));

    const authHeader = `AWS4-HMAC-SHA256 Credential=${this.config.keyId}/${scope}, SignedHeaders=${signedHeaders}, Signature=${signature}`;

    const res = await fetch(`${this.origin}${canonicalUri}`, {
      method: 'PUT',
      headers: {
        'Content-Type': contentType,
        'x-amz-content-sha256': payloadHash,
        'x-amz-date': amzDate,
        Authorization: authHeader,
      },
      body,
    });

    if (!res.ok) {
      const errText = await res.text();
      throw new Error(`Backblaze B2 upload failed (${res.status}): ${errText.slice(0, 240)}`);
    }
  }
}
