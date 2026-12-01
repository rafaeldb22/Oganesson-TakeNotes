import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'logo.dart' show logoGlyphPath, logoGold, logoNavyTop, logoNavyBottom;

/// Animaciones de inicio, una distinta por tema. Cada una pinta la escena
/// entera (fondo, efecto y el logo) a partir de [t], de 0 a 1:
///
/// - clasico: pluma dorada con chispas y un brillo que recorre el trazo.
/// - oceano: el logo sale del agua, con ondas y su reflejo.
/// - atardecer: el sol se pone detrás del logo, que pasa de silueta a color.
/// - bosque: el trazo crece como una enredadera y le brotan hojas.
/// - galaxia: las estrellas giran en espiral y forman el logo.
/// - cereza: pétalos que llegan girando, el logo florece y vuelan más.
/// - medianoche: luna, niebla y la luz de la luna que descubre el logo.
/// - cafe: arte latte que gira en la taza y deja el logo; vapor.
/// - grafito: boceto a lápiz en varias pasadas y después la tinta.
/// - aurora: cortinas de aurora boreal ondeando y el logo encendiéndose.
/// - sepia: cuenta atrás de película antigua, grano y parpadeo.
/// - nordico: nieve con profundidad y destellos de escarcha en el trazo.
/// - neon: tubo de neón que se enciende sobre una pared, con reflejo.
/// - matcha: ensō a pincel sobre papel, el logo en tinta y un sello.
/// - rubi: facetas que se juntan en una gema con destellos.
/// - miel: panal que crece desde el centro, una gota y el trazo de miel.
/// - glaciar: el logo dentro de un bloque de hielo que se agrieta y estalla.
/// - pizarra: tiza sobre pizarra, con polvo que cae.
class ThemedSplashPainter extends CustomPainter {
  ThemedSplashPainter({
    required this.id,
    required this.accent,
    required this.base,
    required this.t,
    required this.side,
  });

  final String id;
  final Color accent;

  /// Fondo oscuro del tema.
  final Color base;
  final double t;

  /// Lado del logo.
  final double side;

  /// Color del nombre bajo el logo (el ensō va sobre papel claro).
  static Color wordColor(String id, Color accent) => switch (id) {
        'clasico' => logoGold[1],
        'matcha' => Color.lerp(accent, Colors.black, 0.55)!,
        _ => Color.lerp(accent, Colors.white, 0.2)!,
      };

  late Size _size;
  late Offset _c; // centro del logo
  late Offset _o; // esquina del cuadro del logo
  late Path _glyph;
  late ui.PathMetric _m;

  double get _w => side * 0.043;

  double _e(double a, double b, [Curve curve = Curves.easeInOutCubic]) =>
      curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  Color _mix(Color a, Color b, double f) => Color.lerp(a, b, f)!;

  Color _a(Color c, double alpha) =>
      c.withValues(alpha: (c.a * alpha).clamp(0.0, 1.0));

  List<Color> get _ink => id == 'clasico'
      ? logoGold
      : [
          _mix(accent, Colors.white, 0.55),
          accent,
          _mix(accent, Colors.black, 0.3),
        ];

  Offset _at(double f) =>
      _m.getTangentForOffset(_m.length * f.clamp(0.0, 1.0))!.position;

  Offset _dir(double f) {
    final v = _m.getTangentForOffset(_m.length * f.clamp(0.0, 1.0))!.vector;
    final d = v.distance;
    return d == 0 ? const Offset(1, 0) : v / d;
  }

  void _bg(Canvas cv, Color top, Color bottom) => cv.drawRect(
      Offset.zero & _size,
      Paint()
        ..shader = ui.Gradient.linear(
            Offset.zero, Offset(0, _size.height), [top, bottom]));

  Paint _stroke(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = color;

  /// El trazo hasta [p], con el degradado de [colors] (3 colores).
  void _logo(Canvas cv, double p,
      {double width = 1,
      double opacity = 1,
      double glow = 0,
      List<Color>? colors}) {
    if (p <= 0 || opacity <= 0) return;
    final cs = colors ?? _ink;
    final part = _m.extractPath(0, _m.length * p.clamp(0.0, 1.0));
    if (glow > 0) {
      cv.drawPath(
          part,
          _stroke(_w * 2.8 * width, _a(cs[1], 0.4 * glow * opacity))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, _w * 1.8));
    }
    cv.drawPath(
        part,
        _stroke(_w * width, Colors.white)
          ..shader = ui.Gradient.linear(_o, _o + Offset(side, side),
              [for (final c in cs) _a(c, opacity)], const [0, 0.5, 1]));
  }

