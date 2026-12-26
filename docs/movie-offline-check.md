# Tears of Steel offline cold start on V2529

[Issue #5](https://github.com/gvillaluz/ai-shorts-app/issues/5) · 2026-12-26 · Times in UTC+08:00

**Pass within the revised scope.** The saved Movie and attribution worked after a cold start with the service stopped and the port mapping removed. The revised trial requires Wi-Fi to stay on for wireless debugging while the API is stopped. Full disconnection is untested and outside scope. The device session supplied images and text only. The user separately [confirmed](movie-trial-report.md#listener-confirmation) clear dialogue and lip sync during saved playback on V2529.

## Review retest on V2529, Android 16

At 12:51–12:54 I installed the regular debug APK over the existing package. Its app source matches `8b266ff` (the final amendment corrected only test file encoding). SHA-256 was `a95d6eb44b53a397cf0ef5694a85ac8b3e4a1c60c6aa2496615ad00bcfa11196`. I stopped the trial API before relaunch, confirmed no listener on 18787 and an empty reverse list, and kept Wi-Fi on.

- Downloads showed the existing 349.3 MB Movie ready offline, Wi-Fi Only and both previous Continue Watching entries. No new download was needed.
- Info & Credits showed the same Blender Foundation attribution, conversion notice and both complete URLs recorded below.
- Play Offline opened the rocket sequence in landscape with black bars. The player showed OFFLINE PLAYBACK and English dialogue at 00:25. After seeking to 12:01 it reached 12:14 / 12:14 and 100%. This was a playback spot check. The longer ending comparison below belongs to the first run.

## Original run on physical vivo V2529, Android 16.0

I installed the debug APK over the existing AIFlix package (`com.aiflix.app.aiflix`) without clearing data. I ran the API on port 18787 using a temporary copy of the isolated SQLite database and the existing trial media. No seed or ingestion ran.

| Wall time | Expected | Observed | Result |
| --- | --- | --- | --- |
| 12:27–12:29 | Stream on the updated build before saving | Downloads initially showed zero saved items, Wi-Fi Only and existing watch history. Browse opened the Movie in landscape, the opening showed English captions, and reopening showed “Resumed from 00:38”. | Pass, opening only |
| 12:30–12:31 | Complete a fresh Wi-Fi download | With the player paused, Download Movie Offline showed a download notification and then “Downloaded Offline”. | Pass |
| 12:31:28–12:31:57 | Relaunch with no trial service or fresh ticket | Closed AIFlix and confirmed no process remained. Removed phone 8787 → host 18787, stopped the API and verified no listener. Launched directly into the app and selected Downloads without tapping Refresh Feed. One item showed “Ready Offline · 12:14 · 349.3 MB”. | Pass with Wi-Fi on |
| 12:32:04–12:32:13 | Read all attribution from Downloads | Info & Credits visibly showed “Tears of Steel © Blender Foundation \| www.tearsofsteel.org”, “CC BY 3.0 (transcoded, English SRT converted to WebVTT)”, `https://creativecommons.org/licenses/by/3.0/` and `https://mango.blender.org/about/`. Both destinations were readable without opening a browser. | Pass |
| 12:32:27–12:34:38 | Play Offline, seek both ways and toggle English captions | The player showed OFFLINE PLAYBACK. From 02:19 I sought back to 00:24, switched CC off and on and saw the opening cue disappear and return. Forward seeks showed the expected breakup replay at 06:23 and resolution cues at 08:38 and 08:55. | Pass at sampled positions |
| 12:32–12:38 | Hear dialogue and verify lip sync | Caption timing and moving pictures were observable. Speaker output was unavailable. | Confirmed separately by the listener for saved playback overall |

## Ending comparison

**Pass on sampled pictures.** At 12:34:38 I resumed from 08:38 and left playback running without further seeks. The bridge and robot sequence led into the office exchange and exterior shot. At 12:38:14 the picture was black. Revealing the controls at 12:38:34 showed OFFLINE PLAYBACK, 12:14 / 12:14 and 100%.

I compared 15 nonblack screen samples to the source-matched trial MP4 from 08:30 onward. After cropping the phone's letterbox bars, I compared 96 × 40 grayscale thumbnails by minimum mean absolute pixel difference. These approximate Movie positions establish scene order. The samples cannot rule out individual dropped frames or missing credit lines.

| Approximate Movie time | Observed on the phone |
| --- | --- |
| 09:35.1, 09:49.3 | Exterior with robot, then blue mechanical animation |
| 10:02.5, 10:17.4, 10:30.6 | Music and sound, Blender development, costume and casting credits |
| 10:42.9, 10:56.0, 11:09.5, 11:22.9 | Developer acknowledgments, sponsors and scrolling names |
| 11:36.6, 11:44.4 | Blender Foundation support, then Blender Institute, Creative Commons Attribution 3.0 and www.tearsofsteel.org |
| 11:49.8, 11:58.4, 12:03.8, 12:09.3 | Robot debris, man seated among the parts, then holding his drink |

## Cleanup

At 12:38–12:39 Downloads still showed the new Movie ready offline alongside the original watch history. I left the saved copy in place. Settings confirmed the unchanged URL `http://127.0.0.1:8787`, Wi-Fi Only and default captions enabled. Connectivity stayed unchanged. The reverse list was empty again and port 18787 had no listener. No new substantial defect surfaced.

## Host checks

At 12:13 the Android debug build of AIFlix 1.0.0+1 from `be4fabe` (including attribution fix `486134d`) was ready. APK SHA-256 was `d26d165e1897c4d574c4fd2a5dff55cfc35e188cd90784daa5cc0a423f91218e`. Flutter analysis passed and all seven Flutter tests passed, including saved credits after catalog replacement and restart and legacy downloads with missing credits.

I used the existing [isolated trial](catalog-review.md#complete-story-trial) as the comparison reference. Its video frames previously matched the source. At 12:12–12:13, ffprobe reported 17,620 H.264 frames at 1280 × 534 over 734.167 seconds and 734.093 seconds of AAC audio. The following checkpoints come from its English WebVTT and sampled frames. These are expectations for phone playback.

| Movie time | Expected on V2529 |
| --- | --- |
| 00:23–00:24.5 | Opening dialogue addressing Thom. English captions should disappear and return when toggled. |
| 06:23–06:25 | Replay dialogue about a broken heart. Check sync after seeking forward and back. |
| 08:38–08:40 and 08:54–08:59 | Resolution dialogue addressing Celia followed by the memory overwrite announcement. |
| 09:25–09:27 and 09:40 | Indoor scene with the last caption, then outdoor footage by the machinery. |
| 10:05, 11:10 and 11:40 | Blue mechanical hand, scrolling names, then funding and production credits. Watch the full sequence for omissions. |
| 12:00–12:14 | Man seated among robot parts, holding a cup at 12:10, then black at 12:14. |
