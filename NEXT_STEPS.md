# Next session checklist

Read [HANDOFF.md](HANDOFF.md) for the local setup and test catalog limitations.

## After the V2529 Movie trial

The [Movie trial](docs/movie-trial-report.md) passed. Signed delivery worked and the full stream reached 12:14. The user confirmed clear dialogue and lip sync during streaming and saved playback. The saved Movie, credits and ending worked with the API stopped and Wi-Fi on.

- Keep the [six sample works](docs/catalog-review.md#existing-samples) on hold pending permission. No launch catalog size has been agreed.
- For repeat streaming checks, use a separate application ID while the regular app has a saved copy. For offline checks, keep Wi-Fi on for wireless debugging, stop the API and remove the trial port mapping before cold start. Full disconnection is untested and outside the revised scope.

## Verification before release

- In `api/`, run `npm run typecheck` and `npm test`. In `tools/curator/`, run `npm test`. In `mobile/`, run `flutter analyze` and `flutter test`. All passed on 2026-12-26 after the trial fixes.
- On the phone, check episode transitions, seeking, resume after restart, movie rotation, captions, interrupted downloads, Wi-Fi restrictions and offline playback after a cold start.
- Before cloud deployment, review admin access and purge behavior, measure storage and bandwidth, verify current pricing and configure D1 and private B2. Keep credentials out of Git. No cloud deployment has been confirmed.
