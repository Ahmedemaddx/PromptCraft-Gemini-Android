/// Global Riverpod 3 Providers: Settings, Personal Encrypted API Key Vault,
/// Hidden Built-in Key Pool, Pacific Daily Quota (4 images/day), History DB,
/// Saved Portrait, Gemini Client, and Media Service.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../cloud/cloud_service.dart';
import '../constants/app_constants.dart';
import '../gemini/gemini_api_client.dart';
import '../l10n/app_strings.dart';
import '../media/media_service.dart';
import '../quota/daily_quota_manager.dart';
import 'history_database.dart';
import 'secure_key_vault.dart';

// ===================== Core Singletons =====================

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPrefsProvider must be overridden at boot');
});

final secureKeyVaultProvider = Provider<SecureKeyVault>(
  (ref) => SecureKeyVault(),
);

final cloudServiceProvider = Provider<CloudService>(
  (ref) => CloudService(vault: ref.read(secureKeyVaultProvider)),
);

final historyDatabaseProvider = Provider<HistoryDatabase>(
  (ref) => HistoryDatabase(),
);

final geminiClientProvider = Provider<GeminiApiClient>(
  (ref) => GeminiApiClient(),
);

final mediaServiceProvider = Provider<MediaService>(
  (ref) => MediaService(),
);

// ===================== Available In-App Update Provider =====================

class AvailableUpdateNotifier extends Notifier<AppUpdateInfo?> {
  @override
  AppUpdateInfo? build() => null;

  void setUpdate(AppUpdateInfo? info) {
    state = info;
  }
}

final availableUpdateProvider =
    NotifierProvider<AvailableUpdateNotifier, AppUpdateInfo?>(
  AvailableUpdateNotifier.new,
);

// ===================== Daily Free App Quota Notifier =====================

class DailyQuotaNotifier extends Notifier<DailyQuotaState> {
  static const String _prefDayKey = 'prompt_gemini_quota_day_v1';
  static const String _prefUsedKey = 'prompt_gemini_quota_used_v1';

  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  DailyQuotaState build() {
    final todayKey = PacificQuotaSchedule.pacificDayKey();
    final savedDay = _prefs.getString(_prefDayKey) ?? '';
    final savedUsed = savedDay == todayKey
        ? (_prefs.getInt(_prefUsedKey) ?? 0).clamp(0, appDailyFreeImageLimit)
        : 0;

    if (savedDay != todayKey) {
      _prefs.setString(_prefDayKey, todayKey);
      _prefs.setInt(_prefUsedKey, 0);
    }

    _syncFromSecureVault(todayKey, savedUsed);

    return DailyQuotaState(
      pacificDayKey: todayKey,
      usedToday: savedUsed,
      dailyLimit: appDailyFreeImageLimit,
    );
  }

  Future<void> _syncFromSecureVault(String todayKey, int localUsed) async {
    final record = await ref.read(secureKeyVaultProvider).readQuotaRecord();
    if (!ref.mounted) return;
    if (record != null && record.dayKey == todayKey) {
      final merged = record.used > localUsed ? record.used : localUsed;
      final clamped = merged.clamp(0, appDailyFreeImageLimit);
      if (clamped != state.usedToday && state.pacificDayKey == todayKey) {
        state = state.copyWith(usedToday: clamped);
        await _prefs.setInt(_prefUsedKey, clamped);
      }
    } else if (record != null && record.dayKey != todayKey) {
      await ref.read(secureKeyVaultProvider).writeQuotaRecord(todayKey, localUsed);
    }
  }

  /// Checks if the Pacific Time calendar day rolled over past 12:00 AM PT,
  /// resetting today's usage back to 0 automatically.
  DailyQuotaState refreshIfDayChanged([DateTime? now]) {
    final todayKey = PacificQuotaSchedule.pacificDayKey(now);
    if (state.pacificDayKey != todayKey) {
      final resetState = DailyQuotaState(
        pacificDayKey: todayKey,
        usedToday: 0,
        dailyLimit: appDailyFreeImageLimit,
      );
      state = resetState;
      _prefs.setString(_prefDayKey, todayKey);
      _prefs.setInt(_prefUsedKey, 0);
      ref.read(secureKeyVaultProvider).writeQuotaRecord(todayKey, 0);
      return resetState;
    }
    return state;
  }

