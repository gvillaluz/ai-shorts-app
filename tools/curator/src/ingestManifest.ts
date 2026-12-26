import { execFile } from 'node:child_process';
import { createWriteStream, existsSync } from 'node:fs';
import { copyFile, mkdir, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { Readable } from 'node:stream';
import { pipeline } from 'node:stream/promises';
import { promisify } from 'node:util';
import {
  extractThumbnailJpeg,
  inspectAndVerifyMedia,
  normalizeVideoToFaststartMp4,
  resolveYtDlpBinary,
} from './ffmpegPipeline.ts';
import type { IStorageUploader } from './storageUploader.ts';

const execFileAsync = promisify(execFile);

export interface ManifestAttribution {
  licenseType: string;
  licenseUrl: string;
  creatorCredit: string;
  sourceUrl: string;
}

export interface SubtitleCueInput {
  startSeconds: number;
  endSeconds: number;
  text: string;
}

export interface ManifestEpisodeInput {
  episodeNumber: number;
  title: string;
  synopsis: string;
  sourceVideoUrlOrPath: string;
  sourceSubtitleUrlOrPath?: string;
  startTimeSeconds?: number;
  maxDurationSeconds?: number;
  subtitles?: SubtitleCueInput[];
}

export interface ManifestSeriesInput extends ManifestAttribution {
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  featured?: boolean;
  sourceSubtitleUrlOrPath?: string;
  episodes: ManifestEpisodeInput[];
}

export interface ManifestMovieInput extends ManifestAttribution {
  slug: string;
  title: string;
  synopsis: string;
  genres: string[];
  releaseYear: number;
  featured?: boolean;
  sourceVideoUrlOrPath: string;
  sourceSubtitleUrlOrPath?: string;
  startTimeSeconds?: number;
  maxDurationSeconds?: number;
  fastRemuxIfCompatible?: boolean;
  subtitles?: SubtitleCueInput[];
}

export interface CuratorManifest {
  series: ManifestSeriesInput[];
  movies: ManifestMovieInput[];
}

export interface IAdminCatalogSink {
  purgeCatalog?(): Promise<void>;
  upsertSeries(payload: Record<string, unknown>): Promise<void>;
  upsertEpisode(seriesSlug: string, payload: Record<string, unknown>): Promise<void>;
  publishSeries(seriesSlug: string): Promise<void>;
  upsertMovie(payload: Record<string, unknown>): Promise<void>;
}

export interface CuratorIngestContext {
  cacheDir: string;
  workDir: string;
  uploader: IStorageUploader;
  apiBaseUrl?: string;
  curatorAdminToken?: string;
  customSink?: IAdminCatalogSink;
  purgeExisting?: boolean;
}

function formatVttTimestamp(seconds: number): string {
  const totalMs = Math.max(0, Math.round(seconds * 1000));
  const hrs = Math.floor(totalMs / 3_600_000);
  const mins = Math.floor((totalMs % 3_600_000) / 60_000);
  const secs = Math.floor((totalMs % 60_000) / 1000);
  const ms = totalMs % 1000;
  return `${String(hrs).padStart(2, '0')}:${String(mins).padStart(2, '0')}:${String(secs).padStart(2, '0')}.${String(ms).padStart(3, '0')}`;
}

export function buildWebVtt(cues: SubtitleCueInput[]): string {
  const lines = ['WEBVTT', ''];
  for (const cue of cues) {
    lines.push(
      `${formatVttTimestamp(cue.startSeconds)} --> ${formatVttTimestamp(cue.endSeconds)}`,
      cue.text,
      '',
    );
  }
  return lines.join('\n');
}

function parseTimestampToSeconds(ts: string): number {
  const cleaned = ts.trim().replace(',', '.');
  const parts = cleaned.split(':');
  if (parts.length === 3) {
    return Number(parts[0]) * 3600 + Number(parts[1]) * 60 + Number(parts[2]);
  }
  if (parts.length === 2) {
    return Number(parts[0]) * 60 + Number(parts[1]);
  }
  return Number(cleaned) || 0;
}

export function parseSrtOrVttToCues(rawText: string): SubtitleCueInput[] {
  const normalized = rawText.replace(/\r\n/g, '\n').replace(/^\uFEFF/, '');
  const blocks = normalized.split(/\n{2,}/);
  const cues: SubtitleCueInput[] = [];

  for (const block of blocks) {
    const lines = block
      .split('\n')
      .map((l) => l.trim())
      .filter((l) => l.length > 0);
    if (lines.length === 0 || lines[0].startsWith('WEBVTT') || lines[0].startsWith('NOTE')) {
      continue;
    }

    const timingIdx = lines.findIndex((l) => l.includes('-->'));
    if (timingIdx < 0) {
      continue;
    }

    const timingMatch = lines[timingIdx].match(
      /(\d{1,2}:\d{2}(?::\d{2})?[.,]\d{1,3})\s*-->\s*(\d{1,2}:\d{2}(?::\d{2})?[.,]\d{1,3})/,
    );
    if (!timingMatch) {
      continue;
    }

    const startSeconds = parseTimestampToSeconds(timingMatch[1]);
    const endSeconds = parseTimestampToSeconds(timingMatch[2]);
    const text = lines
      .slice(timingIdx + 1)
      .join(' ')
      .replace(/<[^>]+>/g, '')
      .replace(/\{\\[^}]+\}/g, '')
      .trim();

    if (text && endSeconds > startSeconds) {
      cues.push({ startSeconds, endSeconds, text });
    }
  }

  return cues;
}

