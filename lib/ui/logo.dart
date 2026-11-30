import 'dart:io' show Platform;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:window_manager/window_manager.dart';

import '../data/desktop_integration.dart';
import 'theme.dart';

/// Logo de Oganesson: una línea dorada continua con dos bucles sobre azul
/// marino. Lo usan la animación de inicio y el generador del icono
/// (tool/generate_icon_test.dart), así que siempre tienen la misma forma.

/// Fondo del logo: azul marino con degradado.
const logoNavyTop = Color(0xFF243049);
const logoNavyBottom = Color(0xFF0E1420);

/// Dorado del trazo: claro → oro → bronce.
const logoGold = [Color(0xFFFBE6A8), Color(0xFFE2B866), Color(0xFFB07C2E)];

/// Grosor del trazo respecto al lado del logo.
const logoStroke = 0.043;

/// Parte del cuadrado que ocupa el trazo (centrado según sus límites).
const logoFill = 0.74;

/// El trazo, en un cuadrado de lado [s]: una sola línea con dos bucles
/// unidos por una curva (como una "e" doble manuscrita). Se centra según
/// sus límites reales y se escala para ocupar [logoFill] del cuadro.
Path logoGlyphPath(Size s) {
  final raw = _rawGlyph();
  final b = raw.getBounds();
  final scale = logoFill * s.width / math.max(b.width, b.height);
  final m = Matrix4.identity()
    ..translateByDouble(s.width / 2, s.height / 2, 0, 1)
    ..scaleByDouble(scale, scale, 1, 1)
    ..translateByDouble(-b.center.dx, -b.center.dy, 0, 1);
  return raw.transform(m.storage);
}

/// El trazo en coordenadas de 0 a 1 (sin centrar).
Path _rawGlyph() {
  const s = Size(1, 1);
  final p = Path();
  Offset o(double x, double y) => Offset(x * s.width, y * s.height);
  void c(double x1, double y1, double x2, double y2, double x, double y) {
    final a = o(x1, y1), b = o(x2, y2), e = o(x, y);
    p.cubicTo(a.dx, a.dy, b.dx, b.dy, e.dx, e.dy);
  }

  final start = o(0.225, 0.270);
  p.moveTo(start.dx, start.dy);
  // Entrada y primer bucle (alto y estrecho, inclinado a la derecha).
  c(0.215, 0.335, 0.255, 0.405, 0.305, 0.405);
  c(0.355, 0.405, 0.402, 0.335, 0.396, 0.280);
  c(0.390, 0.228, 0.338, 0.222, 0.330, 0.282);
  // Bajada en curva hasta la base.
  c(0.320, 0.350, 0.332, 0.475, 0.392, 0.560);
  c(0.452, 0.645, 0.565, 0.668, 0.642, 0.600);
  // Segundo bucle.
  c(0.722, 0.533, 0.775, 0.420, 0.750, 0.368);
  c(0.726, 0.318, 0.664, 0.342, 0.660, 0.420);
  // Cola larga hacia abajo a la derecha.
  c(0.655, 0.520, 0.715, 0.690, 0.790, 0.770);
  return p;
}

/// Pinta el trazo del logo hasta [progress] (0..1), como si lo escribiera
/// una pluma, con una chispa en la punta mientras se dibuja.
class LogoStrokePainter extends CustomPainter {
  const LogoStrokePainter(
      {required this.progress, this.glow = 0, this.colors = logoGold});

  final double progress;

  /// Degradado del trazo (claro → medio → oscuro). El icono usa el dorado;
  /// la animación de inicio, los colores del tema.
  final List<Color> colors;

  /// Brillo extra al terminar (0..1).
  final double glow;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final path = logoGlyphPath(size);
    final metric = path.computeMetrics().first;
    final len = metric.length * progress.clamp(0.0, 1.0);
    final part = metric.extractPath(0, len);
    final stroke = size.width * logoStroke;
    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: colors,
      transform: const GradientRotation(math.pi / 16),
    ).createShader(Offset.zero & size);

    if (glow > 0) {
      canvas.drawPath(
          part,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = stroke * 2.4
            ..strokeCap = StrokeCap.round
            ..color = colors[1].withValues(alpha: 0.28 * glow)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, stroke * 1.4));
    }
    canvas.drawPath(
        part,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..shader = shader);

    // Chispa en la punta de la pluma mientras se dibuja.
    if (progress < 1) {
      final tip = metric.getTangentForOffset(len)?.position;
      if (tip != null) {
        canvas.drawCircle(
            tip,
            stroke * 1.6,
            Paint()
              ..shader = ui.Gradient.radial(tip, stroke * 1.6, [
                colors[0].withValues(alpha: 0.9),
                colors[0].withValues(alpha: 0),
              ]));
      }
    }
  }

  @override
  bool shouldRepaint(LogoStrokePainter old) =>
      old.progress != progress || old.glow != glow || old.colors != colors;
}

