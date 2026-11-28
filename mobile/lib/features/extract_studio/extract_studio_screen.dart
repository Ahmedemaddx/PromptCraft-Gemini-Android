import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/media/media_service.dart';
import '../../core/media/native_bridge.dart';
import '../../core/storage/app_settings_provider.dart';
import '../../shared/widgets/brand_icons.dart';
import '../../shared/widgets/premium_widgets.dart';
import 'extract_controller.dart';

class ExtractStudioScreen extends ConsumerStatefulWidget {
  const ExtractStudioScreen({super.key});

  @override
  ConsumerState<ExtractStudioScreen> createState() =>
      _ExtractStudioScreenState();
}

class _ExtractStudioScreenState extends ConsumerState<ExtractStudioScreen> {
  final TextEditingController _customCtrl = TextEditingController();
  final TextEditingController _promptCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  bool _justCopied = false;

  @override
  void dispose() {
    _customCtrl.dispose();
    _promptCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSourceKind kind) async {
    final s = ref.read(appStringsProvider);
    final media = ref.read(mediaServiceProvider);
    final ctrl = ref.read(extractStudioProvider.notifier);

    try {
      ctrl.setLoadingImage(true);
      LoadedImage? loaded;
      switch (kind) {
        case ImageSourceKind.gallery:
          loaded = await media.pickFromGallery();
          break;
        case ImageSourceKind.camera:
          loaded = await media.captureFromCamera();
          break;
        case ImageSourceKind.paste:
          loaded = await media.pasteFromClipboard();
          if (loaded == null && mounted) {
            showStudioSnack(context, s.t('status_no_clip_img'));
          }
          break;
      }
      if (loaded != null && mounted) {
        ctrl.setImage(
          loaded,
          info: kind == ImageSourceKind.paste ? s.t('status_pasted') : null,
        );
      }
    } catch (e) {
      if (mounted) {
        showStudioSnack(
          context,
          s.t('load_failed', <String, Object?>{'err': '$e'}),
          isError: true,
        );
      }
    } finally {
      ctrl.setLoadingImage(false);
    }
  }

  Future<void> _openUrlDialog() async {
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

    final ctrl = ref.read(extractStudioProvider.notifier);
    try {
      ctrl.setLoadingImage(true);
      showStudioSnack(context, s.t('downloading_url'));
      final loaded = await ref.read(mediaServiceProvider).downloadFromUrl(url);
      if (mounted) ctrl.setImage(loaded);
    } catch (e) {
      if (mounted) {
        showStudioSnack(
          context,
          s.t('download_failed', <String, Object?>{'err': '$e'}),
          isError: true,
        );
      }
    } finally {
      ctrl.setLoadingImage(false);
    }
  }

  Future<void> _cropCurrentImage() async {
    final img = ref.read(extractStudioProvider).image;
    if (img == null) return;
    final s = ref.read(appStringsProvider);
    final p = context.palette;

    try {
      final cropped = await ref.read(mediaServiceProvider).cropImage(
            img,
            toolbarTitle: s.t('btn_crop'),
            toolbarColor: const Color(0xFF0F172A),
            accentColor: p.brandBlue,
          );
      if (cropped != null && mounted) {
        ref.read(extractStudioProvider.notifier).setImage(cropped);
      }
    } catch (_) {}
  }

