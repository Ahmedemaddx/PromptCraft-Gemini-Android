import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/media/native_bridge.dart';
import '../../core/quota/daily_quota_manager.dart';
import '../../core/storage/app_settings_provider.dart';
import '../../shared/widgets/brand_icons.dart';
import '../../shared/widgets/premium_widgets.dart';
import '../../shared/widgets/studio_sheets.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _newKeyCtrl = TextEditingController();
  final Set<String> _revealedKeys = <String>{};
  bool _fetchingModels = false;
  bool _testingAll = false;

  @override
  void dispose() {
    _newKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _addSingleKey() async {
    final val = _newKeyCtrl.text.trim();
    if (val.isEmpty) return;
    await ref.read(apiKeysProvider.notifier).addKeys(<String>[val]);
    _newKeyCtrl.clear();
    if (!mounted) return;
    // Automatically run quick health check on newly added personal key
    await ref.read(apiKeysProvider.notifier).testSingleKey(val);
  }

  Future<void> _openBulkPasteSheet() async {
    final s = ref.read(appStringsProvider);
    final ctrl = TextEditingController();
    final text = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.viewInsetsOf(ctx).bottom + 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              s.t('settings_bulk_title'),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: ctrl,
              autofocus: true,
              minLines: 4,
              maxLines: 8,
              textDirection: TextDirection.ltr,
              style: AppTheme.mono(fontSize: 12),
              decoration: InputDecoration(
                hintText: s.t('settings_bulk_hint'),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, ctrl.text),
              child: Text(s.t('settings_add')),
            ),
          ],
        ),
      ),
    );
    ctrl.dispose();
    if (text == null || text.trim().isEmpty) return;
    final lines = text.split(RegExp(r'[\r\n]+'));
    await ref.read(apiKeysProvider.notifier).addKeys(lines);
  }

  Future<void> _testAll() async {
    if (_testingAll) return;
    setState(() => _testingAll = true);
    try {
      await ref.read(apiKeysProvider.notifier).testAllKeys();
    } finally {
      if (mounted) setState(() => _testingAll = false);
    }
  }

  Future<void> _removeInvalid() async {
    final s = ref.read(appStringsProvider);
    final removed =
        await ref.read(apiKeysProvider.notifier).removeInvalidKeys();
    if (!mounted) return;
    if (removed == 0) {
      showStudioSnack(context, s.t('settings_no_invalid'));
    }
  }

  Future<void> _fetchLiveModels() async {
    final s = ref.read(appStringsProvider);
    final userKeys = ref.read(apiKeysProvider).orderedForExecution();

    setState(() => _fetchingModels = true);
    try {
      final List<String> models;
      if (userKeys.isNotEmpty) {
        models = await ref
            .read(geminiClientProvider)
            .fetchLiveFreeTierModels(apiKeys: userKeys);
      } else {
        models = await ref.read(cloudServiceProvider).fetchCloudModels();
      }
      await ref.read(appSettingsProvider.notifier).setCachedModels(models);
      if (!mounted) return;
      showStudioSnack(
        context,
        s.t('settings_models_updated', <String, Object?>{'n': models.length}),
        isSuccess: true,
      );
    } catch (e) {
      if (mounted) {
        showStudioSnack(
          context,
          userKeys.isNotEmpty
              ? e.toString().replaceFirst('Exception: ', '')
              : s.t('err_network'),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _fetchingModels = false);
    }
  }

  String _maskKey(String key) {
    if (key.length <= 10) return '••••••••••';
    return '${key.substring(0, 6)}••••••••${key.substring(key.length - 4)}';
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final settings = ref.watch(appSettingsProvider);
    final keysState = ref.watch(apiKeysProvider);
    final quota = ref.watch(dailyQuotaProvider);
    final usingPersonal = ref.watch(usingPersonalKeyProvider);

    final now = DateTime.now().toUtc();
    final nextResetLocal = PacificQuotaSchedule.nextResetLocal(now);
    final remDur = PacificQuotaSchedule.timeUntilReset(now);
    final resetTimeStr = PacificQuotaSchedule.formatLocalResetTime(
      nextResetLocal,
      lang: settings.language,
    );
    final remDurStr = PacificQuotaSchedule.formatRemainingDuration(
      remDur,
      lang: settings.language,
    );

    return Scaffold(
      body: CustomScrollView(
        slivers: <Widget>[
          SliverAppBar(
            floating: true,
            snap: true,
            toolbarHeight: 66,
            backgroundColor: p.canvas.withValues(alpha: 0.96),
            title: Row(
              children: <Widget>[
                const AppLogoMark(size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    s.t('settings_title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              IconButton(
                tooltip: s.t('updates_btn'),
                onPressed: () => showFollowUpdatesSheet(context, s, ref: ref),
                icon: Badge(
                  isLabelVisible: ref.watch(availableUpdateProvider) != null,
                  child: const Icon(Icons.system_update_rounded, size: 20),
                ),
              ),
            ],
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
            sliver: SliverList(
              delegate: SliverChildListDelegate(<Widget>[
                // ===================== 0. Daily Quota & Active Mode Card =====================
                StudioCard(
                  padding: const EdgeInsets.all(15),
                  borderColor: usingPersonal
                      ? p.okBorder.withValues(alpha: 0.7)
                      : (quota.isExhausted
                          ? p.warnBorder.withValues(alpha: 0.75)
                          : p.brandBlue.withValues(alpha: 0.4)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: usingPersonal
                                  ? p.okSoft
                                  : (quota.isExhausted
                                      ? p.warnSoft
                                      : p.primarySoft),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              usingPersonal
                                  ? Icons.verified_rounded
                                  : Icons.auto_awesome_rounded,
                              size: 20,
                              color: usingPersonal
                                  ? p.ok
                                  : (quota.isExhausted ? p.warn : p.brandBlue),
                            ),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  usingPersonal
                                      ? s.t('quota_mode_personal_title')
                                      : s.t('quota_mode_free_title'),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  usingPersonal
                                      ? s.t('quota_mode_personal_desc')
                                      : s.t(
                                          'quota_mode_free_desc',
                                          <String, Object?>{
                                            'rem': quota.remaining,
                                            'total': quota.dailyLimit,
                                          },
                                        ),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (!usingPersonal)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: quota.isExhausted
                                    ? p.warnSoft
                                    : p.primarySoft,
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${quota.remaining}/${quota.dailyLimit}',
                                style: AppTheme.mono(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: quota.isExhausted
                                      ? p.warnText
                                      : p.primaryText,
                                ),
                              ),
                            ),
                        ],
                      ),
                      if (!usingPersonal) ...<Widget>[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: quota.remaining / quota.dailyLimit,
                            minHeight: 6,
                            backgroundColor: p.surfaceSoft,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              quota.isExhausted ? p.warn : p.brandBlue,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 15,
                                  color: p.brandBlue,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    s.t('quota_reset_line', <String, Object?>{
                                      'time': resetTimeStr,
                                      'remaining': remDurStr,
                                    }),
                                    style: TextStyle(
                                      fontSize: 11.8,
                                      fontWeight: FontWeight.w700,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              s.t('quota_reset_pacific_note'),
                              style: TextStyle(
                                fontSize: 10.8,
                                color: p.textSecondary,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (keysState.hasUserKeys) ...<Widget>[
                        const SizedBox(height: 6),
                        SwitchListTile.adaptive(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            s.t('quota_switch_personal'),
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          value: settings.usePersonalKeys,
                          onChanged: ref
                              .read(appSettingsProvider.notifier)
                              .setUsePersonalKeys,
                        ),
                      ],
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => showApiKeyGuideSheet(context, s),
                        icon: const Icon(Icons.menu_book_rounded, size: 17),
                        label: Text(s.t('quota_btn_guide')),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ===================== 1. Personal Encrypted API Keys Vault =====================
                StudioCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.shield_rounded,
                            size: 19,
                            color: p.brandBlue,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  s.t('settings_keys_sec'),
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color: p.textPrimary,
                                  ),
                                ),
                                Text(
                                  s.t('settings_keys_sub'),
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      if (keysState.keys.isEmpty) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: p.surfaceElevated,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: p.border),
                          ),
                          child: Text(
                            s.t('settings_keys_empty_hint'),
                            style: TextStyle(
                              fontSize: 11.8,
                              height: 1.45,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ] else ...<Widget>[
                        // 4-Stat Health Summary Grid (Personal Keys Only)
                        Row(
                          children: <Widget>[
                            _StatMiniTile(
                              label: s.t('settings_summary_total'),
                              value: '${keysState.totalCount}',
                              color: p.textPrimary,
                              bg: p.surfaceElevated,
                            ),
                            const SizedBox(width: 6),
                            _StatMiniTile(
                              label: s.t('settings_summary_ok'),
                              value: '${keysState.workingCount}',
                              color: p.okText,
                              bg: p.okSoft,
                            ),
                            const SizedBox(width: 6),
                            _StatMiniTile(
                              label: s.t('settings_summary_quota'),
                              value: '${keysState.quotaCount}',
                              color: p.warnText,
                              bg: p.warnSoft,
                            ),
                            const SizedBox(width: 6),
                            _StatMiniTile(
                              label: s.t('settings_summary_bad'),
                              value: '${keysState.invalidCount}',
                              color: p.dangerText,
                              bg: p.dangerSoft,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Quick Vault Actions Row
                      Wrap(
                        spacing: 7,
                        runSpacing: 7,
                        children: <Widget>[
                          ActionChip(
                            avatar: Icon(
                              Icons.menu_book_rounded,
                              size: 16,
                              color: p.brandCyan,
                            ),
                            label: Text(s.t('quota_btn_guide')),
                            onPressed: () => showApiKeyGuideSheet(context, s),
                          ),
                          ActionChip(
                            avatar: Icon(
                              Icons.open_in_new_rounded,
                              size: 15,
                              color: p.ok,
                            ),
                            label: Text(s.t('onboard_get_key')),
                            onPressed: () =>
                                NativeAndroidBridge.openUrl(aiStudioApiKeyUrl),
                          ),
                          ActionChip(
                            avatar: Icon(
                              Icons.playlist_add_rounded,
                              size: 16,
                              color: p.brandViolet,
                            ),
                            label: Text(s.t('settings_paste_bulk')),
                            onPressed: _openBulkPasteSheet,
                          ),
                          if (keysState.keys.isNotEmpty) ...<Widget>[
                            ActionChip(
                              avatar: _testingAll
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : Icon(
                                      Icons.bolt_rounded,
                                      size: 16,
                                      color: p.brandBlue,
                                    ),
                              label: Text(s.t('settings_test_all')),
                              onPressed: _testingAll ? null : _testAll,
                            ),
                            ActionChip(
                              avatar: Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: p.danger,
                              ),
                              label: Text(s.t('settings_remove_invalid')),
                              onPressed: _removeInvalid,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Personal Keys List (Built-in app keys NEVER appear here)
                      ...List<Widget>.generate(keysState.keys.length, (i) {
                        final key = keysState.keys[i];
                        final info = keysState.statuses[key] ??
                            const ApiKeyHealthInfo();
                        final revealed = _revealedKeys.contains(key);
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _ApiKeyTile(
                            index: i,
                            total: keysState.keys.length,
                            displayKey: revealed ? key : _maskKey(key),
                            revealed: revealed,
                            info: info,
                            strings: s,
                            onToggleReveal: () {
                              setState(() {
                                if (revealed) {
                                  _revealedKeys.remove(key);
                                } else {
                                  _revealedKeys.add(key);
                                }
                              });
                            },
                            onTest: () => ref
                                .read(apiKeysProvider.notifier)
                                .testSingleKey(key),
                            onMoveUp: i > 0
                                ? () => ref
                                    .read(apiKeysProvider.notifier)
                                    .reorderKeys(i, i - 1)
                                : null,
                            onDelete: () => ref
                                .read(apiKeysProvider.notifier)
                                .removeKey(key),
                          ),
                        );
                      }),

                      // Add Single Personal Key Input
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: TextField(
                              controller: _newKeyCtrl,
                              textDirection: TextDirection.ltr,
                              obscureText: true,
                              style: AppTheme.mono(fontSize: 12),
                              onSubmitted: (_) => _addSingleKey(),
                              decoration: InputDecoration(
                                hintText: s.t('settings_key_placeholder'),
                                hintTextDirection: s.textDirection,
                                isDense: true,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _addSingleKey,
                            child: const Icon(Icons.add_rounded, size: 20),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ===================== 2. Verified Free-Tier Models =====================
                StudioCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.smart_toy_rounded,
                            size: 19,
                            color: p.brandViolet,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.t('settings_model_sec'),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          TextButton.icon(
                            onPressed:
                                _fetchingModels ? null : _fetchLiveModels,
                            icon: _fetchingModels
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : const Icon(Icons.refresh_rounded, size: 17),
                            label: Text(
                              _fetchingModels
                                  ? s.t('settings_fetching')
                                  : s.t('settings_fetch_models'),
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ...settings.cachedModels.map((modelId) {
                        final selected = modelId == settings.model;
                        final descPair = modelDescriptions[modelId];
                        final desc = descPair != null
                            ? (settings.language == 'ar'
                                ? descPair.ar
                                : descPair.en)
                            : (settings.language == 'ar'
                                ? 'نموذج Gemini مجاني للرؤية والوصف'
                                : 'Free-Tier Gemini Vision Model');
                        final isRec = desc.startsWith('★');

                        return Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(14),
                            onTap: () => ref
                                .read(appSettingsProvider.notifier)
                                .setModel(modelId),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: selected
                                    ? p.primarySoft
                                    : p.surfaceElevated,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: selected ? p.brandBlue : p.border,
                                  width: selected ? 1.5 : 1,
                                ),
                              ),
                              child: Row(
                                children: <Widget>[
                                  Icon(
                                    selected
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_unchecked_rounded,
                                    size: 20,
                                    color:
                                        selected ? p.brandBlue : p.textMuted,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: <Widget>[
                                        Text(
                                          modelId,
                                          style: AppTheme.mono(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: selected
                                                ? p.primaryText
                                                : p.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          desc,
                                          style: TextStyle(
                                            fontSize: 11.2,
                                            color: isRec
                                                ? p.ok
                                                : p.textSecondary,
                                            fontWeight: isRec
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ===================== 3. Appearance, Language & Prefs =====================
                StudioCard(
                  padding: const EdgeInsets.all(15),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.palette_rounded,
                            size: 19,
                            color: p.brandCyan,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            s.t('settings_appearance_sec'),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Language Segmented Button
                      Text(
                        s.t('settings_lang_label'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<String>(
                        segments: const <ButtonSegment<String>>[
                          ButtonSegment<String>(
                            value: 'ar',
                            label: Text('العربية (RTL)'),
                          ),
                          ButtonSegment<String>(
                            value: 'en',
                            label: Text('English (LTR)'),
                          ),
                        ],
                        selected: <String>{settings.language},
                        onSelectionChanged: (v) {
                          if (v.isNotEmpty) {
                            ref
                                .read(appSettingsProvider.notifier)
                                .setLanguage(v.first);
                          }
                        },
                      ),
                      const SizedBox(height: 14),

                      // Theme Segmented Button
                      Text(
                        s.t('settings_theme_label'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SegmentedButton<ThemeMode>(
                        segments: <ButtonSegment<ThemeMode>>[
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.dark,
                            icon: const Icon(Icons.dark_mode_rounded, size: 15),
                            label: Text(
                              s.t('theme_dark'),
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.light,
                            icon:
                                const Icon(Icons.light_mode_rounded, size: 15),
                            label: Text(
                              s.t('theme_light'),
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          ButtonSegment<ThemeMode>(
                            value: ThemeMode.system,
                            icon: const Icon(
                              Icons.brightness_auto_rounded,
                              size: 15,
                            ),
                            label: Text(
                              s.t('theme_system'),
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                        selected: <ThemeMode>{settings.themeMode},
                        onSelectionChanged: (v) {
                          if (v.isNotEmpty) {
                            ref
                                .read(appSettingsProvider.notifier)
                                .setThemeMode(v.first);
                          }
                        },
                      ),
                      const SizedBox(height: 10),

                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.t('settings_dynamic_color'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: settings.useDynamicColor,
                        onChanged: ref
                            .read(appSettingsProvider.notifier)
                            .setUseDynamicColor,
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.t('settings_auto_copy'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: settings.autoCopy,
                        onChanged: ref
                            .read(appSettingsProvider.notifier)
                            .setAutoCopy,
                      ),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          s.t('settings_haptics'),
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        value: settings.hapticsEnabled,
                        onChanged: ref
                            .read(appSettingsProvider.notifier)
                            .setHapticsEnabled,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ===================== 4. About, Updates & ByteAhmed Developer Card =====================
                StudioCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          const AppLogoMark(size: 48),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Row(
                                  children: <Widget>[
                                    Flexible(
                                      child: Text(
                                        appName,
                                        style: TextStyle(
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w800,
                                          color: p.textPrimary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: p.primarySoft,
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        'v$appVersion',
                                        style: AppTheme.mono(
                                          fontSize: 10.5,
                                          color: p.primaryText,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  s.t('about_sub'),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Dedicated Prominent Follow Updates Button (In-App + Website + WhatsApp Channel)
                      AuroraCtaButton(
                        label: s.t('updates_btn'),
                        icon: Icons.system_update_rounded,
                        height: 48,
                        hapticsEnabled: settings.hapticsEnabled,
                        onPressed: () =>
                            showFollowUpdatesSheet(context, s, ref: ref),
                      ),
                      const SizedBox(height: 14),
                      const Divider(),
                      const SizedBox(height: 12),

                      // Quick Start Guide
                      Text(
                        s.t('about_guide_title'),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      _GuideBox(
                        title: s.t('about_step1_t'),
                        desc: s.t('about_step1_d'),
                      ),
                      const SizedBox(height: 7),
                      _GuideBox(
                        title: s.t('about_step2_t'),
                        desc: s.t('about_step2_d'),
                      ),
                      const SizedBox(height: 7),
                      _GuideBox(
                        title: s.t('about_step3_t'),
                        desc: s.t('about_step3_d'),
                      ),
                      const SizedBox(height: 14),

                      // Developer Spotlight (ByteAhmed)
                      Text(
                        s.t('about_dev_name'),
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.t('about_dev_role'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: p.primaryText,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        s.t('about_dev_bio'),
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: p.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: p.primarySoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: p.brandBlue.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          s.t('about_updates_note'),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: p.primaryText,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Official YouTube Channel + 4 Branded Buttons
                      _BrandChannelBtn(
                        label: s.t('about_btn_youtube'),
                        color: const Color(0xFFDC2626),
                        icon: const BrandSocialIcon.youtube(size: 19),
                        onTap: () =>
                            NativeAndroidBridge.openUrl(devYoutubeUrl),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _BrandChannelBtn(
                              label: s.t('about_btn_website'),
                              color: const Color(0xFF1D4ED8),
                              icon: const BrandSocialIcon.website(size: 18),
                              onTap: () =>
                                  NativeAndroidBridge.openUrl(devWebsiteUrl),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _BrandChannelBtn(
                              label: s.t('about_btn_facebook'),
                              color: const Color(0xFF1877F2),
                              icon: const BrandSocialIcon.facebook(size: 18),
                              onTap: () =>
                                  NativeAndroidBridge.openUrl(devFacebookUrl),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: _BrandChannelBtn(
                              label: s.t('about_btn_whatsapp'),
                              color: const Color(0xFF16A34A),
                              icon: const BrandSocialIcon.whatsapp(size: 18),
                              onTap: () =>
                                  NativeAndroidBridge.openUrl(devWhatsappUrl),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _BrandChannelBtn(
                              label: s.t('about_btn_telegram'),
                              color: const Color(0xFF0088CC),
                              icon: const BrandSocialIcon.telegram(size: 18),
                              onTap: () =>
                                  NativeAndroidBridge.openUrl(devTelegramUrl),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        s.t('about_copyright'),
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatMiniTile extends StatelessWidget {
  const _StatMiniTile({
    required this.label,
    required this.value,
    required this.color,
    required this.bg,
  });

  final String label;
  final String value;
  final Color color;
  final Color bg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: <Widget>[
            Text(
              value,
              style: AppTheme.mono(
                fontSize: 14,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ApiKeyTile extends StatelessWidget {
  const _ApiKeyTile({
    required this.index,
    required this.total,
    required this.displayKey,
    required this.revealed,
    required this.info,
    required this.strings,
    required this.onToggleReveal,
    required this.onTest,
    required this.onMoveUp,
    required this.onDelete,
  });

  final int index;
  final int total;
  final String displayKey;
  final bool revealed;
  final ApiKeyHealthInfo info;
  final AppStrings strings;
  final VoidCallback onToggleReveal;
  final VoidCallback onTest;
  final VoidCallback? onMoveUp;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (badgeText, badgeFg, badgeBg, borderCol) = switch (info.health) {
      ApiKeyHealth.working => (
          strings.t(
            'settings_badge_working',
            <String, Object?>{'ms': info.latencyMs},
          ),
          p.okText,
          p.okSoft,
          p.okBorder,
        ),
      ApiKeyHealth.quota => (
          strings.t('settings_badge_quota'),
          p.warnText,
          p.warnSoft,
          p.warnBorder,
        ),
      ApiKeyHealth.invalid => (
          strings.t('settings_badge_invalid'),
          p.dangerText,
          p.dangerSoft,
          p.dangerBorder,
        ),
      ApiKeyHealth.testing => (
          strings.t('settings_badge_testing'),
          p.primaryText,
          p.primarySoft,
          p.brandBlue,
        ),
      ApiKeyHealth.untested => (
          strings.t('settings_badge_untested'),
          p.textSecondary,
          p.surfaceSoft,
          p.border,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: borderCol.withValues(alpha: 0.7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                '#${index + 1}',
                style: AppTheme.mono(fontSize: 11, color: p.textMuted),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  displayKey,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textDirection: TextDirection.ltr,
                  style: AppTheme.mono(fontSize: 12, color: p.textPrimary),
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: badgeFg,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: <Widget>[
              if (onMoveUp != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.arrow_upward_rounded, size: 17),
                  onPressed: onMoveUp,
                ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  revealed
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 17,
                ),
                onPressed: onToggleReveal,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(Icons.bolt_rounded, size: 18, color: p.brandBlue),
                onPressed:
                    info.health == ApiKeyHealth.testing ? null : onTest,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 17,
                  color: p.danger,
                ),
                onPressed: onDelete,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GuideBox extends StatelessWidget {
  const _GuideBox({required this.title, required this.desc});

  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: TextStyle(
              fontSize: 12.2,
              fontWeight: FontWeight.w800,
              color: p.primaryText,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            desc,
            style: TextStyle(
              fontSize: 11.5,
              height: 1.4,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _BrandChannelBtn extends StatelessWidget {
  const _BrandChannelBtn({
    required this.label,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final Color color;
  final Widget icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(13),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 10),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              icon,
              const SizedBox(width: 7),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
