-- Prompt Gemini — Cloudflare D1 Database Schema
-- Tracks anonymous device analytics (country, city, device model, app version),
-- Pacific-time daily free quota (4 images/day), daily aggregates, and live remote config.

CREATE TABLE IF NOT EXISTS devices (
  device_id TEXT PRIMARY KEY,
  first_seen_at TEXT NOT NULL,
  last_seen_at TEXT NOT NULL,
  country TEXT NOT NULL DEFAULT 'XX',
  city TEXT NOT NULL DEFAULT '',
  device_model TEXT NOT NULL DEFAULT '',
  android_sdk INTEGER NOT NULL DEFAULT 0,
  abi TEXT NOT NULL DEFAULT '',
  app_version TEXT NOT NULL DEFAULT '',
  build_number INTEGER NOT NULL DEFAULT 0,
  app_lang TEXT NOT NULL DEFAULT 'ar',
  uses_personal_key INTEGER NOT NULL DEFAULT 0,
  total_extracts INTEGER NOT NULL DEFAULT 0,
  total_fusions INTEGER NOT NULL DEFAULT 0,
  total_refines INTEGER NOT NULL DEFAULT 0
);

CREATE INDEX IF NOT EXISTS idx_devices_last_seen ON devices (last_seen_at DESC);
CREATE INDEX IF NOT EXISTS idx_devices_country ON devices (country);

CREATE TABLE IF NOT EXISTS daily_quota (
  device_id TEXT NOT NULL,
  pacific_day TEXT NOT NULL,
  used_count INTEGER NOT NULL DEFAULT 0,
  updated_at TEXT NOT NULL,
  PRIMARY KEY (device_id, pacific_day)
);

CREATE INDEX IF NOT EXISTS idx_daily_quota_day ON daily_quota (pacific_day);

CREATE TABLE IF NOT EXISTS daily_device_activity (
  pacific_day TEXT NOT NULL,
  device_id TEXT NOT NULL,
  country TEXT NOT NULL DEFAULT 'XX',
  PRIMARY KEY (pacific_day, device_id)
);

CREATE TABLE IF NOT EXISTS daily_stats (
  pacific_day TEXT NOT NULL,
  country TEXT NOT NULL DEFAULT 'XX',
  active_devices INTEGER NOT NULL DEFAULT 0,
  extract_count INTEGER NOT NULL DEFAULT 0,
  fusion_count INTEGER NOT NULL DEFAULT 0,
  refine_count INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (pacific_day, country)
);

CREATE INDEX IF NOT EXISTS idx_daily_stats_day ON daily_stats (pacific_day DESC);

CREATE TABLE IF NOT EXISTS app_config (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_at TEXT NOT NULL
);
