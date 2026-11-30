/**
 * Prompt Gemini — Cloudflare Worker + D1 Backend
 *
 * Engineered to Cloudflare Workers Best Practices:
 * - Zero module-level mutable request state
 * - Web Crypto SHA-256 + timingSafeEqual for admin authentication
 * - Structured JSON logging & Observability logs/traces ready
 * - ctx.waitUntil() for non-blocking edge cache writes
 * - Server-enforced Pacific Time (PST/PDT) daily free quota & silent multi-key rotation
 */

import { renderAdminDashboardHtml } from './dashboard.js';

const GEMINI_BASE = 'https://generativelanguage.googleapis.com/v1beta';
const MODEL_FALLBACK_CHAIN = [
  'gemini-2.5-flash',
  'gemini-3-flash-preview',
  'gemini-3.5-flash-lite',
  'gemini-flash-lite-latest',
  'gemini-2.5-flash-lite',
];
const MAX_PROXY_BODY_BYTES = 1350 * 1024; // ~1.35 MB (two 400KB base64 images + prompt JSON)

// ===================== Exact US Pacific Time (PST/PDT) =====================

function dstStartUtc(year) {
  const march1 = new Date(Date.UTC(year, 2, 1));
  const w = march1.getUTCDay();
  const firstSun = 1 + ((7 - w) % 7);
  return new Date(Date.UTC(year, 2, firstSun + 7, 10, 0, 0));
}

function dstEndUtc(year) {
  const nov1 = new Date(Date.UTC(year, 10, 1));
  const w = nov1.getUTCDay();
  const firstSun = 1 + ((7 - w) % 7);
  return new Date(Date.UTC(year, 10, firstSun, 9, 0, 0));
}

function isPacificDaylightTime(utcDate) {
  const y = utcDate.getUTCFullYear();
  return utcDate >= dstStartUtc(y) && utcDate < dstEndUtc(y);
}

