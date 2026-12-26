import { execFile } from 'node:child_process';
import { existsSync, readdirSync, renameSync, statSync } from 'node:fs';
import path from 'node:path';
import { promisify } from 'node:util';
import { fileURLToPath } from 'node:url';

const execFileAsync = promisify(execFile);
const currentDir = path.dirname(fileURLToPath(import.meta.url));
const curatorRoot = path.resolve(currentDir, '..');

export interface ProbedVideoMetadata {
  width: number;
  height: number;
  durationSeconds: number;
  sizeBytes: number;
  hasAudio: boolean;
  videoCodec: string;
  audioCodec?: string;
}

export interface NormalizeVideoOptions {
  inputPath: string;
  outputPath: string;
  orientation: 'portrait' | 'landscape';
  startTimeSeconds?: number;
  maxDurationSeconds?: number;
  fastRemuxIfCompatible?: boolean;
}

export function resolveBinary(binaryName: 'ffmpeg' | 'ffprobe'): string {
  const exe = process.platform === 'win32' ? `${binaryName}.exe` : binaryName;
  const localAppData = process.env.LOCALAPPDATA ?? '';

  if (localAppData) {
    const wingetLink = path.join(localAppData, 'Microsoft', 'WinGet', 'Links', exe);
    if (existsSync(wingetLink)) {
      return wingetLink;
    }

    const packagesDir = path.join(localAppData, 'Microsoft', 'WinGet', 'Packages');
    if (existsSync(packagesDir)) {
      for (const entry of readdirSync(packagesDir)) {
        if (entry.startsWith('Gyan.FFmpeg')) {
          const pkgRoot = path.join(packagesDir, entry);
          for (const sub of readdirSync(pkgRoot)) {
            const candidate = path.join(pkgRoot, sub, 'bin', exe);
            if (existsSync(candidate)) {
              return candidate;
            }
          }
        }
      }
    }
  }

  return binaryName;
}

export function resolveYtDlpBinary(): string {
  const exe = process.platform === 'win32' ? 'yt-dlp.exe' : 'yt-dlp';
  const bundled = path.join(curatorRoot, '.bin', exe);
  if (existsSync(bundled)) {
    return bundled;
  }

  const localAppData = process.env.LOCALAPPDATA ?? '';
  if (localAppData) {
    const wingetLink = path.join(localAppData, 'Microsoft', 'WinGet', 'Links', exe);
    if (existsSync(wingetLink)) {
      return wingetLink;
    }
  }
  return 'yt-dlp';
}

export async function inspectAndVerifyMedia(filePath: string): Promise<ProbedVideoMetadata> {
  const ffprobeBin = resolveBinary('ffprobe');
  const { stdout } = await execFileAsync(
    ffprobeBin,
    [
      '-v',
      'error',
      '-show_entries',
      'format=format_name,duration,size',
      '-show_entries',
      'stream=codec_type,codec_name,width,height',
      '-of',
      'json',
      filePath,
    ],
    { timeout: 30_000, maxBuffer: 4 * 1024 * 1024 },
  );

  const parsed = JSON.parse(stdout) as {
    streams?: Array<{
      codec_type?: string;
      codec_name?: string;
      width?: number;
      height?: number;
    }>;
    format?: {
      format_name?: string;
      duration?: string;
      size?: string;
    };
  };

  const streams = parsed.streams ?? [];
  const videoStream = streams.find((s) => s.codec_type === 'video');
  if (!videoStream || !videoStream.width || !videoStream.height) {
    throw new Error(`Security rejection: '${filePath}' does not contain a valid video stream.`);
  }

  if (videoStream.width < 120 || videoStream.height < 120) {
    throw new Error(
      `Security rejection: video dimensions ${videoStream.width}x${videoStream.height} are invalid.`,
    );
  }

  const rawDuration = Number(parsed.format?.duration ?? '0');
  if (!Number.isFinite(rawDuration) || rawDuration < 0.5) {
    throw new Error(`Security rejection: '${filePath}' has invalid duration (${rawDuration}).`);
  }

  const audioStream = streams.find((s) => s.codec_type === 'audio');
  const hasAudio = Boolean(audioStream);
  const sizeBytes = statSync(filePath).size;

  return {
    width: Number(videoStream.width),
    height: Number(videoStream.height),
    durationSeconds: Math.max(1, Math.round(rawDuration)),
    sizeBytes,
    hasAudio,
    videoCodec: videoStream.codec_name ?? 'unknown',
    audioCodec: audioStream?.codec_name,
  };
}

async function ensureStereoAudioTrack(outputPath: string): Promise<ProbedVideoMetadata> {
  const meta = await inspectAndVerifyMedia(outputPath);
  if (meta.hasAudio) {
    return meta;
  }

  const ffmpegBin = resolveBinary('ffmpeg');
  const tempWithAudio = `${outputPath}.withaudio.mp4`;
  await execFileAsync(
    ffmpegBin,
    [
      '-y',
      '-i',
      outputPath,
      '-f',
      'lavfi',
      '-i',
      'anullsrc=channel_layout=stereo:sample_rate=44100',
      '-map',
      '0:v:0',
      '-map',
      '1:a:0',
      '-map_metadata',
      '-1',
      '-c:v',
      'copy',
      '-c:a',
      'aac',
      '-b:a',
      '128k',
      '-shortest',
      '-movflags',
      '+faststart',
      tempWithAudio,
    ],
    { timeout: 5 * 60_000, maxBuffer: 8 * 1024 * 1024 },
  );
  renameSync(tempWithAudio, outputPath);
  return inspectAndVerifyMedia(outputPath);
}