/// Efecto de la animación de inicio según el tema que estaba puesto.
enum SplashFx { pen, waves, sun, leaves, stars, neon, steam }

SplashFx splashFxFor(String themeId) => switch (themeId) {
      'oceano' || 'glaciar' || 'nordico' => SplashFx.waves,
      'atardecer' || 'miel' || 'rubi' || 'cereza' => SplashFx.sun,
      'bosque' || 'matcha' => SplashFx.leaves,
      'galaxia' || 'aurora' || 'medianoche' => SplashFx.stars,
      'neon' => SplashFx.neon,
      'cafe' => SplashFx.steam,
      _ => SplashFx.pen,
    };

/// Animación de inicio: el trazo se dibuja con los colores del tema que
/// estaba puesto y con su propio efecto (ondas en Océano, sol en Atardecer,
/// hojas en Bosque, estrellas en Galaxia, neón, vapor en Café…); aparece el
/// nombre y todo se desvanece hacia la app.
class StartupSplash extends StatefulWidget {
  const StartupSplash({super.key, required this.child});
  final Widget child;

  @override
  State<StartupSplash> createState() => _StartupSplashState();
}

class _StartupSplashState extends State<StartupSplash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1850),
  );
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  /// En Windows la ventana aparece un poco después del primer dibujo:
  /// se espera a que sea visible y opaca para que la animación se vea entera.
  Future<void> _start() async {
    // Abierta en segundo plano: sin animación (nadie la vería).
    if (DesktopIntegration.instance.startedHidden) {
      if (mounted) setState(() => _done = true);
      return;
    }
    if (!kIsWeb && Platform.isWindows) {
      final until = DateTime.now().add(const Duration(seconds: 4));
      while (mounted && DateTime.now().isBefore(until)) {
        try {
          // Con tiempo máximo: si la consulta no respondiera, la pantalla de
          // inicio no se quedaría colgada.
          final visible = await windowManager.isVisible().timeout(
              const Duration(milliseconds: 300),
              onTimeout: () => true);
          // main.dart la enseña transparente y la vuelve opaca al tener imagen.
          final opaque = visible &&
              await windowManager.getOpacity().timeout(
                      const Duration(milliseconds: 300),
                      onTimeout: () => 1) >=
                  1;
          if (opaque) break;
        } catch (_) {
          break;
        }
        await Future<void>.delayed(const Duration(milliseconds: 40));
      }
      // Margen para que el primer fotograma ya esté en pantalla.
      await Future<void>.delayed(const Duration(milliseconds: 120));
    } else {
      await Future<void>.delayed(const Duration(milliseconds: 120));
    }
    // Debajo se cargan las notas y se dibuja la lista: con la interfaz
    // ocupada la animación (que va por tiempo) saltaba al final y el logo no
    // se veía moverse. Se espera a 3 fotogramas fluidos seguidos (o 1,5 s).
    final until = DateTime.now().add(const Duration(milliseconds: 1500));
    var calm = 0;
    while (mounted && calm < 3 && DateTime.now().isBefore(until)) {
      final t = DateTime.now();
      SchedulerBinding.instance.scheduleFrame();
      await SchedulerBinding.instance.endOfFrame;
      calm = DateTime.now().difference(t).inMilliseconds < 34 ? calm + 1 : 0;
    }
    if (!mounted) return;
    await _c.forward();
    if (mounted) setState(() => _done = true);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  // Colores y efecto del tema con el que se cerró la app (ya cargado).
  late final AppTheme _theme = themeSettings.theme;
  late final SplashFx _fx = splashFxFor(_theme.id);
  late final Color _accent = _theme.dark.accent;
  // El Clásico conserva el dorado sobre azul marino del icono.
  late final bool _brand = _theme.id == 'clasico';
  late final List<Color> _ink = _brand
      ? logoGold
      : [
          Color.lerp(_accent, Colors.white, 0.55)!,
          _accent,
          Color.lerp(_accent, Colors.black, 0.3)!,
        ];
  late final List<Color> _bg = _brand
      ? const [logoNavyTop, logoNavyBottom]
      : [
          Color.lerp(_theme.dark.card, _accent, 0.16)!,
          Color.lerp(_theme.dark.background, Colors.black, 0.35)!,
        ];

  /// Neón: el tubo parpadea al encenderse y luego se queda fijo.
  double get _flicker {
    if (_fx != SplashFx.neon) return 1;
    final v = _c.value;
    if (v > 0.5) return 1;
    const steps = [0.0, 1, 0.15, 1, 1, 0.3, 1, 0.6, 1, 1];
    return steps[(v / 0.5 * steps.length).floor().clamp(0, steps.length - 1)]
        .toDouble();
  }

  /// Tramo [a, b] de la animación, con curva.
  double _seg(double a, double b, [Curve curve = Curves.easeInOutCubic]) =>
      curve.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    if (_done) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final draw = _fx == SplashFx.neon
                ? _seg(0.02, 0.18, Curves.easeOut)
                : _seg(0.04, 0.62);
            // Ondas: el logo flota un poco, como en el agua.
            final bob = _fx == SplashFx.waves
                ? math.sin(_c.value * math.pi * 2) * 0.025
                : 0.0;
            final glow =
                _seg(0.55, 0.72, Curves.easeOut) * (1 - _seg(0.72, 0.9));
            final word = _seg(0.5, 0.72, Curves.easeOutCubic);
            final out = _seg(0.78, 1.0, Curves.easeInCubic);
            final side =
                math.min(MediaQuery.sizeOf(context).shortestSide * 0.42, 220.0);
            return IgnorePointer(
              ignoring: out > 0.5,
              child: Opacity(
                opacity: 1 - out,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: _bg,
                    ),
                  ),
                  child: Stack(fit: StackFit.expand, children: [
                    CustomPaint(
                      painter: SplashFxPainter(
                          fx: _fx, t: _c.value, color: _accent, side: side),
                    ),
                    Center(
                      child: Transform.translate(
                        offset: Offset(0, bob * side),
                        child: Transform.scale(
                          scale: 1 + 0.08 * out,
                          child: Opacity(
                            opacity: _flicker,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox.square(
                                  dimension: side,
                                  child: CustomPaint(
                                    painter: LogoStrokePainter(
                                        progress: draw,
                                        glow: _fx == SplashFx.neon
                                            ? math.max(glow, draw)
                                            : glow,
                                        colors: _ink),
                                  ),
                                ),
                                const SizedBox(height: 8),
                                Opacity(
                                  opacity: word,
                                  child: Transform.translate(
                                    offset: Offset(
                                        0, -side * 0.06 + 10 * (1 - word)),
                                    child: Text(
                                      'oganesson',
                                      style: TextStyle(
                                        fontFamily: 'Shrikhand',
                                        fontSize: side * 0.17,
                                        letterSpacing: 1,
                                        color: _ink[1],
                                        decoration: TextDecoration.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

/// Capa de efecto detrás del logo en la animación de inicio. [t] va de 0 a
/// 1 con la animación; todo se dibuja con [color] (el acento del tema).
class SplashFxPainter extends CustomPainter {
  const SplashFxPainter(
      {required this.fx,
      required this.t,
      required this.color,
      required this.side});
  final SplashFx fx;
  final double t;
  final Color color;
  final double side;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final rnd = math.Random(7); // siempre las mismas posiciones
    double ease(double a, double b) =>
        Curves.easeOutCubic.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
    switch (fx) {
      case SplashFx.pen:
        return;
      case SplashFx.neon:
        // Un halo suave que late detrás del tubo.
        canvas.drawCircle(
            c,
            side * 0.9,
            Paint()
              ..shader = ui.Gradient.radial(c, side * 0.9, [
                color.withValues(alpha: 0.22 * ease(0.1, 0.5)),
                color.withValues(alpha: 0),
              ]));
      case SplashFx.waves:
        // Ondas que salen del centro, una tras otra.
        final maxR = size.longestSide * 0.6;
        for (var k = 0; k < 4; k++) {
          final ph = ((t * 1.4) - k * 0.22).clamp(0.0, 1.0);
          if (ph <= 0) continue;
          canvas.drawCircle(
              c,
              side * 0.3 + ph * maxR,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.2 * (1 - ph) + 0.6
                ..color = color.withValues(alpha: 0.4 * (1 - ph)));
        }
      case SplashFx.sun:
        // Un sol que sube detrás del logo, con rayos que giran despacio.
        final rise = ease(0.0, 0.6);
        final at = c + Offset(0, side * 0.9 * (1 - rise));
        canvas.drawCircle(
            at,
            side * 1.25,
            Paint()
              ..shader = ui.Gradient.radial(at, side * 1.25, [
                color.withValues(alpha: 0.5 * rise),
                color.withValues(alpha: 0),
              ]));
        final ray = Paint()
          ..strokeWidth = side * 0.035
          ..strokeCap = StrokeCap.round
          ..color = color.withValues(alpha: 0.16 * rise);
        for (var k = 0; k < 12; k++) {
          final a = k * math.pi / 6 + t * 0.8;
          final dir = Offset(math.cos(a), math.sin(a));
          canvas.drawLine(at + dir * side * 0.75, at + dir * side * 1.15, ray);
        }
      case SplashFx.leaves:
        // Hojas que caen balanceándose.
        for (var k = 0; k < 22; k++) {
          final x0 = rnd.nextDouble(), speed = 0.5 + rnd.nextDouble() * 0.7;
          final start = rnd.nextDouble(), sway = rnd.nextDouble() * math.pi;
          final r = 4 + rnd.nextDouble() * 6;
          final y = ((start + t * speed) % 1.2 - 0.1) * size.height;
          final x = x0 * size.width + math.sin(t * 6 + sway) * 18;
          canvas.save();
          canvas.translate(x, y);
          canvas.rotate(math.sin(t * 5 + sway) * 0.9 + sway);
          canvas.drawOval(
              Rect.fromCenter(center: Offset.zero, width: r * 2.2, height: r),
              Paint()
                ..color =
                    color.withValues(alpha: 0.18 + 0.3 * rnd.nextDouble()));
          canvas.restore();
        }
      case SplashFx.stars:
        // Un cielo de estrellas que se encienden y titilan.
        for (var k = 0; k < 70; k++) {
          final at = Offset(
              rnd.nextDouble() * size.width, rnd.nextDouble() * size.height);
          final ph = rnd.nextDouble() * math.pi * 2;
          final on = ease(rnd.nextDouble() * 0.4, 0.5 + rnd.nextDouble() * 0.2);
          final tw = 0.35 + 0.65 * math.sin(t * math.pi * 4 + ph).abs();
          canvas.drawCircle(
              at,
              0.7 + rnd.nextDouble() * 1.6,
              Paint()
                ..color = Color.lerp(color, Colors.white, 0.6)!
                    .withValues(alpha: on * tw * 0.9));
        }
      case SplashFx.steam:
        // Vapor que sube por detrás, como de una taza.
        final wisp = Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = side * 0.05;
        for (var k = 0; k < 3; k++) {
          final ph = ((t * 1.3) - k * 0.18).clamp(0.0, 1.0);
          if (ph <= 0) continue;
          final x = c.dx + (k - 1) * side * 0.32;
          final y0 = c.dy + side * 0.7 - ph * side * 0.5;
          // Curvas suaves entre puntos que se mecen.
          final pts = [
            for (var j = 0; j <= 5; j++)
              Offset(x + math.sin(j * 1.3 + t * 5 + k) * side * 0.09,
                  y0 - j * side * 0.18)
          ];
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (var j = 1; j < pts.length - 1; j++) {
            final mid = (pts[j] + pts[j + 1]) / 2;
            path.quadraticBezierTo(pts[j].dx, pts[j].dy, mid.dx, mid.dy);
          }
          canvas.drawPath(
              path,
              wisp
                ..color =
                    color.withValues(alpha: 0.22 * math.sin(ph * math.pi)));
        }
    }
  }

  @override
  bool shouldRepaint(SplashFxPainter o) =>
      o.t != t || o.fx != fx || o.color != color || o.side != side;
}
