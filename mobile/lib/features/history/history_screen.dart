import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:path/path.dart' as path_util;

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/media/media_service.dart';
import '../../core/storage/app_settings_provider.dart';
import '../../core/storage/history_database.dart';
import '../../shared/widgets/brand_icons.dart';
import '../../shared/widgets/premium_widgets.dart';
import '../extract_studio/extract_controller.dart';
import '../identity_studio/identity_controller.dart';

enum _HistoryFilter { all, favorites, extract, fusion }

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final TextEditingController _searchCtrl = TextEditingController();
  _HistoryFilter _filter = _HistoryFilter.all;
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  String _relativeTime(AppStrings s, int createdAtMs) {
    final diff = DateTime.now()
        .difference(DateTime.fromMillisecondsSinceEpoch(createdAtMs));
    if (diff.inMinutes < 1) return s.t('just_now');
    if (diff.inHours < 1) {
      return s.t('mins_ago', <String, Object?>{'n': diff.inMinutes});
    }
    if (diff.inDays < 1) {
      return s.t('hours_ago', <String, Object?>{'n': diff.inHours});
    }
    return s.t('days_ago', <String, Object?>{'n': diff.inDays});
  }

  Future<void> _restoreItem(HistoryEntry entry) async {
    final s = ref.read(appStringsProvider);
    final thumbFile =
        await ref.read(historyDatabaseProvider).resolveThumbFile(entry.thumbName);
    LoadedImage? restoredImg;
    if (thumbFile != null) {
      restoredImg =
          await ref.read(mediaServiceProvider).fromFilePath(thumbFile.path);
    }

    if (!mounted) return;
    if (entry.isFusion) {
      ref
          .read(identityStudioProvider.notifier)
          .restoreFromHistory(entry, restoredImg);
      context.go('/identity');
    } else {
      ref
          .read(extractStudioProvider.notifier)
          .restoreFromHistory(entry, restoredImg);
      context.go('/extract');
    }

    showStudioSnack(context, s.t('history_restored'), isSuccess: true);
  }

  Future<void> _confirmClearHistory() async {
    final s = ref.read(appStringsProvider);
    final p = context.palette;
    final items = ref.read(historyProvider);
    if (items.isEmpty) return;

    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.t('history_clear_title')),
        content: Text(s.t('history_clear_msg')),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.t('confirm_cancel')),
          ),
          OutlinedButton(
            onPressed: () => Navigator.pop(ctx, 'keep_fav'),
            child: Text(s.t('history_clear_keep_fav')),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: p.danger),
            onPressed: () => Navigator.pop(ctx, 'all'),
            child: Text(s.t('history_clear_all')),
          ),
        ],
      ),
    );

    if (action == 'keep_fav') {
      await ref.read(historyProvider.notifier).clearAll(keepFavorites: true);
    } else if (action == 'all') {
      await ref.read(historyProvider.notifier).clearAll(keepFavorites: false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final allItems = ref.watch(historyProvider);
    final thumbsDir = ref.watch(historyThumbsDirProvider).value;
    final haptics =
        ref.watch(appSettingsProvider.select((st) => st.hapticsEnabled));

    final q = _query.trim().toLowerCase();
    final filtered = allItems.where((item) {
      if (_filter == _HistoryFilter.favorites && !item.favorite) return false;
      if (_filter == _HistoryFilter.extract && item.isFusion) return false;
      if (_filter == _HistoryFilter.fusion && !item.isFusion) return false;
      if (q.isNotEmpty) {
        final hay = '${item.prompt} ${item.model} ${item.mode}'.toLowerCase();
        if (!hay.contains(q)) return false;
      }
      return true;
    }).toList();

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
                    s.t('history_title'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                ),
              ],
            ),
            actions: <Widget>[
              if (allItems.isNotEmpty)
                TextButton.icon(
                  onPressed: _confirmClearHistory,
                  icon: Icon(
                    Icons.delete_sweep_rounded,
                    size: 18,
                    color: p.danger,
                  ),
                  label: Text(
                    s.t('history_clear'),
                    style: TextStyle(
                      color: p.danger,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                ),
              const SizedBox(width: 4),
            ],
          ),

          // Search + Filter Chips
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Column(
                children: <Widget>[
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: s.t('history_search'),
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    height: 36,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: <(_HistoryFilter, String, IconData?)>[
                        (_HistoryFilter.all, s.t('history_all'), null),
                        (
                          _HistoryFilter.favorites,
                          s.t('history_fav_only'),
                          Icons.star_rounded,
                        ),
                        (
                          _HistoryFilter.extract,
                          s.t('history_extract_tag'),
                          Icons.auto_awesome_rounded,
                        ),
                        (
                          _HistoryFilter.fusion,
                          s.t('history_fusion_tag'),
                          Icons.face_retouching_natural_rounded,
                        ),
                      ].map((f) {
                        final selected = _filter == f.$1;
                        return Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: ChoiceChip(
                            selected: selected,
                            showCheckmark: false,
                            avatar: f.$3 != null
                                ? Icon(
                                    f.$3,
                                    size: 15,
                                    color: selected
                                        ? Colors.white
                                        : (f.$1 == _HistoryFilter.favorites
                                            ? p.warn
                                            : p.textSecondary),
                                  )
                                : null,
                            label: Text(f.$2),
                            selectedColor: p.brandBlue,
                            labelStyle: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : p.textPrimary,
                            ),
                            onSelected: (_) {
                              if (haptics) HapticFeedback.selectionClick();
                              setState(() => _filter = f.$1);
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (allItems.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(32, 0, 32, 100),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: p.surfaceElevated,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(color: p.border),
                      ),
                      child: Icon(
                        Icons.history_toggle_off_rounded,
                        size: 32,
                        color: p.textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Text(
                      s.t('history_empty'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      s.t('history_empty_sub'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: p.textSecondary,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else if (filtered.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 100),
                  child: Text(
                    s.t('history_no_match'),
                    style: TextStyle(
                      color: p.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 118),
              sliver: SliverList.separated(
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, idx) {
                  final entry = filtered[idx];
                  final thumbPath = (thumbsDir != null &&
                          entry.thumbName.isNotEmpty)
                      ? path_util.join(thumbsDir, entry.thumbName)
                      : null;

                  return Dismissible(
                    key: ValueKey<String>(entry.id),
                    direction: DismissDirection.endToStart,
                    background: Container(
                      alignment: AlignmentDirectional.centerEnd,
                      padding: const EdgeInsetsDirectional.only(end: 20),
                      decoration: BoxDecoration(
                        color: p.dangerSoft,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: p.dangerBorder),
                      ),
                      child: Icon(
                        Icons.delete_rounded,
                        color: p.danger,
                      ),
                    ),
                    onDismissed: (_) async {
                      final backupThumb = await ref
                          .read(historyProvider.notifier)
                          .deleteEntry(entry);
                      if (!context.mounted) return;
                      showStudioSnack(
                        context,
                        s.t('history_deleted'),
                        action: SnackBarAction(
                          label: s.t('undo'),
                          onPressed: () => ref
                              .read(historyProvider.notifier)
                              .undoDelete(entry, backupThumb),
                        ),
                      );
                    },
                    child: _HistoryCard(
                      entry: entry,
                      thumbPath: thumbPath,
                      strings: s,
                      timeAgo: _relativeTime(s, entry.createdAtMs),
                      onTap: () => _restoreItem(entry),
                      onCopy: () async {
                        await Clipboard.setData(
                          ClipboardData(text: entry.prompt),
                        );
                        if (haptics) HapticFeedback.lightImpact();
                        if (context.mounted) {
                          showStudioSnack(
                            context,
                            s.t('status_copied'),
                            isSuccess: true,
                          );
                        }
                      },
                      onToggleFav: () {
                        if (haptics) HapticFeedback.selectionClick();
                        ref
                            .read(historyProvider.notifier)
                            .toggleFavorite(entry);
                      },
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({
    required this.entry,
    required this.thumbPath,
    required this.strings,
    required this.timeAgo,
    required this.onTap,
    required this.onCopy,
    required this.onToggleFav,
  });

  final HistoryEntry entry;
  final String? thumbPath;
  final AppStrings strings;
  final String timeAgo;
  final VoidCallback onTap;
  final VoidCallback onCopy;
  final VoidCallback onToggleFav;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final tagLabel = entry.isFusion
        ? strings.t('history_fusion_tag')
        : strings.t('history_extract_tag');
    final tagColor = entry.isFusion ? p.brandViolet : p.brandBlue;

    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: p.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              // Lightweight synchronous cached Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Container(
                  width: 72,
                  height: 84,
                  color: p.surfaceElevated,
                  child: thumbPath != null
                      ? Image.file(
                          File(thumbPath!),
                          fit: BoxFit.cover,
                          cacheWidth: 216,
                          gaplessPlayback: true,
                          filterQuality: FilterQuality.low,
                          errorBuilder: (_, __, ___) => Icon(
                            entry.isFusion
                                ? Icons.face_retouching_natural_rounded
                                : Icons.image_outlined,
                            color: p.textMuted,
                          ),
                        )
                      : Icon(
                          entry.isFusion
                              ? Icons.face_retouching_natural_rounded
                              : Icons.image_outlined,
                          color: p.textMuted,
                        ),
                ),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tagColor.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Text(
                            tagLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color: tagColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            timeAgo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              color: p.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        GestureDetector(
                          onTap: onCopy,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              Icons.copy_rounded,
                              size: 16,
                              color: p.textSecondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 4),
                        GestureDetector(
                          onTap: onToggleFav,
                          child: Padding(
                            padding: const EdgeInsets.all(4),
                            child: Icon(
                              entry.favorite
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              size: 19,
                              color: entry.favorite ? p.warn : p.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Directionality(
                      textDirection:
                          AppStrings.isTextPrimarilyArabic(entry.prompt)
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                      child: Text(
                        entry.prompt.replaceAll('\n', ' '),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.4,
                          color: p.textSecondary,
                        ),
                      ),
                    ),
                    if (entry.model.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 5),
                      Text(
                        entry.model,
                        style: AppTheme.mono(
                          fontSize: 10,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
