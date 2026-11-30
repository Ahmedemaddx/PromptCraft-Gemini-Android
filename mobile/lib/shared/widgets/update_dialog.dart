/// Direct ABI-Matched App Update Bottom Sheet.
/// Shows the changelog and launches the direct optimal APK download (64-bit / 32-bit)
/// via Android's trusted system browser/Download Manager without requiring
/// invasive REQUEST_INSTALL_PACKAGES permissions.
library;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/cloud/cloud_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/media/native_bridge.dart';
import '../../core/storage/app_settings_provider.dart';
import 'premium_widgets.dart';

/// Displays the update sheet for [update].
Future<void> showInAppUpdateSheet(
  BuildContext context, {
  required AppUpdateInfo update,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: !update.forceUpdate,
    enableDrag: !update.forceUpdate,
    builder: (ctx) => PopScope(
      canPop: !update.forceUpdate,
      child: _InAppUpdateSheetBody(update: update),
    ),
  );
}

class _InAppUpdateSheetBody extends ConsumerWidget {
  const _InAppUpdateSheetBody({required this.update});

  final AppUpdateInfo update;

  Future<void> _openDirectDownload(BuildContext context) async {
    final target = update.hasDirectApk ? update.apkUrl : update.fallbackUrl;
    await NativeAndroidBridge.openUrl(target);
    if (!update.forceUpdate && context.mounted) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final notes = update.notesForLang(s.lang);

    return SafeArea(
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
                    gradient: p.auroraGradient,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.system_update_rounded,
                    color: Colors.white,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        s.t('upd_new_title'),
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'v$appVersion  →  v${update.latestVersion}',
                        textDirection: TextDirection.ltr,
                        style: AppTheme.mono(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: p.ok,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (notes.isNotEmpty) ...<Widget>[
              const SizedBox(height: 14),
              Container(
                constraints: const BoxConstraints(maxHeight: 180),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: p.border),
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        s.t('upd_whats_new'),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: p.primaryText,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        notes,
                        style: TextStyle(
                          fontSize: 12.2,
                          height: 1.45,
                          color: p.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),
            AuroraCtaButton(
              label: s.t('upd_btn_now'),
              icon: Icons.download_rounded,
              onPressed: () => _openDirectDownload(context),
            ),

            if (update.hasDirectApk && update.fallbackUrl.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () => NativeAndroidBridge.openUrl(update.fallbackUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: Text(s.t('upd_btn_browser')),
              ),
            ],

            if (!update.forceUpdate) ...<Widget>[
              const SizedBox(height: 4),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  s.t('upd_btn_later'),
                  style: TextStyle(color: p.textSecondary),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