  /// Synchronizes local daily quota state with the authoritative snapshot
  /// returned by the Cloudflare Worker + D1 backend.
  Future<void> syncFromServer(CloudQuotaSnapshot snapshot) async {
    final limit = snapshot.dailyLimit.clamp(1, 100);
    final used = snapshot.usedToday.clamp(0, limit);
    state = DailyQuotaState(
      pacificDayKey: snapshot.pacificDayKey,
      usedToday: used,
      dailyLimit: limit,
    );
    await _prefs.setString(_prefDayKey, snapshot.pacificDayKey);
    await _prefs.setInt(_prefUsedKey, used);
    await ref
        .read(secureKeyVaultProvider)
        .writeQuotaRecord(snapshot.pacificDayKey, used);
  }

  /// Consumes 1 free image generation slot after a successful generation
  /// using the cloud app keys.
  Future<void> consumeOne([DateTime? now]) async {
    final current = refreshIfDayChanged(now);
    final nextUsed = (current.usedToday + 1).clamp(0, current.dailyLimit);
    state = current.copyWith(usedToday: nextUsed);
    await _prefs.setString(_prefDayKey, current.pacificDayKey);
    await _prefs.setInt(_prefUsedKey, nextUsed);
    await ref
        .read(secureKeyVaultProvider)
        .writeQuotaRecord(current.pacificDayKey, nextUsed);
  }
}

final dailyQuotaProvider =
    NotifierProvider<DailyQuotaNotifier, DailyQuotaState>(
  DailyQuotaNotifier.new,
);

// ===================== App Settings Notifier =====================

@immutable
class AppSettingsState {
  const AppSettingsState({
    required this.language,
    required this.themeMode,
    required this.useDynamicColor,
    required this.model,
    required this.cachedModels,
    required this.mode,
    required this.autoCopy,
    required this.hapticsEnabled,
    required this.usePersonalKeys,
    required this.onboardingDone,
  });

  final String language;
  final ThemeMode themeMode;
  final bool useDynamicColor;
  final String model;
  final List<String> cachedModels;
  final PromptMode mode;
  final bool autoCopy;
  final bool hapticsEnabled;
  final bool usePersonalKeys;
  final bool onboardingDone;

  TargetPlatformPreset get platform => TargetPlatformPreset.geminiApp;