export function sliceSubtitleCues(
  cues: SubtitleCueInput[],
  startTimeSeconds?: number,
  maxDurationSeconds?: number,
): SubtitleCueInput[] {
  const offset = startTimeSeconds && startTimeSeconds > 0 ? startTimeSeconds : 0;
  const maxEnd =
    maxDurationSeconds && maxDurationSeconds > 0 ? offset + maxDurationSeconds : Number.POSITIVE_INFINITY;

  const sliced: SubtitleCueInput[] = [];
  for (const cue of cues) {
    if (cue.endSeconds <= offset || cue.startSeconds >= maxEnd) {
      continue;
    }
    const shiftedStart = Math.max(0, cue.startSeconds - offset);
    const shiftedEnd = Math.min(maxEnd - offset, cue.endSeconds - offset);
    if (shiftedEnd - shiftedStart >= 0.15) {
      sliced.push({
        startSeconds: Number(shiftedStart.toFixed(3)),
        endSeconds: Number(shiftedEnd.toFixed(3)),
        text: cue.text,
      });
    }
  }
  return sliced;
}

async function shortSha256(input: string): Promise<string> {
  const hashDigest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(input));
  return Array.from(new Uint8Array(hashDigest))
    .slice(0, 8)
    .map((b) => b.toString(16).padStart(2, '0'))
    .join('');
}

async function acquireSubtitleCues(
  subtitleUrlOrPath: string | undefined,
  cacheDir: string,
  startTimeSeconds?: number,
  maxDurationSeconds?: number,
  fallbackCues?: SubtitleCueInput[],
): Promise<SubtitleCueInput[]> {
  if (!subtitleUrlOrPath) {
    return fallbackCues ?? [];
  }

  let rawContent: string;
  if (!/^https?:\/\//i.test(subtitleUrlOrPath)) {
    rawContent = await readFile(path.resolve(subtitleUrlOrPath), 'utf-8');
  } else {
    const parsed = new URL(subtitleUrlOrPath);
    if (parsed.protocol !== 'https:') {
      throw new Error(`Security policy requires HTTPS subtitle URLs, got: ${parsed.protocol}`);
    }
    await mkdir(cacheDir, { recursive: true });
    const hash = await shortSha256(subtitleUrlOrPath);
    const cachedSub = path.join(cacheDir, `sub_${hash}.srt`);
    if (!existsSync(cachedSub)) {
      const res = await fetch(subtitleUrlOrPath, {
        headers: { 'User-Agent': 'AIFlix-Curator/1.0' },
        redirect: 'follow',
      });
      if (!res.ok) {
        throw new Error(`Failed to download subtitles ${subtitleUrlOrPath}: HTTP ${res.status}`);
      }
      rawContent = await res.text();
      await writeFile(cachedSub, rawContent, 'utf-8');
    } else {
      rawContent = await readFile(cachedSub, 'utf-8');
    }
  }

  const parsedCues = parseSrtOrVttToCues(rawContent);
  const sliced = sliceSubtitleCues(parsedCues, startTimeSeconds, maxDurationSeconds);
  return sliced.length > 0 ? sliced : (fallbackCues ?? []);
}

