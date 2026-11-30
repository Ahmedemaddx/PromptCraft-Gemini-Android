/// In-App Direct APK Auto-Updater Bottom Sheet.
/// Downloads the matching ABI APK directly inside Prompt Gemini with live progress
/// and launches Android's native Package Installer without opening a browser.
library;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/cloud/cloud_service.dart';
import '../../core/constants/app_constants.dart';
import '../../core/media/native_bridge.dart';
import '../../core/storage/app_settings_provider.dart';
import 'premium_widgets.dart';

/// Displays the sleek in-app update sheet for [update].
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

class _InAppUpdateSheetBody extends ConsumerStatefulWidget {
  const _InAppUpdateSheetBody({required this.update});

  final AppUpdateInfo update;

  @override
  ConsumerState<_InAppUpdateSheetBody> createState() =>
      _InAppUpdateSheetBodyState();
}

class _InAppUpdateSheetBodyState extends ConsumerState<_InAppUpdateSheetBody> {
  CancelToken? _cancelToken;
  bool _downloading = false;
  double _progress = 0.0;
  String _sizeText = '';
  String? _downloadedApkPath;
  String? _statusMessage;
  bool _isError = false;

  @override
  void dispose() {
    _cancelToken?.cancel('closed');
    super.dispose();
  }

  String _formatMb(int bytes) => (bytes / (1024 * 1024)).toStringAsFixed(1);

  Future<void> _installPath(String path) async {
    final s = ref.read(appStringsProvider);
    setState(() {
      _statusMessage = s.t('upd_installing');
      _isError = false;
    });

    final outcome = await NativeAndroidBridge.installApk(path);
    if (!mounted) return;

    switch (outcome) {
      case ApkInstallOutcome.started:
        setState(() {
          _statusMessage = s.t('upd_installing');
          _isError = false;
        });
        break;
      case ApkInstallOutcome.permissionRequired:
        setState(() {
          _statusMessage = s.t('upd_perm_needed');
          _isError = false;
        });
        break;
      case ApkInstallOutcome.failed:
        setState(() {
          _statusMessage = s.t('upd_failed');
          _isError = true;
        });
        break;
    }
  }

  Future<void> _startUpdate() async {
    if (_downloadedApkPath != null) {
      await _installPath(_downloadedApkPath!);
      return;
    }

    if (!widget.update.hasDirectApk) {
      await NativeAndroidBridge.openUrl(widget.update.fallbackUrl);
      return;
    }

    final s = ref.read(appStringsProvider);
    _cancelToken?.cancel();
    final token = CancelToken();
    _cancelToken = token;

    setState(() {
      _downloading = true;
      _progress = 0.0;
      _sizeText = '';
      _statusMessage = null;
      _isError = false;
    });

    try {
      final path = await ref.read(cloudServiceProvider).downloadUpdateApk(
            widget.update.apkUrl,
            cancelToken: token,
            onProgress: (received, total) {
              if (!mounted) return;
              setState(() {
                if (total > 0) {
                  _progress = (received / total).clamp(0.0, 1.0);
                  _sizeText = '${_formatMb(received)} / ${_formatMb(total)} MB';
                } else {
                  _sizeText = '${_formatMb(received)} MB';
                }
              });
            },
          );

      if (!mounted || token.isCancelled) return;
      setState(() {
        _downloading = false;
        _progress = 1.0;
        _downloadedApkPath = path;
      });
      await _installPath(path);
    } on DioException catch (e) {
      if (!mounted) return;
      if (CancelToken.isCancel(e)) {
        setState(() {
          _downloading = false;
          _statusMessage = null;
        });
        return;
      }
      setState(() {
        _downloading = false;
        _statusMessage = s.t('upd_failed');
        _isError = true;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _statusMessage = s.t('upd_failed');
        _isError = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final notes = widget.update.notesForLang(s.lang);
    final pct = (_progress * 100).round();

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
                        'v$appVersion  →  v${widget.update.latestVersion}',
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
                constraints: const BoxConstraints(maxHeight: 160),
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

            if (_downloading) ...<Widget>[
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      s.t('upd_downloading', <String, Object?>{'pct': pct}),
                      style: TextStyle(
                        fontSize: 12.2,
                        fontWeight: FontWeight.w700,
                        color: p.primaryText,
                      ),
                    ),
                  ),
                  if (_sizeText.isNotEmpty)
                    Text(
                      _sizeText,
                      textDirection: TextDirection.ltr,
                      style: AppTheme.mono(fontSize: 11, color: p.textSecondary),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: _progress > 0 ? _progress : null,
                  minHeight: 7,
                  backgroundColor: p.surfaceSoft,
                  valueColor: AlwaysStoppedAnimation<Color>(p.brandBlue),
                ),
              ),
            ],

            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: _isError ? p.dangerSoft : p.primarySoft,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _isError ? p.dangerBorder : p.brandBlue,
                  ),
                ),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    fontWeight: FontWeight.w700,
                    color: _isError ? p.dangerText : p.primaryText,
                  ),
                ),
              ),
            ],

            const SizedBox(height: 16),
            AuroraCtaButton(
              label: _downloading
                  ? s.t('confirm_cancel')
                  : (_downloadedApkPath != null
                      ? s.t('upd_btn_install_again')
                      : s.t('upd_btn_now')),
              icon: _downloading
                  ? Icons.close_rounded
                  : Icons.download_rounded,
              isDanger: _downloading,
              onPressed: () {
                if (_downloading) {
                  _cancelToken?.cancel('user_cancelled');
                } else {
                  _startUpdate();
                }
              },
            ),

            if (_isError) ...<Widget>[
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () =>
                    NativeAndroidBridge.openUrl(widget.update.fallbackUrl),
                icon: const Icon(Icons.open_in_new_rounded, size: 17),
                label: Text(s.t('upd_btn_browser')),
              ),
            ],

            if (!widget.update.forceUpdate && !_downloading) ...<Widget>[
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
