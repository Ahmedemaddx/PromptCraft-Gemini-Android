/// GoRouter 4-Tab Stateful Shell + Live Android Share Sheet Receiver.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../core/storage/app_settings_provider.dart';
import '../features/extract_studio/extract_controller.dart';
import '../features/extract_studio/extract_studio_screen.dart';
import '../features/history/history_screen.dart';
import '../features/identity_studio/identity_controller.dart';
import '../features/identity_studio/identity_studio_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/settings/settings_screen.dart';
import '../shared/widgets/premium_widgets.dart';
import '../shared/widgets/update_dialog.dart';

final appRouterProvider = Provider<GoRouter>((ref) {
  final initialSettings = ref.read(appSettingsProvider);
  final initialLocation =
      initialSettings.onboardingDone ? '/extract' : '/onboarding';

  return GoRouter(
    initialLocation: initialLocation,
    routes: <RouteBase>[
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _StudioAppShell(navigationShell: navigationShell);
        },
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/extract',
                builder: (context, state) => const ExtractStudioScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/identity',
                builder: (context, state) => const IdentityStudioScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/history',
                builder: (context, state) => const HistoryScreen(),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/settings',
                builder: (context, state) => const SettingsScreen(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
});

class _StudioAppShell extends ConsumerStatefulWidget {
  const _StudioAppShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  ConsumerState<_StudioAppShell> createState() => _StudioAppShellState();
}

class _StudioAppShellState extends ConsumerState<_StudioAppShell> {
  StreamSubscription<List<SharedMediaFile>>? _shareSub;

  @override
  void initState() {
    super.initState();
    _initShareIntentReceiver();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _runSilentCloudBootstrap();
    });
  }

  Future<void> _runSilentCloudBootstrap() async {
    try {
      final lang = ref.read(appSettingsProvider).language;
      final usingPersonal = ref.read(usingPersonalKeyProvider);
      final res = await ref.read(cloudServiceProvider).bootstrap(
            lang: lang,
            usesPersonalKey: usingPersonal,
          );
      if (!mounted) return;
      if (res.quota != null) {
        await ref.read(dailyQuotaProvider.notifier).syncFromServer(res.quota!);
      }
      if (res.update != null) {
        ref.read(availableUpdateProvider.notifier).setUpdate(res.update);
        if (mounted) {
          await showInAppUpdateSheet(context, update: res.update!);
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _shareSub?.cancel();
    super.dispose();
  }

  void _initShareIntentReceiver() {
    try {
      // Cold launch via Android Share Sheet
      ReceiveSharingIntent.instance.getInitialMedia().then((files) {
        if (files.isNotEmpty) {
          _handleSharedMedia(files);
          ReceiveSharingIntent.instance.reset();
        }
      });

      // Warm resume via Android Share Sheet
      _shareSub = ReceiveSharingIntent.instance.getMediaStream().listen(
        (files) {
          if (files.isNotEmpty) {
            _handleSharedMedia(files);
          }
        },
        onError: (_) {},
      );
    } catch (_) {}
  }

  Future<void> _handleSharedMedia(List<SharedMediaFile> files) async {
    final s = ref.read(appStringsProvider);
    final media = ref.read(mediaServiceProvider);

    final imagePaths = files
        .where((f) => f.type == SharedMediaType.image && f.path.isNotEmpty)
        .map((f) => f.path)
        .toList();

    // If user shared 2 photos simultaneously -> load both straight into Identity Studio!
    if (imagePaths.length >= 2) {
      final first = await media.fromFilePath(imagePaths[0]);
      final second = await media.fromFilePath(imagePaths[1]);
      if (!mounted) return;
      if (first != null && second != null) {
        final idCtrl = ref.read(identityStudioProvider.notifier);
        idCtrl.setUserImage(first);
        idCtrl.setTargetImage(second);
        widget.navigationShell.goBranch(1);
        showStudioSnack(context, s.t('status_shared_fusion'), isSuccess: true);
        return;
      }
    }

    // Single shared image -> load straight into Extract Studio!
    if (imagePaths.isNotEmpty) {
      final loaded = await media.fromFilePath(imagePaths.first);
      if (!mounted) return;
      if (loaded != null) {
        ref.read(extractStudioProvider.notifier).setImage(loaded);
        widget.navigationShell.goBranch(0);
        showStudioSnack(
          context,
          s.t('status_shared_received'),
          isSuccess: true,
        );
        return;
      }
    }

    // Shared image URL (text/plain)
    final urlCandidate = files
        .where(
          (f) =>
              f.type == SharedMediaType.text || f.type == SharedMediaType.url,
        )
        .map((f) => f.path.trim())
        .firstWhere(
          (t) => t.startsWith('http://') || t.startsWith('https://'),
          orElse: () => '',
        );

    if (urlCandidate.isNotEmpty) {
      try {
        final loaded = await media.downloadFromUrl(urlCandidate);
        if (!mounted) return;
        ref.read(extractStudioProvider.notifier).setImage(loaded);
        widget.navigationShell.goBranch(0);
        showStudioSnack(
          context,
          s.t('status_shared_received'),
          isSuccess: true,
        );
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(appStringsProvider);
    final haptics =
        ref.watch(appSettingsProvider.select((st) => st.hapticsEnabled));

    return Scaffold(
      extendBody: true,
      body: widget.navigationShell,
      bottomNavigationBar: FloatingGlassNavBar(
        currentIndex: widget.navigationShell.currentIndex,
        hapticsEnabled: haptics,
        onTap: (index) {
          widget.navigationShell.goBranch(
            index,
            initialLocation: index == widget.navigationShell.currentIndex,
          );
        },
        items: <({IconData icon, IconData activeIcon, String label})>[
          (
            icon: Icons.auto_awesome_outlined,
            activeIcon: Icons.auto_awesome_rounded,
            label: s.t('nav_extract'),
          ),
          (
            icon: Icons.face_retouching_natural_outlined,
            activeIcon: Icons.face_retouching_natural_rounded,
            label: s.t('nav_identity'),
          ),
          (
            icon: Icons.history_outlined,
            activeIcon: Icons.history_rounded,
            label: s.t('nav_history'),
          ),
          (
            icon: Icons.tune_outlined,
            activeIcon: Icons.tune_rounded,
            label: s.t('nav_settings'),
          ),
        ],
      ),
    );
  }
}
