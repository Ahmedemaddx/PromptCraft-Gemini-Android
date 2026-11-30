/// Prompt Gemini Mobile — Core Constants, Live-Verified Free-Tier Models,
/// Prompt Modes, Quota Limits, Compression Caps, and Official Links.
library;

const String appOrg = 'Prompt Gemini';
const String appName = 'Prompt Gemini';
const String appVersion = '2.1.0';
const int appBuildNumber = 2;

// Official ByteAhmed, Updates Channels, Cloud Backend & Google Gemini URLs
const String devWebsiteUrl = 'https://byteahmed.wuaze.com/';
const String updatesWhatsappChannelUrl =
    'https://whatsapp.com/channel/0029VbBOdcu0G0XncNxlqC2X';
const String devYoutubeUrl = 'https://www.youtube.com/@ByteAhmedd';
const String devFacebookUrl = 'https://www.facebook.com/ahmd.mad.883579';
const String devWhatsappUrl = 'https://wa.me/201006241423';
const String devTelegramUrl = 'https://t.me/ahmedzz2';
const String aiStudioApiKeyUrl = 'https://aistudio.google.com/apikey';
const String geminiWebAppUrl = 'https://gemini.google.com/app';

/// Deployed Cloudflare Worker URL (see `cloudflare-worker/DEPLOY_GUIDE.md`).
/// Built-in Gemini API keys live ONLY on Cloudflare Secrets — never inside the APK.
const String cloudflareWorkerBaseUrl =
    'https://prompt-gemini-api.byteahmed.workers.dev';

/// Official GitHub repository used for direct in-app APK updates (GitHub Releases).
const String githubRepoSlug = 'Ahmedemaddx/PromptCraft-Gemini-Android';

bool get isCloudBackendConfigured =>
    cloudflareWorkerBaseUrl.trim().startsWith('http://') ||
    cloudflareWorkerBaseUrl.trim().startsWith('https://');

/// Daily free image generation quota when using the built-in app keys.
/// Resets every day at 12:00 AM Pacific Time (shown in the user's local timezone).
const int appDailyFreeImageLimit = 4;

/// Strict maximum compressed image size sent to the Gemini API (400 KB)
/// to minimize token consumption and keep the app fast on all devices.
const int maxApiImageBytes = 400 * 1024;

// Default & curated LIVE-VERIFIED working Free-Tier Gemini API vision models
const String defaultModel = 'gemini-2.5-flash';

const List<String> freeTierModels = <String>[
  'gemini-2.5-flash',
  'gemini-3-flash-preview',
  'gemini-3.5-flash-lite',
  'gemini-flash-lite-latest',
];

const List<String> modelFallbackChain = <String>[
  'gemini-2.5-flash',
  'gemini-3-flash-preview',
  'gemini-3.5-flash-lite',
  'gemini-flash-lite-latest',
];

const Set<String> retiredOrPaidModels = <String>{
  'gemini-1.5-flash',
  'gemini-1.5-pro',
  'gemini-1.5-flash-8b',
  'gemini-2.0-flash',
  'gemini-2.0-flash-exp',
  'gemini-2.0-flash-lite',
  'gemini-2.5-flash-lite',
  'gemini-2.5-flash-preview-05-20',
  'gemini-2.5-pro',
  'gemini-3.1-pro-preview',
  'gemini-3.1-flash-lite',
  'gemini-3.1-flash-lite-preview',
  'gemini-3.5-flash',
  'gemini-3.6-flash',
  'gemini-3.7-flash',
  'gemini-3.8-flash',
  'gemini-flash-latest',
  'gemini-pro-latest',
  'gemini-4-argon',
  'gemini-4-carbon',
  'gemini-4-hydrogen',
  'gemini-4-neon',
};

const Map<String, ({String en, String ar})> modelDescriptions =
    <String, ({String en, String ar})>{
  'gemini-2.5-flash': (
    en: '★ Recommended #1 (Free API · ~0.8s) · Most stable, fastest & highest accuracy',
    ar: '★ الأفضل والمُرشَّح الأول (مجاني · 0.8 ثانية) · الأكثر استقراراً وسرعة ودقة',
  ),
  'gemini-3-flash-preview': (
    en: '★ Fast & Accurate (Free API · ~1.1s) · Sharp Gemini 3 multimodal vision',
    ar: '★ سريع ودقيق جداً (مجاني · 1.1 ثانية) · تحليل بصري قوي من الجيل الثالث',
  ),
  'gemini-3.5-flash-lite': (
    en: '★ Highest Free Daily Quota · Lightweight & great for heavy daily usage',
    ar: '★ أعلى حصة يومية مجانية · خفيف وممتاز للاستخدام اليومي الكثيف',
  ),
  'gemini-flash-lite-latest': (
    en: 'Free API · Auto-updated stable Flash-Lite backup model',
    ar: 'مجاني · أحدث إصدار Flash-Lite مستقر كخيار احتياطي',
  ),
};

