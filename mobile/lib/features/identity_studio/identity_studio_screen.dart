import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/media/media_service.dart';
import '../../core/media/native_bridge.dart';
import '../../core/storage/app_settings_provider.dart';
import '../../shared/widgets/brand_icons.dart';
import '../../shared/widgets/premium_widgets.dart';
import '../../shared/widgets/studio_sheets.dart';
import 'identity_controller.dart';

class IdentityStudioScreen extends ConsumerStatefulWidget {
  const IdentityStudioScreen({super.key});

  @override
  ConsumerState<IdentityStudioScreen> createState() =>
      _IdentityStudioScreenState();
}

class _IdentityStudioScreenState extends ConsumerState<IdentityStudioScreen> {
  final TextEditingController _extraCtrl = TextEditingController();
  final TextEditingController _promptCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _justCopied = false;

  @override
  void dispose() {
    _extraCtrl.dispose();
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _showSlotPickerSheet({required bool isUserSlot}) async {
    final s = ref.read(appStringsProvider);
    final p = context.palette;
    final hasSavedPortrait = ref.read(savedPortraitProvider) != null;

    await showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text(
                isUserSlot ? s.t('id_user_card') : s.t('id_target_card'),
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
              const SizedBox(height: 14),
              if (isUserSlot && hasSavedPortrait) ...<Widget>[
                ListTile(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side:
                        BorderSide(color: p.brandViolet.withValues(alpha: 0.4)),
                  ),
                  tileColor: p.primarySoft,
                  leading: Icon(Icons.bookmark_rounded, color: p.brandViolet),
                  title: Text(
                    s.t('id_use_saved_portrait'),
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    ref
                        .read(identityStudioProvider.notifier)
                        .useSavedPortrait();
                  },
                ),
                const SizedBox(height: 8),
              ],
              _SheetOptionTile(
                icon: Icons.photo_library_rounded,
                color: p.brandBlue,
                label: s.t('btn_gallery'),
                onTap: () {
                  Navigator.pop(ctx);
                  _loadSlotFromSource(
                    isUserSlot: isUserSlot,
                    source: 'gallery',
                  );
                },
              ),
              _SheetOptionTile(
                icon: Icons.photo_camera_rounded,
                color: p.brandViolet,
                label: s.t('btn_camera'),
                onTap: () {
                  Navigator.pop(ctx);
                  _loadSlotFromSource(
                    isUserSlot: isUserSlot,
                    source: 'camera',
                  );
                },
              ),
              _SheetOptionTile(
                icon: Icons.content_paste_rounded,
                color: p.ok,
                label: s.t('btn_paste'),
                onTap: () {
                  Navigator.pop(ctx);
                  _loadSlotFromSource(
                    isUserSlot: isUserSlot,
                    source: 'paste',
                  );
                },
              ),
              _SheetOptionTile(
                icon: Icons.link_rounded,
                color: p.brandCyan,
                label: s.t('btn_url'),
                onTap: () {
                  Navigator.pop(ctx);
                  _loadSlotFromUrl(isUserSlot: isUserSlot);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _loadSlotFromSource({
    required bool isUserSlot,
    required String source,
  }) async {
    final s = ref.read(appStringsProvider);
    final media = ref.read(mediaServiceProvider);
    try {
      LoadedImage? img;
      if (source == 'gallery') {
        img = await media.pickFromGallery();
      } else if (source == 'camera') {
        img = await media.captureFromCamera();
      } else {
        img = await media.pasteFromClipboard();
        if (img == null && mounted) {
          showStudioSnack(context, s.t('status_no_clip_img'));
        }
      }
      if (img != null && mounted) {
        final ctrl = ref.read(identityStudioProvider.notifier);
        if (isUserSlot) {
          ctrl.setUserImage(img);
        } else {
          ctrl.setTargetImage(img);
        }
      }
    } catch (e) {
      if (mounted) {
        showStudioSnack(
          context,
          s.t('load_failed', <String, Object?>{'err': '$e'}),
          isError: true,
        );
      }
    }
  }

  Future<void> _loadSlotFromUrl({required bool isUserSlot}) async {
    final s = ref.read(appStringsProvider);
    final urlCtrl = TextEditingController();
    final url = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('url_dialog_title')),
        content: TextField(
          controller: urlCtrl,
          autofocus: true,
          keyboardType: TextInputType.url,
          textDirection: TextDirection.ltr,
          decoration: InputDecoration(
            hintText: s.t('url_dialog_hint'),
            prefixIcon: const Icon(Icons.link_rounded),
          ),
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('confirm_cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, urlCtrl.text.trim()),
            child: Text(s.t('url_download')),
          ),
        ],
      ),
    );
    urlCtrl.dispose();
    if (url == null || url.isEmpty || !mounted) return;

    try {
      showStudioSnack(context, s.t('downloading_url'));
      final img = await ref.read(mediaServiceProvider).downloadFromUrl(url);
      if (!mounted) return;
      final ctrl = ref.read(identityStudioProvider.notifier);
      if (isUserSlot) {
        ctrl.setUserImage(img);
      } else {
        ctrl.setTargetImage(img);
      }
    } catch (e) {
      if (mounted) {
        showStudioSnack(
          context,
          s.t('download_failed', <String, Object?>{'err': '$e'}),
          isError: true,
        );
      }
    }
  }

  Future<void> _cropSlot({required bool isUserSlot}) async {
    final st = ref.read(identityStudioProvider);
    final img = isUserSlot ? st.userImage : st.targetImage;
    if (img == null) return;
    final s = ref.read(appStringsProvider);
    final p = context.palette;

    try {
      final cropped = await ref.read(mediaServiceProvider).cropImage(
            img,
            toolbarTitle: s.t('btn_crop'),
            toolbarColor: const Color(0xFF0F172A),
            accentColor: p.brandViolet,
          );
      if (cropped != null && mounted) {
        final ctrl = ref.read(identityStudioProvider.notifier);
        if (isUserSlot) {
          ctrl.setUserImage(cropped);
        } else {
          ctrl.setTargetImage(cropped);
        }
      }
    } catch (_) {}
  }

  Future<void> _copyPrompt() async {
    final s = ref.read(appStringsProvider);
    final text = _promptCtrl.text.trim();
    if (text.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: text));
    if (ref.read(appSettingsProvider).hapticsEnabled) {
      HapticFeedback.lightImpact();
    }
    setState(() => _justCopied = true);
    if (mounted) {
      showStudioSnack(context, s.t('status_copied'), isSuccess: true);
    }
    Future<void>.delayed(const Duration(milliseconds: 1800), () {
      if (mounted) setState(() => _justCopied = false);
    });
  }

