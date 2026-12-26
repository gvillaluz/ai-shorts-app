# Tears of Steel signed delivery — PASS

2026-12-26 04:03:24 UTC · Windows host · Node v26.13.0 · API build `5c7abd9` · [Issue #2](https://github.com/gvillaluz/ai-shorts-app/issues/2)

I resumed the [isolated trial](catalog-review.md#resume-the-isolated-trial) on `127.0.0.1:18787` using the existing `trial1` database and media. No seed or ingestion ran. The sample library was untouched.

| Request | Expected | Observed |
| --- | --- | --- |
| GET `/v1/health` | 200, healthy | 200, `aiflix-api` reported `ok` |
| GET `/v1/catalog` | 200, Tears of Steel, 366,236,402 bytes | 200, Tears of Steel (`mov_8133b441c88642c1`), 366,236,402 bytes, subtitles available |

I sent separate JSON requests to `POST /v1/media/ticket` with `targetKind` set to `movie`, `targetId` from the catalog and the indicated `intent`. Both returned HTTP 200 with the expected Movie ID and byte count. I used each ticket's own video and subtitle URLs for these GETs.

| Request | Expected response | Stream observed | Download observed |
| --- | --- | --- | --- |
| `Range: bytes=0-127` | 206, 128 bytes | 206, 128 bytes | 206, 128 bytes |
| `Range: bytes=366236274-366236401` | 206, 128 bytes | 206, 128 bytes | 206, 128 bytes |
| English captions | 200, WebVTT, 76 matching cues | 200, `text/vtt`, 76/76 | 200, `text/vtt`, 76/76 |

Both intents returned the exact expected `Content-Range` values of `bytes 0-127/366236402` and `bytes 366236274-366236401/366236402`. Lengths above count received body bytes.

Both 4,228-byte WebVTT bodies matched `tools/curator/.work/movie_tears-of-steel.vtt` byte for byte. All 76 start and end times also matched the cached English `sub_3be62051fb3d6b17.srt` after normalizing decimal separators.

The server exited and port 18787 had no listener after the check. V2529 playback, caption sync and offline use remain unverified by this API check.
