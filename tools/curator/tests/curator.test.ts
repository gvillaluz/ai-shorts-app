import assert from 'node:assert/strict';
import { execFile } from 'node:child_process';
import { mkdtempSync, rmSync, statSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { after, before, describe, it } from 'node:test';
import { promisify } from 'node:util';
import {
  extractThumbnailJpeg,
  inspectAndVerifyMedia,
  normalizeVideoToFaststartMp4,
  resolveBinary,
} from '../src/ffmpegPipeline.ts';
import { buildWebVtt } from '../src/ingestManifest.ts';

const execFileAsync = promisify(execFile);

describe('AIFlix Curator FFmpeg Sanitization Pipeline', () => {
  let workDir: string;
  let sampleVideoPath: string;

  before(async () => {
    workDir = mkdtempSync(path.join(tmpdir(), 'aiflix-curator-test-'));
    sampleVideoPath = path.join(workDir, 'raw_input.mp4');

    await execFileAsync(resolveBinary('ffmpeg'), [
      '-y',
      '-f',
      'lavfi',
      '-i',
      'testsrc=size=1280x720:rate=24',
      '-t',
      '2',
      '-pix_fmt',
      'yuv420p',
      sampleVideoPath,
    ]);
  });

  after(() => {
    if (workDir) {
      rmSync(workDir, { recursive: true, force: true });
    }
  });

  it('rejects non-video HTML or script payloads masquerading as .mp4', async () => {
    const fakeMp4 = path.join(workDir, 'malicious_embed.mp4');
    writeFileSync(fakeMp4, '<html><script>alert("adware")</script></html>', 'utf-8');

    await assert.rejects(async () => {
      await inspectAndVerifyMedia(fakeMp4);
    }, /Security rejection|Error/i);
  });

  it('normalizes video into portrait 9:16 and landscape 16:9 faststart MP4s with synthesized audio and thumbnails', async () => {
    const portraitOut = path.join(workDir, 'portrait.mp4');
    const portraitThumb = path.join(workDir, 'portrait.jpg');

    const portraitMeta = await normalizeVideoToFaststartMp4({
      inputPath: sampleVideoPath,
      outputPath: portraitOut,
      orientation: 'portrait',
    });

    assert.equal(portraitMeta.hasAudio, true);
    assert.ok(portraitMeta.height > portraitMeta.width, 'Portrait output should be 9:16 vertical');

    await extractThumbnailJpeg(portraitOut, portraitThumb, 0.5, 'portrait');
    assert.ok(statSync(portraitThumb).size > 100);

    const landscapeOut = path.join(workDir, 'landscape.mp4');
    const landscapeMeta = await normalizeVideoToFaststartMp4({
      inputPath: sampleVideoPath,
      outputPath: landscapeOut,
      orientation: 'landscape',
    });
    assert.ok(
      landscapeMeta.width > landscapeMeta.height,
      'Landscape output should be 16:9 widescreen',
    );
  });

  it('keeps the last video frame when real audio ends early', async () => {
    const inputPath = path.join(workDir, 'short-audio.mov');
    await execFileAsync(resolveBinary('ffmpeg'), [
      '-i', sampleVideoPath, '-f', 'lavfi', '-i', 'sine=duration=1',
      '-c:v', 'copy', '-c:a', 'mp3', inputPath,
    ]);
    for (const fastRemuxIfCompatible of [true, false]) {
      const outputPath = path.join(workDir, `full-${fastRemuxIfCompatible}.mp4`);
      const meta = await normalizeVideoToFaststartMp4({
        inputPath, outputPath, orientation: 'landscape', fastRemuxIfCompatible,
      });
      assert.equal(meta.audioCodec, 'aac');
      const { stdout } = await execFileAsync(resolveBinary('ffprobe'), [
        '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=nb_frames',
        '-of', 'csv=p=0', outputPath,
      ]);
      assert.equal(Number(stdout), 48);
    }
  });

  it('formats WebVTT closed caption files cleanly', () => {
    const vtt = buildWebVtt([
      { startSeconds: 0, endSeconds: 2.5, text: 'Transmission online.' },
    ]);
    assert.match(vtt, /^WEBVTT/);
    assert.match(vtt, /00:00:00\.000 --> 00:00:02\.500/);
  });
});
