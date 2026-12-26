# Tears of Steel trial · 2026-12-26

**[Movie trial #1](https://github.com/gvillaluz/ai-shorts-app/issues/1) passed within the revised scope.** Both journeys reached 12:14 with credits and final footage in source order at sampled positions. The listener confirmed clear dialogue and lip sync on both paths. The revised offline trial requires Wi-Fi on and the API stopped. A fully disconnected launch is untested and outside scope.

## Live evidence for [#6](https://github.com/gvillaluz/ai-shorts-app/issues/6)

Wall times use UTC+08:00. Playback positions use minutes and seconds. All phone sessions used a physical vivo V2529 running Android 16 and AIFlix 1.0.0+1. The linked records include individual observations against the [isolated reference](catalog-review.md#complete-story-trial).

| Journey and build | Expected | Observed | Verdict |
| --- | --- | --- | --- |
| [API #2](movie-api-check.md) · 12:03:24 · Windows, Node 26.13.0, `5c7abd9` | Healthy catalog, valid signed stream and download tickets, exact ranges and captions | Both intents returned 206 with matching first and last 128-byte ranges of 366,236,402 bytes and all 76 English cues. Health, catalog and tickets returned 200. | Pass |
| [Streaming #3](movie-streaming-check.md) · about 12:06–12:24 · APK updated 11:12:36, source revision unknown | Play from Browse in landscape, preserve framing, seek, toggle captions, resume and reach the complete ending with synchronized dialogue | Frame fit the screen. CC toggled at 00:34, resume showed 05:23 and replay and resolution cues matched near 06:23 and 08:38. Playback ran from 05:27 to 12:14 without further input, including credits and the final drink shot. | Visual checks passed across seeks and restarts. |
| [Offline Download #5](movie-offline-check.md) · 12:27–12:39 · debug APK `be4fabe` including `486134d` | Save over Wi-Fi, cold start with Wi-Fi on, API stopped and no fresh ticket, read attribution and play through the ending with captions and synchronized dialogue | With API stopped and mapping removed, Downloads showed the saved Movie, Blender Foundation, source and CC BY 3.0 links and conversion notice. Seeking and CC worked at sampled positions. Playback continued from 08:38 through credits and final footage to 100%. | Pass with API stopped and Wi-Fi on. |

## Review retest with app source `8b266ff`

- **12:51–12:54, [regular APK](movie-offline-check.md#review-retest-on-v2529-android-16).** With Wi-Fi on and the API stopped, the saved Movie survived upgrade and cold start. All credits and links were readable. Offline playback showed English captions and reached 100% after a seek.
- **12:55–13:09, [temporary package](movie-streaming-check.md#review-retest-on-an-identified-build).** The regular app prefers local playback. A separate application ID enabled a genuine stream without deleting the saved Movie. Playback resumed consistently with the 00:29 pause and reached 12:14 without seeking. Sampled pictures matched the source through the credits and final footage. Both check records include APK hashes.

## Listener confirmation

The user confirmed clear dialogue and matching lip movements on V2529 during both streaming (#3) and saved playback (#5). This resolves the audio checks for both journeys. The device sessions supplied only images and text. The listener did not identify an APK or report individual scene times, so the confirmation applies to each playback mode overall.

## Final regression and cleanup

At 12:58–12:59 the Windows review run used the app source at `8b266ff`. The API and Curator code were unchanged since `5c7abd9`.

| Directory | Command | Result |
| --- | --- | --- |
| `api` | `npm run typecheck` | Pass |
| `api` | `npm test` | 4/4 passed |
| `tools/curator` | `npm test` | 4/4 passed |
| `mobile` | `flutter analyze --no-pub` | No issues |
| `mobile` | `flutter test --no-pub --reporter expanded` | 9/9 passed, including cached Browse and Downloads with legacy defaults beside a real CC BY URL, newly saved credits, catalog replacement and restart |

The device records confirm the original loopback URL on port 8787, Wi-Fi Only, default captions, unchanged connectivity and an empty reverse list. The saved Movie and watch history remain. Neither host port 18787 nor 18788 had a listener at final review. All live runs used isolated trial storage. No seed or ingestion ran and the sample library was preserved.