function getPacificDayKey(now = new Date()) {
  const offsetHours = isPacificDaylightTime(now) ? -7 : -8;
  const wall = new Date(now.getTime() + offsetHours * 3600 * 1000);
  const y = String(wall.getUTCFullYear()).padStart(4, '0');
  const m = String(wall.getUTCMonth() + 1).padStart(2, '0');
  const d = String(wall.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${d}`;
}

function getNextPacificMidnightUtc(now = new Date()) {
  const offsetHours = isPacificDaylightTime(now) ? -7 : -8;
  const wall = new Date(now.getTime() + offsetHours * 3600 * 1000);
  const nextDay = new Date(Date.UTC(wall.getUTCFullYear(), wall.getUTCMonth(), wall.getUTCDate() + 1));
  const probe = new Date(Date.UTC(nextDay.getUTCFullYear(), nextDay.getUTCMonth(), nextDay.getUTCDate(), 8, 0, 0));
  const midnightOffset = isPacificDaylightTime(probe) ? -7 : -8;
  return new Date(Date.UTC(nextDay.getUTCFullYear(), nextDay.getUTCMonth(), nextDay.getUTCDate(), -midnightOffset, 0, 0));
}

// ===================== Security & Helpers =====================

function json(data, status = 200, extraHeaders = {}) {
  return new Response(JSON.stringify(data), {
    status,
    headers: {
      'Content-Type': 'application/json; charset=utf-8',
      'Cache-Control': 'no-store',
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Device-Id, X-App-Version, X-Build-Number',
      'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
      ...extraHeaders,
    },
  });
}

function getConfiguredGeminiKeys(env) {
  const raw = [];
  if (env.GEMINI_API_KEYS) {
    const str = String(env.GEMINI_API_KEYS).trim();
    if (str.startsWith('[')) {
      try {
        const arr = JSON.parse(str);
        if (Array.isArray(arr)) raw.push(...arr.map(String));
      } catch (_) {}
    } else {
      raw.push(...str.split(/[\r\n,;\s]+/));
    }
  }
  for (let i = 1; i <= 10; i++) {
    const k = env[`GEMINI_KEY_${i}`];
    if (k) raw.push(String(k));
  }
  const seen = new Set();
  const clean = [];
  for (const k of raw) {
    const t = k.trim();
    if (t && !seen.has(t)) {
      seen.add(t);
      clean.push(t);
    }
  }
  return clean;
}

function secureRandomIndex(length) {
  if (length <= 1) return 0;
  const buf = new Uint32Array(1);
  crypto.getRandomValues(buf);
  return buf[0] % length;
}

async function checkAdminAuth(request, env) {
  const expected = String(env.ADMIN_PASSWORD || '').trim();
  if (!expected) return false;
  const auth = request.headers.get('Authorization') || '';
  const provided = auth.startsWith('Bearer ') ? auth.slice(7).trim() : '';
  if (!provided) return false;

  const encoder = new TextEncoder();
  const [providedHash, expectedHash] = await Promise.all([
    crypto.subtle.digest('SHA-256', encoder.encode(provided)),
    crypto.subtle.digest('SHA-256', encoder.encode(expected)),
  ]);
  return crypto.subtle.timingSafeEqual(providedHash, expectedHash);
}

function sanitizeId(raw) {
  const s = String(raw || '').trim().replace(/[^a-zA-Z0-9_-]/g, '');
  return s.slice(0, 64);
}

function sanitizeModel(raw) {
  const clean = String(raw || '').replace(/^models\//, '').trim().toLowerCase();
  if (!clean || !clean.startsWith('gemini-') || !clean.includes('flash') || clean.length > 64) {
    return MODEL_FALLBACK_CHAIN[0];
  }
  return clean;
}

function classifyGeminiStatus(status, bodyText) {
  const low = String(bodyText || '').toLowerCase();
  if (
    status === 429 ||
    low.includes('resource_exhausted') ||
    low.includes('quota') ||
    low.includes('too many requests') ||
    low.includes('rate_limit') ||
    low.includes('rate limit')
  ) {
    const isDaily =
      low.includes('per_day') ||
      low.includes('perday') ||
      low.includes('per day') ||
      low.includes('daily') ||
      low.includes('rpd') ||
      low.includes('free_tier_requests');
    return isDaily ? 'api_daily_quota' : 'api_rate_limit';
  }
  if (status === 401 || status === 403 || low.includes('api_key_invalid') || low.includes('leaked')) {
    return 'invalid_key';
  }
  if (status === 404 || low.includes('not found') || low.includes('deprecated')) {
    return 'model_not_found';
  }
  if (status >= 500 || low.includes('overloaded') || low.includes('unavailable')) {
    return 'server_error';
  }
  return 'unknown';
}

async function loadAppConfig(env) {
  const cfg = {};
  if (!env.DB) return cfg;
  try {
    const rows = await env.DB.prepare('SELECT key, value FROM app_config').all();
    for (const r of rows.results || []) {
      cfg[r.key] = r.value;
    }
  } catch (_) {}
  return cfg;
}

function resolveDailyLimit(env, cfg) {
  const raw = parseInt(cfg.daily_free_limit || env.DAILY_FREE_LIMIT || '4', 10);
  return Number.isFinite(raw) && raw > 0 ? Math.min(raw, 100) : 4;
}

// ===================== GitHub Releases Auto-Update Lookup =====================

function pickApkForAbi(assets, abi) {
  if (!Array.isArray(assets) || assets.length === 0) return '';
  const apkAssets = assets.filter((a) => String(a.name || '').toLowerCase().endsWith('.apk'));
  if (apkAssets.length === 0) return '';

  const lowAbi = String(abi || '').toLowerCase();
  if (lowAbi.includes('arm64')) {
    const match = apkAssets.find((a) => a.name.toLowerCase().includes('arm64'));
    if (match) return match.browser_download_url;
  } else if (lowAbi.includes('armeabi') || lowAbi.includes('v7a')) {
    const match = apkAssets.find(
      (a) => a.name.toLowerCase().includes('armeabi') || a.name.toLowerCase().includes('v7a')
    );
    if (match) return match.browser_download_url;
  }

  const universal = apkAssets.find(
    (a) => a.name.toLowerCase().includes('universal') || a.name.toLowerCase() === 'app-release.apk'
  );
  return (universal || apkAssets[0]).browser_download_url || '';
}

async function fetchLatestGithubRelease(repo, ctx) {
  if (!repo) return null;
  const cacheKey = new Request(`https://cache.prompt-gemini.local/gh-release/${repo}`);
  const cache = caches.default;
  const cached = await cache.match(cacheKey);
  if (cached) {
    try {
      return await cached.json();
    } catch (_) {}
  }

  try {
    const resp = await fetch(`https://api.github.com/repos/${repo}/releases/latest`, {
      headers: {
        'User-Agent': 'PromptGemini-CloudflareWorker/1.0',
        Accept: 'application/vnd.github+json',
      },
    });
    if (!resp.ok) return null;
    const data = await resp.json();
    const out = {
      tag_name: String(data.tag_name || '').replace(/^v/i, ''),
      body: String(data.body || '').trim(),
      html_url: String(data.html_url || `https://github.com/${repo}/releases/latest`),
      assets: (data.assets || []).map((a) => ({
        name: a.name,
        browser_download_url: a.browser_download_url,
        size: a.size || 0,
      })),
    };
    const cacheResp = new Response(JSON.stringify(out), {
      headers: { 'Content-Type': 'application/json', 'Cache-Control': 'max-age=600' },
    });
    ctx.waitUntil(cache.put(cacheKey, cacheResp));
    return out;
  } catch (_) {
    return null;
  }
}

async function resolveUpdatePayload(env, cfg, abi, ctx) {
  const repo = String(env.GITHUB_REPO || 'Ahmedemaddx/PromptCraft-Gemini-Android').trim();
  const gh = await fetchLatestGithubRelease(repo, ctx);

  const latestVersion = (cfg.latest_version || gh?.tag_name || '').trim();
  const latestBuild = parseInt(cfg.latest_build || '0', 10) || 0;
  const forceUpdate = (cfg.force_update || env.FORCE_UPDATE || 'false') === 'true';

  let apkUrl = '';
  if (cfg.apk_universal_url) {
    apkUrl = cfg.apk_universal_url.trim();
  } else if (gh?.assets) {
    apkUrl = pickApkForAbi(gh.assets, abi);
  }

  return {
    latest_version: latestVersion,
    latest_build: latestBuild,
    force_update: forceUpdate,
    release_notes_ar: (cfg.release_notes_ar || gh?.body || '').trim(),
    release_notes_en: (cfg.release_notes_en || gh?.body || '').trim(),
    apk_url: apkUrl,
    fallback_url: gh?.html_url || `https://github.com/${repo}/releases/latest`,
  };
}

// ===================== Analytics & Quota D1 Queries =====================

async function recordDevicePresence(
  env,
  { deviceId, country, city, deviceModel, androidSdk, abi, appVersion, buildNumber, lang, usesPersonalKey, pacificDay }
) {
  if (!env.DB || !deviceId) return;
  const nowIso = new Date().toISOString();

  await env.DB.prepare(
    `INSERT INTO devices (device_id, first_seen_at, last_seen_at, country, city, device_model, android_sdk, abi, app_version, build_number, app_lang, uses_personal_key)
     VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
     ON CONFLICT(device_id) DO UPDATE SET
       last_seen_at = excluded.last_seen_at,
       country = CASE WHEN excluded.country != 'XX' THEN excluded.country ELSE devices.country END,
       city = CASE WHEN excluded.city != '' THEN excluded.city ELSE devices.city END,
       device_model = CASE WHEN excluded.device_model != '' THEN excluded.device_model ELSE devices.device_model END,
       android_sdk = CASE WHEN excluded.android_sdk > 0 THEN excluded.android_sdk ELSE devices.android_sdk END,
       abi = CASE WHEN excluded.abi != '' THEN excluded.abi ELSE devices.abi END,
       app_version = CASE WHEN excluded.app_version != '' THEN excluded.app_version ELSE devices.app_version END,
       build_number = CASE WHEN excluded.build_number > 0 THEN excluded.build_number ELSE devices.build_number END,
       app_lang = CASE WHEN ? != '' THEN ? ELSE devices.app_lang END,
       uses_personal_key = excluded.uses_personal_key`
  )
    .bind(
      deviceId,
      nowIso,
      nowIso,
      country,
      city,
      deviceModel,
      androidSdk,
      abi,
      appVersion,
      buildNumber,
      lang || 'ar',
      usesPersonalKey ? 1 : 0,
      lang || '',
      lang || ''
    )
    .run();

  const act = await env.DB.prepare(
    `INSERT OR IGNORE INTO daily_device_activity (pacific_day, device_id, country) VALUES (?, ?, ?)`
  )
    .bind(pacificDay, deviceId, country)
    .run();

  if ((act.meta?.changes || 0) > 0) {
    await env.DB.prepare(
      `INSERT INTO daily_stats (pacific_day, country, active_devices) VALUES (?, ?, 1)
       ON CONFLICT(pacific_day, country) DO UPDATE SET active_devices = active_devices + 1`
    )
      .bind(pacificDay, country)
      .run();
  }
}

async function recordActionCount(env, { deviceId, country, pacificDay, action }) {
  if (!env.DB || !deviceId) return;
  const col =
    action === 'fusion' ? 'fusion_count' : action === 'refine' ? 'refine_count' : 'extract_count';
  const devCol =
    action === 'fusion' ? 'total_fusions' : action === 'refine' ? 'total_refines' : 'total_extracts';

  await env.DB.prepare(
    `UPDATE devices SET ${devCol} = ${devCol} + 1, last_seen_at = ? WHERE device_id = ?`
  )
    .bind(new Date().toISOString(), deviceId)
    .run();

  await env.DB.prepare(
    `INSERT INTO daily_stats (pacific_day, country, ${col}) VALUES (?, ?, 1)
     ON CONFLICT(pacific_day, country) DO UPDATE SET ${col} = ${col} + 1`
  )
    .bind(pacificDay, country)
    .run();
}

async function getDeviceQuotaUsed(env, deviceId, pacificDay) {
  if (!env.DB || !deviceId) return 0;
  const row = await env.DB.prepare(
    'SELECT used_count FROM daily_quota WHERE device_id = ? AND pacific_day = ?'
  )
    .bind(deviceId, pacificDay)
    .first();
  return row ? Number(row.used_count || 0) : 0;
}

async function incrementDeviceQuota(env, deviceId, pacificDay) {
  if (!env.DB || !deviceId) return 1;
  await env.DB.prepare(
    `INSERT INTO daily_quota (device_id, pacific_day, used_count, updated_at)
     VALUES (?, ?, 1, ?)
     ON CONFLICT(device_id, pacific_day) DO UPDATE SET
       used_count = used_count + 1,
       updated_at = excluded.updated_at`
  )
    .bind(deviceId, pacificDay, new Date().toISOString())
    .run();
  return getDeviceQuotaUsed(env, deviceId, pacificDay);
}

// ===================== Route Handlers =====================

async function handleBootstrap(request, env, ctx) {
  let body = {};
  try {
    body = await request.json();
  } catch (_) {}

  const deviceId = sanitizeId(body.device_id || request.headers.get('X-Device-Id'));
  const country = String(request.cf?.country || 'XX').toUpperCase().slice(0, 4);
  const city = String(request.cf?.city || '').slice(0, 64);
  const deviceModel = String(body.device_model || '').slice(0, 80);
  const androidSdk = parseInt(body.android_sdk || '0', 10) || 0;
  const abi = String(body.abi || '').slice(0, 32);
  const appVersion = String(body.app_version || '').slice(0, 24);
  const buildNumber = parseInt(body.build_number || '0', 10) || 0;
  const lang = body.lang === 'en' ? 'en' : 'ar';
  const usesPersonalKey = Boolean(body.uses_personal_key);

  const now = new Date();
  const pacificDay = getPacificDayKey(now);
  const nextResetUtc = getNextPacificMidnightUtc(now).toISOString();
  const cfg = await loadAppConfig(env);
  const dailyLimit = resolveDailyLimit(env, cfg);

  if (deviceId) {
    await recordDevicePresence(env, {
      deviceId,
      country,
      city,
      deviceModel,
      androidSdk,
      abi,
      appVersion,
      buildNumber,
      lang,
      usesPersonalKey,
      pacificDay,
    });
  }

  const usedToday = deviceId ? await getDeviceQuotaUsed(env, deviceId, pacificDay) : 0;
  const update = await resolveUpdatePayload(env, cfg, abi, ctx);

  return json({
    ok: true,
    pacific_day: pacificDay,
    daily_limit: dailyLimit,
    used_today: usedToday,
    remaining_today: Math.max(0, dailyLimit - usedToday),
    next_reset_utc: nextResetUtc,
    update,
  });
}

async function handleTelemetry(request, env, ctx) {
  let body = {};
  try {
    body = await request.json();
  } catch (_) {}

  const deviceId = sanitizeId(body.device_id || request.headers.get('X-Device-Id'));
  const action = ['extract', 'fusion', 'refine'].includes(body.event) ? body.event : 'extract';
  const country = String(request.cf?.country || 'XX').toUpperCase().slice(0, 4);
  const pacificDay = getPacificDayKey();

  if (deviceId && env.DB) {
    ctx.waitUntil(
      (async () => {
        await recordActionCount(env, { deviceId, country, pacificDay, action });
        if (typeof body.uses_personal_key === 'boolean') {
          await env.DB.prepare('UPDATE devices SET uses_personal_key = ? WHERE device_id = ?')
            .bind(body.uses_personal_key ? 1 : 0, deviceId)
            .run();
        }
      })()
    );
  }
  return json({ ok: true });
}

async function handleGeminiGenerate(request, env) {
  const contentLen = parseInt(request.headers.get('content-length') || '0', 10);
  if (contentLen > MAX_PROXY_BODY_BYTES) {
    return json({ error_kind: 'payload_too_large', message: 'Image payload exceeds 400KB cap.' }, 413);
  }

  const rawText = await request.text();
  if (rawText.length > MAX_PROXY_BODY_BYTES) {
    return json({ error_kind: 'payload_too_large', message: 'Image payload exceeds 400KB cap.' }, 413);
  }

  let body;
  try {
    body = JSON.parse(rawText);
  } catch (_) {
    return json({ error_kind: 'bad_request', message: 'Invalid JSON request.' }, 400);
  }

  const deviceId = sanitizeId(body.device_id || request.headers.get('X-Device-Id'));
  if (!deviceId) {
    return json({ error_kind: 'bad_request', message: 'Missing device identifier.' }, 400);
  }

  const action = ['extract', 'fusion', 'refine'].includes(body.action) ? body.action : 'extract';
  const consumesQuota = action === 'extract' || action === 'fusion';
  const country = String(request.cf?.country || 'XX').toUpperCase().slice(0, 4);
  const pacificDay = getPacificDayKey();

  const cfg = await loadAppConfig(env);
  const dailyLimit = resolveDailyLimit(env, cfg);

  const usedBefore = await getDeviceQuotaUsed(env, deviceId, pacificDay);
  if (consumesQuota && usedBefore >= dailyLimit) {
    return json(
      {
        error_kind: 'app_daily_limit',
        message: 'Daily free app quota reached.',
        quota: {
          pacific_day: pacificDay,
          daily_limit: dailyLimit,
          used_today: usedBefore,
          remaining_today: 0,
        },
      },
      429
    );
  }

  const keys = getConfiguredGeminiKeys(env);
  if (keys.length === 0) {
    return json(
      { error_kind: 'service_unavailable', message: 'No cloud Gemini keys configured yet.' },
      503
    );
  }

  // Stateless cryptographic random starting index balances traffic across all keys cleanly
  const start = secureRandomIndex(keys.length);
  const orderedKeys = [...keys.slice(start), ...keys.slice(0, start)];

  const requestedModel = sanitizeModel(body.model);
  const candidateModels = [
    requestedModel,
    ...MODEL_FALLBACK_CHAIN.filter((m) => m !== requestedModel),
  ];
  const payload = body.payload;
  if (!payload || typeof payload !== 'object') {
    return json({ error_kind: 'bad_request', message: 'Missing Gemini payload.' }, 400);
  }

  let lastErrorKind = 'unknown';
  let lastStatus = 500;
  let lastMessage = 'Upstream generation failed.';
  const invalidKeys = new Set();
  let totalAttempts = 0;
  const maxTotalAttempts = 12;

  for (const currentModel of candidateModels) {
    if (totalAttempts >= maxTotalAttempts) break;

    for (let idx = 0; idx < orderedKeys.length; idx++) {
      if (totalAttempts >= maxTotalAttempts) break;
      const apiKey = orderedKeys[idx];
      if (invalidKeys.has(apiKey)) continue;

      totalAttempts++;
      let resp;
      try {
        resp = await fetch(`${GEMINI_BASE}/models/${currentModel}:generateContent`, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey,
          },
          body: JSON.stringify(payload),
        });
      } catch (netErr) {
        lastErrorKind = 'server_error';
        lastStatus = 502;
        lastMessage = netErr instanceof Error ? netErr.message : 'Upstream fetch failed';
        continue;
      }

      const text = await resp.text();
      if (resp.ok) {
        let parsed;
        try {
          parsed = JSON.parse(text);
        } catch (_) {
          return json({ error_kind: 'server_error', message: 'Invalid JSON from upstream.' }, 502);
        }

        await recordDevicePresence(env, {
          deviceId,
          country,
          city: String(request.cf?.city || '').slice(0, 64),
          deviceModel: '',
          androidSdk: 0,
          abi: '',
          appVersion: String(request.headers.get('X-App-Version') || '').slice(0, 24),
          buildNumber: parseInt(request.headers.get('X-Build-Number') || '0', 10) || 0,
          lang: '',
          usesPersonalKey: false,
          pacificDay,
        });

        const usedAfter = consumesQuota
          ? await incrementDeviceQuota(env, deviceId, pacificDay)
          : usedBefore;

        await recordActionCount(env, { deviceId, country, pacificDay, action });

        return json({
          data: parsed,
          used_model: currentModel,
          quota: {
            pacific_day: pacificDay,
            daily_limit: dailyLimit,
            used_today: usedAfter,
            remaining_today: Math.max(0, dailyLimit - usedAfter),
          },
        });
      }

      const kind = classifyGeminiStatus(resp.status, text);
      lastErrorKind = kind;
      lastStatus = resp.status;
      lastMessage = `Upstream status ${resp.status} (${currentModel})`;

      if (resp.status === 400) {
        return json({ error_kind: 'invalid_argument', message: text.slice(0, 400) }, 400);
      }

      if (kind === 'invalid_key') {
        invalidKeys.add(apiKey);
        continue; // Try next key on this model
      }

      if (kind === 'model_not_found' || kind === 'server_error') {
        break; // Move straight to next healthy model in fallback chain
      }

      if (kind === 'api_daily_quota' || kind === 'api_rate_limit') {
        continue; // Try remaining keys on this model; if all hit 429, outer loop advances to next model!
      }
    }
  }

  const outStatus =
    lastErrorKind === 'api_daily_quota' || lastErrorKind === 'api_rate_limit'
      ? 429
      : lastStatus >= 400
        ? lastStatus
        : 503;

  return json(
    {
      error_kind: lastErrorKind === 'invalid_key' ? 'service_unavailable' : lastErrorKind,
      message: lastMessage,
    },
    outStatus
  );
}

