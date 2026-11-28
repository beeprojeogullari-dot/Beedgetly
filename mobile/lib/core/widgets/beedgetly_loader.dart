import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Beedgetly yükleme animasyonu.
///
/// Arı, petek logonun sağ altından başlar → petekin ARKASINDAN dolanır →
/// sol üstten çıkar → petekin ÖNÜNDEN tekrar sağ alta geçer ve döngü devam eder.
/// Arının arkasından logodaki gibi beyaz kesikli çizgi (iz) akar.
///
/// Kullanım:
/// ```dart
/// const BeedgetlyLoaderScreen()
/// ```
class BeedgetlyLoader extends StatefulWidget {
  const BeedgetlyLoader({
    super.key,
    this.size = 260,
    this.duration = const Duration(milliseconds: 2600),
    this.trailColor = Colors.white,
    this.outlineColor = const Color(0xFF0D0D0D),
  });

  /// Petek + arı alanının kenar uzunluğu (logo yazısı hariç).
  final double size;

  /// Arının bir tam tur süresi.
  final Duration duration;

  /// Arının arkasından akan kesikli çizginin rengi.
  final Color trailColor;

  /// Hücreler arası ince çizgilerin rengi (dış çerçeve beyaz).
  final Color outlineColor;

  @override
  State<BeedgetlyLoader> createState() => _BeedgetlyLoaderState();
}

