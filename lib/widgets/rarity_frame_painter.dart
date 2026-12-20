// Rarity frames for the achievement medallions: five geometries and accent
// colors, drawn procedurally so the same base art works for every tier.
//
// The approved frame family for each rarity (2026-12-20) is:
//   common    -> heraldic
//   uncommon  -> radiant
//   rare      -> crystal
//   epic      -> arcane
//   legendary -> radiant (with the full legendary ornamentation)
//
// Effects (rotating arcs, aura, shine sweep, orbit stars, particles and gem
// pulses) share one lightweight clock driven by a single Ticker.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:jellybris/models/achievement.dart';

Color rarityColor(AchievementRarity rarity) {
  switch (rarity) {
    case AchievementRarity.common:
      return const Color(0xFF9FA8B2);
    case AchievementRarity.uncommon:
      return const Color(0xFF4CAF7A);
    case AchievementRarity.rare:
      return const Color(0xFF4A90E2);
    case AchievementRarity.epic:
      return const Color(0xFF9C6ADE);
    case AchievementRarity.legendary:
      return const Color(0xFFFFB300);
  }
}

Color rarityDarkColor(AchievementRarity rarity) {
  switch (rarity) {
    case AchievementRarity.common:
      return const Color(0xFF5C6670);
    case AchievementRarity.uncommon:
      return const Color(0xFF1E6B47);
    case AchievementRarity.rare:
      return const Color(0xFF1E4E8C);
    case AchievementRarity.epic:
      return const Color(0xFF5A2D8C);
    case AchievementRarity.legendary:
      return const Color(0xFF8A5A00);
  }
}

/// Shared animation clock for every animated achievement badge. It throttles
/// notifications to ~30 fps and stops its ticker when there are no listeners.
class AchievementFrameClock extends ChangeNotifier {
  AchievementFrameClock._();

  static final AchievementFrameClock instance = AchievementFrameClock._();

  Ticker? _ticker;
  Duration _elapsed = Duration.zero;
  Duration _lastNotification = Duration.zero;

  double get seconds => _elapsed.inMicroseconds / 1000000.0;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _ensureTicker();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _stopTicker();
  }

  void _ensureTicker() {
    if (_ticker != null) return;
    _elapsed = Duration.zero;
    _lastNotification = Duration.zero;
    _ticker = Ticker((elapsed) {
      _elapsed = elapsed;
      if ((elapsed - _lastNotification).inMilliseconds >= 33) {
        _lastNotification = elapsed;
        notifyListeners();
      }
    })..start();
  }

  void _stopTicker() {
    _ticker?.dispose();
    _ticker = null;
  }
}

enum _FrameStyle { heraldic, radiant, crystal, arcane }

_FrameStyle _styleFor(AchievementRarity rarity) {
  switch (rarity) {
    case AchievementRarity.common:
      return _FrameStyle.heraldic;
    case AchievementRarity.uncommon:
      return _FrameStyle.radiant;
    case AchievementRarity.rare:
      return _FrameStyle.crystal;
    case AchievementRarity.epic:
      return _FrameStyle.arcane;
    case AchievementRarity.legendary:
      return _FrameStyle.radiant;
  }
}

