# Run a TypeScript Hono catalog API on Cloudflare Workers and D1

The catalog and URL-signing backend runs on **Cloudflare Workers** with **Cloudflare D1 (SQLite)** using **TypeScript and Hono**, structured into clean, idiomatic Node.js layers (`Routes/Middlewares` -> `Services` -> `Repositories/Signers`) without C#-style interface boilerplate. Because video files stream directly from Backblaze B2, the backend only handles JSON metadata, rate limiting, and SigV4 URL presigning—fitting well inside Cloudflare's `$0/month` free tier with `~0-5 ms` wake times and a built-in database that never pauses or expires.

## Considered Options

- **Laravel (PHP) or ASP.NET Core (.NET) in Docker on Render Free Tier**: Rejected because `$0/month` no-card Docker hosts spin containers down after 15 minutes of inactivity (causing 50-60 second cold starts when a **Viewer** opens the mobile app), and Render's free Postgres databases expire after 30 days.
- **FastAPI (Python) on Vercel Hobby + Neon Free Postgres**: Viable `$0/month` runner-up, rejected in favor of Workers + D1 to keep compute and database on a single zero-cold-start platform (`~0-5 ms` vs `~1-2 s` Python/Neon wake latency).