class _BeedgetlyLoaderState extends State<BeedgetlyLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Phase follows the wall clock so a loader that replaces another continues the same loop.
    final period = widget.duration.inMicroseconds;
    final phase = DateTime.now().microsecondsSinceEpoch % period / period;
    _controller = AnimationController(vsync: this, duration: widget.duration, value: phase)
      ..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: s,
          child: Stack(
            children: [
              // 1) Arka katman: petekin ARKASINDA kalan arı + iz parçaları
              Positioned.fill(
                child: CustomPaint(
                  painter: _BeeLayerPainter(
                    _controller,
                    front: false,
                    trailColor: widget.trailColor,
                  ),
                ),
              ),
              // 2) Petek (statik, bir kez çizilir)
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _HoneycombPainter(widget.outlineColor),
                  ),
                ),
              ),
              // 3) Ön katman: petekin ÖNÜNDEN geçen arı + iz parçaları
              Positioned.fill(
                child: CustomPaint(
                  painter: _BeeLayerPainter(
                    _controller,
                    front: true,
                    trailColor: widget.trailColor,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Yörünge geometrisi
// ─────────────────────────────────────────────────────────────────────────────

/// Arının izlediği eğik elips. a = 0 → sağ alt uç, a = π → sol üst uç.
/// a ∈ (0, π)  : arı petekin ARKASINDA (sağ-üst taraftan dolanır)
/// a ∈ (π, 2π) : arı petekin ÖNÜNDE (sol-alt taraftan geçer)
class _Orbit {
  _Orbit(this.s)
      : center = Offset(s / 2, s / 2),
        rx = s * 0.40,
        ry = s * 0.13,
        beeSize = s * 0.15;

  final double s;
  final Offset center;
  final double rx; // elipsin uzun yarı çapı (sağ alt ↔ sol üst)
  final double ry; // elipsin kısa yarı çapı (derinlik)
  final double beeSize;

  /// Elipsin ana ekseninin ekrandaki eğimi (~40°, sağ aşağı).
  static const double tilt = 0.70;

  Offset _map(double u, double v) => Offset(
        u * math.cos(tilt) + v * math.sin(tilt),
        u * math.sin(tilt) - v * math.cos(tilt),
      );

  Offset pos(double a) =>
      center + _map(rx * math.cos(a), ry * math.sin(a));

  Offset vel(double a) => _map(-rx * math.sin(a), ry * math.cos(a));

  /// > 0 ise ön planda, < 0 ise petekin arkasında.
  double front(double a) => -math.sin(a);
}

// ─────────────────────────────────────────────────────────────────────────────
// Arı + iz katmanı
// ─────────────────────────────────────────────────────────────────────────────

class _BeeLayerPainter extends CustomPainter {
  _BeeLayerPainter(
    this.animation, {
    required this.front,
    required this.trailColor,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final bool front;
  final Color trailColor;

  /// Bir turda kanat çırpma sayısı (tam sayı olmalı ki döngü pürüzsüz olsun).
  static const int _flapsPerLoop = 26;

  @override
  void paint(Canvas canvas, Size size) {
    final o = _Orbit(size.shortestSide);
    final t = animation.value;
    final a = t * 2 * math.pi;

    _paintTrail(canvas, o, a);

    final beeInFront = o.front(a) > 0;
    if (beeInFront == front) {
      _paintBee(canvas, o, a, t * 2 * math.pi * _flapsPerLoop);
    }
  }

  // ── Beyaz kesikli iz ──────────────────────────────────────────────────────
  void _paintTrail(Canvas canvas, _Orbit o, double a) {
    const trailLen = 1.9; // radyan (~110°) kuyruk uzunluğu
    const headGap = 0.17; // arının gövdesinin altında kalan boşluk
    const period = 2 * math.pi / 30; // dash + boşluk
    const dashLen = period * 0.55;

    final tail = a - trailLen;
    final head = a - headGap;

    for (var start = (tail / period).floor() * period;
        start < head;
        start += period) {
      final s0 = math.max(start, tail);
      final s1 = math.min(start + dashLen, head);
      if (s1 - s0 < 0.012) continue;

      final mid = (s0 + s1) / 2;
      final depth = o.front(mid);
      if ((depth > 0) != front) continue; // bu dash başka katmanın

      final life = ((mid - tail) / (head - tail)).clamp(0.0, 1.0); // 0=kuyruk
      final alpha = Curves.easeOut.transform(life);

      final paint = Paint()
        ..color = trailColor.withAlpha((255 * alpha).round().clamp(0, 255))
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = o.s * 0.016 * (0.55 + 0.45 * life) * (1 + 0.12 * depth);

      final path = Path();
      const steps = 4;
      for (var i = 0; i <= steps; i++) {
        final p = o.pos(s0 + (s1 - s0) * i / steps);
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      canvas.drawPath(path, paint);
    }
  }

  // ── Arı ───────────────────────────────────────────────────────────────────
  void _paintBee(Canvas canvas, _Orbit o, double a, double flapPhase) {
    final p = o.pos(a);
    final v = o.vel(a);
    final speed = v.distance;
    final dirX = v.dx / speed;

    // Yön değiştirirken arı yatay olarak "döner" (ani flip yok).
    final turn = (dirX / 0.35).clamp(-1.0, 1.0);
    final scaleX = -turn; // arı çizimi sola bakıyor
    final pitch = math.atan2(v.dy / speed, dirX.abs());

    final depth = o.front(a);
    final k = o.beeSize * (1 + 0.16 * depth); // öndeyken biraz büyük
    final bob = math.sin(flapPhase) * o.s * 0.004;

    final sx = (scaleX < 0 ? -1.0 : 1.0) * math.max(scaleX.abs(), 0.08);

    canvas.save();
    canvas.translate(p.dx, p.dy + bob);
    canvas.rotate(-pitch * scaleX * 0.5);
    canvas.scale(k * sx, k);
    _drawBee(canvas, math.sin(flapPhase));
    canvas.restore();
  }

  static const double _halo = 0.06; // dış beyaz çizgi kalınlığı
  static const double _wingStroke = 0.09; // kanatların siyah kontürü
  static const double _tilt = 27 * math.pi / 180; // logodaki burun-yukarı duruş
  static const Color _black = Color(0xFF0D0D0D);

  /// Kanat: tabanda sivri, uçta yuvarlak damla. Yerel -y yönüne bakar.
  Path _teardrop(double w, double h) => Path()
    ..moveTo(0, 0)
    ..cubicTo(-0.62 * w, -0.22 * h, -0.58 * w, -h, 0, -h)
    ..cubicTo(0.58 * w, -h, 0.62 * w, -0.22 * h, 0, 0)
    ..close();

  /// Gövde: elipsten biraz daha "dolgun" uçlu (süper elips) → yuvarlak kafa ve popo.
  static final Path _bodyPath = _superellipse(0.48, 0.20, 2.5);

  static Path _superellipse(double a, double b, double n) {
    final p = Path();
    const steps = 64;
    for (var i = 0; i <= steps; i++) {
      final t = i / steps * 2 * math.pi;
      final c = math.cos(t), s = math.sin(t);
      final x = a * c.sign * math.pow(c.abs(), 2 / n);
      final y = b * s.sign * math.pow(s.abs(), 2 / n);
      i == 0 ? p.moveTo(x, y) : p.lineTo(x, y);
    }
    return p..close();
  }

  /// Kısa, ucu kıvrık anten (kafanın üst-sol kenarından çıkar).
  Path _antenna() => Path()
    ..moveTo(-0.38, -0.15)
    ..cubicTo(-0.44, -0.22, -0.50, -0.30, -0.48, -0.38)
    ..cubicTo(-0.46, -0.46, -0.39, -0.48, -0.36, -0.43)
    ..cubicTo(-0.34, -0.39, -0.37, -0.35, -0.41, -0.36);

  /// Birim koordinatlarda (gövde uzunluğu ≈ 1) sola bakan, logodaki arı.
  /// Gövdenin iki ucu da yuvarlak (kafa ve popo), iğne ve ağız yok.
  void _drawBee(Canvas canvas, double flap) {
    canvas.rotate(_tilt);

    const bodyRect = Rect.fromLTWH(-0.48, -0.20, 0.96, 0.40);
    final f = 0.22 * flap;
    final wings = <_Wing>[
      _Wing(const Offset(-0.04, -0.18), -97 * math.pi / 180 + f, 0.52, 0.66, true),
      _Wing(const Offset(0.05, -0.18), -25 * math.pi / 180 + f, 0.46, 0.70, false),
    ];

    Paint whiteStroke(double w, {StrokeCap cap = StrokeCap.butt}) => Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = cap
      ..strokeJoin = StrokeJoin.round;

    // 1) Dış beyaz hale (en dış çizgi): gövde, kanatlar ve antenin etrafında
    canvas.drawPath(_bodyPath, whiteStroke(_halo + 0.01));
    for (final w in wings) {
      canvas.save();
      canvas.translate(w.base.dx, w.base.dy);
      canvas.rotate(w.angle + math.pi / 2);
      canvas.drawPath(_teardrop(w.w, w.h), whiteStroke(_wingStroke + _halo));
      canvas.restore();
    }
    canvas.drawPath(_antenna(), whiteStroke(0.09, cap: StrokeCap.round));

    // 2) Anten (siyah, beyaz çizginin üstüne)
    canvas.drawPath(
      _antenna(),
      Paint()
        ..color = _black
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.045
        ..strokeCap = StrokeCap.round,
    );

    // 3) Gövde: sarı gradient + siyah bantlar (kafa | sarı | siyah | sarı | popo)
    canvas.save();
    canvas.clipPath(_bodyPath);
    canvas.drawRect(
      bodyRect.inflate(0.1),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFC82E), Color(0xFFF59E00)],
        ).createShader(bodyRect),
    );
    double lean(double x, double y) => x - 0.16 * y; // bantlar hafif yatık
    void band(double xl, double xr) {
      canvas.drawPath(
        Path()
          ..moveTo(lean(xl, -0.4), -0.4)
          ..lineTo(lean(xr, -0.4), -0.4)
          ..lineTo(lean(xr, 0.4), 0.4)
          ..lineTo(lean(xl, 0.4), 0.4)
          ..close(),
        Paint()..color = _black,
      );
    }

    band(-0.7, -0.25); // kafa
    band(-0.07, 0.08); // orta siyah bant
    band(0.27, 0.7); // popo
    canvas.restore();

    // 4) Kanatlar: krem dolgu + kalın siyah kontür + parlama
    for (final w in wings) {
      canvas.save();
      canvas.translate(w.base.dx, w.base.dy);
      canvas.rotate(w.angle + math.pi / 2);
      final path = _teardrop(w.w, w.h);
      canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFCEAB2), Color(0xFFF8D983)],
          ).createShader(Rect.fromLTWH(-w.w / 2, -w.h, w.w, w.h)),
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = _black
          ..style = PaintingStyle.stroke
          ..strokeWidth = _wingStroke
          ..strokeJoin = StrokeJoin.round,
      );
      final shine = Paint()..color = Colors.white.withAlpha(222);
      canvas.save();
      if (w.first) {
        canvas.translate(-0.10 * w.w, -0.62 * w.h);
        canvas.rotate(14 * math.pi / 180);
        canvas.drawOval(const Rect.fromLTWH(-0.035, -0.09, 0.07, 0.18), shine);
      } else {
        canvas.translate(0.22 * w.w, -0.80 * w.h);
        canvas.rotate(-8 * math.pi / 180);
        canvas.drawOval(const Rect.fromLTWH(-0.03, -0.07, 0.06, 0.14), shine);
      }
      canvas.restore();
      canvas.restore();
    }

    // 5) Göz
    canvas.save();
    canvas.translate(-0.41, -0.05);
    canvas.rotate(-17 * math.pi / 180);
    canvas.drawOval(
      const Rect.fromLTWH(-0.05, -0.07, 0.10, 0.14),
      Paint()..color = Colors.white,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BeeLayerPainter old) =>
      old.front != front || old.trailColor != trailColor;
}