Path rarityShapePath(Rect rect, AchievementRarity rarity) {
  final center = rect.center;
  final radius = math.min(rect.width, rect.height) / 2;
  switch (rarity) {
    case AchievementRarity.common:
    case AchievementRarity.legendary:
      return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
    case AchievementRarity.uncommon:
      final path = Path();
      final r = radius;
      const sides = 8;
      for (var i = 0; i < sides; i++) {
        final angle = -math.pi / 2 + i * (2 * math.pi / sides) + math.pi / 8;
        final point = Offset(
          center.dx + r * math.cos(angle),
          center.dy + r * math.sin(angle),
        );
        if (i == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      return path;
    case AchievementRarity.rare:
      final path = Path();
      final r = radius;
      final k = r * 0.4142;
      final points = <Offset>[
        Offset(center.dx - k, center.dy - r),
        Offset(center.dx + k, center.dy - r),
        Offset(center.dx + r, center.dy - k),
        Offset(center.dx + r, center.dy + k),
        Offset(center.dx + k, center.dy + r),
        Offset(center.dx - k, center.dy + r),
        Offset(center.dx - r, center.dy + k),
        Offset(center.dx - r, center.dy - k),
      ];
      path.moveTo(points.first.dx, points.first.dy);
      for (final p in points.skip(1)) {
        path.lineTo(p.dx, p.dy);
      }
      path.close();
      return path;
    case AchievementRarity.epic:
      final path = Path();
      final r = radius;
      path
        ..moveTo(center.dx, center.dy - r)
        ..lineTo(center.dx + r * 0.88, center.dy - r * 0.62)
        ..lineTo(center.dx + r * 0.78, center.dy + r * 0.35)
        ..lineTo(center.dx, center.dy + r)
        ..lineTo(center.dx - r * 0.78, center.dy + r * 0.35)
        ..lineTo(center.dx - r * 0.88, center.dy - r * 0.62)
        ..close();
      return path;
  }
}

Path _scalePath(Path path, Offset center, double scale) {
  final m = Float64List(16);
  m[0] = scale;
  m[5] = scale;
  m[10] = 1;
  m[15] = 1;
  m[12] = center.dx * (1 - scale);
  m[13] = center.dy * (1 - scale);
  return path.transform(m);
}

class RarityShapeClipper extends CustomClipper<Path> {
  final AchievementRarity rarity;

  const RarityShapeClipper(this.rarity);

  @override
  Path getClip(Size size) => rarityShapePath(Offset.zero & size, rarity);

  @override
  bool shouldReclip(covariant RarityShapeClipper oldClipper) =>
      oldClipper.rarity != rarity;
}

class RarityFramePainter extends CustomPainter {
  final AchievementRarity rarity;
  final bool locked;
  final double time;
  final bool animate;

  RarityFramePainter({
    required this.rarity,
    required this.locked,
    this.time = 0,
    this.animate = true,
  });

  bool get _legendary => rarity == AchievementRarity.legendary;
  bool get _epic => rarity == AchievementRarity.epic;
  bool get _rare => rarity == AchievementRarity.rare;
  bool get _uncommon => rarity == AchievementRarity.uncommon;

  Size _canvasSize = Size.zero;

  @override
  void paint(Canvas canvas, Size size) {
    _canvasSize = size;
    final rect = Offset.zero & size;
    final center = rect.center;
    final radius = math.min(size.width, size.height) / 2;
    final wood = size.width / 100.0;
    final path = rarityShapePath(rect.deflate(size.width * 0.045), rarity);

    if (locked) {
      _drawDashedPath(
        canvas,
        path,
        Paint()
          ..color = const Color(0xFF8A8F96).withValues(alpha: 0.85)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.8 * wood
          ..strokeCap = StrokeCap.round,
        dash: 3.4 * wood,
        gap: 3.0 * wood,
      );
      final inner = _scalePath(path, center, 0.8);
      _drawDashedPath(
        canvas,
        inner,
        Paint()
          ..color = const Color(0xFF8A8F96).withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.15 * wood,
        dash: 2.0 * wood,
        gap: 3.0 * wood,
      );
      return;
    }

    final t = animate ? time : 0.0;
    final style = _styleFor(rarity);
    final color = rarityColor(rarity);
    final dark = rarityDarkColor(rarity);
    final light = Color.lerp(color, Colors.white, 0.58)!;
    final strong = _epic || _legendary;

    // Shared soft aura behind the ring.
    final auraPeriod = strong ? 2.4 : 3.2;
    final auraPulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi / auraPeriod);
    final auraAlpha = (_uncommon || _rare ? 0.24 : 0.34) +
        auraPulse * (_uncommon || _rare ? 0.12 : 0.18);
    canvas.drawPath(
      _scalePath(path, center, 1.02),
      Paint()
        ..color = color.withValues(alpha: auraAlpha.clamp(0.0, 0.7))
        ..style = PaintingStyle.stroke
        ..strokeWidth = (strong ? 13.0 : 10.5) * wood
        ..maskFilter = MaskFilter.blur(
          BlurStyle.normal,
          (strong ? 6.2 : 5.0) * wood,
        ),
    );

    switch (style) {
      case _FrameStyle.heraldic:
        _paintHeraldic(canvas, size, path, center, radius, wood, t, color, dark, light, strong);
      case _FrameStyle.radiant:
        _paintRadiant(canvas, size, path, center, radius, wood, t, color, dark, light);
      case _FrameStyle.crystal:
        _paintCrystal(canvas, size, path, center, radius, wood, t, color, dark, light);
      case _FrameStyle.arcane:
        _paintArcane(canvas, size, path, center, radius, wood, t, color, dark, light);
    }

    // Shine sweep over the artwork (all approved styles include it).
    _paintShine(canvas, size, path, center, wood, t, rarity);

    // Orbit sparkles.
    if (style == _FrameStyle.radiant ||
        style == _FrameStyle.crystal ||
        style == _FrameStyle.arcane) {
      final count = style == _FrameStyle.radiant
          ? (_legendary ? 4 : (_epic ? 3 : (_rare ? 2 : 1)))
          : style == _FrameStyle.arcane
              ? (_legendary ? 4 : (_epic ? 3 : (_rare ? 2 : 1)))
              : (_legendary ? 3 : (_epic ? 2 : 1));
      if (_uncommon && style == _FrameStyle.radiant) {
        _drawOrbit(canvas, center, radius, 1, t, 7.0, light, 1);
      } else {
        _drawOrbit(
          canvas,
          center,
          radius,
          count,
          t,
          style == _FrameStyle.arcane ? 11.0 : 7.0,
          light,
          style == _FrameStyle.arcane ? -1 : 1,
        );
      }
    }

    // Floating particles for epic/legendary.
    if (_epic || _legendary) {
      _drawParticles(canvas, size, t, rarity, color, light);
    }
  }

  // ---------------------------------------------------------------------------
  // Heraldic (common): thick ring, inner ring, ribbon, gems and side circles.
  // ---------------------------------------------------------------------------
  void _paintHeraldic(
    Canvas canvas,
    Size size,
    Path path,
    Offset center,
    double radius,
    double wood,
    double t,
    Color color,
    Color dark,
    Color light,
    bool strong,
  ) {
    final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.9);
    canvas.drawPath(
      path,
      Paint()
        ..color = dark.withValues(alpha: 0.46)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0 * wood,
    );
    canvas.drawPath(path, _gradientRingPaint(color, light, dark, 5.25 * wood));
    canvas.drawPath(
      _scalePath(path, center, 0.83),
      Paint()
        ..color = light.withValues(alpha: 0.9)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8 * wood,
    );

    // Ribbon at the bottom.
    final ribbon = Path()
      ..moveTo(center.dx - 31 * wood, center.dy + 30 * wood)
      ..quadraticBezierTo(
        center.dx,
        center.dy + 48 * wood,
        center.dx + 31 * wood,
        center.dy + 30 * wood,
      );
    canvas.drawPath(
      ribbon,
      Paint()
        ..color = dark.withValues(alpha: 0.92)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.0 * wood
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(ribbon, _gradientRingPaint(color, light, dark, 3.2 * wood));
    canvas.drawPath(
      ribbon,
      Paint()
        ..color = light.withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * wood
        ..strokeCap = StrokeCap.round,
    );

    // Gems with a subtle pulse.
    final gemPaint = Paint()
      ..color = light.withValues(alpha: 0.68 + 0.32 * pulse);
    _drawGem(canvas, Offset(center.dx, center.dy - 43.8 * wood), 4.8 * wood, gemPaint);
    _drawGem(canvas, Offset(center.dx + 43 * wood, center.dy), 4.2 * wood, gemPaint);
    _drawGem(canvas, Offset(center.dx - 43 * wood, center.dy), 4.2 * wood, gemPaint);

    final sidePaint = Paint()
      ..color = light.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1 * wood;
    canvas.drawCircle(Offset(center.dx - 34 * wood, center.dy), 3.4 * wood, sidePaint);
    canvas.drawCircle(Offset(center.dx + 34 * wood, center.dy), 3.4 * wood, sidePaint);
  }

  // ---------------------------------------------------------------------------
  // Radiant (uncommon / legendary): thick glowing ring, rotating light arcs,
  // rays for legendary and orbit sparkles.
  // ---------------------------------------------------------------------------
  void _paintRadiant(
    Canvas canvas,
    Size size,
    Path path,
    Offset center,
    double radius,
    double wood,
    double t,
    Color color,
    Color dark,
    Color light,
  ) {
    final rayCount = _legendary ? 16 : (_epic ? 12 : (_rare ? 8 : 0));
    if (rayCount > 0) {
      _drawRays(
        canvas,
        center,
        rayCount,
        47.5 * wood,
        53.8 * wood,
        light,
        width: 1.15 * wood,
        opacity: _legendary ? 0.85 : 0.55,
        rotation: -t * 2 * math.pi / 13.0,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = dark.withValues(alpha: 0.34)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 8.5 * wood,
    );
    canvas.drawPath(path, _gradientRingPaint(color, light, dark, 4.8 * wood));
    canvas.drawPath(
      _scalePath(path, center, 0.82),
      Paint()
        ..color = light.withValues(alpha: 0.88)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.55 * wood,
    );
    _drawRotatingArc(
      canvas,
      path,
      light: Colors.white.withValues(alpha: 0.82),
      strokeWidth: 1.65 * wood,
      fraction: 0.11,
      phase: t / 9.0,
    );
    _drawRotatingArc(
      canvas,
      path,
      light: light.withValues(alpha: 0.55),
      strokeWidth: 1.1 * wood,
      fraction: 0.045,
      phase: -t / 13.0,
    );
    if (rayCount > 0) {
      _drawRays(
        canvas,
        center,
        rayCount,
        53.8 * wood,
        57.2 * wood,
        light,
        width: 1.0 * wood,
        opacity: 0.5,
        rotation: t * 2 * math.pi / 9.0,
      );
    }
    if (_legendary) {
      final flash = 0.75 + 0.25 * math.sin(t * 2 * math.pi / 1.4);
      _drawSparkle(canvas, Offset(center.dx, center.dy - 44 * wood), 6.4 * wood,
          Colors.white.withValues(alpha: flash));
      _drawSparkle(canvas, Offset(center.dx + 33 * wood, center.dy - 26 * wood),
          4.6 * wood, light);
      _drawSparkle(canvas, Offset(center.dx - 33 * wood, center.dy + 26 * wood),
          4.2 * wood, light);
    } else if (_uncommon) {
      final pulse = 0.65 + 0.35 * math.sin(t * 2 * math.pi / 1.9);
      final paint = Paint()..color = light.withValues(alpha: 0.7 + 0.3 * pulse);
      _drawGem(canvas, Offset(center.dx, center.dy - 46.8 * wood), 3.0 * wood, paint);
      _drawGem(canvas, Offset(center.dx, center.dy + 46.8 * wood), 3.0 * wood, paint);
    }
  }

  // ---------------------------------------------------------------------------
  // Crystal (rare): faceted ring, dashed inner ring, rotating arc and sparkles.
  // ---------------------------------------------------------------------------
  void _paintCrystal(
    Canvas canvas,
    Size size,
    Path path,
    Offset center,
    double radius,
    double wood,
    double t,
    Color color,
    Color dark,
    Color light,
  ) {
    canvas.drawPath(
      path,
      Paint()
        ..color = dark.withValues(alpha: 0.3)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.5 * wood,
    );
    canvas.drawPath(path, _gradientRingPaint(color, light, dark, 5.0 * wood));
    canvas.drawPath(
      _scalePath(path, center, 0.87),
      Paint()
        ..color = light.withValues(alpha: 0.95)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.1 * wood,
    );
    _drawDashedPath(
      canvas,
      _scalePath(path, center, 0.78),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.5)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0 * wood,
      dash: 8.0 * wood,
      gap: 5.0 * wood,
    );
    _drawRotatingArc(
      canvas,
      path,
      light: Colors.white.withValues(alpha: 0.78),
      strokeWidth: 1.45 * wood,
      fraction: 0.07,
      phase: t / 9.0,
    );
    _drawRays(
      canvas,
      center,
      6,
      37.5 * wood,
      43.5 * wood,
      light,
      width: 1.0 * wood,
      opacity: 0.36,
    );
    final flash = 0.72 + 0.28 * math.sin(t * 2 * math.pi / 1.7);
    _drawSparkle(canvas, Offset(center.dx + 30 * wood, center.dy - 30 * wood),
        6.8 * wood, light.withValues(alpha: flash));
    _drawSparkle(canvas, Offset(center.dx - 30 * wood, center.dy + 26 * wood),
        3.5 * wood, light);
  }

  // ---------------------------------------------------------------------------
  // Arcane (epic): magic circles, radial ticks, orbiting orbs and gems.
  // ---------------------------------------------------------------------------
  void _paintArcane(
    Canvas canvas,
    Size size,
    Path path,
    Offset center,
    double radius,
    double wood,
    double t,
    Color color,
    Color dark,
    Color light,
  ) {
    canvas.drawPath(
      path,
      Paint()
        ..color = dark.withValues(alpha: 0.32)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6.5 * wood,
    );
    canvas.drawPath(path, _gradientRingPaint(color, light, dark, 3.4 * wood));
    canvas.drawPath(
      _scalePath(path, center, 0.86),
      Paint()
        ..color = light.withValues(alpha: 0.82)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3 * wood,
    );
    _drawRotatingArc(
      canvas,
      path,
      light: light.withValues(alpha: 0.88),
      strokeWidth: 1.55 * wood,
      fraction: 0.1,
      phase: t / 9.0,
    );
    _drawRotatingArc(
      canvas,
      path,
      light: Colors.white.withValues(alpha: 0.52),
      strokeWidth: 1.05 * wood,
      fraction: 0.035,
      phase: -t / 13.0,
    );
    _drawRays(
      canvas,
      center,
      24,
      38.5 * wood,
      44.2 * wood,
      light,
      width: 1.0 * wood,
      opacity: 0.55,
    );

    // Orbiting luminous orbs.
    final orbCount = _legendary ? 5 : 4;
    for (var i = 0; i < orbCount; i++) {
      final a = -math.pi / 2 +
          i * (2 * math.pi / orbCount) +
          t * 2 * math.pi / 5.5;
      final point = Offset(
        center.dx + math.cos(a) * 40.5 * wood,
        center.dy + math.sin(a) * 40.5 * wood,
      );
      canvas.drawCircle(
        point,
        4.2 * wood,
        Paint()
          ..color = color.withValues(alpha: 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3 * wood),
      );
      canvas.drawCircle(point, 2.0 * wood, Paint()..color = light);
    }

    // Pulsing epic gems.
    final pulse = 0.68 + 0.32 * math.sin(t * 2 * math.pi / 1.9);
    final gemPaint = Paint()..color = light.withValues(alpha: pulse);
    _drawGem(canvas, Offset(center.dx, center.dy - 43 * wood), 5.0 * wood, gemPaint);
    _drawGem(canvas, Offset(center.dx + 43 * wood, center.dy), 5.0 * wood, gemPaint);
    _drawGem(canvas, Offset(center.dx, center.dy + 43 * wood), 5.0 * wood, gemPaint);
    _drawGem(canvas, Offset(center.dx - 43 * wood, center.dy), 5.0 * wood, gemPaint);
  }

  // ---------------------------------------------------------------------------
  // Shared drawing helpers
  // ---------------------------------------------------------------------------

  Paint _gradientRingPaint(Color color, Color light, Color dark, double width) {
    return Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeJoin = StrokeJoin.round
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(_canvasSize.width, _canvasSize.height),
        [color, light, dark, color],
        [0.0, 0.32, 0.68, 1.0],
      );
  }

  void _drawRotatingArc(
    Canvas canvas,
    Path path, {
    required Color light,
    required double strokeWidth,
    required double fraction,
    required double phase,
  }) {
    final paint = Paint()
      ..color = light
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      final len = metric.length;
      final seg = len * fraction;
      var start = (phase % 1.0) * len;
      if (start < 0) start += len;
      if (start + seg <= len) {
        canvas.drawPath(metric.extractPath(start, start + seg), paint);
      } else {
        canvas.drawPath(metric.extractPath(start, len), paint);
        canvas.drawPath(metric.extractPath(0, start + seg - len), paint);
      }
    }
  }

  void _drawDashedPath(
    Canvas canvas,
    Path path,
    Paint paint, {
    required double dash,
    required double gap,
  }) {
    for (final metric in path.computeMetrics()) {
      final length = metric.length;
      final d = math.max(1.0, dash);
      final g = math.max(0.8, gap);
      var distance = 0.0;
      while (distance < length) {
        canvas.drawPath(
          metric.extractPath(distance, math.min(distance + d, length)),
          paint,
        );
        distance += d + g;
      }
    }
  }

  void _drawRays(
    Canvas canvas,
    Offset center,
    int count,
    double r1,
    double r2,
    Color color, {
    required double width,
    required double opacity,
    double rotation = 0,
  }) {
    final paint = Paint()
      ..color = color.withValues(alpha: opacity)
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < count; i++) {
      final a = rotation - math.pi / 2 + i * (2 * math.pi / count);
      final p1 = Offset(center.dx + math.cos(a) * r1, center.dy + math.sin(a) * r1);
      final p2 = Offset(center.dx + math.cos(a) * r2, center.dy + math.sin(a) * r2);
      canvas.drawLine(p1, p2, paint);
    }
  }

  void _drawSparkle(Canvas canvas, Offset center, double r, Color color) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..quadraticBezierTo(center.dx + r * 0.18, center.dy - r * 0.18,
          center.dx + r, center.dy)
      ..quadraticBezierTo(center.dx + r * 0.18, center.dy + r * 0.18,
          center.dx, center.dy + r)
      ..quadraticBezierTo(center.dx - r * 0.18, center.dy + r * 0.18,
          center.dx - r, center.dy)
      ..quadraticBezierTo(center.dx - r * 0.18, center.dy - r * 0.18,
          center.dx, center.dy - r)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawGem(Canvas canvas, Offset center, double r, Paint paint) {
    final path = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r * 0.7, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r * 0.7, center.dy)
      ..close();
    canvas.drawPath(path, paint);
  }

  void _drawOrbit(
    Canvas canvas,
    Offset center,
    double radius,
    int count,
    double t,
    double period,
    Color color,
    int direction,
  ) {
    for (var i = 0; i < count; i++) {
      final angle = ((i * 360.0 / count) + 25.0) * math.pi / 180.0 +
          direction * t * 2 * math.pi / period;
      final point = Offset(
        center.dx + math.cos(angle) * radius * 0.56,
        center.dy + math.sin(angle) * radius * 0.56,
      );
      final twinkle = 0.5 + 0.5 * math.sin(t * 2 * math.pi / 1.8 + i * 1.1);
      final r = radius * (0.055 + 0.03 * twinkle);
      _drawSparkle(
        canvas,
        point,
        r,
        Colors.white.withValues(alpha: 0.25 + 0.75 * twinkle),
      );
    }
  }

  void _drawParticles(
    Canvas canvas,
    Size size,
    double t,
    AchievementRarity rarity,
    Color color,
    Color light,
  ) {
    final index = rarity == AchievementRarity.legendary ? 4 : 3;
    final count = index >= 4 ? 8 : 6;
    final random = math.Random(19 + index * 31);
    for (var i = 0; i < count; i++) {
      final left = (12 + random.nextDouble() * 76) / 100.0 * size.width;
      final top = (12 + random.nextDouble() * 76) / 100.0 * size.height;
      final dur = 2.8 + random.nextDouble() * 2.2;
      final delay = random.nextDouble() * 2.4;
      final phase = ((t / dur + delay / dur) % 1.0);
      final opacity = phase < 0.2
          ? phase / 0.2 * 0.9
          : phase > 0.8
              ? (1 - phase) / 0.2 * 0.55
              : 0.65;
      final y = top - phase * size.height * 0.22;
      final x = left + math.sin((phase + i) * math.pi * 2) * size.width * 0.015;
      final r = size.width * 0.018 * (0.75 + phase * 0.35);
      canvas.drawCircle(
        Offset(x, y),
        r * 2.1,
        Paint()
          ..color = color.withValues(alpha: opacity * 0.55)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.4),
      );
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = Color.lerp(color, light, 0.5)!.withValues(alpha: opacity),
      );
    }
  }

  void _paintShine(
    Canvas canvas,
    Size size,
    Path path,
    Offset center,
    double wood,
    double t,
    AchievementRarity rarity,
  ) {
    final idx = rarity.index;
    final delay = idx * 0.37;
    final phase = ((t / 4.4 + delay / 4.4) % 1.0 + 1.0) % 1.0;
    if (phase < 0.52) return;
    final p = (phase - 0.52) / 0.48;
    final x = -0.75 * size.width + p * 2.0 * size.width;
    final opacity = phase < 0.60
        ? (phase - 0.52) / 0.08
        : phase > 0.82
            ? ((1 - phase) / 0.18) * 0.5
            : 0.95;
    canvas.save();
    canvas.clipPath(_scalePath(path, center, 0.78));
    final beam = Path()
      ..moveTo(x - 0.17 * size.width, -0.25 * size.height)
      ..lineTo(x + 0.04 * size.width, -0.25 * size.height)
      ..lineTo(x + 0.31 * size.width, 1.25 * size.height)
      ..lineTo(x + 0.10 * size.width, 1.25 * size.height)
      ..close();
    final paint = Paint()
      ..shader = ui.Gradient.linear(
        Offset(x - 0.17 * size.width, 0),
        Offset(x + 0.10 * size.width, 0),
        [
          Colors.transparent,
          Colors.white.withValues(alpha: 0.12 * opacity),
          Colors.white.withValues(alpha: 0.72 * opacity),
          Colors.white.withValues(alpha: 0.12 * opacity),
          Colors.transparent,
        ],
        [0.0, 0.22, 0.5, 0.78, 1.0],
      );
    canvas.drawPath(beam, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant RarityFramePainter oldDelegate) =>
      oldDelegate.rarity != rarity ||
      oldDelegate.locked != locked ||
      oldDelegate.time != time ||
      oldDelegate.animate != animate;
}

class LockedGrayscale extends StatelessWidget {
  final Widget child;
  final bool locked;
  final double opacity;

  const LockedGrayscale({
    super.key,
    required this.child,
    required this.locked,
    this.opacity = 0.4,
  });

  @override
  Widget build(BuildContext context) {
    if (!locked) return child;
    return Opacity(
      opacity: opacity,
      child: ColorFiltered(
        colorFilter: const ColorFilter.matrix(<double>[
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0.2126, 0.7152, 0.0722, 0, 0,
          0, 0, 0, 1, 0,
        ]),
        child: child,
      ),
    );
  }
}
