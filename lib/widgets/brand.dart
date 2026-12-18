import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// The Amanah mark: official logo symbol inside a rounded badge.
class LogoMark extends StatelessWidget {
  const LogoMark({
    super.key,
    this.size = 36,
    this.colors = const [Color(0xFFFFB44A), AppColors.brand],
    this.radius,
  });

  final double size;
  final List<Color> colors;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius ?? size * 0.3),
        border: Border.all(
          color: const Color(0xFFF1E4D4),
          width: size * 0.03,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.brand.withValues(alpha: 0.28),
            blurRadius: size * 0.3,
            offset: Offset(0, size * 0.12),
          ),
        ],
      ),
      child: Image.asset(
        'assets/images/logo_amanah_mark.png',
        fit: BoxFit.contain,
      ),
    );
  }
}

/// "MY AMANAH" lockup: the MY badge followed by the AMANAH word.
class Wordmark extends StatelessWidget {
  const Wordmark({
    super.key,
    this.size = 21,
    this.light = false,
    this.showMark = true,
    this.markSize,
  });

  final double size;
  final bool light;
  final bool showMark;
  final double? markSize;

  @override
  Widget build(BuildContext context) {
    final ink = light ? Colors.white : AppColors.ink;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showMark) ...[
          LogoMark(size: markSize ?? size * 1.5),
          SizedBox(width: size * 0.38),
        ],
        Text(
          'AMANAH',
          style: TextStyle(
            fontFamily: T.font,
            fontSize: size,
            height: 1,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.4,
            color: ink,
          ),
        ),
      ],
    );
  }
}

/// Oversized faint Amanah logo used as a background motif.
class LogoWatermark extends StatelessWidget {
  const LogoWatermark({super.key, this.color, this.opacity = 0.08});

  final Color? color;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    Widget image = Image.asset(
      'assets/images/logo_amanah_src.png',
      fit: BoxFit.contain,
    );
    if (color != null) {
      image = ColorFiltered(
        colorFilter: ColorFilter.mode(color!, BlendMode.srcIn),
        child: image,
      );
    }
    return Opacity(opacity: opacity, child: image);
  }
}

/// Minimal four-colour Google G, drawn so no image asset is needed.
class GoogleGlyph extends StatelessWidget {
  const GoogleGlyph({super.key, this.size = 18});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _GooglePainter()),
    );
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final stroke = w * 0.2;
    final center = Offset(w / 2, w / 2);
    final radius = (w - stroke) / 2;

    void arc(double startDeg, double sweepDeg, Color color) {
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt
        ..color = color;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startDeg * math.pi / 180,
        sweepDeg * math.pi / 180,
        false,
        paint,
      );
    }

    arc(202, 110, const Color(0xFFEA4335)); // red, top
    arc(132, 70, const Color(0xFFFBBC05)); // yellow, left
    arc(42, 90, const Color(0xFF34A853)); // green, bottom
    arc(-18, 60, const Color(0xFF4285F4)); // blue, right
    // Blue crossbar into the centre.
    final bar = Paint()..color = const Color(0xFF4285F4);
    canvas.drawRect(Rect.fromLTWH(w * 0.48, w * 0.42, w * 0.42, stroke), bar);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