export async function normalizeVideoToFaststartMp4(
  options: NormalizeVideoOptions,
): Promise<ProbedVideoMetadata> {
  const ffmpegBin = resolveBinary('ffmpeg');
  const isRemoteHttps = /^https:\/\//i.test(options.inputPath);

  // Preserve up to 1080p without artificially upscaling lower-resolution sources
  const vfFilter =
    options.orientation === 'portrait'
      ? "crop='trunc(min(iw,ih*9/16)/2)*2':'trunc(min(ih,iw*16/9)/2)*2',scale='min(1080,iw)':-2"
      : "scale='min(1920,iw)':-2,pad='ceil(iw/2)*2':'ceil(ih/2)*2'";

  if (isRemoteHttps) {
    const remoteArgs: string[] = ['-y'];
    if (options.startTimeSeconds && options.startTimeSeconds > 0) {
      remoteArgs.push('-ss', String(options.startTimeSeconds));
    }
    remoteArgs.push('-i', options.inputPath);
    if (options.maxDurationSeconds && options.maxDurationSeconds > 0) {
      remoteArgs.push('-t', String(options.maxDurationSeconds));
    }
    remoteArgs.push(
      '-map',
      '0:v:0',
      '-map',
      '0:a:0?',
      '-map_metadata',
      '-1',
      '-dn',
      '-vf',
      vfFilter,
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-crf',
      '23',
      '-pix_fmt',
      'yuv420p',
      '-c:a',
      'aac',
      '-b:a',
      '128k',
      '-movflags',
      '+faststart',
      options.outputPath,
    );

    await execFileAsync(ffmpegBin, remoteArgs, {
      timeout: 15 * 60_000,
      maxBuffer: 8 * 1024 * 1024,
    });

    return ensureStereoAudioTrack(options.outputPath);
  }

  const probedInput = await inspectAndVerifyMedia(options.inputPath);
  const noTimeSlice = !options.startTimeSeconds && !options.maxDurationSeconds;

  // Preserve full-length H.264 video even when the audio needs conversion.
  if (
    options.fastRemuxIfCompatible &&
    options.orientation === 'landscape' &&
    noTimeSlice &&
    probedInput.videoCodec === 'h264' &&
    probedInput.hasAudio &&
    probedInput.width <= 1920 &&
    probedInput.height <= 1080 &&
    probedInput.width >= probedInput.height
  ) {
    await execFileAsync(
      ffmpegBin,
      [
        '-y',
        '-i',
        options.inputPath,
        '-map',
        '0:v:0',
        '-map',
        '0:a:0',
        '-map_metadata',
        '-1',
        '-dn',
        '-c:v',
        'copy',
        ...(probedInput.audioCodec === 'aac'
          ? ['-c:a', 'copy']
          : ['-c:a', 'aac', '-b:a', '128k']),
        '-movflags',
        '+faststart',
        options.outputPath,
      ],
      { timeout: 10 * 60_000, maxBuffer: 8 * 1024 * 1024 },
    );
    return inspectAndVerifyMedia(options.outputPath);
  }

  const args: string[] = ['-y'];

  if (options.startTimeSeconds && options.startTimeSeconds > 0) {
    args.push('-ss', String(options.startTimeSeconds));
  }

  args.push('-i', options.inputPath);

  if (!probedInput.hasAudio) {
    args.push('-f', 'lavfi', '-i', 'anullsrc=channel_layout=stereo:sample_rate=44100');
  }

  if (options.maxDurationSeconds && options.maxDurationSeconds > 0) {
    args.push('-t', String(options.maxDurationSeconds));
  }

  args.push(
    '-map',
    '0:v:0',
    '-map',
    probedInput.hasAudio ? '0:a:0' : '1:a:0',
    '-map_metadata',
    '-1',
    '-dn',
    '-vf',
    vfFilter,
    '-c:v',
    'libx264',
    '-preset',
    'veryfast',
    '-crf',
    '23',
    '-pix_fmt',
    'yuv420p',
    '-c:a',
    'aac',
    '-b:a',
    '128k',
    // Only synthesized silence is infinite. Real audio can end before the credits.
    ...(probedInput.hasAudio ? [] : ['-shortest']),
    '-movflags',
    '+faststart',
    options.outputPath,
  );

  await execFileAsync(ffmpegBin, args, {
    timeout: 15 * 60_000,
    maxBuffer: 8 * 1024 * 1024,
  });

  return inspectAndVerifyMedia(options.outputPath);
}

export async function extractThumbnailJpeg(
  videoPath: string,
  outputJpegPath: string,
  seekSeconds: number,
  orientation: 'portrait' | 'landscape',
): Promise<void> {
  const ffmpegBin = resolveBinary('ffmpeg');
  const scaleFilter =
    orientation === 'portrait' ? "scale='min(720,iw)':-2" : "scale='min(1280,iw)':-2";

  await execFileAsync(
    ffmpegBin,
    [
      '-y',
      '-ss',
      String(Math.max(0.2, seekSeconds)),
      '-i',
      videoPath,
      '-frames:v',
      '1',
      '-vf',
      scaleFilter,
      '-q:v',
      '3',
      outputJpegPath,
    ],
    { timeout: 60_000 },
  );
}
