# Next session checklist

Read [HANDOFF.md](HANDOFF.md) for the local setup and test catalog limitations.

## First priority — verify the complete film on V2529

1. Keep [the Movie trial](docs/movie-trial-report.md) open. Signed delivery passed. The saved Movie, credits and ending worked with the API stopped and Wi-Fi on.
2. Have a listener verify dialogue and lip sync on V2529 during streaming and saved playback at 00:23, 06:23 and 08:38. Check the full stream on the identified build. Only its opening was streamed during the offline trial.
3. A fully disconnected cold start remains untested. With the user's agreement, repeat the Downloads check with all network access unavailable and the API stopped. Restore prior settings afterward.
4. Defer expansion until verification is complete. Preserve the [six sample works](docs/catalog-review.md#existing-samples) on hold pending permission. No launch catalog size has been agreed.

## Verification before release

- In `api/`, run `npm run typecheck` and `npm test`. In `tools/curator/`, run `npm test`. In `mobile/`, run `flutter analyze` and `flutter test`. All passed on 2026-12-26 after the trial fixes.
- On the phone, check episode transitions, seeking, resume after restart, movie rotation, captions, interrupted downloads, Wi-Fi restrictions and offline playback after a cold start.
- Before cloud deployment, review admin access and purge behavior, measure storage and bandwidth, verify current pricing and configure D1 and private B2. Keep credentials out of Git. No cloud deployment has been confirmed.