// ─────────────────────────────────────────────────────────────────────────────
// Bal peteği (4 hücre: $  €  grafik  ₺)
// ─────────────────────────────────────────────────────────────────────────────

class _HoneycombPainter extends CustomPainter {
  const _HoneycombPainter(this.outlineColor);

  final Color outlineColor;

  static const _ink = Color(0xFF141414);

  Path _hex(Offset c, double r) {
    final p = Path();
    for (var i = 0; i < 6; i++) {
      final ang = -math.pi / 2 + i * math.pi / 3; // sivri uç yukarıda
      final pt = Offset(c.dx + r * math.cos(ang), c.dy + r * math.sin(ang));
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.shortestSide;
    final r = s * 0.125;
    final c = Offset(size.width / 2, size.height / 2);
    final w = math.sqrt(3) * r;

    final top = c + Offset(0, -1.5 * r);
    final left = c + Offset(-w / 2, 0);
    final right = c + Offset(w / 2, 0);
    final bottom = c + Offset(0, 1.5 * r);
    final cells = [top, left, right, bottom];

    // Kümenin dış beyaz çerçevesi
    var union = _hex(cells.first, r * 1.01);
    for (final h in cells.skip(1)) {
      union = Path.combine(PathOperation.union, union, _hex(h, r * 1.01));
    }
    canvas.drawPath(
      union.shift(Offset(0, r * 0.22)),
      Paint()
        ..color = const Color(0x402B5C8A)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.35),
    );
    canvas.drawPath(
      union,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = r * 0.18
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawPath(union, Paint()..color = outlineColor);

    // Hücreler
    for (final h in cells) {
      final path = _hex(h, r * 0.93);
      canvas.drawPath(
        path,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFFD84A), Color(0xFFF7A600)],
          ).createShader(Rect.fromCircle(center: h, radius: r)),
      );
      // parlak yansıma
      final gloss = Paint()
        ..color = Colors.white.withAlpha(150)
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * 0.07;
      canvas.drawArc(
        Rect.fromCircle(center: h, radius: r * 0.72),
        math.pi * 1.02,
        math.pi * 0.38,
        false,
        gloss,
      );
      canvas.drawCircle(
        h + Offset(-r * 0.5, -r * 0.45),
        r * 0.035,
        Paint()..color = Colors.white.withAlpha(170),
      );
    }

    // Semboller
    _glyph(canvas, r'$', top, r * 1.15);
    _glyph(canvas, '€', left, r * 1.15);
    _glyph(canvas, '₺', bottom, r * 1.15);
    _chart(canvas, right, r);
  }

  void _glyph(Canvas canvas, String t, Offset c, double fontSize) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: TextStyle(
          color: _ink,
          fontSize: fontSize,
          fontWeight: FontWeight.w900,
          height: 1,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, c - Offset(tp.width / 2, tp.height / 2));
  }

  void _chart(Canvas canvas, Offset c, double r) {
    final fill = Paint()..color = _ink;
    final base = c.dy + r * 0.45;
    final bw = r * 0.17;
    const heights = [0.20, 0.38, 0.56];
    for (var i = 0; i < 3; i++) {
      final left = c.dx - r * 0.45 + i * (bw + r * 0.09);
      final h = heights[i] * r;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, base - h, left + bw, base),
          Radius.circular(r * 0.03),
        ),
        fill,
      );
    }
    final line = Paint()
      ..color = _ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = r * 0.09;
    Offset q(double x, double y) => c + Offset(x * r, y * r);
    final arrow = Path()
      ..moveTo(q(-0.45, -0.05).dx, q(-0.45, -0.05).dy)
      ..lineTo(q(-0.12, -0.30).dx, q(-0.12, -0.30).dy)
      ..lineTo(q(0.06, -0.18).dx, q(0.06, -0.18).dy)
      ..lineTo(q(0.45, -0.50).dx, q(0.45, -0.50).dy);
    canvas.drawPath(arrow, line);
    final head = Path()
      ..moveTo(q(0.23, -0.50).dx, q(0.23, -0.50).dy)
      ..lineTo(q(0.45, -0.50).dx, q(0.45, -0.50).dy)
      ..lineTo(q(0.45, -0.28).dx, q(0.45, -0.28).dy);
    canvas.drawPath(head, line);
  }

  @override
  bool shouldRepaint(_HoneycombPainter old) => old.outlineColor != outlineColor;
}

// ─────────────────────────────────────────────────────────────────────────────
// Tam ekran
// ─────────────────────────────────────────────────────────────────────────────

/// Tam ekran loader: uygulama arka planı + ortada BeedgetlyLoader.
class BeedgetlyLoaderScreen extends StatelessWidget {
  const BeedgetlyLoaderScreen({super.key, this.size = 260});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.backgroundGradient == null ? context.colors.background : Colors.transparent,
      body: Center(child: BeedgetlyLoader(size: size)),
    );
  }
}

class _Wing {
  const _Wing(this.base, this.angle, this.w, this.h, this.first);

  final Offset base; // kanadın gövdeye bağlandığı nokta
  final double angle; // kanadın baktığı yön (radyan)
  final double w;
  final double h;
  final bool first; // ön (dik duran) kanat mı?
}
