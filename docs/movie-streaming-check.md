# Tears of Steel streaming on V2529

2026-12-26, China Standard Time (UTC+8) · [Streaming trial #3](https://github.com/gvillaluz/ai-shorts-app/issues/3) · [Parent #1](https://github.com/gvillaluz/ai-shorts-app/issues/1)

Physical vivo V2529, Android 16.0, installed AIFlix `com.aiflix.app.aiflix` 1.0.0+1 (updated 11:12:36). The installed APK's source commit was unverified. API revision `5c7abd9` used a private copy of the prepared trial SQLite database and the existing trial1 media from [catalog review](catalog-review.md). No seed, ingestion, reinstall or data reset.

## Viewer checks

Times below are Movie positions unless marked as wall time. The reference is the 12:14.167 source, including credits and final footage. Catalog review previously matched all 17,620 output video packets to the source and all 76 English cue intervals to the SRT.

| Check | Expected | Observed on V2529 | Result |
| --- | --- | --- | --- |
| Browse and stream | Find and play the live Movie without signing in | Initially Browse showed OFFLINE CATALOG and sample titles. After Refresh Feed, Browse showed Tears of Steel, 12:14, 349.3 MB, CC. Tapping the Movie at about 12:06 wall time opened the rocket sequence and advanced through the breakup and title. No sign-in. Downloads had zero saved items. | Pass |
| Rotation and framing | Keep the 1280 × 534 picture intact | Portrait 1080 × 2392 became landscape 2392 × 1080. The rocket shot filled the width with about 41 black pixels above and below, consistent with a 2392 × 998 image despite the generic 16:9 Cinema label. | Pass |
| Opening captions | Show English cues at their WebVTT times | The player showed the memory-lock line at 00:50 (expected 00:50–00:53.5). | Pass |
| Seek and toggle | Change position both ways and refresh the cue | Paused at 01:29, scrubbed back to 00:34. The response about the robot hand matched the 00:34.5–00:36 cue at whole-second display precision. CC off removed it and CC on restored it at the same position. Scrubbed forward to 01:18, then used −10 to reach 01:08 and continued past 02:18. | Pass |
| Audible dialogue and lip sync | Hear clear speech aligned to the picture at opening, replay and resolution | The device session supplied pictures and text. Visual feedback alone cannot establish speaker output or audio sync. | Blocked |
| Restart and resume | Reopen from Browse near the paused position | After relaunch at 03:09, the first readable clock was 04:01 roughly 52 seconds after selection. Repeated at 05:23. The second relaunch timed out waiting for the device helper, but a fresh snapshot showed For You. Browse → Tears of Steel showed “Resumed from 05:23” at 05:23 and advanced to 05:24. | Pass |
| Replay captions | Follow the repeated scene after resuming | Memory overwrite appeared at 04:57 (04:56.5–04:58). The screen returned to Browse after the second restart for an undetermined reason. Reopening the featured title resumed at 05:27 with the space line (05:25–05:28). The conductor's “Vivacissimo!” appeared over the picture nearest 05:45.7 (05:45–05:46), Thom's apology began at 05:56, and “Nooooo!” appeared near 06:22.8 (06:21–06:23). | Pass |
| Resolution caption | Show the correct cue after seeking | After the natural end, sought back to 08:38. “The world's changed, Celia...” appeared (08:38–08:40). Returned to 12:12 and played to the end again. | Pass on seek |
| Story and ending | Reach the resolution, credits and final footage in source order | Played from the opening through the end across seeks and restarts. From 05:27 the player continued without further input affecting playback to 12:14 / 12:14 (100%). See sampled pictures below. | Pass |

## Picture comparison

Sampled the phone screen during playback. For approximate picture times, compared the upper 31 rows of 96 × 40 grayscale thumbnails after removing the phone's letterbox bars. Used the smallest mean absolute difference among nearby 24 fps frames of the source-matched trial MP4, excluding the lower area to avoid matching on captions. This identifies scenes and approximate cue alignment. It cannot prove frame-perfect playback or continuous audio.

| Approximate reference time | Matching phone picture |
| --- | --- |
| 06:55.7, 07:50.8, 08:37.8 | Bridge confrontation, action inside the building, then Thom facing the robot on the bridge |
| 09:25.3–09:30.5, 09:38.7 | Office exchange, wall breached, then the exterior with the robot |
| 09:55.4, 10:29.1, 11:09.8 | Ton Roosendaal producer card, costume and casting credits, then scrolling names |
| 11:40.9 | Blender Foundation, Blender Institute, Creative Commons Attribution 3.0 and www.tearsofsteel.org visible in frame |
| 11:58.8, 12:08.7 | Man among robot debris, then holding a drink. Picture went dark before the final clock reading. |

## Cleanup and outstanding check

The saved URL stayed at `http://127.0.0.1:8787`. Wireless debugging briefly disconnected before streaming. Reconnected and reinstated the temporary phone 8787 → host 18788 reverse mapping. At 12:24 wall time, exited the player, removed only this mapping, verified the original empty reverse list, stopped the trial API and verified no listener on 18788. Wi-Fi Only and default CC stayed enabled. Normal catalog refresh and Movie progress remain on the device. No downloads were added or deleted.

Keep #3 open for a listener to verify dialogue clarity and lip sync on V2529 at the opening, replay and resolution. The run included interruptions and sampled observations, not an uninterrupted human viewing.