function canUseDirectHttpsRangeSlice(
  sourceUrlOrPath: string,
  startTimeSeconds?: number,
  maxDurationSeconds?: number,
): boolean {
  if (!/^https:\/\//i.test(sourceUrlOrPath)) {
    return false;
  }
  const hasSlice =
    (startTimeSeconds !== undefined && startTimeSeconds > 0) ||
    (maxDurationSeconds !== undefined && maxDurationSeconds > 0);
  if (!hasSlice) {
    return false;
  }
  const pathname = new URL(sourceUrlOrPath).pathname.toLowerCase();
  return /\.(mp4|mov|mkv|webm|m4v)$/.test(pathname);
}

async function acquireSourceFile(sourceUrlOrPath: string, cacheDir: string): Promise<string> {
  if (!/^https?:\/\//i.test(sourceUrlOrPath)) {
    const resolved = path.resolve(sourceUrlOrPath);
    if (!existsSync(resolved)) {
      throw new Error(`Local source video not found: ${resolved}`);
    }
    return resolved;
  }

  const parsed = new URL(sourceUrlOrPath);
  if (parsed.protocol !== 'https:') {
    throw new Error(`Security policy requires HTTPS source URLs, got: ${parsed.protocol}`);
  }

  await mkdir(cacheDir, { recursive: true });
  const shortHash = await shortSha256(sourceUrlOrPath);
  const rawExt = path.extname(parsed.pathname);
  const isDirectMediaFile = /\.(mp4|mov|mkv|webm|m4v)$/i.test(rawExt);
  const ext = isDirectMediaFile ? rawExt : '.mp4';
  const cachedPath = path.join(cacheDir, `src_${shortHash}${ext}`);

  if (existsSync(cachedPath)) {
    return cachedPath;
  }

  if (!isDirectMediaFile) {
    const ytDlpBin = resolveYtDlpBinary();
    console.log(`[Curator] Downloading platform media via yt-dlp: ${sourceUrlOrPath}`);
    await execFileAsync(
      ytDlpBin,
      [
        '--no-playlist',
        '--no-warnings',
        '-f',
        'bestvideo[height<=1080]+bestaudio/best[height<=1080]/best',
        '--merge-output-format',
        'mp4',
        '-o',
        cachedPath,
        sourceUrlOrPath,
      ],
      { timeout: 15 * 60_000, maxBuffer: 8 * 1024 * 1024 },
    );
    if (!existsSync(cachedPath)) {
      throw new Error(`yt-dlp did not produce output file for ${sourceUrlOrPath}`);
    }
    return cachedPath;
  }

  console.log(`[Curator] Downloading verified open-license source: ${sourceUrlOrPath}`);
  let res: Response | null = null;
  for (let attempt = 1; attempt <= 3; attempt++) {
    if (attempt > 1) {
      await new Promise((r) => setTimeout(r, attempt * 2500));
    } else {
      await new Promise((r) => setTimeout(r, 400));
    }
    res = await fetch(sourceUrlOrPath, {
      headers: {
        'User-Agent': 'AIFlix-Curator/1.0 (https://github.com/aiflix/open-media; Open-Cinema Seeder)',
      },
      redirect: 'follow',
    });
    if (res.status !== 429 && res.status < 500) {
      break;
    }
    console.warn(`[Curator] HTTP ${res.status} on attempt ${attempt}, retrying...`);
  }

  if (!res || !res.ok || !res.body) {
    throw new Error(`Failed to download ${sourceUrlOrPath}: HTTP ${res?.status ?? 'unknown'}`);
  }

  const finalProtocol = new URL(res.url).protocol;
  if (finalProtocol !== 'https:') {
    throw new Error(`Refusing insecure redirect target: ${res.url}`);
  }

  const contentType = (res.headers.get('content-type') ?? '').toLowerCase();
  if (contentType.includes('text/html') || contentType.includes('javascript')) {
    throw new Error(`Security rejection: URL returned ${contentType} instead of a media stream.`);
  }

  const outStream = createWriteStream(cachedPath);
  await pipeline(Readable.fromWeb(res.body as never), outStream);
  return cachedPath;
}

class HttpAdminCatalogSink implements IAdminCatalogSink {
  private readonly baseUrl: string;
  private readonly token: string;

