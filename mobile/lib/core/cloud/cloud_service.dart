/// Lightweight Cloud Backend Client for Prompt Gemini:
/// - Syncs with Cloudflare Worker + D1 (anonymous device count, country stats,
///   authoritative Pacific daily quota, and remote update metadata)
/// - Falls back seamlessly to GitHub Releases API for direct in-app APK updates
///   even if Cloudflare Worker URL is not configured yet
/// - Downloads the optimal ABI APK directly into cache for native Package Installer
library;

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../constants/app_constants.dart';
import '../media/native_bridge.dart';
import '../network/resilient_http.dart';
import '../storage/secure_key_vault.dart';

@immutable
class CloudQuotaSnapshot {
  const CloudQuotaSnapshot({
    required this.pacificDayKey,
    required this.dailyLimit,
    required this.usedToday,
  });

  final String pacificDayKey;
  final int dailyLimit;
  final int usedToday;

  int get remainingToday => (dailyLimit - usedToday).clamp(0, dailyLimit);

  static CloudQuotaSnapshot? tryParse(Object? raw) {
    if (raw is! Map<String, dynamic>) return null;
    final day = raw['pacific_day']?.toString() ?? '';
    if (day.isEmpty) return null;
    final limitVal = raw['daily_limit'];
    final usedVal = raw['used_today'];
    final limit = limitVal is int
        ? limitVal
        : int.tryParse('$limitVal') ?? appDailyFreeImageLimit;
    final used = usedVal is int ? usedVal : int.tryParse('$usedVal') ?? 0;
    return CloudQuotaSnapshot(
      pacificDayKey: day,
      dailyLimit: limit.clamp(1, 100),
      usedToday: used.clamp(0, 100),
    );
  }
}

@immutable
class AppUpdateInfo {
  const AppUpdateInfo({
    required this.latestVersion,
    required this.latestBuild,
    required this.forceUpdate,
    required this.releaseNotesAr,
    required this.releaseNotesEn,
    required this.apkUrl,
    required this.fallbackUrl,
  });

  final String latestVersion;
  final int latestBuild;
  final bool forceUpdate;
  final String releaseNotesAr;
  final String releaseNotesEn;
  final String apkUrl;
  final String fallbackUrl;

  bool get hasDirectApk =>
      apkUrl.startsWith('https://') || apkUrl.startsWith('http://');

  String notesForLang(String lang) {
    final preferred = lang == 'ar' ? releaseNotesAr : releaseNotesEn;
    if (preferred.trim().isNotEmpty) return preferred.trim();
    final alt = lang == 'ar' ? releaseNotesEn : releaseNotesAr;
    return alt.trim();
  }

  /// Compares semantic versions (`2.2.0 > 2.1.0`) and build numbers (`3 > 2`).
  bool isNewerThan({
    String currentVersion = appVersion,
    int currentBuild = appBuildNumber,
  }) {
    if (latestBuild > 0 && latestBuild > currentBuild) return true;
    final cleanLatest = latestVersion.replaceFirst(RegExp(r'^[vV]'), '').trim();
    if (cleanLatest.isEmpty) return false;
    return compareSemver(cleanLatest, currentVersion) > 0;
  }

  static int compareSemver(String a, String b) {
    final pa = _parseSemver(a);
    final pb = _parseSemver(b);
    for (var i = 0; i < 3; i++) {
      if (pa[i] != pb[i]) return pa[i].compareTo(pb[i]);
    }
    return 0;
  }

  static List<int> _parseSemver(String raw) {
    final clean = raw.replaceFirst(RegExp(r'^[vV]'), '').split('+').first.trim();
    final parts = clean.split('.');
    return List<int>.generate(
      3,
      (i) => i < parts.length ? (int.tryParse(parts[i]) ?? 0) : 0,
    );
  }
}

@immutable
class CloudBootstrapResult {
  const CloudBootstrapResult({
    this.quota,
    this.update,
    this.serverReachable = false,
    this.errorDetail,
  });

  final CloudQuotaSnapshot? quota;
  final AppUpdateInfo? update;
  final bool serverReachable;
  final String? errorDetail;
}

class CloudService {
  CloudService({
    required SecureKeyVault vault,
    Dio? dio,
    String? workerBaseUrl,
  })  : _vault = vault,
        _workerBaseUrl = (workerBaseUrl ?? cloudflareWorkerBaseUrl)
            .trim()
            .replaceAll(RegExp(r'/+$'), ''),
        _dio = dio ??
            createResilientDio(
              connectTimeout: const Duration(seconds: 12),
              receiveTimeout: const Duration(seconds: 18),
              sendTimeout: const Duration(seconds: 12),
              headers: const <String, Object>{
                'Content-Type': 'application/json',
                'Accept': 'application/json',
              },
            );

