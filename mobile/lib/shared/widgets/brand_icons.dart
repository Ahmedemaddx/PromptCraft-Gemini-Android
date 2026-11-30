import 'dart:math' as math;

import 'package:flutter/material.dart';

/// App Logo rendered inside a subtle frosted squircle container.
class AppLogoMark extends StatelessWidget {
  const AppLogoMark({super.key, this.size = 36});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A),
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(
          color: const Color(0xFF3B82F6).withValues(alpha: 0.45),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF7C3AED).withValues(alpha: 0.25),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Image.asset(
        'assets/branding/logo.png',
        fit: BoxFit.contain,
        cacheWidth: (size * 3).round(),
        filterQuality: FilterQuality.medium,
        errorBuilder: (_, __, ___) => Icon(
          Icons.auto_awesome_rounded,
          size: size * 0.56,
          color: const Color(0xFF38BDF8),
        ),
      ),
    );
  }
}

/// Crisp custom vector icons for official ByteAhmed developer channels.
class BrandSocialIcon extends StatelessWidget {
  const BrandSocialIcon.facebook({super.key, this.size = 20, this.color = Colors.white})
      : _kind = _SocialKind.facebook;
  const BrandSocialIcon.whatsapp({super.key, this.size = 20, this.color = Colors.white})
      : _kind = _SocialKind.whatsapp;
  const BrandSocialIcon.telegram({super.key, this.size = 20, this.color = Colors.white})
      : _kind = _SocialKind.telegram;
  const BrandSocialIcon.website({super.key, this.size = 20, this.color = Colors.white})
      : _kind = _SocialKind.website;
  const BrandSocialIcon.youtube({super.key, this.size = 20, this.color = Colors.white})
      : _kind = _SocialKind.youtube;

  final double size;
  final Color color;
  final _SocialKind _kind;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SocialPainter(kind: _kind, color: color),
    );
  }
}

enum _SocialKind { facebook, whatsapp, telegram, website, youtube }

class _SocialPainter extends CustomPainter {
  const _SocialPainter({required this.kind, required this.color});

  final _SocialKind kind;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 32.0;
    final sy = size.height / 32.0;
    canvas.save();
    canvas.scale(sx, sy);

    switch (kind) {
      case _SocialKind.website:
        final paint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        canvas.drawOval(const Rect.fromLTWH(4, 4, 24, 24), paint);
        canvas.drawOval(const Rect.fromLTWH(10, 4, 12, 24), paint..strokeWidth = 1.8);
        canvas.drawLine(const Offset(5, 12), const Offset(27, 12), paint);
        canvas.drawLine(const Offset(5, 20), const Offset(27, 20), paint);
        break;

      case _SocialKind.facebook:
        final ring = Paint()..color = color.withValues(alpha: 0.22);
        canvas.drawCircle(const Offset(16, 16), 14, ring);
        final path = Path()
          ..moveTo(18.2, 26.5)
          ..lineTo(18.2, 17.5)
          ..lineTo(21.3, 17.5)
          ..lineTo(21.8, 13.8)
          ..lineTo(18.2, 13.8)
          ..lineTo(18.2, 11.5)
          ..cubicTo(18.2, 10.3, 18.6, 9.5, 20.3, 9.5)
          ..lineTo(22.0, 9.5)
          ..lineTo(22.0, 6.2)
          ..cubicTo(21.2, 6.1, 20.1, 6.0, 19.0, 6.0)
          ..cubicTo(15.8, 6.0, 14.0, 7.8, 14.0, 11.1)
          ..lineTo(14.0, 13.8)
          ..lineTo(11.0, 13.8)
          ..lineTo(11.0, 17.5)
          ..lineTo(14.0, 17.5)
          ..lineTo(14.0, 26.5)
          ..close();
        canvas.drawPath(path, Paint()..color = color);
        break;

      case _SocialKind.whatsapp:
        final stroke = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.3
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
        final bubble = Path()
          ..arcTo(
            const Rect.fromLTWH(4.5, 4.0, 23.0, 23.0),
            148 * math.pi / 180,
            302 * math.pi / 180,
            false,
          )
          ..lineTo(4.5, 27.5)
          ..close();
        canvas.drawPath(bubble, stroke);

        final phone = Path()
          ..moveTo(12.2, 10.2)
          ..cubicTo(11.5, 10.2, 10.5, 11.2, 10.5, 12.6)
          ..cubicTo(10.5, 15.5, 13.3, 19.2, 17.5, 20.8)
          ..cubicTo(19.2, 21.4, 20.8, 20.9, 21.4, 19.6)
          ..lineTo(21.7, 18.7)
          ..cubicTo(21.9, 18.2, 21.6, 17.8, 21.1, 17.5)
          ..lineTo(19.0, 16.5)
          ..cubicTo(18.5, 16.3, 18.1, 16.4, 17.8, 16.9)
          ..lineTo(17.0, 17.9)
          ..cubicTo(15.4, 17.1, 14.1, 15.8, 13.4, 14.2)
          ..lineTo(14.2, 13.3)
          ..cubicTo(14.6, 12.9, 14.6, 12.5, 14.4, 12.0)
          ..lineTo(13.5, 10.6)
          ..cubicTo(13.2, 10.2, 12.7, 10.2, 12.2, 10.2)
          ..close();
        canvas.drawPath(phone, Paint()..color = color);
        break;

      case _SocialKind.telegram:
        final plane = Path()
          ..moveTo(27.5, 6.2)
          ..lineTo(4.2, 15.2)
          ..cubicTo(3.5, 15.5, 3.5, 16.3, 4.3, 16.6)
          ..lineTo(10.4, 18.6)
          ..lineTo(12.8, 25.2)
          ..cubicTo(13.0, 25.8, 13.7, 25.9, 14.2, 25.4)
          ..lineTo(17.6, 22.0)
          ..lineTo(23.2, 26.1)
          ..cubicTo(24.0, 26.6, 24.8, 26.2, 25.0, 25.2)
          ..lineTo(28.4, 7.2)
          ..cubicTo(28.6, 6.3, 28.1, 5.9, 27.5, 6.2)
          ..close();
        canvas.drawPath(plane, Paint()..color = color);
        break;

      case _SocialKind.youtube:
        final boxPaint = Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round;
        final rect = RRect.fromRectAndRadius(
          const Rect.fromLTWH(3.2, 7.2, 25.6, 17.6),
          const Radius.circular(5.2),
        );
        canvas.drawRRect(rect, boxPaint);
        final play = Path()
          ..moveTo(13.2, 11.8)
          ..lineTo(20.6, 16.0)
          ..lineTo(13.2, 20.2)
          ..close();
        canvas.drawPath(play, Paint()..color = color);
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SocialPainter oldDelegate) =>
      oldDelegate.kind != kind || oldDelegate.color != color;
}
