import { readFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { type CuratorManifest, runManifestIngestion } from './ingestManifest.ts';
import {
  BackblazeB2StorageUploader,
  type IStorageUploader,
  LocalStorageUploader,
} from './storageUploader.ts';

const currentDir = path.dirname(fileURLToPath(import.meta.url));
const curatorRoot = path.resolve(currentDir, '..');
const repoRoot = path.resolve(curatorRoot, '..', '..');

function parseArgValue(flag: string): string | undefined {
  const idx = process.argv.indexOf(flag);
  if (idx >= 0 && idx + 1 < process.argv.length) {
    return process.argv[idx + 1];
  }
  return undefined;
}

export function buildStorageUploaderFromEnv(): IStorageUploader {
  const storageMode = (process.env.STORAGE_MODE ?? 'local').toLowerCase();
  if (storageMode === 'b2') {
    const keyId = process.env.B2_KEY_ID ?? '';
    const applicationKey = process.env.B2_APPLICATION_KEY ?? '';
    if (!keyId || !applicationKey) {
      throw new Error(
        'STORAGE_MODE=b2 requires B2_KEY_ID and B2_APPLICATION_KEY environment variables.',
      );
    }
    return new BackblazeB2StorageUploader({
      endpoint: process.env.B2_ENDPOINT ?? 'https://s3.us-west-004.backblazeb2.com',
      region: process.env.B2_REGION ?? 'us-west-004',
      bucket: process.env.B2_BUCKET ?? 'aiflix-private-media',
      keyId,
      applicationKey,
    });
  }

  const localMediaRoot =
    process.env.LOCAL_MEDIA_DIR ?? path.join(repoRoot, 'api', '.local-media');
  return new LocalStorageUploader(localMediaRoot);
}

async function main(): Promise<void> {
  const manifestArg = parseArgValue('--manifest');
  if (!manifestArg) {
    console.error(
      'Usage: npm run ingest -- --manifest <path-to-manifest.json>\n' +
        'Env vars: STORAGE_MODE=local|b2, API_BASE_URL=http://127.0.0.1:8787, CURATOR_ADMIN_TOKEN=...',
    );
    process.exit(1);
  }

  const manifestPath = path.resolve(manifestArg);
  const rawJson = await readFile(manifestPath, 'utf-8');
  const manifest = JSON.parse(rawJson) as CuratorManifest;

  const uploader = buildStorageUploaderFromEnv();
  const apiBaseUrl = process.env.API_BASE_URL ?? 'http://127.0.0.1:8787';
  const curatorAdminToken =
    process.env.CURATOR_ADMIN_TOKEN ?? 'dev-curator-token-change-in-prod';

  await runManifestIngestion(manifest, {
    cacheDir: path.join(curatorRoot, '.cache'),
    workDir: path.join(curatorRoot, '.work'),
    uploader,
    apiBaseUrl,
    curatorAdminToken,
  });

  console.log('\n[Curator] Manifest ingestion completed successfully.');
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch((err) => {
    console.error('[Curator] Fatal error:', err instanceof Error ? err.message : err);
    process.exit(1);
  });
}
