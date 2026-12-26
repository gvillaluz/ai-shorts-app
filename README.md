# AIFlix

Start with [the session handoff](HANDOFF.md) and [next steps](NEXT_STEPS.md). The current catalog contains test excerpts.

A **100% free, ad-free, zero-login** mobile streaming app for complete episodic AI **Series** (`9:16` vertical) and standalone AI **Movies** (`16:9` landscape viewport, original source aspect ratio preserved) with private in-app **Offline Downloads**.

- **Domain Glossary**: [GLOSSARY.md](./GLOSSARY.md)
- **Architectural Decision Records**:
  - [0001 — Private Backblaze B2 Media Delivery](./docs/adr/0001-private-backblaze-b2-media-delivery.md)
  - [0002 — Zero-Login Device-Local Viewer State](./docs/adr/0002-zero-login-device-local-viewer-state.md)
  - [0003 — Serverless Edge Catalog API (Hono + Cloudflare Workers & D1)](./docs/adr/0003-serverless-edge-catalog-api.md)

---

## Repository Structure

```text
/
├── GLOSSARY.md              # Canonical domain vocabulary
├── docs/adr/                # Architectural Decision Records (0001-0003)
├── api/                     # TypeScript + Hono catalog & presigned-URL API (Cloudflare Workers + D1)
├── tools/curator/           # FFmpeg transcoding, B2 upload and catalog ingestion
└── mobile/                  # Flutter (Android + iOS-ready) dark-first cinema mobile app
```

---

## Quickstart (Local Android Emulator / Local Dev Mode)

You can run the entire stack locally out of the box—even before creating Backblaze B2 or Cloudflare accounts:

### 1. Check the local catalog

Reuse existing local media and SQLite data when available. Fresh clones exclude both. The sample manifest describes 20 episode clips and four movie excerpts. Verify rights before ingestion. The seed command purges existing data by default.

### 2. Start the Local Catalog & Range-Streaming API

```powershell
cd api
npm ci
npm run dev
```

- Listens on `http://0.0.0.0:8787`
- For the default Android loopback URL, run `adb reverse tcp:8787 tcp:8787` with one device connected.

### 3. Run the Flutter Mobile App

```powershell
cd mobile
flutter run
```

---

## Deploying to the Cloud for `$0/Month` (24/7, Your PC Can Stay Off)

Once deployed, viewers stream and save **Offline Downloads** 24/7 directly from the cloud—your PC is only used when running `tools/curator` to upload new titles.

### 1. Private Backblaze B2 Bucket (`$0/mo` Free Tier: 10 GB Storage / 3× Egress)

1. Sign up at Backblaze B2 (no credit card required for the first 10 GB) and create a **Private** bucket (e.g., `aiflix-private-media`).
2. Create an Application Key restricted to that bucket and note `endpoint`, `region`, `keyId`, and `applicationKey`.

### 2. Cloudflare Workers + D1 (`$0/mo` Free Tier: 100k req/day, 5 GB SQLite)

```powershell
cd api
npx wrangler login
npx wrangler d1 create aiflix-db
# Paste the returned database_id into api/wrangler.toml

npx wrangler d1 migrations apply aiflix-db --remote

npx wrangler secret put B2_KEY_ID
npx wrangler secret put B2_APPLICATION_KEY
npx wrangler secret put CURATOR_ADMIN_TOKEN

npm run deploy
```

### 3. Upload Videos to Backblaze B2 & Publish via Curator CLI

Your PC runs `ffmpeg` locally ($0 cloud transcoding cost), uploads clean `.mp4`/`.jpg`/`.vtt` objects straight to your private Backblaze B2 bucket, and publishes metadata to your Cloudflare Worker (enforcing the **Complete Series** rule):

```powershell
cd tools/curator
$env:STORAGE_MODE="b2"
$env:B2_ENDPOINT="https://s3.us-west-004.backblazeb2.com"
$env:B2_REGION="us-west-004"
$env:B2_BUCKET="aiflix-private-media"
$env:B2_KEY_ID="your_key_id"
$env:B2_APPLICATION_KEY="your_app_key"
$env:API_BASE_URL="https://aiflix-api.your-subdomain.workers.dev"
$env:CURATOR_ADMIN_TOKEN="your_admin_secret"

# Use a manifest with verified distribution rights.
npm run ingest -- --manifest ./my-catalog.json
```

### 4. Build Production Android APK Pointing to Your Worker

```powershell
cd mobile
flutter build apk --release --dart-define=AIFLIX_API_URL=https://aiflix-api.your-subdomain.workers.dev
```