  AppSettingsState copyWith({
    String? language,
    ThemeMode? themeMode,
    bool? useDynamicColor,
    String? model,
    List<String>? cachedModels,
    PromptMode? mode,
    bool? autoCopy,
    bool? hapticsEnabled,
    bool? usePersonalKeys,
    bool? onboardingDone,
  }) {
    return AppSettingsState(
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      model: model ?? this.model,
      cachedModels: cachedModels ?? this.cachedModels,
      mode: mode ?? this.mode,
      autoCopy: autoCopy ?? this.autoCopy,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      usePersonalKeys: usePersonalKeys ?? this.usePersonalKeys,
      onboardingDone: onboardingDone ?? this.onboardingDone,
    );
  }
}

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettingsState build() {
    // Seamless in-place upgrade migration when user updates from an older APK version
    final prevBuild = _prefs.getInt('last_app_build_number') ?? 0;
    final hasLegacyPrefs = _prefs.containsKey('language') ||
        _prefs.containsKey('theme_mode') ||
        _prefs.containsKey('model');
    if (prevBuild < appBuildNumber) {
      if (_prefs.containsKey('target_platform')) {
        _prefs.remove('target_platform');
      }
      if (hasLegacyPrefs && !(_prefs.getBool('onboarding_done') ?? false)) {
        _prefs.setBool('onboarding_done', true);
      }
      _prefs.setInt('last_app_build_number', appBuildNumber);
      _prefs.setString('last_app_version', appVersion);
    }

    final savedLang = _prefs.getString('language') ?? 'ar';
    final lang = (savedLang == 'ar' || savedLang == 'en') ? savedLang : 'ar';

    final savedTheme = _prefs.getString('theme_mode') ?? 'dark';
    final themeMode = switch (savedTheme) {
      'light' => ThemeMode.light,
      'system' => ThemeMode.system,
      _ => ThemeMode.dark,
    };

    var savedModel = (_prefs.getString('model') ?? defaultModel).trim();
    if (savedModel.isEmpty ||
        retiredOrPaidModels.contains(savedModel) ||
        !isFreeTierVisionModel(savedModel)) {
      savedModel = defaultModel;
      _prefs.setString('model', defaultModel);
    }

    final rawCached = _prefs.getStringList('cached_models') ?? <String>[];
    final cached =
        filterAndSortModels(<String>[...rawCached, ...freeTierModels]);

    return AppSettingsState(
      language: lang,
      themeMode: themeMode,
      useDynamicColor: _prefs.getBool('use_dynamic_color') ?? false,
      model: savedModel,
      cachedModels:
          cached.isEmpty ? List<String>.from(freeTierModels) : cached,
      mode: PromptMode.fromId(_prefs.getString('prompt_mode')),
      autoCopy: _prefs.getBool('auto_copy') ?? true,
      hapticsEnabled: _prefs.getBool('haptics_enabled') ?? true,
      usePersonalKeys: _prefs.getBool('use_personal_keys') ?? true,
      onboardingDone: _prefs.getBool('onboarding_done') ?? false,
    );
  }

  Future<void> setLanguage(String lang) async {
    final safe = (lang == 'en') ? 'en' : 'ar';
    state = state.copyWith(language: safe);
    await _prefs.setString('language', safe);
  }

  Future<void> toggleLanguage() =>
      setLanguage(state.language == 'ar' ? 'en' : 'ar');

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final str = switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.system => 'system',
      ThemeMode.dark => 'dark',
    };
    await _prefs.setString('theme_mode', str);
  }

  Future<void> setUseDynamicColor(bool val) async {
    state = state.copyWith(useDynamicColor: val);
    await _prefs.setBool('use_dynamic_color', val);
  }

  Future<void> setModel(String model) async {
    final clean = model.replaceFirst('models/', '').trim();
    final safe = clean.isEmpty ? defaultModel : clean;
    state = state.copyWith(model: safe);
    await _prefs.setString('model', safe);
  }

  Future<void> setCachedModels(List<String> models) async {
    final clean = filterAndSortModels(models);
    if (clean.isEmpty) return;
    state = state.copyWith(cachedModels: clean);
    await _prefs.setStringList('cached_models', clean);
  }

  Future<void> setMode(PromptMode mode) async {
    state = state.copyWith(mode: mode);
    await _prefs.setString('prompt_mode', mode.id);
  }

  Future<void> setAutoCopy(bool val) async {
    state = state.copyWith(autoCopy: val);
    await _prefs.setBool('auto_copy', val);
  }

  Future<void> setHapticsEnabled(bool val) async {
    state = state.copyWith(hapticsEnabled: val);
    await _prefs.setBool('haptics_enabled', val);
  }

  Future<void> setUsePersonalKeys(bool val) async {
    state = state.copyWith(usePersonalKeys: val);
    await _prefs.setBool('use_personal_keys', val);
  }

  Future<void> markOnboardingDone() async {
    state = state.copyWith(onboardingDone: true);
    await _prefs.setBool('onboarding_done', true);
  }
}

final appSettingsProvider =
    NotifierProvider<AppSettingsNotifier, AppSettingsState>(
  AppSettingsNotifier.new,
);

final appStringsProvider = Provider<AppStrings>((ref) {
  final lang = ref.watch(appSettingsProvider.select((s) => s.language));
  return AppStrings(lang);
});

// ===================== Personal Encrypted API Key Pool Notifier =====================

@immutable
class ApiKeyHealthInfo {
  const ApiKeyHealthInfo({
    this.health = ApiKeyHealth.untested,
    this.latencyMs = 0,
    this.detail = '',
  });

  final ApiKeyHealth health;
  final int latencyMs;
  final String detail;
}

@immutable
class ApiKeysState {
  const ApiKeysState({
    required this.keys,
    required this.statuses,
    required this.loaded,
  });

  final List<String> keys;
  final Map<String, ApiKeyHealthInfo> statuses;
  final bool loaded;

  bool get hasUserKeys => keys.isNotEmpty;
  int get totalCount => keys.length;
  int get workingCount =>
      keys.where((k) => statuses[k]?.health == ApiKeyHealth.working).length;
  int get quotaCount =>
      keys.where((k) => statuses[k]?.health == ApiKeyHealth.quota).length;
  int get invalidCount =>
      keys.where((k) => statuses[k]?.health == ApiKeyHealth.invalid).length;

  int get availableCount => keys.where((k) {
        final h = statuses[k]?.health;
        return h != ApiKeyHealth.quota && h != ApiKeyHealth.invalid;
      }).length;