  final SecureKeyVault _vault;
  final Dio _dio;
  final String _workerBaseUrl;
  String? _cachedDeviceId;

  bool get isConfigured =>
      _workerBaseUrl.startsWith('http://') ||
      _workerBaseUrl.startsWith('https://');

  String get workerBaseUrl => _workerBaseUrl;

  Future<String> getDeviceId() async {
    if (_cachedDeviceId != null && _cachedDeviceId!.isNotEmpty) {
      return _cachedDeviceId!;
    }
    final id = await _vault.readOrCreateAnonymousDeviceId();
    _cachedDeviceId = id;
    return id;
  }

  /// Lightweight startup sync: registers anonymous device stats (country/model/version),
  /// syncs server-enforced Pacific daily quota, and checks for in-app APK updates.
  Future<CloudBootstrapResult> bootstrap({
    required String lang,
    required bool usesPersonalKey,
  }) async {
    final deviceInfo = await NativeAndroidBridge.getDeviceInfo();

    String? lastErr;
    if (isConfigured) {
      try {
        final deviceId = await getDeviceId();
        final res = await resilientCloudJsonRequest(
          dio: _dio,
          method: 'POST',
          url: '$_workerBaseUrl/v1/bootstrap',
          headers: <String, String>{
            'X-Device-Id': deviceId,
            'X-App-Version': appVersion,
            'X-Build-Number': '$appBuildNumber',
          },
          jsonBody: <String, Object?>{
            'device_id': deviceId,
            'app_version': appVersion,
            'build_number': appBuildNumber,
            'device_model': deviceInfo.model,
            'android_sdk': deviceInfo.sdkInt,
            'abi': deviceInfo.abi,
            'lang': lang,
            'uses_personal_key': usesPersonalKey,
          },
          receiveTimeout: const Duration(seconds: 18),
          sendTimeout: const Duration(seconds: 12),
        );

        final data = res.data;
        if (res.isOk && data != null) {
          final quota = CloudQuotaSnapshot.tryParse(data);
          AppUpdateInfo? update;
          final rawUpdate = data['update'];
          if (rawUpdate is Map<String, dynamic>) {
            final parsed = AppUpdateInfo(
              latestVersion: rawUpdate['latest_version']?.toString() ?? '',
              latestBuild: rawUpdate['latest_build'] is int
                  ? rawUpdate['latest_build'] as int
                  : int.tryParse('${rawUpdate['latest_build']}') ?? 0,
              forceUpdate: rawUpdate['force_update'] == true,
              releaseNotesAr: rawUpdate['release_notes_ar']?.toString() ?? '',
              releaseNotesEn: rawUpdate['release_notes_en']?.toString() ?? '',
              apkUrl: rawUpdate['apk_url']?.toString() ?? '',
              fallbackUrl: rawUpdate['fallback_url']?.toString() ??
                  'https://github.com/$githubRepoSlug/releases/latest',
            );
            if (parsed.isNewerThan()) {
              update = parsed;
            }
          }
          return CloudBootstrapResult(
            quota: quota,
            update: update,
            serverReachable: true,
          );
        }
        lastErr = 'HTTP ${res.statusCode}';
      } catch (e) {
        lastErr = e.toString();
      }
    }

    final ghCheck = await _checkGithubReleaseWithStatus(abi: deviceInfo.abi);
    return CloudBootstrapResult(
      update: ghCheck.update,
      serverReachable: ghCheck.reachable,
      errorDetail: lastErr,
    );
  }

  Future<({bool reachable, AppUpdateInfo? update})>
      _checkGithubReleaseWithStatus({required String abi}) async {
    try {
      final res = await resilientCloudJsonRequest(
        dio: _dio,
        method: 'GET',
        url: 'https://api.github.com/repos/$githubRepoSlug/releases/latest',
        headers: const <String, String>{
          'Accept': 'application/vnd.github+json',
          'User-Agent': 'PromptGemini/$appVersion',
        },
        receiveTimeout: const Duration(seconds: 12),
      );
      final data = res.data;
      if (!res.isOk || data == null) {
        return (reachable: false, update: null);
      }

      final tag = (data['tag_name']?.toString() ?? '')
          .replaceFirst(RegExp(r'^[vV]'), '')
          .trim();
      final body = (data['body']?.toString() ?? '').trim();
      final htmlUrl = data['html_url']?.toString() ??
          'https://github.com/$githubRepoSlug/releases/latest';
      final assets = data['assets'];
      final apkUrl = _pickBestApkFromGithubAssets(assets, abi);

      final info = AppUpdateInfo(
        latestVersion: tag,
        latestBuild: 0,
        forceUpdate: false,
        releaseNotesAr: body,
        releaseNotesEn: body,
        apkUrl: apkUrl,
        fallbackUrl: htmlUrl,
      );
      return (reachable: true, update: info.isNewerThan() ? info : null);
    } catch (_) {
      return (reachable: false, update: null);
    }
  }

