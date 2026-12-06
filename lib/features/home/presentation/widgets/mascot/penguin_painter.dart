import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:opennutritracker/features/home/presentation/widgets/mascot/mascot_look.dart';

/// Colours the penguin is drawn with, so it fits light and dark themes.
class PenguinColors {
  final Color body;
  final Color belly;
  final Color beak;
  final Color eye;
  final Color cheek;
  final Color shadow;
  final Color snow;
  final Color accentText;

  const PenguinColors({
    required this.body,
    required this.belly,
    required this.beak,
    required this.eye,
    required this.cheek,
    required this.shadow,
    required this.snow,
    required this.accentText,
  });

  factory PenguinColors.of(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return PenguinColors(
      body: isDark ? const Color(0xFF3E5368) : const Color(0xFF263646),
      belly: const Color(0xFFFFFFFF),
      beak: const Color(0xFFFFA726),
      eye: const Color(0xFF1B1B1F),
      cheek: const Color(0xFFFF8A80),
      shadow: isDark ? const Color(0x55000000) : const Color(0x22000000),
      snow: isDark ? const Color(0xFFE3F2FD) : const Color(0xFF90CAF9),
      accentText: isDark ? const Color(0xFFE0E0E0) : const Color(0xFF455A64),
    );
  }
}

/// Draws the Home penguin for a [MascotLook] with plain canvas shapes, so
/// no image assets or licences are involved.
///
/// Everything is laid out in a 200 × 200 box and scaled to the canvas. The
/// [animation] runs from 0 to 1 over one loop (see `PenguinMascot`); every
/// motion is a function of that value, so the drawing repeats seamlessly.
class PenguinPainter extends CustomPainter {
  final MascotLook look;
  final Animation<double> animation;
  final PenguinColors colors;
  final String signText;
  final String growlText;

  /// Font for the sign and the growl, so they match the app's typeface.
  final TextStyle textStyle;

  PenguinPainter({
    required this.look,
    required this.animation,
    required this.colors,
    required this.signText,
    required this.growlText,
    this.textStyle = const TextStyle(),
  }) : super(repaint: animation);

  static const double _box = 200;
  static const Color _scarfRed = Color(0xFFE53935);
  static const Color _scarfStripe = Color(0xFFFFF3E0);
  static const Color _beanieRed = Color(0xFFD32F2F);
  static const Color _beanieBand = Color(0xFFB71C1C);
  static const Color _cardboard = Color(0xFFD7A86E);
  static const Color _cardboardEdge = Color(0xFF9C6B3A);
  static const Color _mug = Color(0xFF4DB6AC);
  static const Color _tea = Color(0xFF8D5524);

  double get _t => animation.value;

