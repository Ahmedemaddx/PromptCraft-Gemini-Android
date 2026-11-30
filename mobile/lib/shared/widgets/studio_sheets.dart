/// Shared Lightweight Bottom Sheets for Prompt Gemini:
/// - Follow Updates (Official Website + WhatsApp Channel)
/// - Step-by-Step Guide to Get a Free Personal Gemini API Key
/// - Daily Quota & Key Mode Overview (Local Timezone Reset from 12:00 AM PT)
/// - Smart API Error / Daily Limit -> Own Key Recommendation Sheet
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/cloud/cloud_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/media/native_bridge.dart';
import '../../core/quota/daily_quota_manager.dart';
import '../../core/storage/app_settings_provider.dart';
import 'brand_icons.dart';
import 'premium_widgets.dart';
import 'update_dialog.dart';

/// Server-first Update Check Flow:
/// 1. Checks the cloud server first to see if a newer release is available.
/// 2. If an update exists -> launches the direct in-app update sheet immediately.
/// 3. If the server confirms the app is up-to-date -> informs the user cleanly.
/// 4. If contacting the server fails -> automatically opens the fallback sheet
///    offering Official Website & WhatsApp Updates Channel (+ Retry button).
Future<void> checkAndHandleAppUpdate(
  BuildContext context,
  WidgetRef ref,
) async {
  final s = ref.read(appStringsProvider);
  final p = context.palette;
  final navigator = Navigator.of(context, rootNavigator: true);

  var dialogOpen = true;
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    useRootNavigator: true,
    builder: (dialogCtx) => PopScope(
      canPop: false,
      child: AlertDialog(
        contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        content: Row(
          children: <Widget>[
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: p.brandBlue,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                s.t('upd_checking_server'),
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  ).whenComplete(() => dialogOpen = false);

  CloudBootstrapResult res;
  try {
    final usingPersonal = ref.read(usingPersonalKeyProvider);
    res = await ref.read(cloudServiceProvider).bootstrap(
          lang: s.lang,
          usesPersonalKey: usingPersonal,
        );
  } catch (e) {
    res = CloudBootstrapResult(
      serverReachable: false,
      errorDetail: e.toString(),
    );
  }

  if (dialogOpen && navigator.canPop()) {
    navigator.pop();
  }

  if (res.quota != null) {
    await ref.read(dailyQuotaProvider.notifier).syncFromServer(res.quota!);
  }

  if (!context.mounted) return;

  if (res.update != null) {
    ref.read(availableUpdateProvider.notifier).setUpdate(res.update);
    await showInAppUpdateSheet(context, update: res.update!);
    return;
  }

  if (res.serverReachable) {
    showStudioSnack(
      context,
      s.t('upd_up_to_date', <String, Object?>{'ver': appVersion}),
      isSuccess: true,
      duration: const Duration(milliseconds: 3800),
      action: SnackBarAction(
        label: s.t('updates_channels_action'),
        onPressed: () {
          if (!context.mounted) return;
          showFollowUpdatesSheet(
            context,
            s,
            ref: ref,
            serverFailed: false,
          );
        },
      ),
    );
    return;
  }

  // Server check failed -> offer Website & WhatsApp Updates Channel fallback!
  await showFollowUpdatesSheet(
    context,
    s,
    ref: ref,
    serverFailed: true,
  );
}

/// Opens the Follow Updates sheet with Website and WhatsApp Channel
/// (automatically triggered as fallback when the server check cannot be completed).
Future<void> showFollowUpdatesSheet(
  BuildContext context,
  AppStrings s, {
  WidgetRef? ref,
  bool serverFailed = false,
}) {
  final p = context.palette;
  final hasWaChannel = updatesWhatsappChannelUrl.trim().isNotEmpty;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: serverFailed ? p.warnSoft : p.primarySoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    serverFailed
                        ? Icons.cloud_off_rounded
                        : Icons.system_update_rounded,
                    color: serverFailed ? p.warn : p.brandBlue,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.t('updates_title'),
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (serverFailed) ...<Widget>[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.warnSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: p.warnBorder.withValues(alpha: 0.75),
                  ),
                ),
                child: Text(
                  s.t('upd_server_failed_banner'),
                  style: TextStyle(
                    fontSize: 12.2,
                    height: 1.45,
                    fontWeight: FontWeight.w700,
                    color: p.warnText,
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ] else ...<Widget>[
              Text(
                s.t('updates_sub'),
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.45,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
            ],

            // Official Website Option
            _UpdateChannelCard(
              color: const Color(0xFF1D4ED8),
              icon: const BrandSocialIcon.website(size: 22),
              title: s.t('updates_website_t'),
              subtitle: s.t('updates_website_d'),
              onTap: () {
                Navigator.pop(ctx);
                NativeAndroidBridge.openUrl(devWebsiteUrl);
              },
            ),
            const SizedBox(height: 10),

            // WhatsApp Updates Channel Option
            _UpdateChannelCard(
              color: const Color(0xFF16A34A),
              icon: const BrandSocialIcon.whatsapp(size: 22),
              title: s.t('updates_wa_t'),
              subtitle: s.t('updates_wa_d'),
              onTap: () {
                Navigator.pop(ctx);
                if (hasWaChannel) {
                  NativeAndroidBridge.openUrl(updatesWhatsappChannelUrl);
                } else {
                  showStudioSnack(
                    context,
                    s.t('updates_wa_soon'),
                    duration: const Duration(milliseconds: 3600),
                  );
                }
              },
            ),

            if (ref != null && serverFailed) ...<Widget>[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  checkAndHandleAppUpdate(context, ref);
                },
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(s.t('upd_retry_server')),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Opens a beginner-friendly 5-step visual guide on obtaining a free Google Gemini API key.
Future<void> showApiKeyGuideSheet(
  BuildContext context,
  AppStrings s, {
  VoidCallback? onGoToSettings,
}) {
  final p = context.palette;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.82,
      minChildSize: 0.5,
      maxChildSize: 0.94,
      builder: (_, scrollCtrl) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.okSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.key_rounded, color: p.ok, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    s.t('guide_title'),
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              s.t('guide_sub'),
              style: TextStyle(
                fontSize: 12.5,
                height: 1.45,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 14),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                children: <Widget>[
                  _GuideStepTile(
                    num: '1',
                    title: s.t('guide_s1_t'),
                    desc: s.t('guide_s1_d'),
                  ),
                  const SizedBox(height: 8),
                  _GuideStepTile(
                    num: '2',
                    title: s.t('guide_s2_t'),
                    desc: s.t('guide_s2_d'),
                  ),
                  const SizedBox(height: 8),
                  _GuideStepTile(
                    num: '3',
                    title: s.t('guide_s3_t'),
                    desc: s.t('guide_s3_d'),
                  ),
                  const SizedBox(height: 8),
                  _GuideStepTile(
                    num: '4',
                    title: s.t('guide_s4_t'),
                    desc: s.t('guide_s4_d'),
                  ),
                  const SizedBox(height: 8),
                  _GuideStepTile(
                    num: '5',
                    title: s.t('guide_s5_t'),
                    desc: s.t('guide_s5_d'),
                  ),
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: p.brandBlue.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Icon(
                          Icons.verified_user_rounded,
                          size: 18,
                          color: p.brandBlue,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Text(
                            s.t('guide_tip'),
                            style: TextStyle(
                              fontSize: 11.8,
                              height: 1.45,
                              fontWeight: FontWeight.w600,
                              color: p.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: () => NativeAndroidBridge.openUrl(aiStudioApiKeyUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(s.t('guide_open_studio')),
            ),
            if (onGoToSettings != null) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  onGoToSettings();
                },
                icon: const Icon(Icons.vpn_key_outlined, size: 18),
                label: Text(s.t('guide_go_settings')),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Shows current Daily Free Quota (or Personal Key status) with local reset time
/// calculated automatically from 12:00 AM Pacific Time.
Future<void> showQuotaStatusSheet(BuildContext context, WidgetRef ref) {
  final quota = ref.read(dailyQuotaProvider.notifier).refreshIfDayChanged();
  final usingPersonal = ref.read(usingPersonalKeyProvider);
  final s = ref.read(appStringsProvider);
  final p = context.palette;

  final now = DateTime.now().toUtc();
  final nextResetLocal = PacificQuotaSchedule.nextResetLocal(now);
  final remainingDur = PacificQuotaSchedule.timeUntilReset(now);
  final localTimeStr = PacificQuotaSchedule.formatLocalResetTime(
    nextResetLocal,
    lang: s.lang,
  );
  final remDurStr = PacificQuotaSchedule.formatRemainingDuration(
    remainingDur,
    lang: s.lang,
  );

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Text(
              s.t('quota_sheet_title'),
              style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 14),

            // Status Card
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: usingPersonal ? p.okSoft : p.surfaceElevated,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: usingPersonal
                      ? p.okBorder
                      : (quota.isExhausted ? p.warnBorder : p.border),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        usingPersonal
                            ? Icons.verified_rounded
                            : Icons.auto_awesome_rounded,
                        size: 20,
                        color: usingPersonal
                            ? p.ok
                            : (quota.isExhausted ? p.warn : p.brandBlue),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          usingPersonal
                              ? s.t('quota_mode_personal_title')
                              : s.t('quota_mode_free_title'),
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: usingPersonal ? p.okText : p.textPrimary,
                          ),
                        ),
                      ),
                      if (!usingPersonal)
                        Text(
                          '${quota.remaining}/${quota.dailyLimit}',
                          style: AppTheme.mono(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: quota.isExhausted ? p.warn : p.brandBlue,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    usingPersonal
                        ? s.t('quota_mode_personal_desc')
                        : s.t('quota_mode_free_desc', <String, Object?>{
                            'rem': quota.remaining,
                            'total': quota.dailyLimit,
                          }),
                    style: TextStyle(
                      fontSize: 12,
                      color: usingPersonal ? p.okText : p.textSecondary,
                    ),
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
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Pacific -> Local Timezone Reset Card
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.primarySoft,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: p.brandBlue.withValues(alpha: 0.3),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Icon(
                        Icons.schedule_rounded,
                        size: 17,
                        color: p.brandBlue,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          s.t('quota_reset_line', <String, Object?>{
                            'time': localTimeStr,
                            'remaining': remDurStr,
                          }),
                          style: TextStyle(
                            fontSize: 12.2,
                            fontWeight: FontWeight.w800,
                            color: p.primaryText,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.t('quota_reset_pacific_note'),
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.35,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (!usingPersonal) ...<Widget>[
              Text(
                s.t('quota_upgrade_title'),
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                s.t('quota_upgrade_desc'),
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 14),
            ],

            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                context.go('/settings');
              },
              icon: const Icon(Icons.key_rounded, size: 18),
              label: Text(s.t('quota_btn_add_own_key')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                showApiKeyGuideSheet(
                  context,
                  s,
                  onGoToSettings: () => context.go('/settings'),
                );
              },
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text(s.t('quota_btn_guide')),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Proactive recommendation sheet shown whenever the daily 4-image app limit is reached
/// OR Gemini API returns 429 Too Many Requests / Daily Quota Exhausted.
Future<void> showOwnKeySuggestionSheet(
  BuildContext context, {
  required AppStrings s,
  required OwnKeySuggestionReason reason,
  required VoidCallback onAddOwnKey,
}) {
  final p = context.palette;
  final now = DateTime.now().toUtc();
  final nextResetLocal = PacificQuotaSchedule.nextResetLocal(now);
  final remainingDur = PacificQuotaSchedule.timeUntilReset(now);
  final localTimeStr = PacificQuotaSchedule.formatLocalResetTime(
    nextResetLocal,
    lang: s.lang,
  );
  final remDurStr = PacificQuotaSchedule.formatRemainingDuration(
    remainingDur,
    lang: s.lang,
  );

  final (title, body, icon) = switch (reason) {
    OwnKeySuggestionReason.appDailyLimitReached => (
        s.t('suggest_limit_title'),
        s.t('suggest_limit_body'),
        Icons.hourglass_bottom_rounded,
      ),
    OwnKeySuggestionReason.apiRateLimit => (
        s.t('suggest_rate_title'),
        s.t('suggest_rate_body'),
        Icons.speed_rounded,
      ),
    OwnKeySuggestionReason.apiDailyQuota => (
        s.t('suggest_daily_title'),
        s.t('suggest_daily_body'),
        Icons.data_usage_rounded,
      ),
    OwnKeySuggestionReason.serviceBusy => (
        s.t('suggest_busy_title'),
        s.t('suggest_busy_body'),
        Icons.cloud_off_rounded,
      ),
  };

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Row(
              children: <Widget>[
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: p.warnSoft,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: p.warnBorder),
                  ),
                  child: Icon(icon, color: p.warn, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              body,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: p.textSecondary,
              ),
            ),
            if (reason == OwnKeySuggestionReason.appDailyLimitReached ||
                reason == OwnKeySuggestionReason.apiDailyQuota) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.primarySoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: p.brandBlue.withValues(alpha: 0.35),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Icon(
                          Icons.schedule_rounded,
                          size: 16,
                          color: p.brandBlue,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            s.t('quota_reset_line', <String, Object?>{
                              'time': localTimeStr,
                              'remaining': remDurStr,
                            }),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: p.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      s.t('quota_reset_pacific_note'),
                      style: TextStyle(
                        fontSize: 11,
                        height: 1.35,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                onAddOwnKey();
              },
              icon: const Icon(Icons.key_rounded, size: 18),
              label: Text(s.t('quota_btn_add_own_key')),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(ctx);
                showApiKeyGuideSheet(
                  context,
                  s,
                  onGoToSettings: onAddOwnKey,
                );
              },
              icon: const Icon(Icons.menu_book_rounded, size: 18),
              label: Text(s.t('quota_btn_guide')),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text(
                s.t('ok_btn'),
                style: TextStyle(color: p.textSecondary),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _UpdateChannelCard extends StatelessWidget {
  const _UpdateChannelCard({
    required this.color,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final Color color;
  final Widget icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.surfaceElevated,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.45)),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(13),
                ),
                alignment: Alignment.center,
                child: icon,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.8,
                        color: p.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.open_in_new_rounded, size: 18, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _GuideStepTile extends StatelessWidget {
  const _GuideStepTile({
    required this.num,
    required this.title,
    required this.desc,
  });

  final String num;
  final String title;
  final String desc;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.border),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: p.brandBlue,
              shape: BoxShape.circle,
            ),
            child: Text(
              num,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: Colors.white,
              ),
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
