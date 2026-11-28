import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';
import '../../core/constants/app_constants.dart';
import '../../core/media/native_bridge.dart';
import '../../core/storage/app_settings_provider.dart';
import '../../shared/widgets/brand_icons.dart';
import '../../shared/widgets/premium_widgets.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final TextEditingController _keyCtrl = TextEditingController();
  bool _verifying = false;
  String? _statusMsg;
  bool _statusIsError = false;

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyAndStart() async {
    final key = _keyCtrl.text.trim();
    final s = ref.read(appStringsProvider);
    if (key.isEmpty) {
      setState(() {
        _statusIsError = true;
        _statusMsg = s.t('err_key_missing');
      });
      return;
    }

    setState(() {
      _verifying = true;
      _statusMsg = null;
    });

    final res = await ref
        .read(geminiClientProvider)
        .testApiKey(apiKey: key, modelName: defaultModel);

    if (!mounted) return;
    if (res.health == ApiKeyHealth.working ||
        res.health == ApiKeyHealth.quota) {
      await ref.read(apiKeysProvider.notifier).addKeys(<String>[key]);
      ref.read(apiKeysProvider.notifier).updateHealth(
            key,
            res.health,
            latencyMs: res.latencyMs,
            detail: res.message,
          );
      await ref.read(appSettingsProvider.notifier).markOnboardingDone();
      setState(() {
        _verifying = false;
        _statusIsError = false;
        _statusMsg = s.t(
          'onboard_key_ok',
          <String, Object?>{'ms': res.latencyMs},
        );
      });
      await Future<void>.delayed(const Duration(milliseconds: 650));
      if (mounted) context.go('/extract');
    } else {
      setState(() {
        _verifying = false;
        _statusIsError = true;
        _statusMsg = '${s.t('onboard_key_bad')}\n${res.message}';
      });
    }
  }

  Future<void> _skip() async {
    await ref.read(appSettingsProvider.notifier).markOnboardingDone();
    if (mounted) context.go('/extract');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final s = ref.watch(appStringsProvider);
    final settings = ref.watch(appSettingsProvider);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 16, 22, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // Top Language Switch
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: <Widget>[
                  OutlinedButton.icon(
                    onPressed: () =>
                        ref.read(appSettingsProvider.notifier).toggleLanguage(),
                    icon: const Icon(Icons.translate_rounded, size: 17),
                    label: Text(
                      settings.language == 'ar' ? 'English' : 'العربية',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Hero Brand Header
              Center(
                child: const AppLogoMark(size: 76)
                    .animate()
                    .scale(
                      begin: const Offset(0.85, 0.85),
                      end: const Offset(1, 1),
                      duration: 420.ms,
                      curve: Curves.easeOutBack,
                    )
                    .fadeIn(),
              ),
              const SizedBox(height: 16),
              Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: p.primarySoft,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: p.brandBlue.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Text(
                    s.t('onboard_badge'),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: p.primaryText,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                s.t('onboard_title'),
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      height: 1.25,
                    ),
              ),
              const SizedBox(height: 10),
              Text(
                s.t('onboard_sub'),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  height: 1.5,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(height: 24),

              // Setup Card
              StudioCard(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      s.t('onboard_step1'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () =>
                          NativeAndroidBridge.openUrl(aiStudioApiKeyUrl),
                      icon: const Icon(Icons.open_in_new_rounded, size: 17),
                      label: Text(s.t('onboard_get_key')),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      s.t('onboard_step2'),
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _keyCtrl,
                      textDirection: TextDirection.ltr,
                      style: AppTheme.mono(fontSize: 12.5),
                      decoration: InputDecoration(
                        hintText: s.t('settings_key_placeholder'),
                        hintTextDirection: s.textDirection,
                        prefixIcon: const Icon(Icons.key_rounded, size: 20),
                      ),
                    ),
                    if (_statusMsg != null) ...<Widget>[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: _statusIsError ? p.dangerSoft : p.okSoft,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                _statusIsError ? p.dangerBorder : p.okBorder,
                          ),
                        ),
                        child: Text(
                          _statusMsg!,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: _statusIsError ? p.dangerText : p.okText,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    AuroraCtaButton(
                      label: s.t('onboard_test_start'),
                      icon: Icons.rocket_launch_rounded,
                      isLoading: _verifying,
                      onPressed: _verifying ? null : _verifyAndStart,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              TextButton(
                onPressed: _verifying ? null : _skip,
                child: Text(
                  s.t('onboard_skip'),
                  style: TextStyle(
                    color: p.textSecondary,
                    fontWeight: FontWeight.w700,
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