  Future<void> _openInGemini() async {
    final s = ref.read(appStringsProvider);
    final text = _promptCtrl.text.trim();
    if (ref.read(appSettingsProvider).hapticsEnabled) {
      HapticFeedback.mediumImpact();
    }
    await NativeAndroidBridge.openGeminiWithPrompt(
      text,
      isArabic: s.isRtl,
      isIdentityFusion: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final settings = ref.watch(appSettingsProvider);
    final usingPersonal = ref.watch(usingPersonalKeyProvider);
    final quota = ref.watch(dailyQuotaProvider);
    final studio = ref.watch(identityStudioProvider);
    final savedPortrait = ref.watch(savedPortraitProvider);

    if (_promptCtrl.text != studio.finalPrompt) {
      _promptCtrl.value = TextEditingValue(
        text: studio.finalPrompt,
        selection: TextSelection.collapsed(offset: studio.finalPrompt.length),
      );
    }
    if (_extraCtrl.text != studio.extraInstructions) {
      _extraCtrl.text = studio.extraInstructions;
    }

    ref.listen<IdentityStudioState>(identityStudioProvider, (prev, next) {
      if (prev?.lastEventId != next.lastEventId) {
        if (next.suggestionReason != null) {
          showOwnKeySuggestionSheet(
            context,
            s: s,
            reason: next.suggestionReason!,
            onAddOwnKey: () => context.go('/settings'),
          );
        } else if (next.errorMessage != null && next.errorMessage!.isNotEmpty) {
          final showSettingsAction =
              next.errorMessage == s.t('err_personal_key_invalid') ||
                  next.errorMessage!.contains(s.t('err_network_prefix'));
          showStudioSnack(
            context,
            next.errorMessage!,
            isError: true,
            duration: const Duration(milliseconds: 4500),
            action: showSettingsAction
                ? SnackBarAction(
                    label: s.t('go_settings'),
                    onPressed: () => context.go('/settings'),
                  )
                : null,
          );
        } else if (next.infoMessage != null && next.infoMessage!.isNotEmpty) {
          showStudioSnack(context, next.infoMessage!, isSuccess: true);
        }
      }
      if ((prev?.isRunning ?? false) &&
          !next.isRunning &&
          next.finalPrompt.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 380),
              curve: Curves.easeOutCubic,
            );
          }
        });
      }
    });

    return Scaffold(
      body: CustomScrollView(
        controller: _scrollCtrl,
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        s.t('id_title'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                      ),
                      Text(
                        '2-Photo Biometric Lock · Gemini',
                        style: AppTheme.mono(
                          fontSize: 10.5,
                          color: p.brandViolet,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              StatusPill(
                icon: usingPersonal
                    ? Icons.vpn_key_rounded
                    : Icons.auto_awesome_rounded,
                label: usingPersonal
                    ? s.t('quota_pill_personal')
                    : s.t('quota_pill_free', <String, Object?>{
                        'rem': quota.remaining,
                        'total': quota.dailyLimit,
                      }),
                color: usingPersonal
                    ? p.okText
                    : (quota.isExhausted ? p.warnText : p.primaryText),
                backgroundColor: usingPersonal
                    ? p.okSoft
                    : (quota.isExhausted ? p.warnSoft : p.primarySoft),
                borderColor: usingPersonal
                    ? p.okBorder.withValues(alpha: 0.65)
                    : (quota.isExhausted
                        ? p.warnBorder.withValues(alpha: 0.7)
                        : p.brandBlue.withValues(alpha: 0.35)),
                mono: !usingPersonal,
                onTap: () => showQuotaStatusSheet(context, ref),
              ),
              if (studio.userImage != null ||
                  studio.targetImage != null ||
                  studio.finalPrompt.isNotEmpty)
                IconButton(
                  tooltip: s.t('btn_clear'),
                  onPressed: studio.isRunning
                      ? null
                      : () {
                          _extraCtrl.clear();
                          ref.read(identityStudioProvider.notifier).clearAll();
                        },
                  icon: const Icon(Icons.refresh_rounded),
                ),
              const SizedBox(width: 4),
            ],
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
            sliver: SliverList(
              delegate: SliverChildListDelegate(<Widget>[
                // Intro Banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: LinearGradient(
                      colors: <Color>[
                        p.brandViolet.withValues(alpha: 0.14),
                        p.brandBlue.withValues(alpha: 0.12),
                      ],
                    ),
                    border: Border.all(
                      color: p.brandViolet.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    s.t('id_sub'),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.45,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // ===================== Dual Biometric Photo Deck =====================
                Stack(
                  alignment: Alignment.center,
                  children: <Widget>[
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(
                          child: _PhotoSlotCard(
                            title: s.t('id_user_card'),
                            badge: s.t('id_user_tag'),
                            badgeColor: p.brandViolet,
                            emptyHint: s.t('id_user_drop'),
                            image: studio.userImage,
                            isScanning: studio.isRunning,
                            onPick: () =>
                                _showSlotPickerSheet(isUserSlot: true),
                            onCrop: () => _cropSlot(isUserSlot: true),
                            onClear: ref
                                .read(identityStudioProvider.notifier)
                                .clearUserImage,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _PhotoSlotCard(
                            title: s.t('id_target_card'),
                            badge: s.t('id_target_tag'),
                            badgeColor: p.brandCyan,
                            emptyHint: s.t('id_target_drop'),
                            image: studio.targetImage,
                            isScanning: studio.isRunning,
                            onPick: () =>
                                _showSlotPickerSheet(isUserSlot: false),
                            onCrop: () => _cropSlot(isUserSlot: false),
                            onClear: ref
                                .read(identityStudioProvider.notifier)
                                .clearTargetImage,
                          ),
                        ),
                      ],
                    ),
                    // Center Swap Button
                    Material(
                      color: p.surface,
                      shape: CircleBorder(
                        side: BorderSide(color: p.borderStrong, width: 1.5),
                      ),
                      elevation: 4,
                      child: InkWell(
                        customBorder: const CircleBorder(),
                        onTap: studio.isRunning
                            ? null
                            : () {
                                if (settings.hapticsEnabled) {
                                  HapticFeedback.selectionClick();
                                }
                                ref
                                    .read(identityStudioProvider.notifier)
                                    .swapSlots();
                              },
                        child: Padding(
                          padding: const EdgeInsets.all(9),
                          child: Icon(
                            Icons.swap_horiz_rounded,
                            size: 20,
                            color: p.brandBlue,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // Mobile-Exclusive Quick Saved Portrait Row
                Row(
                  children: <Widget>[
                    if (savedPortrait != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: studio.isRunning
                              ? null
                              : () => ref
                                  .read(identityStudioProvider.notifier)
                                  .useSavedPortrait(),
                          icon: Icon(
                            Icons.face_rounded,
                            size: 17,
                            color: p.brandViolet,
                          ),
                          label: Text(
                            s.t('id_use_saved_portrait'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    if (savedPortrait != null && studio.userImage != null)
                      const SizedBox(width: 8),
                    if (studio.userImage != null)
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: studio.isRunning
                              ? null
                              : () => ref
                                  .read(identityStudioProvider.notifier)
                                  .saveCurrentAsDefaultPortrait(),
                          icon: Icon(
                            Icons.bookmark_add_outlined,
                            size: 17,
                            color: p.ok,
                          ),
                          label: Text(
                            s.t('id_save_portrait'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 14),

                // ===================== Transfer Scope & Extra Tweaks =====================
                StudioCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        s.t('id_transfer_label'),
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SegmentedButton<IdentityTransferMode>(
                        segments: <ButtonSegment<IdentityTransferMode>>[
                          ButtonSegment<IdentityTransferMode>(
                            value: IdentityTransferMode.fullSceneOutfit,
                            icon: const Icon(Icons.checkroom_rounded, size: 16),
                            label: Text(
                              s.t('id_transfer_full'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                          ButtonSegment<IdentityTransferMode>(
                            value: IdentityTransferMode.keepUserOutfit,
                            icon:
                                const Icon(Icons.person_pin_rounded, size: 16),
                            label: Text(
                              s.t('id_transfer_keep_outfit'),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11.5),
                            ),
                          ),
                        ],
                        selected: <IdentityTransferMode>{studio.transferMode},
                        onSelectionChanged: (sel) {
                          if (sel.isNotEmpty) {
                            ref
                                .read(identityStudioProvider.notifier)
                                .setTransferMode(sel.first);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _extraCtrl,
                        onChanged: ref
                            .read(identityStudioProvider.notifier)
                            .setExtraInstructions,
                        maxLines: 2,
                        minLines: 1,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          hintText: s.t('id_extra_hint'),
                          prefixIcon: const Icon(Icons.tune_rounded, size: 19),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // Running Fusion Status Banner
                if (studio.isRunning && studio.statusStep.isNotEmpty) ...<Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: p.primarySoft,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: p.brandBlue.withValues(alpha: 0.45),
                      ),
                    ),
                    child: Row(
                      children: <Widget>[
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: p.brandCyan,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            studio.statusStep,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: p.primaryText,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                ],

                // Generate Fusion Prompt CTA
                AuroraCtaButton(
                  label: studio.isRunning ? s.t('cancel') : s.t('id_run_btn'),
                  icon: studio.isRunning
                      ? Icons.stop_rounded
                      : Icons.auto_awesome_rounded,
                  isDanger: studio.isRunning,
                  isLoading: studio.isRunning,
                  hapticsEnabled: settings.hapticsEnabled,
                  onPressed: () {
                    if (studio.isRunning) {
                      ref.read(identityStudioProvider.notifier).cancel();
                    } else {
                      ref
                          .read(identityStudioProvider.notifier)
                          .generateFusion();
                    }
                  },
                ),

                const SizedBox(height: 16),

                // ===================== Result & 3-Step Guide Card =====================
                StudioCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: studio.finalPrompt.isNotEmpty
                      ? p.brandViolet.withValues(alpha: 0.5)
                      : p.border,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(
                        s.t('id_result_title'),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Protected Identity Audit Badge
                      if (studio.identityLockNotes.isNotEmpty) ...<Widget>[
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: p.okSoft,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: p.okBorder.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Row(
                                children: <Widget>[
                                  Icon(
                                    Icons.verified_user_rounded,
                                    size: 16,
                                    color: p.ok,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    s.t('id_audit_title'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w800,
                                      color: p.okText,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 5),
                              Directionality(
                                textDirection: TextDirection.ltr,
                                child: Text(
                                  studio.identityLockNotes,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.4,
                                    fontWeight: FontWeight.w600,
                                    color: p.okText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // Interactive 3-Step Visual Guide
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: p.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              s.t('id_steps_title'),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: p.primaryText,
                              ),
                            ),
                            const SizedBox(height: 6),
                            _StepRow(num: '1', text: s.t('id_step_1')),
                            const SizedBox(height: 4),
                            _StepRow(num: '2', text: s.t('id_step_2')),
                            const SizedBox(height: 4),
                            _StepRow(num: '3', text: s.t('id_step_3')),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Editable Master 3-Paragraph Fusion Prompt (LTR)
                      TextField(
                        controller: _promptCtrl,
                        onChanged: ref
                            .read(identityStudioProvider.notifier)
                            .setFinalPromptManual,
                        minLines: 6,
                        maxLines: 14,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.55,
                          color: p.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: s.t('prompt_placeholder'),
                          hintTextDirection: s.textDirection,
                          fillColor: p.canvas.withValues(alpha: 0.65),
                        ),
                      ),

                      if (studio.finalPrompt.trim().isNotEmpty) ...<Widget>[
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: p.okSoft,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: p.okBorder.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Icon(
                                Icons.auto_awesome_rounded,
                                size: 17,
                                color: p.ok,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  s.t('gemini_auto_hint_fusion'),
                                  style: TextStyle(
                                    fontSize: 11.8,
                                    height: 1.4,
                                    fontWeight: FontWeight.w700,
                                    color: p.okText,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 12),

                      // Primary Direct Launch Gemini + Copy + Share Row (clean balanced 3-button layout)
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 5,
                            child: SizedBox(
                              height: 46,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: p.ok,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  minimumSize: const Size(0, 46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: studio.finalPrompt.trim().isEmpty
                                    ? null
                                    : _openInGemini,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      const Icon(
                                        Icons.rocket_launch_rounded,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        s.t('open_gemini'),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 3,
                            child: SizedBox(
                              height: 46,
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor:
                                      _justCopied ? p.ok : p.brandBlue,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                  ),
                                  minimumSize: const Size(0, 46),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: studio.finalPrompt.trim().isEmpty
                                    ? null
                                    : _copyPrompt,
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Icon(
                                        _justCopied
                                            ? Icons.check_rounded
                                            : Icons.copy_rounded,
                                        size: 17,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        _justCopied
                                            ? s.t('copied')
                                            : s.t('copy'),
                                        maxLines: 1,
                                        style: const TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          SizedBox(
                            width: 46,
                            height: 46,
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.zero,
                                minimumSize: const Size(46, 46),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: studio.finalPrompt.trim().isEmpty
                                  ? null
                                  : () => NativeAndroidBridge.sharePromptText(
                                        studio.finalPrompt,
                                      ),
                              child: Tooltip(
                                message: s.t('share'),
                                child: const Icon(
                                  Icons.share_rounded,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ],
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

class _PhotoSlotCard extends StatelessWidget {
  const _PhotoSlotCard({
    required this.title,
    required this.badge,
    required this.badgeColor,
    required this.emptyHint,
    required this.image,
    required this.isScanning,
    required this.onPick,
    required this.onCrop,
    required this.onClear,
  });

  final String title;
  final String badge;
  final Color badgeColor;
  final String emptyHint;
  final LoadedImage? image;
  final bool isScanning;
  final VoidCallback onPick;
  final VoidCallback onCrop;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return StudioCard(
      padding: const EdgeInsets.all(10),
      borderRadius: 20,
      borderColor: isScanning
          ? badgeColor
          : (image != null ? badgeColor.withValues(alpha: 0.45) : p.border),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: p.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          GestureDetector(
            onTap: image == null
                ? onPick
                : () => FullscreenImageViewer.show(
                      context,
                      bytes: image!.bytes,
                      subtitle: '$title · ${image!.dimensionsBadge}',
                    ),
            child: AspectRatio(
              aspectRatio: 3 / 3.8,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: image == null
                    ? Container(
                        decoration: BoxDecoration(
                          color: p.surfaceElevated,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: badgeColor.withValues(alpha: 0.35),
                          ),
                        ),
                        padding: const EdgeInsets.all(10),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Icon(
                              Icons.add_a_photo_rounded,
                              size: 28,
                              color: badgeColor,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              emptyHint,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 11,
                                height: 1.3,
                                fontWeight: FontWeight.w600,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: <Widget>[
                          Container(
                            color: const Color(0xFF090D16),
                            child: Image.memory(
                              image!.bytes,
                              fit: BoxFit.cover,
                              cacheWidth: 480,
                              gaplessPlayback: true,
                              filterQuality: FilterQuality.medium,
                            ),
                          ),
                          PositionedDirectional(
                            bottom: 6,
                            start: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xCC0F172A),
                                borderRadius: BorderRadius.circular(7),
                              ),
                              child: Text(
                                '${image!.sizeKb}KB',
                                style: AppTheme.mono(
                                  fontSize: 9.5,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                          PositionedDirectional(
                            top: 6,
                            end: 6,
                            child: GestureDetector(
                              onTap: onClear,
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Color(0xBB0F172A),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                child: SizedBox(
                  height: 34,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: isScanning ? null : onPick,
                    child: const Icon(Icons.photo_library_outlined, size: 17),
                  ),
                ),
              ),
              if (image != null) ...<Widget>[
                const SizedBox(width: 6),
                Expanded(
                  child: SizedBox(
                    height: 34,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.zero,
                      ),
                      onPressed: isScanning ? null : onCrop,
                      child: const Icon(Icons.crop_rounded, size: 17),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _SheetOptionTile extends StatelessWidget {
  const _SheetOptionTile({
    required this.icon,
    required this.color,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      leading: Icon(icon, color: color),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      onTap: onTap,
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.num, required this.text});

  final String num;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Container(
          width: 19,
          height: 19,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: p.primarySoft,
            shape: BoxShape.circle,
          ),
          child: Text(
            num,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
              color: p.primaryText,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 11.8,
              color: p.textSecondary,
              height: 1.35,
            ),
          ),
        ),
      ],
    );
  }
}
