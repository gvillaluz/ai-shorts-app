# Next session checklist

Read [HANDOFF.md](HANDOFF.md) for the local setup and test catalog limitations.

## First priority — verify the complete film on V2529

1. Resume the [isolated Tears of Steel trial](docs/catalog-review.md). The six sample sources remain on hold pending permission. Preserve the sample library.
2. Reconnect V2529. Wireless ADB dropped during testing. Check framing, dialogue, caption sync, the ending and credits. Verify attribution survives an offline cold start.
3. Expand only after verifying the first title. No launch catalog size has been agreed.

## Verification before release

- In `api/`, run `npm run typecheck` and `npm test`. In `tools/curator/`, run `npm test`. In `mobile/`, run `flutter analyze` and `flutter test`. All passed on 2026-12-26 after the trial fixes.
- On the phone, check episode transitions, seeking, resume after restart, movie rotation, captions, interrupted downloads, Wi-Fi restrictions and offline playback after a cold start.
- Before cloud deployment, review admin access and purge behavior, measure storage and bandwidth, verify current pricing and configure D1 and private B2. Keep credentials out of Git. No cloud deployment has been confirmed.
