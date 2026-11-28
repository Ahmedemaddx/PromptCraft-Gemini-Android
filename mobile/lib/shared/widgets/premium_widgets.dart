import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme/app_palette.dart';
import '../../app/theme/app_theme.dart';

/// Crisp surface container with 1px hairline border and subtle elevation feel.
class StudioCard extends StatelessWidget {
  const StudioCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 22,
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor ?? p.surface,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: borderColor ?? p.border),
      ),
      child: child,
    );
  }
}

/// Flagship Morphing Aurora CTA button (Generate <-> Stop) with tactile haptics.
class AuroraCtaButton extends StatelessWidget {
  const AuroraCtaButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
    this.isDanger = false,
    this.isLoading = false,
    this.hapticsEnabled = true,
    this.height = 54,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  final bool isDanger;
  final bool isLoading;
  final bool hapticsEnabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = onPressed != null;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(18),
        gradient: !enabled
            ? LinearGradient(colors: <Color>[p.surfaceSoft, p.surfaceSoft])
            : isDanger
                ? LinearGradient(
                    colors: <Color>[p.danger, const Color(0xFFB91C1C)],
                  )
                : p.auroraGradient,
        boxShadow: enabled
            ? <BoxShadow>[
                BoxShadow(
                  color: (isDanger ? p.danger : p.brandBlue)
                      .withValues(alpha: 0.36),
                  blurRadius: 18,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: enabled
              ? () {
                  if (hapticsEnabled) {
                    HapticFeedback.mediumImpact();
                  }
                  onPressed?.call();
                }
              : null,
          child: Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (isLoading) ...<Widget>[
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.3,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  ),
                  const SizedBox(width: 10),
                ] else ...<Widget>[
                  Icon(
                    icon,
                    size: 20,
                    color: enabled ? Colors.white : p.textMuted,
                  ),
                  const SizedBox(width: 9),
                ],
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          color: enabled ? Colors.white : p.textMuted,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.2,
                        ),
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

/// 120fps Luminous AI Vision Scan Laser sweeping smoothly over an image during analysis.
class AiVisionScanOverlay extends StatefulWidget {
  const AiVisionScanOverlay({
    super.key,
    required this.statusText,
  });

  final String statusText;

  @override
  State<AiVisionScanOverlay> createState() => _AiVisionScanOverlayState();
}

class _AiVisionScanOverlayState extends State<AiVisionScanOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1900),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Positioned.fill(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            Container(color: const Color(0x66090D16)),
            AnimatedBuilder(
              animation: _ctrl,
              builder: (context, _) {
                final y = _ctrl.value;
                return FractionallySizedBox(
                  alignment: Alignment(0, (y * 2) - 1),
                  heightFactor: 0.16,
                  widthFactor: 1,
                  child: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: <Color>[
                          p.brandCyan.withValues(alpha: 0.0),
                          p.brandCyan.withValues(alpha: 0.35),
                          p.brandViolet.withValues(alpha: 0.85),
                          p.brandCyan.withValues(alpha: 0.0),
                        ],
                        stops: const <double>[0.0, 0.45, 0.52, 1.0],
                      ),
                    ),
                  ),
                );
              },
            ),
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xCC0F172A),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: p.brandCyan.withValues(alpha: 0.55),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.brandCyan,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            widget.statusText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact floating pill badge used in app bar for model name and API keys health.
class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.backgroundColor,
    required this.borderColor,
    this.onTap,
    this.mono = false,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color backgroundColor;
  final Color borderColor;
  final VoidCallback? onTap;
  final bool mono;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Icon(icon, size: 13, color: color),
              const SizedBox(width: 5),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: mono
                    ? AppTheme.mono(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: color,
                      )
                    : TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: color,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Floating translucent glass bottom navigation bar with spring animation & haptics.
class FloatingGlassNavBar extends StatelessWidget {
  const FloatingGlassNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
    this.hapticsEnabled = true,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<({IconData icon, IconData activeIcon, String label})> items;
  final bool hapticsEnabled;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset > 0 ? bottomInset + 6 : 14),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
          child: Container(
            height: 66,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
              color: p.navGlass,
              borderRadius: BorderRadius.circular(26),
              border: Border.all(color: p.borderStrong.withValues(alpha: 0.65)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 24,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Row(
              children: List<Widget>.generate(items.length, (index) {
                final item = items[index];
                final selected = index == currentIndex;
                return Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () {
                      if (index != currentIndex && hapticsEnabled) {
                        HapticFeedback.selectionClick();
                      }
                      onTap(index);
                    },
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 230),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: selected
                            ? LinearGradient(
                                colors: <Color>[
                                  p.brandViolet.withValues(alpha: 0.22),
                                  p.brandBlue.withValues(alpha: 0.22),
                                ],
                              )
                            : null,
                        border: selected
                            ? Border.all(
                                color: p.brandBlue.withValues(alpha: 0.45),
                              )
                            : null,
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Icon(
                            selected ? item.activeIcon : item.icon,
                            size: 22,
                            color: selected ? p.brandBlue : p.textSecondary,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            item.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight:
                                  selected ? FontWeight.w800 : FontWeight.w600,
                              color: selected ? p.textPrimary : p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

/// Fullscreen pinch-to-zoom image inspector modal.
class FullscreenImageViewer extends StatelessWidget {
  const FullscreenImageViewer({
    super.key,
    required this.bytes,
    required this.subtitle,
  });

  final Uint8List bytes;
  final String subtitle;

  static Future<void> show(
    BuildContext context, {
    required Uint8List bytes,
    required String subtitle,
  }) {
    return Navigator.of(context).push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.black87,
        pageBuilder: (_, __, ___) => FullscreenImageViewer(
          bytes: bytes,
          subtitle: subtitle,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black.withValues(alpha: 0.94),
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
        title: Text(
          subtitle,
          style: AppTheme.mono(fontSize: 13, color: Colors.white70),
        ),
      ),
      body: Center(
        child: InteractiveViewer(
          minScale: 0.8,
          maxScale: 5.0,
          child: Image.memory(bytes, fit: BoxFit.contain),
        ),
      ),
    );
  }
}

/// Shows a crisp floating pill toast snackbar.
void showStudioSnack(
  BuildContext context,
  String message, {
  bool isError = false,
  bool isSuccess = false,
  SnackBarAction? action,
  Duration duration = const Duration(milliseconds: 2800),
}) {
  final p = context.palette;
  final bg = isError
      ? p.dangerSoft
      : isSuccess
          ? p.okSoft
          : p.surfaceElevated;
  final fg = isError
      ? p.dangerText
      : isSuccess
          ? p.okText
          : p.textPrimary;
  final border = isError
      ? p.dangerBorder
      : isSuccess
          ? p.okBorder
          : p.borderStrong;

  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        duration: duration,
        backgroundColor: bg,
        elevation: 6,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: border),
        ),
        content: Row(
          children: <Widget>[
            Icon(
              isError
                  ? Icons.error_outline_rounded
                  : isSuccess
                      ? Icons.check_circle_rounded
                      : Icons.info_outline_rounded,
              size: 18,
              color: fg,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: TextStyle(
                  color: fg,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        action: action,
      ),
    );
}