async function handleGeminiModels(env) {
  const keys = getConfiguredGeminiKeys(env);
  if (keys.length === 0) {
    return json({ models: MODEL_FALLBACK_CHAIN });
  }

  for (const key of keys) {
    try {
      const resp = await fetch(`${GEMINI_BASE}/models?pageSize=200`, {
        headers: { 'x-goog-api-key': key },
      });
      if (!resp.ok) continue;
      const data = await resp.json();
      const names = (data.models || [])
        .filter((m) => {
          const methods = m.supportedGenerationMethods;
          return !Array.isArray(methods) || methods.length === 0 || methods.includes('generateContent');
        })
        .map((m) => String(m.name || '').replace(/^models\//, '').trim())
        .filter(Boolean);
      if (names.length > 0) {
        return json({ models: names }, 200, { 'Cache-Control': 'public, max-age=3600' });
      }
    } catch (_) {}
  }

  return json({ models: MODEL_FALLBACK_CHAIN });
}

// ===================== Admin Dashboard API =====================

async function handleAdminStats(request, env, ctx) {
  if (!(await checkAdminAuth(request, env))) {
    return json({ error: 'Unauthorized' }, 401);
  }
  if (!env.DB) {
    return json({ error: 'D1 database binding (DB) not configured.' }, 500);
  }

  const now = new Date();
  const pacificDay = getPacificDayKey(now);
  const wauCutoff = new Date(now.getTime() - 7 * 86400 * 1000).toISOString();
  const mauCutoff = new Date(now.getTime() - 30 * 86400 * 1000).toISOString();
  const dayStartCutoff = new Date(now.getTime() - 24 * 3600 * 1000).toISOString();
  const repo = String(env.GITHUB_REPO || 'Ahmedemaddx/PromptCraft-Gemini-Android').trim();

  const [
    totals,
    dauRow,
    wauRow,
    mauRow,
    newTodayRow,
    todayStatsRow,
    countries,
    cities,
    models,
    versions,
    abis,
    androidSdks,
    dailySeries,
    recentDevices,
    cfg,
    ghRelease,
  ] = await Promise.all([
    env.DB.prepare(
      `SELECT COUNT(*) AS total_devices,
              COALESCE(SUM(total_extracts), 0) AS total_extracts,
              COALESCE(SUM(total_fusions), 0) AS total_fusions,
              COALESCE(SUM(total_refines), 0) AS total_refines,
              COALESCE(SUM(uses_personal_key), 0) AS personal_key_users
       FROM devices`
    ).first(),
    env.DB.prepare('SELECT COUNT(*) AS cnt FROM daily_device_activity WHERE pacific_day = ?')
      .bind(pacificDay)
      .first(),
    env.DB.prepare('SELECT COUNT(*) AS cnt FROM devices WHERE last_seen_at >= ?')
      .bind(wauCutoff)
      .first(),
    env.DB.prepare('SELECT COUNT(*) AS cnt FROM devices WHERE last_seen_at >= ?')
      .bind(mauCutoff)
      .first(),
    env.DB.prepare('SELECT COUNT(*) AS cnt FROM devices WHERE first_seen_at >= ?')
      .bind(dayStartCutoff)
      .first(),
    env.DB.prepare(
      `SELECT COALESCE(SUM(extract_count), 0) AS today_extracts,
              COALESCE(SUM(fusion_count), 0) AS today_fusions,
              COALESCE(SUM(refine_count), 0) AS today_refines
       FROM daily_stats WHERE pacific_day = ?`
    )
      .bind(pacificDay)
      .first(),
    env.DB.prepare(
      'SELECT country, COUNT(*) AS cnt FROM devices GROUP BY country ORDER BY cnt DESC LIMIT 30'
    ).all(),
    env.DB.prepare(
      "SELECT country, city, COUNT(*) AS cnt FROM devices WHERE city != '' GROUP BY country, city ORDER BY cnt DESC LIMIT 25"
    ).all(),
    env.DB.prepare(
      "SELECT device_model, COUNT(*) AS cnt FROM devices WHERE device_model != '' GROUP BY device_model ORDER BY cnt DESC LIMIT 16"
    ).all(),
    env.DB.prepare(
      "SELECT app_version, build_number, COUNT(*) AS cnt FROM devices WHERE app_version != '' GROUP BY app_version, build_number ORDER BY build_number DESC, cnt DESC LIMIT 12"
    ).all(),
    env.DB.prepare(
      "SELECT abi, COUNT(*) AS cnt FROM devices WHERE abi != '' GROUP BY abi ORDER BY cnt DESC"
    ).all(),
    env.DB.prepare(
      'SELECT android_sdk, COUNT(*) AS cnt FROM devices WHERE android_sdk > 0 GROUP BY android_sdk ORDER BY android_sdk DESC'
    ).all(),
    env.DB.prepare(
      `SELECT pacific_day,
              SUM(active_devices) AS active_devices,
              SUM(extract_count) AS extract_count,
              SUM(fusion_count) AS fusion_count,
              SUM(refine_count) AS refine_count
       FROM daily_stats
       GROUP BY pacific_day
       ORDER BY pacific_day DESC
       LIMIT 14`
    ).all(),
    env.DB.prepare(
      `SELECT device_id, first_seen_at, last_seen_at, country, city, device_model,
              android_sdk, abi, app_version, build_number, app_lang, uses_personal_key,
              total_extracts, total_fusions, total_refines
       FROM devices
       ORDER BY last_seen_at DESC
       LIMIT 100`
    ).all(),
    loadAppConfig(env),
    fetchLatestGithubRelease(repo, ctx),
  ]);

  return json({
    pacific_day: pacificDay,
    next_reset_utc: getNextPacificMidnightUtc(now).toISOString(),
    server_time_utc: now.toISOString(),
    configured_keys_count: getConfiguredGeminiKeys(env).length,
    default_daily_limit: resolveDailyLimit(env, cfg),
    summary: {
      total_devices: Number(totals?.total_devices || 0),
      total_extracts: Number(totals?.total_extracts || 0),
      total_fusions: Number(totals?.total_fusions || 0),
      total_refines: Number(totals?.total_refines || 0),
      personal_key_users: Number(totals?.personal_key_users || 0),
      dau: Number(dauRow?.cnt || 0),
      wau: Number(wauRow?.cnt || 0),
      mau: Number(mauRow?.cnt || 0),
      new_last_24h: Number(newTodayRow?.cnt || 0),
      today_extracts: Number(todayStatsRow?.today_extracts || 0),
      today_fusions: Number(todayStatsRow?.today_fusions || 0),
      today_refines: Number(todayStatsRow?.today_refines || 0),
    },
    countries: countries.results || [],
    cities: cities.results || [],
    device_models: models.results || [],
    app_versions: versions.results || [],
    abi_breakdown: abis.results || [],
    android_versions: androidSdks.results || [],
    daily_series: dailySeries.results || [],
    recent_devices: recentDevices.results || [],
    live_release: ghRelease
      ? {
          tag_name: ghRelease.tag_name,
          html_url: ghRelease.html_url,
          assets: (ghRelease.assets || []).map((a) => ({
            name: a.name,
            size: a.size || 0,
            url: a.browser_download_url,
          })),
        }
      : null,
    config: cfg,
  });
}

async function handleAdminConfigSave(request, env) {
  if (!(await checkAdminAuth(request, env))) {
    return json({ error: 'Unauthorized' }, 401);
  }
  if (!env.DB) {
    return json({ error: 'D1 database binding (DB) not configured.' }, 500);
  }

  let body = {};
  try {
    body = await request.json();
  } catch (_) {
    return json({ error: 'Invalid JSON' }, 400);
  }

  const allowedKeys = [
    'daily_free_limit',
    'force_update',
    'latest_version',
    'latest_build',
    'release_notes_ar',
    'release_notes_en',
    'apk_universal_url',
  ];
  const nowIso = new Date().toISOString();

  for (const k of allowedKeys) {
    if (k in body) {
      const val = String(body[k] ?? '').trim();
      await env.DB.prepare(
        `INSERT INTO app_config (key, value, updated_at) VALUES (?, ?, ?)
         ON CONFLICT(key) DO UPDATE SET value = excluded.value, updated_at = excluded.updated_at`
      )
        .bind(k, val, nowIso)
        .run();
    }
  }

  return json({ ok: true });
}

// ===================== Main Fetch Router =====================

export default {
  async fetch(request, env, ctx) {
    if (request.method === 'OPTIONS') {
      return json({ ok: true });
    }

    const url = new URL(request.url);
    const path = url.pathname.replace(/\/+$/, '') || '/';

    try {
      if ((path === '/' || path === '/v1/health') && request.method === 'GET') {
        return json({
          ok: true,
          service: 'Prompt Gemini Cloud API',
          status: 'ok',
          pacific_day: getPacificDayKey(),
          server_time_utc: new Date().toISOString(),
        });
      }

      if (path === '/v1/bootstrap' && request.method === 'POST') {
        return await handleBootstrap(request, env, ctx);
      }

      if (path === '/v1/telemetry' && request.method === 'POST') {
        return await handleTelemetry(request, env, ctx);
      }

      if (path === '/v1/gemini/generate' && request.method === 'POST') {
        return await handleGeminiGenerate(request, env);
      }

      if (path === '/v1/gemini/models' && request.method === 'GET') {
        return await handleGeminiModels(env);
      }

      if (path === '/admin' && request.method === 'GET') {
        return new Response(renderAdminDashboardHtml(), {
          headers: { 'Content-Type': 'text/html; charset=utf-8' },
        });
      }

      if (path === '/admin/api/stats' && request.method === 'GET') {
        return await handleAdminStats(request, env, ctx);
      }

      if (path === '/admin/api/config' && request.method === 'POST') {
        return await handleAdminConfigSave(request, env);
      }

      return json({ error: 'Not found' }, 404);
    } catch (err) {
      console.error(
        JSON.stringify({
          message: 'unhandled worker error',
          path,
          error: err instanceof Error ? err.message : String(err),
        })
      );
      return json({ error_kind: 'server_error', message: 'Internal server error' }, 500);
    }
  },
};
