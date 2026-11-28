/// Global Riverpod 3 Providers: Settings, Encrypted API Key Pool, History DB,
/// Saved Portrait, Gemini Client, and Media Service.
library;

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/app_constants.dart';
import '../gemini/gemini_api_client.dart';
import '../l10n/app_strings.dart';
import '../media/media_service.dart';
import 'history_database.dart';
import 'secure_key_vault.dart';

// ===================== Core Singletons =====================

final sharedPrefsProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPrefsProvider must be overridden at boot');
});

final secureKeyVaultProvider = Provider<SecureKeyVault>(
  (ref) => SecureKeyVault(),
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

// ===================== App Settings Notifier =====================

@immutable
class AppSettingsState {
  const AppSettingsState({
    required this.language,
    required this.themeMode,
    required this.useDynamicColor,
    required this.model,
    required this.cachedModels,
    required this.platform,
    required this.mode,
    required this.autoCopy,
    required this.hapticsEnabled,
    required this.onboardingDone,
  });

  final String language;
  final ThemeMode themeMode;
  final bool useDynamicColor;
  final String model;
  final List<String> cachedModels;
  final TargetPlatformPreset platform;
  final PromptMode mode;
  final bool autoCopy;
  final bool hapticsEnabled;
  final bool onboardingDone;

  AppSettingsState copyWith({
    String? language,
    ThemeMode? themeMode,
    bool? useDynamicColor,
    String? model,
    List<String>? cachedModels,
    TargetPlatformPreset? platform,
    PromptMode? mode,
    bool? autoCopy,
    bool? hapticsEnabled,
    bool? onboardingDone,
  }) {
    return AppSettingsState(
      language: language ?? this.language,
      themeMode: themeMode ?? this.themeMode,
      useDynamicColor: useDynamicColor ?? this.useDynamicColor,
      model: model ?? this.model,
      cachedModels: cachedModels ?? this.cachedModels,
      platform: platform ?? this.platform,
      mode: mode ?? this.mode,
      autoCopy: autoCopy ?? this.autoCopy,
      hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      onboardingDone: onboardingDone ?? this.onboardingDone,
    );
  }
}

class AppSettingsNotifier extends Notifier<AppSettingsState> {
  SharedPreferences get _prefs => ref.read(sharedPrefsProvider);

  @override
  AppSettingsState build() {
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
    final cached = filterAndSortModels(<String>[...rawCached, ...freeTierModels]);

    return AppSettingsState(
      language: lang,
      themeMode: themeMode,
      useDynamicColor: _prefs.getBool('use_dynamic_color') ?? false,
      model: savedModel,
      cachedModels: cached.isEmpty ? List<String>.from(freeTierModels) : cached,
      platform: TargetPlatformPreset.fromId(_prefs.getString('target_platform')),
      mode: PromptMode.fromId(_prefs.getString('prompt_mode')),
      autoCopy: _prefs.getBool('auto_copy') ?? true,
      hapticsEnabled: _prefs.getBool('haptics_enabled') ?? true,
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

  Future<void> setPlatform(TargetPlatformPreset platform) async {
    state = state.copyWith(platform: platform);
    await _prefs.setString('target_platform', platform.id);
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

// ===================== Encrypted API Key Pool Notifier =====================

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

  int get totalCount => keys.length;
  int get workingCount =>
      keys.where((k) => statuses[k]?.health == ApiKeyHealth.working).length;
  int get quotaCount =>
      keys.where((k) => statuses[k]?.health == ApiKeyHealth.quota).length;
  int get invalidCount =>
      keys.where((k) => statuses[k]?.health == ApiKeyHealth.invalid).length;

  /// Keys that are NOT known-bad (shown on status pills: working/untested).
  int get availableCount => keys
      .where((k) {
        final h = statuses[k]?.health;
        return h != ApiKeyHealth.quota && h != ApiKeyHealth.invalid;
      })
      .length;

  /// Prioritizes healthy/untested keys ahead of quota/invalid keys.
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
    for (final raw in rawKeys) {
      final clean = raw.trim().replaceAll(RegExp(r'''^["',]+|["',]+$'''), '');
      if (clean.isNotEmpty && seen.add(clean)) {
        updated.add(clean);
      }
    }
    state = state.copyWith(keys: updated);
    await ref.read(secureKeyVaultProvider).writeApiKeys(updated);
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

final savedPortraitProvider = NotifierProvider<SavedPortraitNotifier, Uint8List?>(
  SavedPortraitNotifier.new,
);