  constructor(baseUrl: string, token: string) {
    this.baseUrl = baseUrl.replace(/\/+$/, '');
    this.token = token;
  }

  private async request(method: 'POST' | 'DELETE', endpointPath: string, payload?: unknown): Promise<void> {
    const res = await fetch(`${this.baseUrl}${endpointPath}`, {
      method,
      headers: {
        ...(payload !== undefined ? { 'Content-Type': 'application/json' } : {}),
        Authorization: `Bearer ${this.token}`,
      },
      body: payload !== undefined ? JSON.stringify(payload) : undefined,
    });
    if (!res.ok) {
      const text = await res.text();
      throw new Error(`Admin API ${method} ${endpointPath} failed (${res.status}): ${text}`);
    }
  }

  public purgeCatalog(): Promise<void> {
    return this.request('DELETE', '/v1/admin/catalog');
  }

  public upsertSeries(payload: Record<string, unknown>): Promise<void> {
    return this.request('POST', '/v1/admin/series', payload);
  }

  public upsertEpisode(seriesSlug: string, payload: Record<string, unknown>): Promise<void> {
    return this.request('POST', `/v1/admin/series/${seriesSlug}/episodes`, payload);
  }

  public publishSeries(seriesSlug: string): Promise<void> {
    return this.request('POST', `/v1/admin/series/${seriesSlug}/publish`, {});
  }

  public upsertMovie(payload: Record<string, unknown>): Promise<void> {
    return this.request('POST', '/v1/admin/movies', payload);
  }
}

async function mapWithConcurrency<T, R>(
  items: T[],
  concurrency: number,
  worker: (item: T) => Promise<R>,
): Promise<R[]> {
  const results = new Array<R>(items.length);
  let nextIdx = 0;

  async function runLane(): Promise<void> {
    while (nextIdx < items.length) {
      const idx = nextIdx++;
      results[idx] = await worker(items[idx]);
    }
  }

  const lanes = Array.from({ length: Math.min(concurrency, items.length) }, () => runLane());
  await Promise.all(lanes);
  return results;
}