  /// Prioritizes healthy/untested personal keys ahead of quota/invalid keys.
  List<String> orderedForExecution() {
    final healthy = <String>[];
    final fallback = <String>[];
    for (final k in keys) {
      final h = statuses[k]?.health;
      if (h == ApiKeyHealth.quota || h == ApiKeyHealth.invalid) {
        fallback.add(k);
      } else {
        healthy.add(k);
      }
    }
    return <String>[...healthy, ...fallback];
  }

  ApiKeysState copyWith({
    List<String>? keys,
    Map<String, ApiKeyHealthInfo>? statuses,
    bool? loaded,
  }) {
    return ApiKeysState(
      keys: keys ?? this.keys,
      statuses: statuses ?? this.statuses,
      loaded: loaded ?? this.loaded,
    );
  }
}

class ApiKeysNotifier extends Notifier<ApiKeysState> {
  @override
  ApiKeysState build() {
    _hydrate();
    return const ApiKeysState(
      keys: <String>[],
      statuses: <String, ApiKeyHealthInfo>{},
      loaded: false,
    );
  }

  Future<void> _hydrate() async {
    final keys = await ref.read(secureKeyVaultProvider).readApiKeys();
    if (!ref.mounted) return;
    state = state.copyWith(keys: keys, loaded: true);
    if (keys.isNotEmpty && !ref.read(appSettingsProvider).onboardingDone) {
      await ref.read(appSettingsProvider.notifier).markOnboardingDone();
    }
  }

  Future<void> addKeys(Iterable<String> rawKeys) async {
    final seen = <String>{...state.keys};
    final updated = <String>[...state.keys];
    var addedAny = false;
    for (final raw in rawKeys) {
      final clean = raw.trim().replaceAll(RegExp(r'''^["',]+|["',]+$'''), '');
      if (clean.isNotEmpty && seen.add(clean)) {
        updated.add(clean);
        addedAny = true;
      }
    }
    state = state.copyWith(keys: updated);
    await ref.read(secureKeyVaultProvider).writeApiKeys(updated);
    if (addedAny) {
      // Automatically activate personal keys when the user adds their own key
      await ref.read(appSettingsProvider.notifier).setUsePersonalKeys(true);
    }
  }

  Future<void> removeKey(String key) async {
    final updated = state.keys.where((k) => k != key).toList();
    final updatedStatuses = Map<String, ApiKeyHealthInfo>.from(state.statuses)
      ..remove(key);
    state = state.copyWith(keys: updated, statuses: updatedStatuses);
    await ref.read(secureKeyVaultProvider).writeApiKeys(updated);
  }

  Future<void> reorderKeys(int oldIndex, int newIndex) async {
    final list = List<String>.from(state.keys);
    var target = newIndex;
    if (target > oldIndex) target--;
    final item = list.removeAt(oldIndex);
    list.insert(target, item);
    state = state.copyWith(keys: list);
    await ref.read(secureKeyVaultProvider).writeApiKeys(list);
  }

  void updateHealth(
    String key,
    ApiKeyHealth health, {
    int latencyMs = 0,
    String detail = '',
  }) {
    final next = Map<String, ApiKeyHealthInfo>.from(state.statuses);
    next[key] = ApiKeyHealthInfo(
      health: health,
      latencyMs: latencyMs,
      detail: detail,
    );
    state = state.copyWith(statuses: next);
  }

  Future<KeyTestResult> testSingleKey(String key) async {
    final model = ref.read(appSettingsProvider).model;
    updateHealth(key, ApiKeyHealth.testing);
    final res = await ref
        .read(geminiClientProvider)
        .testApiKey(apiKey: key, modelName: model);
    if (ref.mounted) {
      updateHealth(
        key,
        res.health,
        latencyMs: res.latencyMs,
        detail: res.message,
      );
    }
    return res;
  }

  Future<void> testAllKeys() async {
    final keysSnapshot = List<String>.from(state.keys);
    await Future.wait<KeyTestResult>(
      keysSnapshot.map(testSingleKey),
    );
  }

  Future<int> removeInvalidKeys() async {
    final toRemove = state.keys
        .where((k) => state.statuses[k]?.health == ApiKeyHealth.invalid)
        .toList();
    if (toRemove.isEmpty) return 0;

    final updated = state.keys.where((k) => !toRemove.contains(k)).toList();
    final nextStatuses = Map<String, ApiKeyHealthInfo>.from(state.statuses);
    for (final k in toRemove) {
      nextStatuses.remove(k);
    }
    state = state.copyWith(keys: updated, statuses: nextStatuses);
    await ref.read(secureKeyVaultProvider).writeApiKeys(updated);
    return toRemove.length;
  }
}