  Future<void> _showModePickerSheet() async {
    final s = ref.read(appStringsProvider);
    final currentMode = ref.read(appSettingsProvider).mode;
    final p = context.palette;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  s.t('mode_sheet_title'),
                  style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const SizedBox(height: 14),
                ...PromptMode.values.map((m) {
                  final selected = m == currentMode;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () {
                        ref.read(appSettingsProvider.notifier).setMode(m);
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: selected ? p.primarySoft : p.surfaceElevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: selected ? p.brandBlue : p.border,
                            width: selected ? 1.5 : 1,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: selected
                                    ? p.brandBlue
                                    : p.surfaceSoft,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                _modeIcon(m),
                                size: 20,
                                color: selected ? Colors.white : p.textSecondary,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    s.t('mode_${m.id}'),
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: selected
                                          ? p.primaryText
                                          : p.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    s.t('mode_${m.id}_desc'),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: p.textSecondary,
                                      height: 1.35,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (selected)
                              Icon(
                                Icons.check_circle_rounded,
                                color: p.brandBlue,
                                size: 20,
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
        );
      },
    );
  }

  IconData _modeIcon(PromptMode mode) => switch (mode) {
        PromptMode.exactReplica => Icons.auto_fix_high_rounded,
        PromptMode.identityLock => Icons.face_retouching_natural_rounded,
        PromptMode.compactPose => Icons.compress_rounded,
        PromptMode.forensicDetailed => Icons.biotech_rounded,
      };

  IconData _platformIcon(TargetPlatformPreset plat) => switch (plat) {
        TargetPlatformPreset.geminiApp => Icons.auto_awesome_rounded,
        TargetPlatformPreset.midjourney => Icons.sailing_rounded,
        TargetPlatformPreset.flux => Icons.bolt_rounded,
        TargetPlatformPreset.imagen => Icons.camera_rounded,
        TargetPlatformPreset.sdxl => Icons.layers_rounded,
      };

  Future<void> _copyPrompt() async {
    final s = ref.read(appStringsProvider);
    final text = _promptCtrl.text.trim();
    if (text.isEmpty) {
      showStudioSnack(context, s.t('err_no_prompt'));
      return;
    }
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

  void _openFullscreenPrompt(String text) {
    final s = ref.read(appStringsProvider);
    final isAr = AppStrings.isTextPrimarilyArabic(text);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.85,
        minChildSize: 0.5,
        maxChildSize: 0.96,
        builder: (_, sc) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      s.t('generated_prompt'),
                      style: Theme.of(ctx).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _copyPrompt,
                    icon: const Icon(Icons.copy_rounded, size: 17),
                    label: Text(s.t('copy')),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Expanded(
                child: SingleChildScrollView(
                  controller: sc,
                  child: SelectableText(
                    text,
                    textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
                    style: Theme.of(ctx).textTheme.bodyLarge?.copyWith(
                          height: 1.65,
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final settings = ref.watch(appSettingsProvider);
    final keysState = ref.watch(apiKeysProvider);
    final studio = ref.watch(extractStudioProvider);

    // Sync controllers when prompt or custom instructions change programmatically
    if (_promptCtrl.text != studio.prompt) {
      _promptCtrl.value = TextEditingValue(
        text: studio.prompt,
        selection: TextSelection.collapsed(offset: studio.prompt.length),
      );
    }
    if (_customCtrl.text != studio.customInstructions) {
      _customCtrl.text = studio.customInstructions;
    }

    // Listen to generation events for crisp toasts & auto-scroll to output
    ref.listen<ExtractStudioState>(extractStudioProvider, (prev, next) {
      if (prev?.lastEventId != next.lastEventId) {
        if (next.errorMessage != null && next.errorMessage!.isNotEmpty) {
          final missingKey = next.errorMessage == s.t('err_key_missing');
          showStudioSnack(
            context,
            next.errorMessage!,
            isError: true,
            action: missingKey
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
      if ((prev?.isGenerating ?? false) &&
          !next.isGenerating &&
          next.prompt.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_scrollCtrl.hasClients) {
            _scrollCtrl.animateTo(
              _scrollCtrl.position.maxScrollExtent,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOutCubic,
            );
          }
        });
      }
    });

    final chars = studio.prompt.length;
    final words = studio.prompt.trim().isEmpty
        ? 0
        : studio.prompt.trim().split(RegExp(r'\s+')).length;
    final isCompact = settings.mode == PromptMode.compactPose;
    final compactRatio = (chars / moderateCharLimit).clamp(0.0, 1.0);
    final counterColor = isCompact
        ? (chars > moderateCharLimit
            ? p.danger
            : (compactRatio > 0.85 ? p.warn : p.textSecondary))
        : p.textSecondary;

    final promptIsArabic = AppStrings.isTextPrimarilyArabic(studio.prompt);

    return Scaffold(
      body: CustomScrollView(
        controller: _scrollCtrl,
        physics: const BouncingScrollPhysics(),
        slivers: <Widget>[
          // ===================== Flagship Glass Top App Bar =====================
          SliverAppBar(
            floating: true,
            snap: true,
            toolbarHeight: 68,
            backgroundColor: p.canvas.withValues(alpha: 0.92),
            title: Row(
              children: <Widget>[
                const AppLogoMark(size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'PromptCraft',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        s.t('tab_extract_title'),
                        style: TextStyle(
                          fontSize: 11,
                          color: p.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              StatusPill(
                icon: Icons.bolt_rounded,
                label: settings.model.replaceFirst('gemini-', ''),
                color: p.primaryText,
                backgroundColor: p.primarySoft,
                borderColor: p.brandBlue.withValues(alpha: 0.35),
                mono: true,
                onTap: () => context.go('/settings'),
              ),
              const SizedBox(width: 6),
              StatusPill(
                icon: Icons.key_rounded,
                label: s.t('status_keys_pill', <String, Object?>{
                  'working': keysState.availableCount,
                  'total': keysState.totalCount,
                }),
                color: keysState.availableCount > 0 ? p.okText : p.dangerText,
                backgroundColor:
                    keysState.availableCount > 0 ? p.okSoft : p.dangerSoft,
                borderColor: keysState.availableCount > 0
                    ? p.okBorder.withValues(alpha: 0.6)
                    : p.dangerBorder.withValues(alpha: 0.6),
                mono: true,
                onTap: () => context.go('/settings'),
              ),
              IconButton(
                tooltip: settings.language == 'ar' ? 'English' : 'العربية',
                onPressed: () =>
                    ref.read(appSettingsProvider.notifier).toggleLanguage(),
                icon: const Icon(Icons.translate_rounded, size: 20),
              ),
              const SizedBox(width: 4),
            ],
          ),

          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
            sliver: SliverList(
              delegate: SliverChildListDelegate(<Widget>[
                // ===================== 1. Smart Photo Canvas =====================
                _buildImageCanvas(context, s, p, studio)
                    .animate()
                    .fadeIn(duration: 280.ms)
                    .slideY(begin: 0.03, end: 0),

                const SizedBox(height: 14),

                // ===================== 2. Target Platform Chips =====================
                StudioCard(
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(Icons.hub_rounded, size: 16, color: p.brandBlue),
                          const SizedBox(width: 7),
                          Text(
                            s.t('platform_label'),
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w800,
                              color: p.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        height: 38,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: TargetPlatformPreset.values.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, idx) {
                            final plat = TargetPlatformPreset.values[idx];
                            final selected = plat == settings.platform;
                            return ChoiceChip(
                              selected: selected,
                              showCheckmark: false,
                              avatar: Icon(
                                _platformIcon(plat),
                                size: 15,
                                color: selected ? Colors.white : p.textSecondary,
                              ),
                              label: Text(s.t('plat_${plat.id}')),
                              selectedColor: p.brandBlue,
                              labelStyle: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: selected ? Colors.white : p.textPrimary,
                              ),
                              side: BorderSide(
                                color: selected ? p.brandBlue : p.border,
                              ),
                              onSelected: (_) {
                                if (settings.hapticsEnabled) {
                                  HapticFeedback.selectionClick();
                                }
                                ref
                                    .read(appSettingsProvider.notifier)
                                    .setPlatform(plat);
                              },
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Interactive Mode Selector Row
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: _showModePickerSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 11,
                          ),
                          decoration: BoxDecoration(
                            color: p.surfaceElevated,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: p.border),
                          ),
                          child: Row(
                            children: <Widget>[
                              Container(
                                width: 34,
                                height: 34,
                                decoration: BoxDecoration(
                                  color: p.primarySoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  _modeIcon(settings.mode),
                                  size: 18,
                                  color: p.brandBlue,
                                ),
                              ),
                              const SizedBox(width: 11),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      s.t('mode_label'),
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: p.textSecondary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      s.t('mode_${settings.mode.id}'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(
                                Icons.unfold_more_rounded,
                                color: p.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Optional Custom Modifications Field + Quick Suggestion Chips
                      TextField(
                        controller: _customCtrl,
                        onChanged: ref
                            .read(extractStudioProvider.notifier)
                            .setCustomInstructions,
                        maxLines: 2,
                        minLines: 1,
                        style: const TextStyle(fontSize: 13),
                        decoration: InputDecoration(
                          labelText: s.t('custom_edit_label'),
                          hintText: s.t('custom_edit_hint'),
                          prefixIcon: const Icon(Icons.edit_note_rounded, size: 20),
                          suffixIcon: _customCtrl.text.isNotEmpty
                              ? IconButton(
                                  icon: const Icon(Icons.close_rounded, size: 18),
                                  onPressed: () {
                                    _customCtrl.clear();
                                    ref
                                        .read(extractStudioProvider.notifier)
                                        .setCustomInstructions('');
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <String>[
                            s.t('chip_cinematic'),
                            s.t('chip_sunset'),
                            s.t('chip_suit'),
                            s.t('chip_studio'),
                          ].map((chipText) {
                            return Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: ActionChip(
                                visualDensity: VisualDensity.compact,
                                label: Text(
                                  '+ $chipText',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                onPressed: () {
                                  final cur = _customCtrl.text.trim();
                                  final next = cur.isEmpty
                                      ? chipText
                                      : '$cur، $chipText';
                                  _customCtrl.text = next;
                                  ref
                                      .read(extractStudioProvider.notifier)
                                      .setCustomInstructions(next);
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // ===================== 3. Aurora Generate CTA =====================
                AuroraCtaButton(
                  label: studio.isGenerating
                      ? s.t('cancel')
                      : s.t('generate'),
                  icon: studio.isGenerating
                      ? Icons.stop_rounded
                      : Icons.auto_awesome_rounded,
                  isDanger: studio.isGenerating,
                  isLoading: studio.isGenerating,
                  hapticsEnabled: settings.hapticsEnabled,
                  onPressed: studio.isRefining
                      ? null
                      : () {
                          if (studio.isGenerating) {
                            ref.read(extractStudioProvider.notifier).cancel();
                          } else {
                            ref.read(extractStudioProvider.notifier).generate();
                          }
                        },
                ),

                const SizedBox(height: 16),

                // ===================== 4. Interactive Prompt Output Studio =====================
                StudioCard(
                  padding: const EdgeInsets.all(14),
                  borderColor: studio.prompt.isNotEmpty
                      ? p.brandBlue.withValues(alpha: 0.45)
                      : p.border,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Icon(
                            Icons.article_rounded,
                            size: 18,
                            color: p.brandBlue,
                          ),
                          const SizedBox(width: 7),
                          Expanded(
                            child: Text(
                              s.t('generated_prompt'),
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          if (studio.canUndo)
                            IconButton(
                              tooltip: s.t('undo'),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.undo_rounded, size: 19),
                              onPressed: ref
                                  .read(extractStudioProvider.notifier)
                                  .undoPrompt,
                            ),
                          if (studio.prompt.isNotEmpty)
                            IconButton(
                              tooltip: s.t('fullscreen_read'),
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.open_in_full_rounded,
                                size: 18,
                              ),
                              onPressed: () =>
                                  _openFullscreenPrompt(studio.prompt),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // Live character/word counter + Compact 1026 progress bar
                      Row(
                        children: <Widget>[
                          Text(
                            isCompact
                                ? '${s.formatNumber(chars)}/${s.formatNumber(moderateCharLimit)} ${s.t('chars_unit')} · ${s.formatNumber(words)} ${s.t('words_unit')}'
                                : '${s.formatNumber(chars)} ${s.t('chars_unit')} · ${s.formatNumber(words)} ${s.t('words_unit')}',
                            style: AppTheme.mono(
                              fontSize: 11,
                              color: counterColor,
                            ),
                          ),
                          if (studio.isRefining) ...<Widget>[
                            const Spacer(),
                            const SizedBox(
                              width: 13,
                              height: 13,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              s.t('refine_working'),
                              style: TextStyle(
                                fontSize: 11,
                                color: p.brandBlue,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                      if (isCompact) ...<Widget>[
                        const SizedBox(height: 6),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(99),
                          child: LinearProgressIndicator(
                            value: compactRatio,
                            minHeight: 4,
                            backgroundColor: p.surfaceSoft,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(counterColor),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      // Editable Smart BiDi Prompt Editor
                      TextField(
                        controller: _promptCtrl,
                        onChanged: ref
                            .read(extractStudioProvider.notifier)
                            .setPromptManual,
                        minLines: 6,
                        maxLines: 12,
                        textDirection: promptIsArabic
                            ? TextDirection.rtl
                            : TextDirection.ltr,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.55,
                          color: p.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: s.t('prompt_placeholder'),
                          hintTextDirection: s.textDirection,
                          fillColor: p.canvas.withValues(alpha: 0.65),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // 4 One-Click AI Refinement Pills
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: <(RefineAction, String, IconData)>[
                            (
                              RefineAction.expand,
                              s.t('refine_expand'),
                              Icons.auto_awesome_outlined,
                            ),
                            (
                              RefineAction.shorten,
                              s.t('refine_shorten'),
                              Icons.content_cut_rounded,
                            ),
                            (
                              RefineAction.gemini,
                              s.t('refine_gemini'),
                              Icons.track_changes_rounded,
                            ),
                            (
                              RefineAction.arabic,
                              s.t('refine_ar'),
                              Icons.translate_rounded,
                            ),
                          ].map((item) {
                            return Padding(
                              padding: const EdgeInsetsDirectional.only(end: 7),
                              child: ActionChip(
                                avatar: Icon(
                                  item.$3,
                                  size: 15,
                                  color: p.brandBlue,
                                ),
                                label: Text(
                                  item.$2,
                                  style: const TextStyle(fontSize: 11.5),
                                ),
                                onPressed: studio.isBusy ||
                                        studio.prompt.trim().isEmpty
                                    ? null
                                    : () => ref
                                        .read(extractStudioProvider.notifier)
                                        .refine(item.$1),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Output Action Buttons Row
                      Row(
                        children: <Widget>[
                          Expanded(
                            flex: 2,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor:
                                    _justCopied ? p.ok : p.brandBlue,
                              ),
                              onPressed:
                                  studio.prompt.trim().isEmpty ? null : _copyPrompt,
                              icon: Icon(
                                _justCopied
                                    ? Icons.check_rounded
                                    : Icons.copy_rounded,
                                size: 18,
                              ),
                              label: Text(
                                _justCopied ? s.t('copied') : s.t('copy'),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 2,
                            child: FilledButton.tonalIcon(
                              onPressed: () async {
                                if (studio.prompt.trim().isNotEmpty) {
                                  await Clipboard.setData(
                                    ClipboardData(text: studio.prompt.trim()),
                                  );
                                }
                                await NativeAndroidBridge.openGeminiApp();
                              },
                              icon: const Icon(Icons.open_in_new_rounded, size: 17),
                              label: Text(
                                s.t('open_gemini'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton.outlined(
                            tooltip: s.t('share'),
                            onPressed: studio.prompt.trim().isEmpty
                                ? null
                                : () => NativeAndroidBridge.sharePromptText(
                                      studio.prompt,
                                    ),
                            icon: const Icon(Icons.share_rounded, size: 19),
                          ),
                          const SizedBox(width: 4),
                          IconButton.outlined(
                            tooltip: s.t('save_txt'),
                            onPressed: studio.prompt.trim().isEmpty
                                ? null
                                : () => NativeAndroidBridge.exportPromptAsTxt(
                                      studio.prompt,
                                    ),
                            icon: const Icon(Icons.description_outlined, size: 19),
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

  Widget _buildImageCanvas(
    BuildContext context,
    AppStrings s,
    AppPalette p,
    ExtractStudioState studio,
  ) {
    final img = studio.image;
    if (img == null) {
      return StudioCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: <Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
              decoration: BoxDecoration(
                color: p.surfaceElevated,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: p.brandBlue.withValues(alpha: 0.35),
                  width: 1.3,
                ),
              ),
              child: Column(
                children: <Widget>[
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      gradient: p.auroraGradient,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: studio.isLoadingImage
                        ? const Padding(
                            padding: EdgeInsets.all(15),
                            child: CircularProgressIndicator(
                              strokeWidth: 2.5,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(
                            Icons.add_photo_alternate_rounded,
                            color: Colors.white,
                            size: 28,
                          ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    s.t('drop_title'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.t('drop_sub'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: p.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                _QuickSourceTile(
                  icon: Icons.photo_library_rounded,
                  label: s.t('btn_gallery'),
                  color: p.brandBlue,
                  onTap: () => _pickImage(ImageSourceKind.gallery),
                ),
                const SizedBox(width: 8),
                _QuickSourceTile(
                  icon: Icons.photo_camera_rounded,
                  label: s.t('btn_camera'),
                  color: p.brandViolet,
                  onTap: () => _pickImage(ImageSourceKind.camera),
                ),
                const SizedBox(width: 8),
                _QuickSourceTile(
                  icon: Icons.content_paste_rounded,
                  label: s.t('btn_paste'),
                  color: p.ok,
                  onTap: () => _pickImage(ImageSourceKind.paste),
                ),
                const SizedBox(width: 8),
                _QuickSourceTile(
                  icon: Icons.link_rounded,
                  label: s.t('btn_url'),
                  color: p.brandCyan,
                  onTap: _openUrlDialog,
                ),
              ],
            ),
          ],
        ),
      );
    }

    return StudioCard(
      padding: const EdgeInsets.all(10),
      child: Column(
        children: <Widget>[
          GestureDetector(
            onTap: () => FullscreenImageViewer.show(
              context,
              bytes: img.bytes,
              subtitle: img.dimensionsBadge,
            ),
            child: SizedBox(
              height: 250,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      color: const Color(0xFF090D16),
                      child: Image.memory(img.bytes, fit: BoxFit.contain),
                    ),
                  ),
                  if (img.dimensionsBadge.isNotEmpty)
                    PositionedDirectional(
                      bottom: 10,
                      start: 10,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xCC0F172A),
                          borderRadius: BorderRadius.circular(9),
                          border: Border.all(
                            color: p.brandCyan.withValues(alpha: 0.55),
                          ),
                        ),
                        child: Text(
                          img.dimensionsBadge,
                          style: AppTheme.mono(
                            fontSize: 11,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  PositionedDirectional(
                    top: 10,
                    end: 10,
                    child: Container(
                      decoration: BoxDecoration(
                        color: const Color(0xBB0F172A),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(
                          Icons.zoom_in_rounded,
                          color: Colors.white,
                          size: 19,
                        ),
                        onPressed: () => FullscreenImageViewer.show(
                          context,
                          bytes: img.bytes,
                          subtitle: img.dimensionsBadge,
                        ),
                      ),
                    ),
                  ),
                  if (studio.isGenerating)
                    AiVisionScanOverlay(statusText: studio.statusStep),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: studio.isBusy ? null : _cropCurrentImage,
                  icon: const Icon(Icons.crop_rounded, size: 17),
                  label: Text(s.t('btn_crop')),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: studio.isBusy
                      ? null
                      : () => _pickImage(ImageSourceKind.gallery),
                  icon: const Icon(Icons.swap_horiz_rounded, size: 17),
                  label: Text(s.t('btn_replace')),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: s.t('btn_clear'),
                onPressed: studio.isBusy
                    ? null
                    : () {
                        _customCtrl.clear();
                        ref.read(extractStudioProvider.notifier).clearAll();
                        showStudioSnack(context, s.t('status_cleared'));
                      },
                icon: Icon(Icons.delete_outline_rounded, color: p.danger, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum ImageSourceKind { gallery, camera, paste }

class _QuickSourceTile extends StatelessWidget {
  const _QuickSourceTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Material(
        color: p.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: <Widget>[
                Icon(icon, size: 20, color: color),
                const SizedBox(height: 5),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