const List<String> _excludedModelTokens = <String>[
  'pro',
  'gemini-4',
  'gemini-1.5',
  'gemini-2.0',
  'tts',
  'embedding',
  'aqa',
  'imagen',
  'veo',
  '-image',
  'nano-banana',
  'transcribe',
  'robotics',
  'computer-use',
  'customtools',
  'audio',
  'live',
  'tuning',
  'bisociative',
  'omni',
  '3.1-flash-lite',
  '3.5-flash',
  '3.6-flash',
  '3.7-flash',
  '3.8-flash',
];

const Map<String, int> _priorityModelOrder = <String, int>{
  'gemini-2.5-flash': 0,
  'gemini-3-flash-preview': 1,
  'gemini-3.5-flash-lite': 2,
  'gemini-flash-lite-latest': 3,
};

final RegExp _geminiVersionRegex = RegExp(r'gemini-(\d+)(?:\.(\d+))?');

/// Returns true ONLY for live-verified working Free-Tier Gemini vision models.
bool isFreeTierVisionModel(String name) {
  final clean = name.replaceFirst('models/', '').trim().toLowerCase();
  if (freeTierModels.contains(clean)) return true;
  if (!clean.startsWith('gemini')) return false;
  if (!clean.contains('flash')) return false;
  if (retiredOrPaidModels.contains(clean)) return false;
  for (final tok in _excludedModelTokens) {
    if (clean.contains(tok)) return false;
  }
  return true;
}

int _compareModels(String a, String b) {
  final lowA = a.toLowerCase();
  final lowB = b.toLowerCase();
  final pA = _priorityModelOrder[lowA];
  final pB = _priorityModelOrder[lowB];

  if (pA != null && pB != null) return pA.compareTo(pB);
  if (pA != null) return -1;
  if (pB != null) return 1;

  final mA = _geminiVersionRegex.firstMatch(lowA);
  final mB = _geminiVersionRegex.firstMatch(lowB);
  final majA = int.tryParse(mA?.group(1) ?? '0') ?? 0;
  final majB = int.tryParse(mB?.group(1) ?? '0') ?? 0;
  if (majA != majB) return majB.compareTo(majA);

  final minA = int.tryParse(mA?.group(2) ?? '0') ?? 0;
  final minB = int.tryParse(mB?.group(2) ?? '0') ?? 0;
  if (minA != minB) return minB.compareTo(minA);

  final liteA = lowA.contains('lite') ? 1 : 0;
  final liteB = lowB.contains('lite') ? 1 : 0;
  if (liteA != liteB) return liteA.compareTo(liteB);

  return lowA.compareTo(lowB);
}

/// Filter strictly to verified fast Free-Tier Gemini vision models and sort best first.
List<String> filterAndSortModels(Iterable<String> rawModels) {
  final seen = <String>{};
  final filtered = <String>[];
  for (final m in rawModels) {
    final clean = m.replaceFirst('models/', '').trim();
    if (clean.isEmpty || seen.contains(clean)) continue;
    if (isFreeTierVisionModel(clean)) {
      seen.add(clean);
      filtered.add(clean);
    }
  }
  filtered.sort(_compareModels);
  return filtered;
}

/// Prompt generation modes (Tab 1 — Extract Studio).
enum PromptMode {
  exactReplica('exact_replica'),
  identityLock('identity_lock'),
  compactPose('compact_pose'),
  forensicDetailed('forensic_detailed');

  const PromptMode(this.id);
  final String id;

  static PromptMode fromId(String? id) {
    return PromptMode.values.firstWhere(
      (e) => e.id == id,
      orElse: () => PromptMode.exactReplica,
    );
  }
}

/// Target AI image generation platform (exclusively Google Gemini).
enum TargetPlatformPreset {
  geminiApp('gemini_app');

  const TargetPlatformPreset(this.id);
  final String id;

  static TargetPlatformPreset fromId(String? id) =>
      TargetPlatformPreset.geminiApp;
}

/// Identity Studio transfer modes (Tab 2 — 2-Photo Gemini App Fusion Prompt).
enum IdentityTransferMode {
  fullSceneOutfit('full_scene_outfit'),
  keepUserOutfit('keep_user_outfit');

  const IdentityTransferMode(this.id);
  final String id;

  static IdentityTransferMode fromId(String? id) {
    return IdentityTransferMode.values.firstWhere(
      (e) => e.id == id,
      orElse: () => IdentityTransferMode.fullSceneOutfit,
    );
  }
}

/// One-click AI prompt refinement actions.
enum RefineAction {
  expand('expand'),
  shorten('shorten'),
  gemini('gemini'),
  arabic('ar');

  const RefineAction(this.id);
  final String id;
}

/// Health status of an API key in the failover pool.
enum ApiKeyHealth {
  untested,
  testing,
  working,
  quota,
  invalid,
}

const int moderateCharLimit = 1026;
const int maxHistoryItems = 80;
const int maxUrlDownloadBytes = 25 * 1024 * 1024;
