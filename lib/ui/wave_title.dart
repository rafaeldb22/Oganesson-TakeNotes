import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'theme.dart';

/// "oganesson" en letra retro (Shrikhand), en minúsculas, con una ola lenta:
/// cada letra sube y baja con un pequeño desfase y el color va pasando
/// del acento a un tono más claro, como un brillo que recorre la palabra.
class WaveTitle extends StatefulWidget {
  const WaveTitle({super.key, this.text = 'oganesson', this.fontSize = 30});

  final String text;
  final double fontSize;

  @override
  State<WaveTitle> createState() => _WaveTitleState();
}

class _WaveTitleState extends State<WaveTitle> {
  // Siempre en movimiento, pero a 20 fotogramas por segundo y no a 60: en
  // una ola lenta no se nota y cada fotograma repinta la ventana entera.
  // Sigue aunque la ventana no tenga el foco (inactive: se ve, pero hay otra
  // ventana activa); solo se para minimizada, en la bandeja o tapada por
  // otra pantalla de la app (TickerMode).
  static const _frame = Duration(milliseconds: 50);
  static const _cycle = 4.0; // segundos por ola
  final _t = ValueNotifier<double>(0);
  Timer? _timer;
  late final AppLifecycleListener _life;
  bool _visible = true, _enabled = true;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onStateChange: (s) {
      _visible = s == AppLifecycleState.resumed ||
          s == AppLifecycleState.inactive;
      _sync();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled = TickerMode.of(context);
    _sync();
  }

  void _sync() {
    final run = _visible && _enabled;
    if (run && _timer == null) {
      _timer = Timer.periodic(_frame, (_) {
        _t.value = (_t.value + _frame.inMilliseconds / 1000 / _cycle) % 1;
      });
    } else if (!run) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _life.dispose();
    _t.dispose();
    _disposeLetters();
    super.dispose();
  }

  void _disposeLetters() {
    for (final l in _letters ?? const <List<TextPainter>>[]) {
      for (final tp in l) {
        tp.dispose();
      }
    }
  }

  // Cada letra se compone una sola vez, en [_steps] tonos del acento al
  // brillo; en cada fotograma solo se mueven (sin rehacer el texto).
  static const _steps = 8;
  List<List<TextPainter>>? _letters;
  Object? _letterKey;

  List<List<TextPainter>> _paintersFor(Color accent) {
    final key = (accent, widget.text, widget.fontSize);
    if (_letterKey == key) return _letters!;
    final glow = Color.lerp(accent, Colors.white, 0.45)!;
    _disposeLetters();
    _letters = [
      for (final ch in widget.text.characters)
        [
          for (var k = 0; k < _steps; k++)
            TextPainter(
              textDirection: TextDirection.ltr,
              text: TextSpan(
                text: ch,
                style: TextStyle(
                  fontFamily: 'Shrikhand',
                  fontSize: widget.fontSize,
                  height: 1.15,
                  letterSpacing: 0.5,
                  color: Color.lerp(accent, glow, k / (_steps - 1) * 0.6),
                  // Sombra desplazada tipo cartel retro.
                  shadows: [
                    Shadow(
                      color: accent.withValues(alpha: 0.28),
                      offset: const Offset(2.5, 2.5),
                    ),
                  ],
                ),
              ),
            )..layout(),
        ],
    ];
    _letterKey = key;
    return _letters!;
  }

  @override
  Widget build(BuildContext context) {
    final letters = _paintersFor(Palette.accent(context));
    final w = letters.fold<double>(0, (s, l) => s + l.first.width) + 3;
    final h = letters.fold<double>(0, (s, l) => math.max(s, l.first.height));
    return RepaintBoundary(
      child: Semantics(
        label: widget.text,
        child: CustomPaint(
          size: Size(w, h + widget.fontSize * 0.1),
          painter: _WavePainter(letters, _t, widget.fontSize),
        ),
      ),
    );
  }
}

class _WavePainter extends CustomPainter {
  _WavePainter(this.letters, this.t, this.fontSize) : super(repaint: t);

  final List<List<TextPainter>> letters;
  final ValueNotifier<double> t;
  final double fontSize;

  @override
  void paint(Canvas canvas, Size size) {
    final base = t.value * 2 * math.pi;
    final top = fontSize * 0.1;
    var x = 0.0;
    for (var i = 0; i < letters.length; i++) {
      final phase = base - i * 0.7;
      final shine = (math.sin(phase) + 1) / 2; // 0..1
      final tp = letters[i][(shine * (letters[i].length - 1)).round()];
      final dy = math.sin(phase) * fontSize * 0.09;
      canvas.save();
      canvas.translate(x + tp.width / 2, top - dy + tp.height / 2);
      canvas.rotate(math.cos(phase) * 0.04);
      tp.paint(canvas, Offset(-tp.width / 2, -tp.height / 2));
      canvas.restore();
      x += tp.width;
    }
  }

  @override
  bool shouldRepaint(_WavePainter old) =>
      old.letters != letters || old.fontSize != fontSize;
}
