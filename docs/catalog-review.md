# Catalog review, 2026-12-26

## Existing samples

Hold all six works from release. For each, permission to edit, host, stream and provide offline copies remains unverified. The linked Internet Archive records have no license URL. The [manifesto](https://archive.org/details/the-pirate-cinema-manifesto) linked by five entries does not establish a grant for those films. Obtain a title-specific license or written permission covering each use before publishing.

The Archive metadata for each linked item lists English. Times are rounded from the specific file used by the [sample manifest](../tools/curator/manifests/open-license-seed.json). Caption availability refers to separate files in the item inventory. Embedded tracks were not checked. Short inline descriptions in the manifest do not establish dialogue coverage.

| Original work and source | Creator | Runtime | Captions | Sample use |
|---|---|---:|---|---|
| [My Boyfriend is a Superhero!? (Abigail A)](https://archive.org/details/my-boyfriend-is-a-superhero-abigail-a) | Hooroo Jackson | 1:32:02 | None listed | Series and movie |
| [Dread Club: Vampire's Verdict](https://archive.org/details/dread-club-vampires-verdict-2024) | Hooroo Jackson | 1:28:01 | SRT | Series and movie |
| [A Very Long Carriage Ride (2D)](https://archive.org/details/a-very-long-carriage-ride-2-d) | Hooroo Jackson | 1:22:31 | None listed | Series |
| [Window Seat](https://archive.org/details/window-seat-full-movie-july-23) | Hooroo Jackson | 1:01:54 | SRT | Series and movie |
| [Alternative Dimensions - The Movie](https://archive.org/details/alt-dim-movie-normalized) | Louis Iacoletti | 1:21:37 | None listed | Series |
| [Strings (randomized ending)](https://archive.org/details/strings-2026) | Hooroo Jackson | 1:14:20 | None listed | Movie |

All five series skip scenes. Each fourth excerpt ends before the original feature ends. The four movie cuts are limited to 12 minutes. Keep these entries as test fixtures only.

## Complete story trial

[Tears of Steel](https://mango.blender.org/about/) is a standalone English-language science fiction drama by Blender Foundation. There is one film and no episode sequence. The [official release](https://mango.blender.org/download/) provides the 720p MOV and English SRT used by the [trial manifest](../tools/curator/manifests/tears-of-steel.json). The film is distributed under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/), permitting adaptation and redistribution, including hosting, streaming and offline copies. Retain the full credits, creator, source, license link and notice of changes. The [V2529 cold start](movie-offline-check.md) showed the full attribution in Downloads with the API stopped and Wi-Fi on. Older downloads without recoverable credits now label missing information.

The isolated trial kept the breakup, replay, resolution, credits and final footage in original order. The source and output H.264 packet hashes matched across all 17,620 frames (1280 × 534, 734.167 seconds). MP3 dialogue audio was converted to AAC (734.093 seconds). All 76 WebVTT intervals matched the SRT. Stream and download tickets each served the first and last 128 bytes with HTTP 206. See the [final trial report](movie-trial-report.md) for device observations and the listener’s confirmation of clear dialogue and lip sync during streaming and saved playback.

### Resume the isolated trial

Use the worktree containing the prepared database and media under the ignored `tools/curator/.work/trial1` directory. From the repository root in PowerShell, start the API in a dedicated terminal. Use a new directory for a fresh trial.

```powershell
$trial = New-Item -ItemType Directory -Force tools/curator/.work/trial1
$env:SQLITE_PATH = Join-Path $trial trial.sqlite
$env:LOCAL_MEDIA_DIR = Join-Path $trial media
$env:STORAGE_MODE = 'local'
$env:PORT = '18787'
$env:CURATOR_ADMIN_TOKEN = [guid]::NewGuid().ToString()
$env:LOCAL_SIGNING_SECRET = [guid]::NewGuid().ToString()
$env:API_BASE_URL = 'http://127.0.0.1:18787'
$server = Start-Process node -ArgumentList '--import','tsx','src/dev-server.ts' -WorkingDirectory api -WindowStyle Hidden -PassThru
```

Once the health endpoint responds, check the catalog. Only ingest if the trial title is absent. Use the same terminal so both processes share the temporary token and storage paths.

```powershell
Invoke-RestMethod "$env:API_BASE_URL/v1/health"
Invoke-RestMethod "$env:API_BASE_URL/v1/catalog"
# For an empty trial only
npm --prefix tools/curator run ingest -- --manifest manifests/tears-of-steel.json
```

For the tested app URL `http://127.0.0.1:8787`, map phone port 8787 to host port 18787. Keep Wi-Fi on, remove the temporary mapping and stop the API before the offline cold start. Restore previous settings after testing. Stop the trial with `Stop-Process -Id $server.Id`. Do not run the sample seed command.
