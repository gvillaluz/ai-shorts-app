# Next session checklist

Read [HANDOFF.md](HANDOFF.md) for the local setup and test catalog limitations.

## First priority — complete stories

1. Inventory the six source works. Record creator, original title, source link, runtime, language, captions and evidence of permission for editing, hosting, streaming and offline copies. Flag missing permissions before publishing.
2. Find one authorized, voiced drama with a complete story. Compare its episode list and ending against the original. Preserve scene continuity, credits and dialogue. The current publish check can count episodes but cannot detect missing plot.
3. Prepare a separate manifest and test against isolated storage and a test database. Check framing, audio and caption timing on the V2529. Keep the sample library intact until replacement is ready.
4. Expand only after verifying the first title. No launch catalog size has been agreed.

## Verification before release

- In `api/`, run `npm run typecheck` and `npm test`. In `tools/curator/`, run `npm test`. In `mobile/`, run `flutter analyze` and `flutter test`. Earlier passes predate the latest ingestion changes.
- On the phone, check episode transitions, seeking, resume after restart, movie rotation, captions, interrupted downloads, Wi-Fi restrictions and offline playback after a cold start.
- Before cloud deployment, review admin access and purge behavior, measure storage and bandwidth, verify current pricing and configure D1 and private B2. Keep credentials out of Git. No cloud deployment has been confirmed.
