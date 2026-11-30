import 'package:dynamic_color/dynamic_color.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/constants/app_constants.dart';
import '../core/storage/app_settings_provider.dart';
import 'router.dart';
import 'theme/app_theme.dart';

class PromptGeminiApp extends ConsumerWidget {
  const PromptGeminiApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Watch ONLY theme/locale fields so studio state edits never rebuild MaterialApp themes
    final lang = ref.watch(appSettingsProvider.select((s) => s.language));
    final themeMode = ref.watch(appSettingsProvider.select((s) => s.themeMode));
    final useDynamicColor =
        ref.watch(appSettingsProvider.select((s) => s.useDynamicColor));
    final router = ref.watch(appRouterProvider);

    return DynamicColorBuilder(
      builder: (ColorScheme? lightDynamic, ColorScheme? darkDynamic) {
        final lightTheme = AppTheme.build(
          brightness: Brightness.light,
          lang: lang,
          dynamicColorScheme: useDynamicColor ? lightDynamic : null,
        );
        final darkTheme = AppTheme.build(
          brightness: Brightness.dark,
          lang: lang,
          dynamicColorScheme: useDynamicColor ? darkDynamic : null,
        );

        return MaterialApp.router(
          title: appName,
          debugShowCheckedModeBanner: false,
          routerConfig: router,
          themeMode: themeMode,
          theme: lightTheme,
          darkTheme: darkTheme,
          locale: Locale(lang),
          supportedLocales: const <Locale>[
            Locale('ar'),
            Locale('en'),
          ],
          localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          builder: (context, child) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return AnnotatedRegion<SystemUiOverlayStyle>(
              value: SystemUiOverlayStyle(
                statusBarColor: Colors.transparent,
                systemNavigationBarColor: Colors.transparent,
                statusBarIconBrightness:
                    isDark ? Brightness.light : Brightness.dark,
                systemNavigationBarIconBrightness:
                    isDark ? Brightness.light : Brightness.dark,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
        );
      },
    );
  }
}