final apiKeysProvider = NotifierProvider<ApiKeysNotifier, ApiKeysState>(
  ApiKeysNotifier.new,
);

/// Convenience derived provider: true when the app is actively using the user's
/// personal API key(s) rather than the built-in 4 images/day app quota.
final usingPersonalKeyProvider = Provider<bool>((ref) {
  final hasUserKeys = ref.watch(apiKeysProvider.select((k) => k.hasUserKeys));
  final enabled =
      ref.watch(appSettingsProvider.select((s) => s.usePersonalKeys));
  return hasUserKeys && enabled;
});

// ===================== History Notifier (SQLite) =====================

class HistoryNotifier extends Notifier<List<HistoryEntry>> {
  @override
  List<HistoryEntry> build() {
    _load();
    return const <HistoryEntry>[];
  }

  Future<void> _load() async {
    final items = await ref.read(historyDatabaseProvider).getAll();
    if (!ref.mounted) return;
    state = items;
  }

  Future<void> refresh() => _load();

  Future<void> addEntry({
    required String prompt,
    required String kind,
    required String mode,
    required String platform,
    required String model,
    String identityNotes = '',
    Uint8List? sourceImageBytes,
  }) async {
    Uint8List? thumbBytes;
    if (sourceImageBytes != null && sourceImageBytes.isNotEmpty) {
      thumbBytes = await ref
          .read(mediaServiceProvider)
          .createHistoryThumbnail(sourceImageBytes);
    }
    await ref.read(historyDatabaseProvider).add(
          prompt: prompt,
          kind: kind,
          mode: mode,
          platform: platform,
          model: model,
          identityNotes: identityNotes,
          thumbnailBytes: thumbBytes,
        );
    await _load();
  }

  Future<void> toggleFavorite(HistoryEntry entry) async {
    final nextVal = !entry.favorite;
    state = state
        .map((e) => e.id == entry.id ? e.copyWith(favorite: nextVal) : e)
        .toList();
    await ref.read(historyDatabaseProvider).toggleFavorite(entry.id, nextVal);
  }

  Future<Uint8List?> deleteEntry(HistoryEntry entry) async {
    Uint8List? backupThumb;
    final thumbFile =
        await ref.read(historyDatabaseProvider).resolveThumbFile(entry.thumbName);
    if (thumbFile != null) {
      backupThumb = await thumbFile.readAsBytes();
    }
    state = state.where((e) => e.id != entry.id).toList();
    await ref
        .read(historyDatabaseProvider)
        .deleteById(entry.id, entry.thumbName);
    return backupThumb;
  }

  Future<void> undoDelete(HistoryEntry entry, Uint8List? backupThumb) async {
    await ref
        .read(historyDatabaseProvider)
        .restoreEntry(entry, thumbBytes: backupThumb);
    await _load();
  }

  Future<void> clearAll({required bool keepFavorites}) async {
    await ref
        .read(historyDatabaseProvider)
        .clearAll(keepFavorites: keepFavorites);
    await _load();
  }
}

final historyProvider = NotifierProvider<HistoryNotifier, List<HistoryEntry>>(
  HistoryNotifier.new,
);

/// Caches the history thumbnails directory path once so list scrolling is synchronous & smooth.
final historyThumbsDirProvider = FutureProvider<String>((ref) async {
  return ref.read(historyDatabaseProvider).thumbsDirectoryPath();
});

// ===================== Saved Personal Portrait Notifier =====================

class SavedPortraitNotifier extends Notifier<Uint8List?> {
  @override
  Uint8List? build() {
    _load();
    return null;
  }

  Future<void> _load() async {
    final bytes = await ref.read(secureKeyVaultProvider).readSavedPortrait();
    if (!ref.mounted) return;
    state = bytes;
  }

  Future<void> save(Uint8List bytes) async {
    await ref.read(secureKeyVaultProvider).saveDefaultPortrait(bytes);
    if (!ref.mounted) return;
    state = bytes;
  }

  Future<void> clear() async {
    await ref.read(secureKeyVaultProvider).deleteDefaultPortrait();
    if (!ref.mounted) return;
    state = null;
  }
}

final savedPortraitProvider =
    NotifierProvider<SavedPortraitNotifier, Uint8List?>(
  SavedPortraitNotifier.new,
);
