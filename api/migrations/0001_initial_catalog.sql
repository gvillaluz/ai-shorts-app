-- AIFlix Catalog & Quota Schema (Cloudflare D1 / SQLite)

CREATE TABLE IF NOT EXISTS series (
  id TEXT PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  synopsis TEXT NOT NULL,
  genres_json TEXT NOT NULL DEFAULT '[]',
  release_year INTEGER NOT NULL,
  poster_key TEXT NOT NULL,
  total_episodes INTEGER NOT NULL CHECK (total_episodes >= 1),
  status TEXT NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'published')),
  license_type TEXT NOT NULL,
  license_url TEXT NOT NULL,
  creator_credit TEXT NOT NULL,
  source_url TEXT NOT NULL DEFAULT '',
  featured INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_series_status_created ON series(status, featured DESC, created_at DESC);

CREATE TABLE IF NOT EXISTS episodes (
  id TEXT PRIMARY KEY,
  series_id TEXT NOT NULL REFERENCES series(id) ON DELETE CASCADE,
  episode_number INTEGER NOT NULL CHECK (episode_number >= 1),
  title TEXT NOT NULL,
  synopsis TEXT NOT NULL DEFAULT '',
  duration_seconds INTEGER NOT NULL CHECK (duration_seconds >= 1),
  video_key TEXT NOT NULL,
  thumbnail_key TEXT NOT NULL,
  subtitle_key TEXT,
  width INTEGER NOT NULL DEFAULT 1080,
  height INTEGER NOT NULL DEFAULT 1920,
  size_bytes INTEGER NOT NULL CHECK (size_bytes >= 1),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  UNIQUE(series_id, episode_number)
);

CREATE INDEX IF NOT EXISTS idx_episodes_series_num ON episodes(series_id, episode_number ASC);

CREATE TABLE IF NOT EXISTS movies (
  id TEXT PRIMARY KEY,
  slug TEXT NOT NULL UNIQUE,
  title TEXT NOT NULL,
  synopsis TEXT NOT NULL,
  genres_json TEXT NOT NULL DEFAULT '[]',
  release_year INTEGER NOT NULL,
  duration_seconds INTEGER NOT NULL CHECK (duration_seconds >= 1),
  poster_key TEXT NOT NULL,
  backdrop_key TEXT NOT NULL,
  video_key TEXT NOT NULL,
  subtitle_key TEXT,
  width INTEGER NOT NULL DEFAULT 1920,
  height INTEGER NOT NULL DEFAULT 1080,
  size_bytes INTEGER NOT NULL CHECK (size_bytes >= 1),
  status TEXT NOT NULL DEFAULT 'published' CHECK (status IN ('draft', 'published')),
  license_type TEXT NOT NULL,
  license_url TEXT NOT NULL,
  creator_credit TEXT NOT NULL,
  source_url TEXT NOT NULL DEFAULT '',
  featured INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))
);

CREATE INDEX IF NOT EXISTS idx_movies_status_created ON movies(status, featured DESC, created_at DESC);

CREATE TABLE IF NOT EXISTS daily_rate_limits (
  client_key TEXT NOT NULL,
  day_utc TEXT NOT NULL,
  ticket_count INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ', 'now')),
  PRIMARY KEY (client_key, day_utc)
);