export async function runManifestIngestion(
  manifest: CuratorManifest,
  ctx: CuratorIngestContext,
): Promise<void> {
  const sink: IAdminCatalogSink =
    ctx.customSink ??
    new HttpAdminCatalogSink(
      ctx.apiBaseUrl ?? 'http://127.0.0.1:8787',
      ctx.curatorAdminToken ?? '',
    );

  await mkdir(ctx.cacheDir, { recursive: true });
  await mkdir(ctx.workDir, { recursive: true });

  if (ctx.purgeExisting && sink.purgeCatalog) {
    console.log('[Curator] Purging previous catalog entries before fresh ingestion...');
    await sink.purgeCatalog();
  }

  for (const series of manifest.series) {
    console.log(`\n[Curator] Processing Drama Series '${series.title}' (${series.episodes.length} episodes)...`);
    const sortedEpisodes = [...series.episodes].sort(
      (a, b) => a.episodeNumber - b.episodeNumber,
    );
    const seriesPosterKey = `series/${series.slug}/poster.jpg`;

    const preparedEpisodes = await mapWithConcurrency(
      sortedEpisodes,
      2,
      async (ep) => {
        const epSlug = `ep-${String(ep.episodeNumber).padStart(2, '0')}`;
        const cleanMp4 = path.join(ctx.workDir, `${series.slug}_${epSlug}.mp4`);
        const thumbJpg = path.join(ctx.workDir, `${series.slug}_${epSlug}.jpg`);

        const sliceCacheKey = await shortSha256(
          `portrait|${ep.sourceVideoUrlOrPath}|${ep.startTimeSeconds ?? 0}|${ep.maxDurationSeconds ?? 0}`,
        );
        const cachedSliceMp4 = path.join(ctx.cacheDir, `slice_${sliceCacheKey}.mp4`);

        let meta;
        if (existsSync(cachedSliceMp4)) {
          await copyFile(cachedSliceMp4, cleanMp4);
          meta = await inspectAndVerifyMedia(cleanMp4);
        } else if (
          canUseDirectHttpsRangeSlice(
            ep.sourceVideoUrlOrPath,
            ep.startTimeSeconds,
            ep.maxDurationSeconds,
          )
        ) {
          console.log(
            `[Curator] Streaming HTTP Range slice for '${series.title}' Ep ${ep.episodeNumber} (${ep.startTimeSeconds ?? 0}s + ${ep.maxDurationSeconds ?? 'end'}s)...`,
          );
          meta = await normalizeVideoToFaststartMp4({
            inputPath: ep.sourceVideoUrlOrPath,
            outputPath: cleanMp4,
            orientation: 'portrait',
            startTimeSeconds: ep.startTimeSeconds,
            maxDurationSeconds: ep.maxDurationSeconds,
          });
          await copyFile(cleanMp4, cachedSliceMp4);
        } else {
          const rawPath = await acquireSourceFile(ep.sourceVideoUrlOrPath, ctx.cacheDir);
          meta = await normalizeVideoToFaststartMp4({
            inputPath: rawPath,
            outputPath: cleanMp4,
            orientation: 'portrait',
            startTimeSeconds: ep.startTimeSeconds,
            maxDurationSeconds: ep.maxDurationSeconds,
          });
          await copyFile(cleanMp4, cachedSliceMp4);
        }

        await extractThumbnailJpeg(
          cleanMp4,
          thumbJpg,
          Math.min(4.0, meta.durationSeconds / 3),
          'portrait',
        );

        const videoKey = `series/${series.slug}/${epSlug}.mp4`;
        const thumbnailKey = `series/${series.slug}/${epSlug}.jpg`;
        await ctx.uploader.uploadFile(cleanMp4, videoKey, 'video/mp4');
        await ctx.uploader.uploadFile(thumbJpg, thumbnailKey, 'image/jpeg');

        if (ep.episodeNumber === 1) {
          await ctx.uploader.uploadFile(thumbJpg, seriesPosterKey, 'image/jpeg');
        }

        const resolvedCues = await acquireSubtitleCues(
          ep.sourceSubtitleUrlOrPath ?? series.sourceSubtitleUrlOrPath,
          ctx.cacheDir,
          ep.startTimeSeconds,
          ep.maxDurationSeconds,
          ep.subtitles,
        );

        let subtitleKey: string | null = null;
        if (resolvedCues.length > 0) {
          const vttPath = path.join(ctx.workDir, `${series.slug}_${epSlug}.vtt`);
          await writeFile(vttPath, buildWebVtt(resolvedCues), 'utf-8');
          subtitleKey = `series/${series.slug}/${epSlug}.vtt`;
          await ctx.uploader.uploadFile(vttPath, subtitleKey, 'text/vtt; charset=utf-8');
        }

        return {
          input: ep,
          videoKey,
          thumbnailKey,
          subtitleKey,
          width: meta.width,
          height: meta.height,
          durationSeconds: meta.durationSeconds,
          sizeBytes: meta.sizeBytes,
        };
      },
    );

    await sink.upsertSeries({
      slug: series.slug,
      title: series.title,
      synopsis: series.synopsis,
      genres: series.genres,
      releaseYear: series.releaseYear,
      posterKey: seriesPosterKey,
      totalEpisodes: sortedEpisodes.length,
      featured: Boolean(series.featured),
      licenseType: series.licenseType,
      licenseUrl: series.licenseUrl,
      creatorCredit: series.creatorCredit,
      sourceUrl: series.sourceUrl,
    });

    for (const ep of preparedEpisodes) {
      await sink.upsertEpisode(series.slug, {
        episodeNumber: ep.input.episodeNumber,
        title: ep.input.title,
        synopsis: ep.input.synopsis,
        durationSeconds: ep.durationSeconds,
        videoKey: ep.videoKey,
        thumbnailKey: ep.thumbnailKey,
        subtitleKey: ep.subtitleKey,
        width: ep.width,
        height: ep.height,
        sizeBytes: ep.sizeBytes,
      });
    }

    await sink.publishSeries(series.slug);
    console.log(
      `[Curator] Published Complete Drama Series '${series.title}' (${preparedEpisodes.length}/${preparedEpisodes.length} episodes).`,
    );
  }

  for (const movie of manifest.movies) {
    console.log(`\n[Curator] Processing Story Movie '${movie.title}'...`);
    const cleanMp4 = path.join(ctx.workDir, `movie_${movie.slug}.mp4`);
    const posterJpg = path.join(ctx.workDir, `movie_${movie.slug}_poster.jpg`);
    const backdropJpg = path.join(ctx.workDir, `movie_${movie.slug}_backdrop.jpg`);

    let meta;
    if (
      canUseDirectHttpsRangeSlice(
        movie.sourceVideoUrlOrPath,
        movie.startTimeSeconds,
        movie.maxDurationSeconds,
      )
    ) {
      const sliceCacheKey = await shortSha256(
        `landscape|${movie.sourceVideoUrlOrPath}|${movie.startTimeSeconds ?? 0}|${movie.maxDurationSeconds ?? 0}`,
      );
      const cachedMovieMp4 = path.join(ctx.cacheDir, `movie_slice_${sliceCacheKey}.mp4`);
      if (existsSync(cachedMovieMp4)) {
        await copyFile(cachedMovieMp4, cleanMp4);
        meta = await inspectAndVerifyMedia(cleanMp4);
      } else {
        console.log(
          `[Curator] Streaming HTTP Range cut for Movie '${movie.title}' (${movie.startTimeSeconds ?? 0}s + ${movie.maxDurationSeconds ?? 'end'}s)...`,
        );
        meta = await normalizeVideoToFaststartMp4({
          inputPath: movie.sourceVideoUrlOrPath,
          outputPath: cleanMp4,
          orientation: 'landscape',
          startTimeSeconds: movie.startTimeSeconds,
          maxDurationSeconds: movie.maxDurationSeconds,
        });
        await copyFile(cleanMp4, cachedMovieMp4);
      }
    } else {
      const rawPath = await acquireSourceFile(movie.sourceVideoUrlOrPath, ctx.cacheDir);
      meta = await normalizeVideoToFaststartMp4({
        inputPath: rawPath,
        outputPath: cleanMp4,
        orientation: 'landscape',
        startTimeSeconds: movie.startTimeSeconds,
        maxDurationSeconds: movie.maxDurationSeconds,
        fastRemuxIfCompatible: movie.fastRemuxIfCompatible ?? true,
      });
    }

    await extractThumbnailJpeg(
      cleanMp4,
      posterJpg,
      Math.min(18, meta.durationSeconds / 5),
      'landscape',
    );
    await extractThumbnailJpeg(
      cleanMp4,
      backdropJpg,
      Math.min(45, meta.durationSeconds / 3),
      'landscape',
    );

    const videoKey = `movies/${movie.slug}/feature.mp4`;
    const posterKey = `movies/${movie.slug}/poster.jpg`;
    const backdropKey = `movies/${movie.slug}/backdrop.jpg`;

    await ctx.uploader.uploadFile(cleanMp4, videoKey, 'video/mp4');
    await ctx.uploader.uploadFile(posterJpg, posterKey, 'image/jpeg');
    await ctx.uploader.uploadFile(backdropJpg, backdropKey, 'image/jpeg');

    const resolvedCues = await acquireSubtitleCues(
      movie.sourceSubtitleUrlOrPath,
      ctx.cacheDir,
      movie.startTimeSeconds,
      movie.maxDurationSeconds,
      movie.subtitles,
    );

    let subtitleKey: string | null = null;
    if (resolvedCues.length > 0) {
      const vttPath = path.join(ctx.workDir, `movie_${movie.slug}.vtt`);
      await writeFile(vttPath, buildWebVtt(resolvedCues), 'utf-8');
      subtitleKey = `movies/${movie.slug}/subtitles.vtt`;
      await ctx.uploader.uploadFile(vttPath, subtitleKey, 'text/vtt; charset=utf-8');
    }

    await sink.upsertMovie({
      slug: movie.slug,
      title: movie.title,
      synopsis: movie.synopsis,
      genres: movie.genres,
      releaseYear: movie.releaseYear,
      durationSeconds: meta.durationSeconds,
      posterKey,
      backdropKey,
      videoKey,
      subtitleKey,
      width: meta.width,
      height: meta.height,
      sizeBytes: meta.sizeBytes,
      status: 'published',
      featured: Boolean(movie.featured),
      licenseType: movie.licenseType,
      licenseUrl: movie.licenseUrl,
      creatorCredit: movie.creatorCredit,
      sourceUrl: movie.sourceUrl,
    });
    console.log(
      `[Curator] Published Story Movie '${movie.title}' (${meta.width}x${meta.height}, ${meta.durationSeconds}s).`,
    );
  }
}
