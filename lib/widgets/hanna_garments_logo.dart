import 'package:flutter/material.dart';

/// Hanna Software Series — Garments ka HD logo (app icon jaisa, series ka andaaz): ivory background,
/// patli gold ring, gold "H" ke do sutoon, beech mein maroon waistcoat.
/// Asal design: app_icon/hanna_garments_icon.svg (512 x 512) — yahan usi naap se CustomPaint.
class HannaGarmentsLogo extends StatelessWidget {
  const HannaGarmentsLogo({super.key, this.size = 64, this.glow = false});

  final double size;

  /// Tan-gold chamak (hero / license / about par).
  final bool glow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.22),
        boxShadow: [
          if (glow) BoxShadow(color: const Color(0xFFE8B06A).withValues(alpha: 0.35), blurRadius: size * 0.4),
          BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: size * 0.12, offset: Offset(0, size * 0.04)),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.22),
        child: CustomPaint(size: Size.square(size), painter: const _LogoPainter()),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter();

  static const _trim = Color(0xFFF3D58C); // button, patti, jeb

  Paint _vgrad(Rect r, List<Color> colors, [List<double>? stops]) => Paint()
    ..isAntiAlias = true
    ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors, stops: stops)
        .createShader(r);

  /// SVG ke saye jaisa (neeche 5, blur 6).
  void _shadow(Canvas canvas, RRect r) {
    canvas.drawRRect(
      r.shift(const Offset(0, 5)),
      Paint()
        ..isAntiAlias = true
        ..color = Colors.black.withValues(alpha: 0.5)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 512, size.height / 512);
    const full = Rect.fromLTWH(0, 0, 512, 512);

    // Background: ivory radial (Hanna series: har app ka apna rang)
    canvas.drawRect(
      full,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(0, -0.24),
          radius: 0.75,
          colors: [Color(0xFFFFFDF7), Color(0xFFF3E6CC), Color(0xFFD9BF92)],
          stops: [0, 0.6, 1],
        ).createShader(full),
    );

    // Patli gold ring
    canvas.drawCircle(
      const Offset(256, 256),
      222,
      Paint()
        ..isAntiAlias = true
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFD9A94A), Color(0xFFB98632), Color(0xFF94651F), Color(0xFFCF9F45)],
          stops: [0, 0.45, 0.75, 1],
        ).createShader(const Rect.fromLTWH(34, 34, 444, 444)),
    );

    // Gold "H" sutoon
    final left = RRect.fromRectAndRadius(const Rect.fromLTWH(136, 124, 60, 264), const Radius.circular(30));
    final right = RRect.fromRectAndRadius(const Rect.fromLTWH(316, 124, 60, 264), const Radius.circular(30));
    const goldV = [Color(0xFFFCEBB3), Color(0xFFDDAE52), Color(0xFFA9772A)];
    _shadow(canvas, left);
    _shadow(canvas, right);
    canvas.drawRRect(left, _vgrad(left.outerRect, goldV, const [0, 0.5, 1]));
    canvas.drawRRect(right, _vgrad(right.outerRect, goldV, const [0, 0.5, 1]));

    // Beech mein hanger par maroon waistcoat (saye ke saath), gold button patti aur jeb
    final vest = vestPath();
    canvas.drawPath(
        vest.shift(const Offset(0, 5)),
        Paint()
          ..isAntiAlias = true
          ..color = Colors.black.withValues(alpha: 0.5)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6));
    canvas.drawPath(hangerPath(), _line(const Color(0xFF6B1E2E), 6));
    canvas.drawPath(vest, Paint()
      ..isAntiAlias = true
      ..color = const Color(0xFF7A1F33));
    canvas.drawLine(const Offset(256, 246), const Offset(256, 326), _line(_trim, 3));
    canvas.drawLine(const Offset(232, 288), const Offset(246, 288), _line(_trim, 4));
    for (final y in const [258.0, 278.0, 298.0]) {
      canvas.drawCircle(Offset(264, y), 3.6, Paint()
        ..isAntiAlias = true
        ..color = _trim);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => false;
}

/// Waistcoat (512 x 512 icon ke naap mein) — logo aur [GarmentMark] dono yahi istemal karte hain.
Path vestPath() => Path()
  ..moveTo(241, 214)
  ..lineTo(256, 246)
  ..lineTo(271, 214)
  ..lineTo(291, 222)
  ..lineTo(290, 250)
  ..lineTo(285, 263)
  ..lineTo(287, 316)
  ..lineTo(256, 328)
  ..lineTo(225, 316)
  ..lineTo(227, 263)
  ..lineTo(222, 250)
  ..lineTo(221, 222)
  ..close();

Path hangerPath() => Path()
  ..moveTo(256, 214)
  ..lineTo(256, 206)
  ..cubicTo(268, 203, 268, 188, 256, 188)
  ..cubicTo(249, 188, 246, 193, 246, 198);

Paint _line(Color c, double w) => Paint()
  ..isAntiAlias = true
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round;

/// Chhoti ek-rang waistcoat (cards, watermark).
class GarmentMark extends StatelessWidget {
  const GarmentMark({super.key, this.size = 24, this.color = const Color(0xFF7A1F33)});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size(size, size), painter: _GarmentMarkPainter(color));
}

class _GarmentMarkPainter extends CustomPainter {
  const _GarmentMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // Nishaan ka dabba: hanger samet x 186..326, y 187..329 (142 x 142).
    final k = size.width / 142;
    canvas.save();
    canvas.translate(0, (size.height - 142 * k) / 2);
    canvas.scale(k);
    canvas.translate(-185, -187);
    final paint = Paint()
      ..isAntiAlias = true
      ..color = color;
    canvas.drawPath(vestPath(), paint);
    canvas.drawPath(hangerPath(), _line(color, 7));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _GarmentMarkPainter old) => old.color != color;
}