  /// One full turn of a sine per loop, times [cycles].
  double _wave([double cycles = 1, double phase = 0]) =>
      math.sin(2 * math.pi * (_t * cycles + phase));

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width, size.height) / _box;
    canvas.save();
    canvas.translate(
      (size.width - _box * scale) / 2,
      (size.height - _box * scale) / 2,
    );
    canvas.scale(scale);

    if (look.shows(MascotEffect.snowfall)) _drawSnow(canvas);
    _drawShadow(canvas);

    canvas.save();
    _applyBodyMotion(canvas);
    _drawFeet(canvas);
    _drawBody(canvas);
    if (look.prop != MascotProp.begSign) _drawFlipper(canvas, left: false);
    _drawFlipper(canvas, left: true);
    _drawFace(canvas);
    if (look.has(MascotAccessory.scarf)) _drawScarf(canvas);
    if (look.has(MascotAccessory.beanie)) _drawBeanie(canvas);
    if (look.prop == MascotProp.teaCup) _drawTeaCup(canvas);
    if (look.prop == MascotProp.begSign) _drawBegSign(canvas);
    if (look.shows(MascotEffect.stomachGrowl)) _drawGrowl(canvas);
    canvas.restore();

    canvas.restore();
  }

  // ---------------------------------------------------------------- motion

  bool get _isGrowling =>
      look.shows(MascotEffect.stomachGrowl) && _t > 0.08 && _t < 0.36;

  void _applyBodyMotion(Canvas canvas) {
    double sway;
    double bob;
    switch (look.mood) {
      case MascotMood.full:
        sway = 0.05 * _wave();
        bob = -3 * _wave(2).abs();
      case MascotMood.stuffed:
        sway = 0.025 * _wave();
        bob = 1.5 * _wave();
      case MascotMood.hungry:
        sway = 0.02 * _wave();
        bob = 1.0 * _wave();
    }
    final shake = _isGrowling ? 2.2 * math.sin(_t * 2 * math.pi * 36) : 0.0;
    // Sway around the feet so the penguin rocks rather than slides.
    canvas.translate(100 + shake, 186 + bob);
    canvas.rotate(sway);
    canvas.translate(-100, -186);
  }

  double get _bodyWidth {
    switch (look.mood) {
      case MascotMood.hungry:
        return 104 - 4 * look.hunger;
      case MascotMood.full:
        return 114;
      case MascotMood.stuffed:
        return 126;
    }
  }

  // ------------------------------------------------------------------ body

  void _drawShadow(Canvas canvas) {
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(100, 190),
        width: _bodyWidth * 0.9,
        height: 10,
      ),
      Paint()..color = colors.shadow,
    );
  }

  void _drawFeet(Canvas canvas) {
    final paint = Paint()..color = colors.beak;
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(84, 185), width: 28, height: 11),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(116, 185), width: 28, height: 11),
      paint,
    );
  }

  void _drawBody(Canvas canvas) {
    final breathe = 1 + 0.012 * _wave(2);
    final width = _bodyWidth * breathe;
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(100, 118),
        width: width,
        height: 136,
      ),
      Paint()..color = colors.body,
    );
    final belly = Paint()..color = colors.belly;
    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(100, 136),
        width: width * 0.7,
        height: 92,
      ),
      belly,
    );
    // Heart-shaped face patch.
    canvas.drawCircle(const Offset(88, 84), 17, belly);
    canvas.drawCircle(const Offset(112, 84), 17, belly);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(100, 98), width: 44, height: 26),
      belly,
    );
  }

  double _flipperAngle({required bool left}) {
    double outward;
    if (look.prop == MascotProp.teaCup && left) {
      // Left flipper curls in to hold the cup.
      return -0.95 - 0.04 * _wave();
    }
    switch (look.mood) {
      case MascotMood.full:
        outward = 0.45 + 0.3 * _wave(2, left ? 0 : 0.25).abs();
      case MascotMood.stuffed:
        outward = 0.55 + 0.04 * _wave();
      case MascotMood.hungry:
        outward = 0.18 + 0.05 * _wave();
    }
    if (look.prop == MascotProp.begSign && left) {
      outward = 0.3 + 0.15 * _wave(2);
    }
    // Positive turns clockwise, which swings a hanging left flipper outward.
    return left ? outward : -outward;
  }

  void _drawFlipper(Canvas canvas, {required bool left}) {
    final half = _bodyWidth / 2;
    final pivot = Offset(left ? 100 - half + 7 : 100 + half - 7, 100);
    canvas.save();
    canvas.translate(pivot.dx, pivot.dy);
    canvas.rotate(_flipperAngle(left: left));
    canvas.drawOval(
      const Rect.fromLTWH(-9, -2, 18, 56),
      Paint()..color = colors.body,
    );
    canvas.restore();
  }

  // ------------------------------------------------------------------ face

  void _drawFace(Canvas canvas) {
    final blinking = _t > 0.9 && _t < 0.94;
    switch (look.mood) {
      case MascotMood.full:
        _drawHappyEyes(canvas);
        _drawCheeks(canvas, 0.6);
        _drawBeak(canvas, open: false);
      case MascotMood.stuffed:
        _drawFlatEyes(canvas);
        _drawCheeks(canvas, 0.75);
        _drawBeak(canvas, open: false);
      case MascotMood.hungry:
        if (blinking && !_isGrowling) {
          _drawFlatEyes(canvas);
        } else {
          _drawOpenEyes(canvas);
        }
        _drawBrows(canvas);
        final begging = look.prop == MascotProp.begSign;
        _drawBeak(canvas, open: begging || _isGrowling || look.hunger > 0.7);
    }
  }

  void _drawOpenEyes(Canvas canvas) {
    final eye = Paint()..color = colors.eye;
    final shine = Paint()..color = Colors.white;
    final lookUp = look.prop == MascotProp.begSign ? -2.0 : 0.0;
    for (final x in const [89.0, 111.0]) {
      final center = Offset(x, 83 + lookUp);
      canvas.drawCircle(center, 7, eye);
      canvas.drawCircle(center + const Offset(2.2, -2.4), 2.4, shine);
      // Droopy lid: the hungrier, the lower it hangs.
      final lid = lookUp < 0 ? 2.0 : 2 + 4 * look.hunger;
      canvas.drawRect(
        Rect.fromLTWH(x - 9, 83 + lookUp - 9, 18, lid),
        Paint()..color = colors.belly,
      );
    }
  }

  void _drawHappyEyes(Canvas canvas) {
    final stroke = Paint()
      ..color = colors.eye
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    for (final x in const [89.0, 111.0]) {
      canvas.drawArc(
        Rect.fromCenter(center: Offset(x, 86), width: 14, height: 12),
        math.pi,
        math.pi,
        false,
        stroke,
      );
    }
  }

  void _drawFlatEyes(Canvas canvas) {
    final stroke = Paint()
      ..color = colors.eye
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(83, 84), const Offset(95, 84), stroke);
    canvas.drawLine(const Offset(105, 84), const Offset(117, 84), stroke);
  }

  void _drawBrows(Canvas canvas) {
    if (look.hunger < 0.3) return;
    final stroke = Paint()
      ..color = colors.body
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    // Inner ends raised: a worried, pleading look.
    canvas.drawLine(const Offset(82, 72), const Offset(94, 68), stroke);
    canvas.drawLine(const Offset(106, 68), const Offset(118, 72), stroke);
  }

  void _drawCheeks(Canvas canvas, double opacity) {
    final paint = Paint()..color = colors.cheek.withValues(alpha: opacity);
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(80, 96), width: 12, height: 7),
      paint,
    );
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(120, 96), width: 12, height: 7),
      paint,
    );
  }

  void _drawBeak(Canvas canvas, {required bool open}) {
    final paint = Paint()..color = colors.beak;
    if (!open) {
      canvas.drawPath(
        Path()
          ..moveTo(91, 93)
          ..quadraticBezierTo(100, 89, 109, 93)
          ..lineTo(100, 101)
          ..close(),
        paint,
      );
      return;
    }
    final gape = _isGrowling ? 3 + 1.5 * _wave(10).abs() : 3.0;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(100, 97 + gape / 2),
        width: 12,
        height: 4 + gape,
      ),
      Paint()..color = const Color(0xFF6D2E2E),
    );
    canvas.drawPath(
      Path()
        ..moveTo(91, 92)
        ..quadraticBezierTo(100, 88, 109, 92)
        ..lineTo(100, 98)
        ..close(),
      paint,
    );
    canvas.drawPath(
      Path()
        ..moveTo(94, 98 + gape)
        ..lineTo(106, 98 + gape)
        ..lineTo(100, 103 + gape)
        ..close(),
      paint,
    );
  }

  // ----------------------------------------------------------- accessories

  void _drawScarf(Canvas canvas) {
    final width = _bodyWidth - 4;
    final band = RRect.fromRectAndRadius(
      Rect.fromCenter(center: const Offset(100, 110), width: width, height: 13),
      const Radius.circular(6.5),
    );
    canvas.drawRRect(band, Paint()..color = _scarfRed);
    canvas.save();
    canvas.clipRRect(band);
    final stripe = Paint()..color = _scarfStripe;
    for (double x = 100 - width / 2 + 6; x < 100 + width / 2; x += 14) {
      canvas.drawRect(Rect.fromLTWH(x, 103, 4, 14), stripe);
    }
    canvas.restore();

    // The loose end hangs over the chest and swings a little.
    canvas.save();
    canvas.translate(124, 112);
    canvas.rotate(-0.12 + 0.08 * _wave());
    final tail = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-6, 0, 13, 34),
      const Radius.circular(4),
    );
    canvas.drawRRect(tail, Paint()..color = _scarfRed);
    canvas.drawRect(const Rect.fromLTWH(-6, 10, 13, 4), stripe);
    canvas.drawRect(const Rect.fromLTWH(-6, 22, 13, 4), stripe);
    final fringe = Paint()
      ..color = _scarfRed
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (double x = -4; x <= 5; x += 3) {
      canvas.drawLine(Offset(x, 34), Offset(x, 39), fringe);
    }
    canvas.restore();
  }

  void _drawBeanie(Canvas canvas) {
    final dome = Rect.fromCenter(
      center: const Offset(100, 66),
      width: 70,
      height: 58,
    );
    canvas.drawArc(dome, math.pi, math.pi, true, Paint()..color = _beanieRed);
    // Knit ribs.
    final rib = Paint()
      ..color = _beanieBand.withValues(alpha: 0.45)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (final dx in const [-18.0, -6.0, 6.0, 18.0]) {
      canvas.drawLine(Offset(100 + dx, 62), Offset(100 + dx * 0.6, 42), rib);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(63, 59, 74, 13),
        const Radius.circular(6),
      ),
      Paint()..color = _beanieBand,
    );
    final pompom = Offset(100 + 1.5 * _wave(), 36 + 1.5 * _wave(2).abs());
    canvas.drawCircle(pompom, 8.5, Paint()..color = _scarfStripe);
  }

  // ----------------------------------------------------------------- props

  void _drawTeaCup(Canvas canvas) {
    // A slow sip: the cup rises towards the beak for part of the loop.
    final sip = _t > 0.55 && _t < 0.8
        ? math.sin((_t - 0.55) / 0.25 * math.pi)
        : 0.0;
    final origin = Offset(76 + 8 * sip, 130 - 16 * sip);

    canvas.save();
    canvas.translate(origin.dx, origin.dy);
    final handle = Paint()
      ..color = _mug
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;
    canvas.drawArc(
      const Rect.fromLTWH(16, 4, 12, 12),
      -math.pi / 2,
      math.pi,
      false,
      handle,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        const Rect.fromLTWH(-2, 0, 22, 22),
        bottomLeft: const Radius.circular(8),
        bottomRight: const Radius.circular(8),
        topLeft: const Radius.circular(2),
        topRight: const Radius.circular(2),
      ),
      Paint()..color = _mug,
    );
    canvas.drawOval(const Rect.fromLTWH(0, -2, 18, 5), Paint()..color = _tea);
    // The flipper tip wrapped round the cup.
    canvas.drawOval(
      const Rect.fromLTWH(-8, 5, 13, 17),
      Paint()..color = colors.body,
    );
    // Tea-bag tag.
    final string = Paint()
      ..color = colors.accentText
      ..strokeWidth = 1;
    canvas.drawLine(const Offset(14, 0), const Offset(19, 9), string);
    canvas.drawRect(
      const Rect.fromLTWH(17, 9, 5, 6),
      Paint()..color = const Color(0xFFFFF59D),
    );

    // Steam curls rising and fading.
    for (var i = 0; i < 3; i++) {
      final phase = (_t * 2 + i / 3) % 1;
      final steam = Paint()
        ..color = colors.accentText.withValues(alpha: 0.5 * (1 - phase))
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round;
      final x = 3.0 + i * 6;
      final y = -5 - phase * 18;
      canvas.drawPath(
        Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + 3, y - 4, x, y - 8)
          ..quadraticBezierTo(x - 3, y - 12, x, y - 16),
        steam,
      );
    }
    canvas.restore();
  }

  void _drawBegSign(Canvas canvas) {
    final half = _bodyWidth / 2;
    final shoulder = Offset(100 + half - 7, 100);
    // The right flipper points up and holds a stick with the sign.
    final angle = -2.55 + 0.06 * _wave(2);
    canvas.save();
    canvas.translate(shoulder.dx, shoulder.dy);
    canvas.rotate(angle);
    canvas.drawOval(
      const Rect.fromLTWH(-9, -2, 18, 52),
      Paint()..color = colors.body,
    );
    canvas.restore();

    // Flipper tip: 46 units down the rotated flipper.
    final tip = shoulder + Offset(-46 * math.sin(angle), 46 * math.cos(angle));
    canvas.save();
    canvas.translate(tip.dx, tip.dy);
    canvas.rotate(0.07 * _wave(2));
    canvas.drawLine(
      Offset.zero,
      const Offset(-10, -18),
      Paint()
        ..color = _cardboardEdge
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    final sign = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-62, -46, 78, 30),
      const Radius.circular(4),
    );
    canvas.drawRRect(sign, Paint()..color = _cardboard);
    canvas.drawRRect(
      sign,
      Paint()
        ..color = _cardboardEdge
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    final text = TextPainter(
      text: TextSpan(
        text: signText,
        style: textStyle.copyWith(
          color: const Color(0xFF4E342E),
          fontSize: 13,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: 72);
    text.paint(canvas, Offset(-23 - text.width / 2, -31 - text.height / 2));
    canvas.restore();
  }

  // --------------------------------------------------------------- effects

  void _drawGrowl(Canvas canvas) {
    if (!_isGrowling) return;
    final strength = math.sin((_t - 0.08) / 0.28 * math.pi);
    final paint = Paint()
      ..color = colors.accentText.withValues(alpha: 0.8 * strength)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    final half = _bodyWidth / 2;
    for (var i = 0; i < 3; i++) {
      final r = 8.0 + i * 6;
      canvas.drawArc(
        Rect.fromCircle(center: Offset(100 - half + 10, 145), radius: r),
        math.pi * 0.7,
        math.pi * 0.6,
        false,
        paint,
      );
      canvas.drawArc(
        Rect.fromCircle(center: Offset(100 + half - 10, 145), radius: r),
        -math.pi * 0.3,
        math.pi * 0.6,
        false,
        paint,
      );
    }
    final text = TextPainter(
      text: TextSpan(
        text: growlText,
        style: textStyle.copyWith(
          color: colors.accentText.withValues(alpha: strength),
          fontSize: 12,
          fontWeight: FontWeight.w800,
          fontStyle: FontStyle.italic,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    text.paint(canvas, Offset(14, 160 - 6 * strength));
  }

  void _drawSnow(Canvas canvas) {
    final paint = Paint()..color = colors.snow;
    for (var i = 0; i < 16; i++) {
      final speed = 0.6 + (i * 7 % 5) / 5;
      final fall = (_t * speed + i * 0.137) % 1;
      final x = (i * 53 % 200) + 5 * math.sin(2 * math.pi * (fall + i / 7));
      final y = fall * 210 - 8;
      canvas.drawCircle(Offset(x, y), 1.6 + (i % 3) * 0.7, paint);
    }
  }

  @override
  bool shouldRepaint(PenguinPainter oldDelegate) =>
      oldDelegate.look != look ||
      oldDelegate.colors != colors ||
      oldDelegate.signText != signText ||
      oldDelegate.growlText != growlText ||
      oldDelegate.textStyle != textStyle ||
      oldDelegate.animation != animation;
}
