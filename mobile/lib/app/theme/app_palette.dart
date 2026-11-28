import 'package:flutter/material.dart';

/// Custom semantic palette extension powering Obsidian OLED Dark & Studio Daylight Light.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  const AppPalette({
    required this.canvas,
    required this.surface,
    required this.surfaceElevated,
    required this.surfaceSoft,
    required this.border,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.brandViolet,
    required this.brandBlue,
    required this.brandCyan,
    required this.primarySoft,
    required this.primaryText,
    required this.ok,
    required this.okSoft,
    required this.okBorder,
    required this.okText,
    required this.warn,
    required this.warnSoft,
    required this.warnBorder,
    required this.warnText,
    required this.danger,
    required this.dangerSoft,
    required this.dangerBorder,
    required this.dangerText,
    required this.navGlass,
  });

  final Color canvas;
  final Color surface;
  final Color surfaceElevated;
  final Color surfaceSoft;
  final Color border;
  final Color borderStrong;
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;
  final Color brandViolet;
  final Color brandBlue;
  final Color brandCyan;
  final Color primarySoft;
  final Color primaryText;
  final Color ok;
  final Color okSoft;
  final Color okBorder;
  final Color okText;
  final Color warn;
  final Color warnSoft;
  final Color warnBorder;
  final Color warnText;
  final Color danger;
  final Color dangerSoft;
  final Color dangerBorder;
  final Color dangerText;
  final Color navGlass;

  LinearGradient get auroraGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: <Color>[brandViolet, brandBlue, brandCyan],
      );

  static const AppPalette dark = AppPalette(
    canvas: Color(0xFF090D16),
    surface: Color(0xFF111827),
    surfaceElevated: Color(0xFF172033),
    surfaceSoft: Color(0xFF1E293B),
    border: Color(0xFF1F2D45),
    borderStrong: Color(0xFF334155),
    textPrimary: Color(0xFFF8FAFC),
    textSecondary: Color(0xFF94A3B8),
    textMuted: Color(0xFF64748B),
    brandViolet: Color(0xFF8B5CF6),
    brandBlue: Color(0xFF3B82F6),
    brandCyan: Color(0xFF0EA5E9),
    primarySoft: Color(0xFF172554),
    primaryText: Color(0xFF93C5FD),
    ok: Color(0xFF10B981),
    okSoft: Color(0xFF062C22),
    okBorder: Color(0xFF059669),
    okText: Color(0xFF6EE7B7),
    warn: Color(0xFFF59E0B),
    warnSoft: Color(0xFF2E2006),
    warnBorder: Color(0xFFD97706),
    warnText: Color(0xFFFCD34D),
    danger: Color(0xFFEF4444),
    dangerSoft: Color(0xFF311015),
    dangerBorder: Color(0xFFDC2626),
    dangerText: Color(0xFFFCA5A5),
    navGlass: Color(0xE6111827),
  );

  static const AppPalette light = AppPalette(
    canvas: Color(0xFFF3F6FB),
    surface: Color(0xFFFFFFFF),
    surfaceElevated: Color(0xFFF8FAFC),
    surfaceSoft: Color(0xFFF1F5F9),
    border: Color(0xFFE2E8F0),
    borderStrong: Color(0xFFCBD5E1),
    textPrimary: Color(0xFF0F172A),
    textSecondary: Color(0xFF475569),
    textMuted: Color(0xFF94A3B8),
    brandViolet: Color(0xFF7C3AED),
    brandBlue: Color(0xFF2563EB),
    brandCyan: Color(0xFF0284C7),
    primarySoft: Color(0xFFEFF6FF),
    primaryText: Color(0xFF1D4ED8),
    ok: Color(0xFF059669),
    okSoft: Color(0xFFECFDF5),
    okBorder: Color(0xFF6EE7B7),
    okText: Color(0xFF065F46),
    warn: Color(0xFFD97706),
    warnSoft: Color(0xFFFFFBEB),
    warnBorder: Color(0xFFFCD34D),
    warnText: Color(0xFF92400E),
    danger: Color(0xFFDC2626),
    dangerSoft: Color(0xFFFEF2F2),
    dangerBorder: Color(0xFFFCA5A5),
    dangerText: Color(0xFF991B1B),
    navGlass: Color(0xEBFFFFFF),
  );

  @override
  AppPalette copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceElevated,
    Color? surfaceSoft,
    Color? border,
    Color? borderStrong,
    Color? textPrimary,
    Color? textSecondary,
    Color? textMuted,
    Color? brandViolet,
    Color? brandBlue,
    Color? brandCyan,
    Color? primarySoft,
    Color? primaryText,
    Color? ok,
    Color? okSoft,
    Color? okBorder,
    Color? okText,
    Color? warn,
    Color? warnSoft,
    Color? warnBorder,
    Color? warnText,
    Color? danger,
    Color? dangerSoft,
    Color? dangerBorder,
    Color? dangerText,
    Color? navGlass,
  }) {
    return AppPalette(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      surfaceSoft: surfaceSoft ?? this.surfaceSoft,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      textPrimary: textPrimary ?? this.textPrimary,
      textSecondary: textSecondary ?? this.textSecondary,
      textMuted: textMuted ?? this.textMuted,
      brandViolet: brandViolet ?? this.brandViolet,
      brandBlue: brandBlue ?? this.brandBlue,
      brandCyan: brandCyan ?? this.brandCyan,
      primarySoft: primarySoft ?? this.primarySoft,
      primaryText: primaryText ?? this.primaryText,
      ok: ok ?? this.ok,
      okSoft: okSoft ?? this.okSoft,
      okBorder: okBorder ?? this.okBorder,
      okText: okText ?? this.okText,
      warn: warn ?? this.warn,
      warnSoft: warnSoft ?? this.warnSoft,
      warnBorder: warnBorder ?? this.warnBorder,
      warnText: warnText ?? this.warnText,
      danger: danger ?? this.danger,
      dangerSoft: dangerSoft ?? this.dangerSoft,
      dangerBorder: dangerBorder ?? this.dangerBorder,
      dangerText: dangerText ?? this.dangerText,
      navGlass: navGlass ?? this.navGlass,
    );
  }

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    return AppPalette(
      canvas: Color.lerp(canvas, other.canvas, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      surfaceSoft: Color.lerp(surfaceSoft, other.surfaceSoft, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      textPrimary: Color.lerp(textPrimary, other.textPrimary, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      textMuted: Color.lerp(textMuted, other.textMuted, t)!,
      brandViolet: Color.lerp(brandViolet, other.brandViolet, t)!,
      brandBlue: Color.lerp(brandBlue, other.brandBlue, t)!,
      brandCyan: Color.lerp(brandCyan, other.brandCyan, t)!,
      primarySoft: Color.lerp(primarySoft, other.primarySoft, t)!,
      primaryText: Color.lerp(primaryText, other.primaryText, t)!,
      ok: Color.lerp(ok, other.ok, t)!,
      okSoft: Color.lerp(okSoft, other.okSoft, t)!,
      okBorder: Color.lerp(okBorder, other.okBorder, t)!,
      okText: Color.lerp(okText, other.okText, t)!,
      warn: Color.lerp(warn, other.warn, t)!,
      warnSoft: Color.lerp(warnSoft, other.warnSoft, t)!,
      warnBorder: Color.lerp(warnBorder, other.warnBorder, t)!,
      warnText: Color.lerp(warnText, other.warnText, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      dangerSoft: Color.lerp(dangerSoft, other.dangerSoft, t)!,
      dangerBorder: Color.lerp(dangerBorder, other.dangerBorder, t)!,
      dangerText: Color.lerp(dangerText, other.dangerText, t)!,
      navGlass: Color.lerp(navGlass, other.navGlass, t)!,
    );
  }
}

extension AppPaletteContext on BuildContext {
  AppPalette get palette =>
      Theme.of(this).extension<AppPalette>() ?? AppPalette.dark;
}
