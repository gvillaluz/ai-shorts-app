# AIFlix session handoff

Last updated 2026-12-26. Start here, then read [NEXT_STEPS.md](NEXT_STEPS.md).

## Product and current state

The goal is free, ad-free viewing without an account. Viewers want voiced dramas with recurring characters, connected episodes and a real ending. Prioritize romance and family betrayal, revenge and mystery, supernatural fantasy and character-driven sci-fi. Support vertical series and landscape movies with offline downloads. Default downloads to Wi-Fi with cellular opt-in.

The Flutter prototype was last launched on a physical Android V2529 over wireless debugging. Prefer that phone over the emulator. Recheck the connection and server each session. Cloud deployment and iOS testing remain unverified.

## What is on this PC

The local test library has 24 MP4s drawn from six sources. Five series each contain four excerpts lasting 72–75 seconds. Four movie entries are capped at 12 minutes. Three sources appear in both formats. These samples skip scenes. Neither story completeness nor redistribution rights have been established. The manifest filename is not evidence of a license.

Git excludes the SQLite database in `api/.local-data/` and media in `api/.local-media/`. A fresh clone needs its own authorized media. Preserve the existing library. **The seed command defaults to purging the catalog and deleting local series and movie directories.** Back up both directories before any replacement.

## Resume on Windows

Start each terminal in the repository root. Use Node with native TypeScript support, Flutter and Android SDK platform tools. The curator also needs ffmpeg and ffprobe.

1. Check `Invoke-RestMethod http://127.0.0.1:8787/v1/health`. If offline, run `Set-Location api`, then `npm ci` if dependencies are missing, then `npm run dev`.
2. In a second PowerShell terminal, check `Invoke-RestMethod http://127.0.0.1:8787/v1/catalog`. Confirm the phone is paired and online before running the following commands.

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb devices -l
$device = Read-Host 'Enter the current V2529 device ID shown above'
& $adb -s $device reverse tcp:8787 tcp:8787
Set-Location mobile
flutter pub get
flutter run -d $device
```

The wireless port can change. Recreate the reverse mapping after reconnecting. A saved API URL in app settings takes precedence over the default `http://127.0.0.1:8787`.

## Code map

- `mobile/lib/` contains Flutter screens, playback, SQLite state and download management.
- `api/src/` uses Hono routes, TypeScript service classes and repositories. Keep the three layers readable. Local development uses SQLite and range requests. The cloud design uses Workers, D1 and private B2 signed URLs.
- `tools/curator/src/` handles ingestion, FFmpeg encoding and publishing. Inspect [the test manifest](tools/curator/manifests/open-license-seed.json) for source links and cut times.
- [Glossary](GLOSSARY.md) and [architecture decisions](docs/adr/) explain the intended behavior.