  /// Destello de cuatro puntas.
  void _sparkle(Canvas cv, Offset at, double r, Color color) {
    if (r <= 0) return;
    final p = Path()
      ..moveTo(at.dx, at.dy - r)
      ..quadraticBezierTo(at.dx, at.dy, at.dx + r, at.dy)
      ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy + r)
      ..quadraticBezierTo(at.dx, at.dy, at.dx - r, at.dy)
      ..quadraticBezierTo(at.dx, at.dy, at.dx, at.dy - r);
    cv.drawPath(p, Paint()..color = color);
  }

  @override
  void paint(Canvas canvas, Size size) {
    _size = size;
    _c = size.center(Offset.zero) - Offset(0, side * 0.12);
    _o = _c - Offset(side / 2, side / 2);
    _glyph = logoGlyphPath(Size(side, side)).shift(_o);
    _m = _glyph.computeMetrics().first;
    switch (id) {
      case 'oceano':
        _ocean(canvas);
      case 'atardecer':
        _sunset(canvas);
      case 'bosque':
        _forest(canvas);
      case 'galaxia':
        _galaxy(canvas);
      case 'cereza':
        _cherry(canvas);
      case 'medianoche':
        _midnight(canvas);
      case 'cafe':
        _coffee(canvas);
      case 'grafito':
        _graphite(canvas);
      case 'aurora':
        _aurora(canvas);
      case 'sepia':
        _film(canvas);
      case 'nordico':
        _nordic(canvas);
      case 'neon':
        _neon(canvas);
      case 'matcha':
        _enso(canvas);
      case 'rubi':
        _ruby(canvas);
      case 'miel':
        _honey(canvas);
      case 'glaciar':
        _glacier(canvas);
      case 'pizarra':
        _chalk(canvas);
      default:
        _classic(canvas);
    }
  }

  // ------------------------------------------------------------- clásico

  void _classic(Canvas cv) {
    if (id == 'clasico') {
      _bg(cv, logoNavyTop, logoNavyBottom);
    } else {
      _bg(cv, _mix(base, accent, 0.16), _mix(base, Colors.black, 0.4));
    }
    final draw = _e(0.04, 0.58);
    _logo(cv, draw, glow: _e(0.56, 0.64) * (1 - _e(0.7, 0.86)));
    // Chispas que deja la punta de la pluma.
    if (draw > 0 && draw < 1) {
      final rnd = math.Random(3);
      final tip = _at(draw);
      cv.drawCircle(
          tip,
          _w * 2.2,
          Paint()
            ..shader = ui.Gradient.radial(
                tip, _w * 2.2, [_a(_ink[0], 0.95), _a(_ink[0], 0)]));
      for (var k = 1; k < 16; k++) {
        final f = draw - k * 0.011;
        if (f <= 0) break;
        final n = _dir(f);
        final jitter =
            Offset(-n.dy, n.dx) * ((rnd.nextDouble() - 0.5) * k * 1.6);
        final fade = 1 - k / 16;
        cv.drawCircle(_at(f) + jitter, 0.6 + _w * 0.22 * fade,
            Paint()..color = _a(_ink[0], 0.8 * fade));
      }
    }
    // Un brillo recorre el trazo ya escrito.
    final s = _e(0.6, 0.86, Curves.easeInOut) * 1.3 - 0.15;
    if (s > -0.15 && s < 1.15) {
      cv.drawPath(
          _glyph,
          _stroke(_w, Colors.white)
            ..shader = ui.Gradient.linear(_o, _o + Offset(side, side), [
              Colors.white.withValues(alpha: 0),
              Colors.white.withValues(alpha: 0.75),
              Colors.white.withValues(alpha: 0),
            ], [
              (s - 0.12).clamp(0.0, 1.0),
              s.clamp(0.0, 1.0),
              (s + 0.12).clamp(0.0, 1.0),
            ]));
    }
  }

  // --------------------------------------------------------------- océano

  void _ocean(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.2), _mix(base, Colors.black, 0.45));
    final water = _c.dy + side * 0.44;
    final rise = _e(0.05, 0.56, Curves.easeOutCubic);
    final dy = side * 0.8 * (1 - rise);
    final glow = _e(0.5, 0.66) * (1 - _e(0.72, 0.9));
    // Sobre el agua: el logo subiendo.
    cv.save();
    cv.clipRect(Rect.fromLTRB(0, 0, _size.width, water));
    cv.translate(0, dy);
    _logo(cv, 1, glow: glow);
    cv.restore();
    // El agua y el reflejo del logo, partido en franjas que se mecen.
    cv.drawRect(
        Rect.fromLTRB(0, water, _size.width, _size.height),
        Paint()
          ..shader =
              ui.Gradient.linear(Offset(0, water), Offset(0, _size.height), [
            _a(_mix(accent, base, 0.5), 0.35),
            _a(_mix(base, Colors.black, 0.5), 0.6),
          ]));
    for (var k = 0; k < 14; k++) {
      final y0 = water + k * side * 0.06;
      final band = Rect.fromLTRB(0, y0, _size.width, y0 + side * 0.06);
      cv.save();
      cv.clipRect(band);
      cv.translate(math.sin(t * 9 + k * 0.9) * (2 + k * 0.6), 0);
      cv.translate(0, 2 * water);
      cv.scale(1, -1);
      cv.translate(0, dy);
      _logo(cv, 1, opacity: 0.22 * (1 - k / 14));
      cv.restore();
    }
    // Superficie que se mueve.
    final surf = Path()..moveTo(0, water);
    for (var x = 0.0; x <= _size.width; x += 6) {
      surf.lineTo(x, water + math.sin(x / 34 + t * 10) * 2.2);
    }
    cv.drawPath(surf, _stroke(1.4, _a(_mix(accent, Colors.white, 0.4), 0.5)));
    // Ondas donde sale del agua.
    for (var k = 0; k < 4; k++) {
      final ph = ((t - 0.05) * 1.5 - k * 0.17).clamp(0.0, 1.0);
      if (ph <= 0 || ph >= 1) continue;
      final rx = side * 0.25 + ph * side * 1.3;
      cv.drawOval(
          Rect.fromCenter(
              center: Offset(_c.dx, water), width: rx * 2, height: rx * 0.32),
          _stroke(1.6 * (1 - ph) + 0.4,
              _a(_mix(accent, Colors.white, 0.3), 0.5 * (1 - ph))));
    }
  }

  // ----------------------------------------------------------- atardecer

  void _sunset(Canvas cv) {
    final sky = _e(0, 0.75);
    _bg(
        cv,
        _mix(const Color(0xFF140C26), _mix(accent, Colors.black, 0.55), sky),
        _mix(const Color(0xFF3A1838), _mix(accent, Colors.white, 0.12), sky));
    final horizon = _c.dy + side * 0.5;
    final sunR = side * 0.4;
    final sunY = horizon - side * 0.3 + side * 0.55 * _e(0.08, 0.9);
    final sun = Offset(_c.dx, sunY);
    cv.drawCircle(
        sun,
        side * 1.5,
        Paint()
          ..shader = ui.Gradient.radial(sun, side * 1.5, [
            _a(_mix(accent, Colors.white, 0.3), 0.35),
            _a(accent, 0),
          ]));
    cv.save();
    cv.clipRect(Rect.fromLTRB(0, 0, _size.width, horizon));
    cv.drawCircle(
        sun,
        sunR,
        Paint()
          ..shader = ui.Gradient.radial(sun, sunR, [
            _mix(accent, Colors.white, 0.7),
            _mix(accent, Colors.white, 0.25),
            accent,
          ], const [
            0,
            0.6,
            1
          ]));
    cv.restore();
    // El mar con el brillo del sol.
    cv.drawRect(Rect.fromLTRB(0, horizon, _size.width, _size.height),
        Paint()..color = _a(_mix(base, Colors.black, 0.5), 0.85));
    final visible = (1 - (sunY - horizon + sunR) / (2 * sunR)).clamp(0.0, 1.0);
    for (var k = 0; k < 12; k++) {
      final y = horizon + 5 + k * 6.5;
      final half = side * (0.42 - k * 0.03) * (1 + 0.15 * math.sin(t * 12 + k));
      if (half <= 0) continue;
      cv.drawLine(
          Offset(_c.dx - half, y),
          Offset(_c.dx + half, y),
          _stroke(
              2,
              _a(_mix(accent, Colors.white, 0.4),
                  0.4 * (1 - k / 12) * visible)));
    }
    // El logo: silueta a contraluz que luego toma color.
    final draw = _e(0.04, 0.55);
    final dark = _mix(base, Colors.black, 0.4);
    _logo(cv, draw,
        glow: 1, colors: [dark, dark, dark], opacity: 1 - _e(0.6, 0.82));
    _logo(cv, draw, opacity: _e(0.6, 0.82), glow: _e(0.6, 0.75));
  }

  // --------------------------------------------------------------- bosque

  void _forest(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.14), _mix(base, Colors.black, 0.5));
    final rnd = math.Random(11);
    // Polen que sube despacio.
    for (var k = 0; k < 26; k++) {
      final x = rnd.nextDouble() * _size.width;
      final y = (rnd.nextDouble() - t * (0.15 + rnd.nextDouble() * 0.2)) %
          1 *
          _size.height;
      cv.drawCircle(
          Offset(x + math.sin(t * 4 + k) * 8, y),
          0.8 + rnd.nextDouble() * 1.4,
          Paint()..color = _a(_mix(accent, Colors.white, 0.5), 0.25));
    }
    final draw = _e(0.04, 0.62, Curves.easeInOut);
    _logo(cv, draw, width: 0.85, glow: _e(0.6, 0.7) * (1 - _e(0.75, 0.9)));
    // Hojas que brotan cuando pasa la punta.
    for (var i = 1; i < 15; i++) {
      final f = i / 15;
      final grown =
          Curves.easeOutBack.transform(((draw - f) / 0.07).clamp(0.0, 1.0));
      if (grown <= 0) continue;
      final pos = _at(f);
      final d = _dir(f);
      final side_ = i.isEven ? 1.0 : -1.0;
      final angle = math.atan2(d.dy, d.dx) +
          side_ * (math.pi / 2 - 0.6) +
          math.sin(t * 6 + i) * 0.15;
      final len = side * 0.085 * grown;
      cv.save();
      cv.translate(pos.dx, pos.dy);
      cv.rotate(angle);
      final leaf = Path()
        ..moveTo(0, 0)
        ..quadraticBezierTo(len * 0.5, -len * 0.38, len, 0)
        ..quadraticBezierTo(len * 0.5, len * 0.38, 0, 0);
      cv.drawPath(
          leaf,
          Paint()
            ..color = i % 3 == 0
                ? _mix(accent, Colors.white, 0.35)
                : _mix(accent, Colors.black, 0.1));
      cv.drawLine(Offset.zero, Offset(len * 0.85, 0),
          _stroke(0.8, _a(Colors.black, 0.25)));
      cv.restore();
    }
  }

  // -------------------------------------------------------------- galaxia

  void _galaxy(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.1), _mix(base, Colors.black, 0.6));
    final rnd = math.Random(5);
    // Nebulosas que giran despacio.
    for (var k = 0; k < 2; k++) {
      final a = t * 0.8 + k * math.pi;
      final at = _c + Offset(math.cos(a), math.sin(a)) * side * 0.5;
      cv.drawCircle(
          at,
          side * 1.1,
          Paint()
            ..shader = ui.Gradient.radial(at, side * 1.1, [
              _a(
                  HSLColor.fromColor(accent)
                      .withHue((HSLColor.fromColor(accent).hue + k * 50) % 360)
                      .toColor(),
                  0.16),
              _a(accent, 0),
            ]));
    }
    for (var k = 0; k < 80; k++) {
      final at = Offset(
          rnd.nextDouble() * _size.width, rnd.nextDouble() * _size.height);
      final tw = 0.3 + 0.7 * math.sin(t * 9 + k).abs();
      cv.drawCircle(at, 0.5 + rnd.nextDouble(),
          Paint()..color = Colors.white.withValues(alpha: 0.35 * tw));
    }
    // Las estrellas giran en espiral hasta su sitio en el trazo.
    const n = 120;
    final fadeOut = 1 - _e(0.5, 0.7);
    final star = _mix(accent, Colors.white, 0.55);
    for (var i = 0; i < n; i++) {
      final target = _at(i / n);
      final a0 = rnd.nextDouble() * math.pi * 2;
      final r0 = _size.longestSide * (0.5 + rnd.nextDouble() * 0.35);
      final d = rnd.nextDouble() * 0.16;
      final r = 1 + rnd.nextDouble() * 1.4;
      double pos(double tt) => Curves.easeInOutCubic
          .transform(((tt - (0.02 + d)) / 0.4).clamp(0.0, 1.0));
      Offset where(double pp) {
        final ang = a0 + (1 - pp) * 2.4;
        return target + Offset(math.cos(ang), math.sin(ang)) * r0 * (1 - pp);
      }

      final pp = pos(t);
      final alpha = fadeOut * math.min(1.0, pp * 4 + 0.15);
      if (alpha <= 0) continue;
      final now = where(pp), before = where(math.max(0, pp - 0.06));
      cv.drawLine(before, now, _stroke(r * 0.8, _a(star, 0.35 * alpha)));
      cv.drawCircle(now, r, Paint()..color = _a(star, alpha));
    }
    _logo(cv, 1,
        opacity: _e(0.4, 0.6), glow: _e(0.42, 0.6) * (1 - _e(0.72, 0.9)));
  }

  // --------------------------------------------------------------- cereza

  Path _petal(double r) => Path()
    ..moveTo(0, -r)
    ..cubicTo(r * 0.25, -r * 1.05, r * 0.95, -r * 0.6, r * 0.6, r * 0.25)
    ..quadraticBezierTo(r * 0.3, r * 0.95, 0, r)
    ..quadraticBezierTo(-r * 0.3, r * 0.95, -r * 0.6, r * 0.25)
    ..cubicTo(-r * 0.95, -r * 0.6, -r * 0.25, -r * 1.05, 0, -r)
    ..close();

  void _cherry(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.18), _mix(base, Colors.black, 0.45));
    final rnd = math.Random(9);
    final petalColor = _mix(accent, Colors.white, 0.45);
    // Pétalos que llegan girando hacia el centro.
    for (var k = 0; k < 26; k++) {
      final a0 = rnd.nextDouble() * math.pi * 2;
      final r0 = _size.longestSide * (0.55 + rnd.nextDouble() * 0.3);
      final d = rnd.nextDouble() * 0.12;
      final q = Curves.easeInCubic.transform(((t - d) / 0.42).clamp(0.0, 1.0));
      if (q >= 1) continue;
      final ang = a0 + q * 2.2;
      final at = _c + Offset(math.cos(ang), math.sin(ang)) * r0 * (1 - q);
      cv.save();
      cv.translate(at.dx, at.dy);
      cv.rotate(ang * 2 + t * 6);
      cv.drawPath(_petal(side * 0.045 * (1 - q * 0.5)),
          Paint()..color = _a(petalColor, 0.85 * (1 - q * 0.6)));
      cv.restore();
    }
    // El logo florece.
    final bloom = _e(0.4, 0.62, Curves.easeOutBack);
    cv.save();
    cv.translate(_c.dx, _c.dy);
    cv.scale(0.5 + 0.5 * bloom);
    cv.translate(-_c.dx, -_c.dy);
    _logo(cv, 1,
        opacity: _e(0.4, 0.5), glow: _e(0.45, 0.62) * (1 - _e(0.7, 0.9)));
    cv.restore();
    // Y al florecer salen pétalos que caen despacio.
    final q = _e(0.42, 1, Curves.easeOutCubic);
    if (q > 0) {
      for (var k = 0; k < 20; k++) {
        final a = k / 20 * math.pi * 2 + rnd.nextDouble() * 0.3;
        final dist = side * (0.25 + 1.1 * q * (0.6 + rnd.nextDouble() * 0.6));
        final at = _c +
            Offset(math.cos(a), math.sin(a)) * dist +
            Offset(math.sin(t * 5 + k) * 10, side * 0.5 * q * q);
        cv.save();
        cv.translate(at.dx, at.dy);
        cv.rotate(a + t * 7);
        cv.drawPath(_petal(side * 0.04),
            Paint()..color = _a(petalColor, 0.9 * (1 - q * 0.75)));
        cv.restore();
      }
    }
  }

  // ----------------------------------------------------------- medianoche

  void _midnight(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.1), _mix(base, Colors.black, 0.6));
    final rnd = math.Random(21);
    for (var k = 0; k < 40; k++) {
      final at = Offset(rnd.nextDouble() * _size.width,
          rnd.nextDouble() * _size.height * 0.6);
      final tw = 0.3 + 0.7 * math.sin(t * 7 + k * 1.7).abs();
      cv.drawCircle(at, 0.5 + rnd.nextDouble() * 0.9,
          Paint()..color = Colors.white.withValues(alpha: 0.5 * tw));
    }
    // Luna creciente que sube un poco.
    final moon =
        _c + Offset(side * 0.95, -side * 0.7 + side * 0.18 * (1 - _e(0, 0.6)));
    final mr = side * 0.2;
    final moonLight = _mix(accent, Colors.white, 0.75);
    cv.drawCircle(
        moon,
        mr * 4,
        Paint()
          ..shader = ui.Gradient.radial(
              moon, mr * 4, [_a(moonLight, 0.25), _a(moonLight, 0)]));
    final crescent = Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: moon, radius: mr)),
        Path()
          ..addOval(Rect.fromCircle(
              center: moon + Offset(mr * 0.45, -mr * 0.2), radius: mr * 0.92)));
    cv.drawPath(crescent, Paint()..color = moonLight);
    // La luz de la luna descubre el logo de izquierda a derecha.
    final reveal = _e(0.12, 0.62, Curves.easeInOut);
    final left = _o.dx - _w * 2;
    final x = left + (side + _w * 4) * reveal;
    cv.save();
    cv.clipRect(Rect.fromLTRB(0, 0, x, _size.height));
    _logo(cv, 1, glow: _e(0.6, 0.72) * (1 - _e(0.76, 0.92)));
    cv.restore();
    if (reveal > 0 && reveal < 1) {
      // El haz de luz que avanza: suave y difuminado.
      cv.drawOval(
          Rect.fromCenter(
              center: Offset(x, _c.dy), width: side * 0.1, height: side * 1.2),
          Paint()
            ..color = _a(moonLight, 0.35 * math.sin(reveal * math.pi))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.06));
    }
    // Niebla que pasa por delante.
    for (var k = 0; k < 3; k++) {
      final y = _c.dy + side * (0.3 + k * 0.22);
      final dx = (t * side * 0.6 + k * side) % (_size.width + side * 2) - side;
      cv.drawOval(
          Rect.fromCenter(
              center: Offset(k.isEven ? dx : _size.width - dx, y),
              width: _size.width * 0.9,
              height: side * 0.32),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.06)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.12));
    }
  }

  // ----------------------------------------------------------------- café

  void _coffee(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.12), _mix(base, Colors.black, 0.5));
    final cup = side * 0.78;
    // La taza vista desde arriba con la crema.
    cv.drawCircle(
        _c, cup + side * 0.06, Paint()..color = _mix(base, Colors.white, 0.12));
    cv.drawCircle(
        _c,
        cup,
        Paint()
          ..shader = ui.Gradient.radial(_c, cup, [
            _mix(accent, Colors.white, 0.15),
            _mix(accent, Colors.black, 0.35),
          ]));
    // Arte latte: una espiral de leche que gira y se desvanece.
    final pour = _e(0, 0.48, Curves.easeOut);
    final swirlAlpha = 1 - _e(0.45, 0.68);
    if (pour > 0 && swirlAlpha > 0) {
      final milk = _mix(accent, Colors.white, 0.8);
      Offset? prev;
      for (var u = 0.0; u <= pour; u += 0.006) {
        final ang = u * math.pi * 6 + t * 3;
        final r = cup * 0.85 * (1 - u);
        final p = _c + Offset(math.cos(ang), math.sin(ang)) * r;
        if (prev != null) {
          cv.drawLine(prev, p,
              _stroke(side * 0.05 * (1 - u * 0.6), _a(milk, 0.6 * swirlAlpha)));
        }
        prev = p;
      }
    }
    _logo(cv, _e(0.32, 0.68),
        colors: [
          _mix(accent, Colors.white, 0.9),
          _mix(accent, Colors.white, 0.75),
          _mix(accent, Colors.white, 0.55),
        ],
        glow: _e(0.6, 0.7) * (1 - _e(0.75, 0.9)));
    // Vapor suave que sube de la taza.
    final steam = _e(0.45, 0.8);
    if (steam > 0) {
      for (var k = 0; k < 3; k++) {
        final x0 = _c.dx + (k - 1) * side * 0.3;
        for (var j = 0; j < 22; j++) {
          final u = j / 22;
          final y = _c.dy - cup - side * 0.05 - u * side * 0.6 - steam * 12;
          final x = x0 + math.sin(u * 5 + t * 6 + k) * side * 0.06;
          cv.drawCircle(
              Offset(x, y),
              side * 0.03 * (1 - u * 0.4),
              Paint()
                ..color = Colors.white.withValues(alpha: 0.05 * steam * (1 - u))
                ..maskFilter = MaskFilter.blur(BlurStyle.normal, 6));
        }
      }
    }
  }

  // -------------------------------------------------------------- grafito

  void _graphite(Canvas cv) {
    _bg(cv, _mix(base, Colors.white, 0.1), _mix(base, Colors.black, 0.35));
    final rnd = math.Random(17);
    for (var k = 0; k < 260; k++) {
      cv.drawCircle(
          Offset(
              rnd.nextDouble() * _size.width, rnd.nextDouble() * _size.height),
          0.6,
          Paint()..color = Colors.white.withValues(alpha: 0.035));
    }
    // Boceto: tres pasadas a lápiz, cada una un poco distinta.
    final pencil = _mix(accent, Colors.white, 0.45);
    final sketchAlpha = 0.4 - 0.25 * _e(0.6, 0.8);
    for (var k = 0; k < 3; k++) {
      final pk = _e(0.02 + k * 0.07, 0.36 + k * 0.07, Curves.easeInOut);
      if (pk <= 0) continue;
      final path = Path();
      const steps = 140;
      for (var i = 0; i <= steps * pk; i++) {
        final f = i / steps;
        final d = _dir(f);
        final wob =
            math.sin(i * 0.55 + k * 2.1) * _w * 0.7 + (rnd.nextDouble() - 0.5);
        final p = _at(f) + Offset(-d.dy, d.dx) * wob;
        i == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      cv.drawPath(path, _stroke(1.1, _a(pencil, sketchAlpha)));
    }
    // Encima, la tinta definitiva.
    final ink = _e(0.36, 0.72);
    _logo(cv, ink, glow: _e(0.7, 0.78) * (1 - _e(0.8, 0.92)));
    if (ink > 0 && ink < 1) {
      cv.drawCircle(_at(ink), _w * 0.55, Paint()..color = _ink[0]);
    }
  }

  // --------------------------------------------------------------- aurora

  void _aurora(Canvas cv) {
    _bg(cv, _mix(base, Colors.black, 0.2), _mix(base, Colors.black, 0.65));
    final rnd = math.Random(4);
    for (var k = 0; k < 50; k++) {
      cv.drawCircle(
          Offset(
              rnd.nextDouble() * _size.width, rnd.nextDouble() * _size.height),
          0.5 + rnd.nextDouble() * 0.8,
          Paint()..color = Colors.white.withValues(alpha: 0.3));
    }
    final appear = _e(0, 0.45);
    final hsl = HSLColor.fromColor(accent);
    for (var k = 0; k < 3; k++) {
      final color = hsl
          .withHue((hsl.hue - 30 + k * 40) % 360)
          .withSaturation(math.max(0.6, hsl.saturation))
          .withLightness(0.6)
          .toColor();
      final path = Path();
      for (var x = -60.0; x <= _size.width + 60; x += 18) {
        final y = _c.dy -
            side * 0.55 +
            k * side * 0.24 +
            math.sin(x / (110 + k * 35) + t * 3.2 + k * 1.3) * side * 0.2;
        x == -60 ? path.moveTo(x, y) : path.lineTo(x, y);
      }
      cv.drawPath(
          path,
          _stroke(side * (0.3 - k * 0.06), _a(color, 0.28 * appear))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.09));
    }
    final on = _e(0.25, 0.58, Curves.easeOut);
    cv.save();
    cv.translate(_c.dx, _c.dy);
    cv.scale(0.92 + 0.08 * on);
    cv.translate(-_c.dx, -_c.dy);
    _logo(cv, 1,
        opacity: on, glow: on * (0.55 + 0.45 * math.sin(t * math.pi * 4)));
    cv.restore();
  }

  // ------------------------------------------------------- sepia (cine)

  void _film(Canvas cv) {
    final frame = (t * 24).floor();
    final rnd = math.Random(frame);
    _bg(cv, _mix(base, accent, 0.22), _mix(base, Colors.black, 0.45));
    final cream = _mix(accent, Colors.white, 0.75);
    final countdown = 1 - _e(0.3, 0.34);
    // Cuenta atrás de película: círculos, cruz y un barrido.
    if (countdown > 0) {
      final r = side * 0.62;
      final sweep = (t / 0.32).clamp(0.0, 1.0) * math.pi * 2;
      cv.drawArc(Rect.fromCircle(center: _c, radius: r * 1.6), -math.pi / 2,
          sweep, true, Paint()..color = _a(cream, 0.12 * countdown));
      for (final rr in [r, r * 0.8]) {
        cv.drawCircle(_c, rr, _stroke(2, _a(cream, 0.55 * countdown)));
      }
      cv.drawLine(Offset(0, _c.dy), Offset(_size.width, _c.dy),
          _stroke(1.2, _a(cream, 0.35 * countdown)));
      cv.drawLine(Offset(_c.dx, 0), Offset(_c.dx, _size.height),
          _stroke(1.2, _a(cream, 0.35 * countdown)));
      final n = 3 - (t / 0.32 * 3).floor().clamp(0, 2);
      final tp = TextPainter(
        text: TextSpan(
            text: '$n',
            style: TextStyle(
                fontSize: side * 0.55,
                fontWeight: FontWeight.w900,
                color: _a(cream, 0.85 * countdown))),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(cv, _c - Offset(tp.width / 2, tp.height / 2));
      tp.dispose();
    } else {
      // El logo entra como en un proyector viejo: tiembla y parpadea.
      final settle = 1 - _e(0.34, 0.7);
      final jitter = Offset((rnd.nextDouble() - 0.5) * 6 * settle,
          (rnd.nextDouble() - 0.5) * 6 * settle);
      final flick =
          0.75 + 0.25 * rnd.nextDouble() * settle + 0.25 * (1 - settle);
      cv.save();
      cv.translate(jitter.dx, jitter.dy);
      _logo(cv, 1,
          opacity: flick.clamp(0.0, 1.0) * _e(0.33, 0.4),
          colors: [cream, _mix(accent, Colors.white, 0.35), accent]);
      cv.restore();
    }
    // Grano, rayas y viñeta.
    for (var k = 0; k < 140; k++) {
      cv.drawCircle(
          Offset(
              rnd.nextDouble() * _size.width, rnd.nextDouble() * _size.height),
          rnd.nextDouble() * 1.2,
          Paint()
            ..color = (rnd.nextBool() ? Colors.white : Colors.black)
                .withValues(alpha: 0.12));
    }
    for (var k = 0; k < 2; k++) {
      final x = rnd.nextDouble() * _size.width;
      cv.drawLine(Offset(x, 0), Offset(x + rnd.nextDouble() * 4, _size.height),
          _stroke(0.8, Colors.white.withValues(alpha: 0.12)));
    }
    cv.drawRect(
        Offset.zero & _size,
        Paint()
          ..shader = ui.Gradient.radial(
              _size.center(Offset.zero),
              _size.longestSide * 0.7,
              [Colors.transparent, Colors.black.withValues(alpha: 0.55)],
              const [0.55, 1]));
  }

  // -------------------------------------------------------------- nórdico

  void _nordic(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.16), _mix(base, Colors.black, 0.5));
    final rnd = math.Random(13);
    final snow = _mix(accent, Colors.white, 0.85);
    // Nieve con profundidad: los copos cercanos son grandes y rápidos.
    for (var k = 0; k < 70; k++) {
      final depth = rnd.nextDouble();
      final x0 = rnd.nextDouble();
      final y = (rnd.nextDouble() + t * (0.2 + depth * 0.5)) % 1.1 - 0.05;
      final p = Offset(x0 * _size.width + math.sin(t * 3 + k) * 12 * depth,
          y * _size.height);
      final r = 0.8 + depth * 3.2;
      final paint = Paint()..color = _a(snow, 0.25 + depth * 0.55);
      if (r > 2.6) {
        final st = _stroke(0.9, paint.color);
        for (var a = 0; a < 3; a++) {
          final ang = a * math.pi / 3 + t * 2;
          final v = Offset(math.cos(ang), math.sin(ang)) * r;
          cv.drawLine(p - v, p + v, st);
        }
      } else {
        cv.drawCircle(p, r * 0.6, paint);
      }
    }
    final draw = _e(0.05, 0.6);
    _logo(cv, draw,
        colors: [Colors.white, _mix(accent, Colors.white, 0.45), accent],
        glow: _e(0.58, 0.68) * (1 - _e(0.74, 0.9)));
    // Destellos de escarcha en el trazo ya dibujado.
    for (var k = 0; k < 9; k++) {
      final f = rnd.nextDouble();
      if (draw < f) continue;
      final tw = math.sin(t * 10 + k * 2.3);
      if (tw <= 0) continue;
      _sparkle(cv, _at(f), side * 0.05 * tw, _a(Colors.white, 0.9 * tw));
    }
  }

  // ----------------------------------------------------------------- neón

  void _neon(Canvas cv) {
    _bg(cv, _mix(base, Colors.black, 0.35), _mix(base, Colors.black, 0.7));
    // Pared de ladrillo apenas visible.
    final brick = _stroke(1, Colors.white.withValues(alpha: 0.03));
    for (var row = 0; row * 22.0 < _size.height; row++) {
      final y = row * 22.0;
      cv.drawLine(Offset(0, y), Offset(_size.width, y), brick);
      for (var x = row.isEven ? 0.0 : 24.0; x < _size.width; x += 48) {
        cv.drawLine(Offset(x, y), Offset(x, y + 22), brick);
      }
    }
    // Se enciende a trompicones y luego se queda fijo.
    const steps = [0.0, 1, 0.1, 0.9, 1, 0.2, 1, 0.5, 1, 1, 0.85, 1];
    final on = t > 0.5
        ? 1.0
        : steps[(t / 0.5 * steps.length).floor().clamp(0, steps.length - 1)]
            .toDouble();
    final tube = _mix(accent, Colors.white, 0.1);
    cv.drawCircle(
        _c,
        side * 1.2,
        Paint()
          ..shader = ui.Gradient.radial(
              _c, side * 1.2, [_a(tube, 0.22 * on), _a(tube, 0)]));
    void neonGlyph(double opacity) {
      cv.drawPath(
          _glyph,
          _stroke(_w * 4.5, _a(tube, 0.25 * opacity))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, _w * 3));
      cv.drawPath(
          _glyph,
          _stroke(_w * 2, _a(tube, 0.6 * opacity))
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, _w * 0.9));
      cv.drawPath(_glyph, _stroke(_w * 0.9, _a(tube, opacity)));
      cv.drawPath(_glyph,
          _stroke(_w * 0.35, Colors.white.withValues(alpha: 0.9 * opacity)));
    }

    // El tubo apagado se intuye; encendido, brilla.
    cv.drawPath(_glyph, _stroke(_w * 0.9, _a(tube, 0.12)));
    neonGlyph(on);
    // Reflejo en el suelo.
    final floor = _o.dy + side * 1.05;
    cv.save();
    cv.clipRect(Rect.fromLTRB(0, floor, _size.width, _size.height));
    cv.translate(0, 2 * floor);
    cv.scale(1, -1);
    neonGlyph(on * 0.18);
    cv.restore();
  }

  // ------------------------------------------------------- matcha (ensō)

  void _enso(Canvas cv) {
    // Papel de arroz claro, distinto al resto.
    _bg(cv, _mix(const Color(0xFFF4F0E3), accent, 0.06),
        _mix(const Color(0xFFE6DFC9), accent, 0.1));
    final ink = _mix(accent, Colors.black, 0.6);
    final rnd = math.Random(8);
    // Ensō: un trazo de pincel que se seca al final.
    final p = _e(0.02, 0.46, Curves.easeInOutCubic);
    final r = side * 0.68;
    const start = -1.75, sweep = math.pi * 1.85;
    for (var i = 0; i < 260 * p; i++) {
      final u = i / 260;
      final a = start + sweep * u;
      final at = _c + Offset(math.cos(a), math.sin(a)) * r;
      final width =
          side * 0.075 * (1 - 0.8 * u) * (0.85 + 0.3 * rnd.nextDouble());
      cv.drawCircle(at, width / 2, Paint()..color = _a(ink, 0.85));
      // Cerdas secas: líneas finas a los lados que se cortan.
      for (var k = -2; k <= 2; k++) {
        if (math.sin(u * 60 + k * 1.7) > 0.4 - u) continue;
        final off = Offset(math.cos(a), math.sin(a)) * (k * width * 0.38);
        cv.drawCircle(at + off, 0.9, Paint()..color = _a(ink, 0.55));
      }
    }
    _logo(cv, _e(0.42, 0.74),
        colors: [_mix(ink, accent, 0.3), ink, _mix(ink, Colors.black, 0.3)]);
    // Sello rojo (hanko) al final.
    final seal = _e(0.72, 0.84, Curves.easeOutBack);
    if (seal > 0) {
      final at = _c + Offset(side * 0.62, side * 0.58);
      final s = side * 0.17 * seal;
      cv.save();
      cv.translate(at.dx, at.dy);
      cv.rotate(-0.08);
      final rect = Rect.fromCenter(center: Offset.zero, width: s, height: s);
      cv.drawRRect(RRect.fromRectAndRadius(rect, Radius.circular(s * 0.12)),
          Paint()..color = const Color(0xFFB3312A));
      final white = _stroke(s * 0.07, const Color(0xFFF4F0E3));
      cv.drawLine(
          Offset(-s * 0.22, -s * 0.25), Offset(-s * 0.22, s * 0.25), white);
      cv.drawLine(
          Offset(s * 0.18, -s * 0.25), Offset(s * 0.18, s * 0.25), white);
      cv.drawLine(Offset(-s * 0.22, 0), Offset(s * 0.18, 0), white);
      cv.restore();
    }
  }

  // ----------------------------------------------------------------- rubí

  void _ruby(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.18), _mix(base, Colors.black, 0.55));
    final rnd = math.Random(6);
    const n = 8;
    final r = side * 0.66;
    Offset corner(int i) {
      final a = -math.pi / 2 + i * math.pi * 2 / n;
      return _c + Offset(math.cos(a), math.sin(a)) * r;
    }

    final settle = 1 - _e(0.46, 0.62);
    final hsl = HSLColor.fromColor(accent);
    // Las facetas llegan desde fuera girando y forman la gema.
    for (var i = 0; i < n; i++) {
      final q = Curves.easeOutCubic
          .transform(((t - i * 0.025) / 0.36).clamp(0.0, 1.0));
      if (q <= 0) continue;
      final mid = (corner(i) + corner(i + 1) + _c) / 3;
      final dir = (mid - _c) / (mid - _c).distance;
      final off = dir * side * 1.3 * (1 - q);
      final spin = (1 - q) * (rnd.nextDouble() - 0.5) * 3;
      cv.save();
      cv.translate(mid.dx + off.dx, mid.dy + off.dy);
      cv.rotate(spin);
      cv.translate(-mid.dx, -mid.dy);
      final tri = Path()
        ..moveTo(_c.dx, _c.dy)
        ..lineTo(corner(i).dx, corner(i).dy)
        ..lineTo(corner(i + 1).dx, corner(i + 1).dy)
        ..close();
      final shade = hsl
          .withLightness(
              (0.32 + (i % 3) * 0.1 + (i.isEven ? 0.05 : 0)).clamp(0.0, 1.0))
          .toColor();
      cv.drawPath(
          tri, Paint()..color = _a(shade, (0.75 * q) * (0.2 + 0.8 * settle)));
      cv.drawPath(
          tri,
          _stroke(
              1,
              _a(_mix(accent, Colors.white, 0.6),
                  0.6 * q * (0.25 + 0.75 * settle))));
      cv.restore();
    }
    _logo(cv, 1,
        opacity: _e(0.44, 0.62),
        colors: [
          _mix(accent, Colors.white, 0.7),
          _mix(accent, Colors.white, 0.3),
          accent
        ],
        glow: _e(0.46, 0.62) * (1 - _e(0.72, 0.9)));
    // Destellos en las puntas de la gema.
    for (final (i, at0) in [(1, 0.34), (4, 0.48), (6, 0.62)]) {
      final s = math.sin(((t - at0) / 0.14).clamp(0.0, 1.0) * math.pi);
      _sparkle(cv, corner(i), side * 0.11 * s,
          Colors.white.withValues(alpha: 0.9 * s));
    }
  }

  // ----------------------------------------------------------------- miel

  void _honey(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.16), _mix(base, Colors.black, 0.5));
    // Panal que crece desde el centro.
    final hr = side * 0.12;
    final maxD = side * 1.5;
    final w = hr * math.sqrt(3);
    for (var row = -9; row <= 9; row++) {
      for (var col = -9; col <= 9; col++) {
        final center =
            _c + Offset(col * w + (row.isOdd ? w / 2 : 0), row * hr * 1.5);
        final d = (center - _c).distance;
        if (d > maxD) continue;
        final s = Curves.easeOutBack
            .transform(((t - d / maxD * 0.35) / 0.22).clamp(0.0, 1.0));
        if (s <= 0) continue;
        final hex = Path();
        for (var k = 0; k < 6; k++) {
          final a = math.pi / 6 + k * math.pi / 3;
          final p = center + Offset(math.cos(a), math.sin(a)) * hr * 0.92 * s;
          k == 0 ? hex.moveTo(p.dx, p.dy) : hex.lineTo(p.dx, p.dy);
        }
        hex.close();
        final fade = 1 - d / maxD * 0.8;
        cv.drawPath(hex, Paint()..color = _a(accent, 0.07 * fade));
        cv.drawPath(hex, _stroke(1.3, _a(accent, 0.4 * fade)));
      }
    }
    // Una gota de miel cae hasta donde empieza el trazo.
    final fall = _e(0.28, 0.44, Curves.easeInCubic);
    if (fall > 0 && fall < 1) {
      final target = _at(0);
      final y = -side * 0.2 + (target.dy + side * 0.2) * fall;
      final stretch = 1 + fall * 0.8;
      cv.drawOval(
          Rect.fromCenter(
              center: Offset(target.dx, y),
              width: _w * 1.6,
              height: _w * 1.6 * stretch),
          Paint()..color = _mix(accent, Colors.white, 0.2));
    }
    final draw = _e(0.43, 0.76);
    _logo(cv, draw, width: 1.25, glow: _e(0.72, 0.8) * (1 - _e(0.82, 0.94)));
    // Brillo húmedo encima del trazo.
    if (draw > 0) {
      final part = _m.extractPath(0, _m.length * draw);
      cv.save();
      cv.translate(-_w * 0.22, -_w * 0.22);
      cv.drawPath(
          part, _stroke(_w * 0.28, Colors.white.withValues(alpha: 0.45)));
      cv.restore();
    }
  }

  // -------------------------------------------------------------- glaciar

  void _glacier(Canvas cv) {
    _bg(cv, _mix(base, accent, 0.18), _mix(base, Colors.black, 0.55));
    final rnd = math.Random(19);
    final block =
        Rect.fromCenter(center: _c, width: side * 1.3, height: side * 1.3);
    final impact = _c + Offset(side * 0.12, -side * 0.18);
    final shatter = _e(0.45, 0.86, Curves.easeOutCubic);
    final ice = _mix(accent, Colors.white, 0.75);
    // El logo dentro del hielo: apagado hasta que el bloque estalla.
    _logo(cv, 1,
        opacity: shatter > 0 ? 1 : 0.4,
        glow: _e(0.45, 0.6) * (1 - _e(0.66, 0.86)));
    if (shatter <= 0) {
      final rr = RRect.fromRectAndRadius(block, Radius.circular(side * 0.12));
      cv.drawRRect(
          rr,
          Paint()
            ..shader = ui.Gradient.linear(block.topLeft, block.bottomRight, [
              _a(ice, 0.28),
              _a(ice, 0.1),
              _a(ice, 0.22),
            ], const [
              0,
              0.55,
              1
            ]));
      cv.drawRRect(rr, _stroke(1.5, _a(ice, 0.55)));
      // Grietas que se extienden desde el golpe.
      final grow = _e(0.14, 0.44, Curves.easeOut);
      final crack = _stroke(1.3, _a(Colors.white, 0.85));
      for (var k = 0; k < 9; k++) {
        var p = impact;
        var ang = k / 9 * math.pi * 2 + rnd.nextDouble() * 0.5;
        final path = Path()..moveTo(p.dx, p.dy);
        final segs = (5 * grow).ceil();
        for (var s = 0; s < segs; s++) {
          ang += (rnd.nextDouble() - 0.5) * 0.9;
          final len = side * (0.08 + rnd.nextDouble() * 0.08);
          p = p + Offset(math.cos(ang), math.sin(ang)) * len;
          if (!block.contains(p)) break;
          path.lineTo(p.dx, p.dy);
        }
        cv.drawPath(path, crack);
      }
      return;
    }
    // Estalla en trozos que salen despedidos y caen.
    const g = 4;
    for (var i = 0; i < g; i++) {
      for (var j = 0; j < g; j++) {
        final cell = Rect.fromLTWH(
            block.left + i * block.width / g,
            block.top + j * block.height / g,
            block.width / g,
            block.height / g);
        final mid = cell.center;
        final dir = (mid - impact) / math.max(1, (mid - impact).distance);
        final speed = 0.8 + rnd.nextDouble() * 0.8;
        final off = dir * side * 1.2 * shatter * speed +
            Offset(0, side * 0.8 * shatter * shatter);
        final spin = shatter * (rnd.nextDouble() - 0.5) * 4;
        final jitter = Offset((rnd.nextDouble() - 0.5) * cell.width * 0.3, 0);
        final shard = Path()
          ..moveTo(cell.left + jitter.dx, cell.top)
          ..lineTo(cell.right, cell.top + cell.height * 0.2)
          ..lineTo(cell.right - jitter.dx, cell.bottom)
          ..lineTo(cell.left, cell.bottom - cell.height * 0.15)
          ..close();
        cv.save();
        cv.translate(mid.dx + off.dx, mid.dy + off.dy);
        cv.rotate(spin);
        cv.translate(-mid.dx, -mid.dy);
        cv.drawPath(shard, Paint()..color = _a(ice, 0.25 * (1 - shatter)));
        cv.drawPath(shard, _stroke(1, _a(Colors.white, 0.6 * (1 - shatter))));
        cv.restore();
      }
    }
  }

  // -------------------------------------------------------------- pizarra

  void _chalk(Canvas cv) {
    final board = _mix(_mix(base, const Color(0xFF1F2B24), 0.5), accent, 0.06);
    _bg(cv, _mix(board, Colors.white, 0.05), _mix(board, Colors.black, 0.3));
    final rnd = math.Random(23);
    // Restos de tiza borrada en la pizarra.
    for (var k = 0; k < 6; k++) {
      cv.drawOval(
          Rect.fromCenter(
              center: Offset(rnd.nextDouble() * _size.width,
                  rnd.nextDouble() * _size.height),
              width: side * (0.8 + rnd.nextDouble()),
              height: side * 0.3),
          Paint()
            ..color = Colors.white.withValues(alpha: 0.03)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 18));
    }
    final chalk = _mix(accent, Colors.white, 0.7);
    final draw = _e(0.05, 0.64, Curves.easeInOut);
    final len = _m.length * draw;
    // Tiza: muchos toques con algo de grano, nunca una línea perfecta.
    for (var d = 0.0; d < len; d += 1.6) {
      final tg = _m.getTangentForOffset(d)!;
      final n = Offset(-tg.vector.dy, tg.vector.dx);
      final j = (rnd.nextDouble() - 0.5) * _w * 0.55;
      cv.drawCircle(tg.position + n * j, _w * (0.32 + rnd.nextDouble() * 0.18),
          Paint()..color = _a(chalk, 0.35 + rnd.nextDouble() * 0.45));
    }
    // Polvo de tiza que cae desde la punta.
    if (draw > 0 && draw < 1) {
      for (var k = 0; k < 26; k++) {
        final f = draw - k * 0.008;
        if (f <= 0) break;
        final p = _at(f) +
            Offset(
                (rnd.nextDouble() - 0.5) * 8, k * 2.4 + rnd.nextDouble() * 3);
        cv.drawCircle(p, 0.6 + rnd.nextDouble(),
            Paint()..color = _a(chalk, 0.5 * (1 - k / 26)));
      }
    }
    if (draw >= 1) {
      // Al acabar, el trazo se aviva un momento.
      _logo(cv, 1,
          opacity: 0.35 * (1 - _e(0.7, 0.9)),
          colors: [chalk, chalk, chalk],
          glow: 1 - _e(0.66, 0.9));
    }
  }

  @override
  bool shouldRepaint(ThemedSplashPainter o) =>
      o.t != t || o.id != id || o.accent != accent || o.side != side;
}