  /// Directly queries public GitHub Releases API to detect newer APKs when
  /// Cloudflare Worker is offline or not configured yet.
  Future<AppUpdateInfo?> checkGithubReleaseDirect({
    required String abi,
  }) async {
    final res = await _checkGithubReleaseWithStatus(abi: abi);
    return res.update;
  }

  static String _pickBestApkFromGithubAssets(Object? rawAssets, String abi) {
    if (rawAssets is! List<dynamic> || rawAssets.isEmpty) return '';
    final apks = <({String name, String url})>[];
    for (final item in rawAssets) {
      if (item is Map<String, dynamic>) {
        final name = (item['name']?.toString() ?? '').toLowerCase();
        final url = item['browser_download_url']?.toString() ?? '';
        if (name.endsWith('.apk') && url.isNotEmpty) {
          apks.add((name: name, url: url));
        }
      }
    }
    if (apks.isEmpty) return '';

    final lowAbi = abi.toLowerCase();
    if (lowAbi.contains('arm64')) {
      for (final a in apks) {
        if (a.name.contains('arm64')) return a.url;
      }
    } else if (lowAbi.contains('armeabi') || lowAbi.contains('v7a')) {
      for (final a in apks) {
        if (a.name.contains('armeabi') || a.name.contains('v7a')) return a.url;
      }
    }
    for (final a in apks) {
      if (a.name.contains('universal') || a.name == 'app-release.apk') {
        return a.url;
      }
    }
    return apks.first.url;
  }

  /// Downloads the update APK directly into `<cacheDir>/updates/` (matching FileProvider paths)
  /// with live progress callback so the app can trigger Android's native installer in-place.
  Future<String> downloadUpdateApk(
    String apkUrl, {
    required void Function(int received, int total) onProgress,
    CancelToken? cancelToken,
  }) async {
    final cacheDir = await getTemporaryDirectory();
    final updatesDir = Directory(p.join(cacheDir.path, 'updates'));
    if (!await updatesDir.exists()) {
      await updatesDir.create(recursive: true);
    }

    final targetPath = p.join(updatesDir.path, 'prompt_gemini_update.apk');
    final existing = File(targetPath);
    if (await existing.exists()) {
      await existing.delete();
    }

    await _dio.download(
      apkUrl,
      targetPath,
      cancelToken: cancelToken,
      onReceiveProgress: onProgress,
      options: Options(
        receiveTimeout: const Duration(minutes: 5),
        headers: const <String, Object>{
          'User-Agent': 'PromptGemini/$appVersion',
        },
      ),
    );

    return targetPath;
  }

  /// Fire-and-forget anonymous telemetry event for personal-key generations
  /// (never sends prompts, images, or personal API keys).
  Future<void> sendTelemetry({
    required String event,
    required bool usesPersonalKey,
  }) async {
    if (!isConfigured) return;
    try {
      final deviceId = await getDeviceId();
      await resilientCloudJsonRequest(
        dio: _dio,
        method: 'POST',
        url: '$_workerBaseUrl/v1/telemetry',
        jsonBody: <String, Object?>{
          'device_id': deviceId,
          'event': event,
          'uses_personal_key': usesPersonalKey,
        },
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 8),
      );
    } catch (_) {}
  }

  /// Fetches live Free-Tier Gemini vision models via the Cloudflare Worker
  /// when the user has not configured a personal API key.
  Future<List<String>> fetchCloudModels() async {
    if (!isConfigured) {
      return List<String>.from(freeTierModels);
    }
    final res = await resilientCloudJsonRequest(
      dio: _dio,
      method: 'GET',
      url: '$_workerBaseUrl/v1/gemini/models',
      receiveTimeout: const Duration(seconds: 15),
    );
    final data = res.data;
    final raw = res.isOk && data != null ? data['models'] : null;
    if (raw is List<dynamic>) {
      final filtered = filterAndSortModels(raw.map((e) => e.toString()));
      if (filtered.isNotEmpty) return filtered;
    }
    return List<String>.from(freeTierModels);
  }
}
