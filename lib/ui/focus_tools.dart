import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/desktop_integration.dart';
import '../data/notes_repository.dart';
import '../data/reminders.dart';
import '../models/note.dart';
import 'anim.dart';
import 'format.dart' show fechaMedia;
import 'i18n.dart';
import 'theme.dart';

// ---------------------------------------------------------------- pomodoro

enum PomodoroPhase { focus, rest }

/// Pomodoro: 25 min de concentración y 5 de descanso (largo cada 4). Sigue
/// contando aunque se cierre la hoja, y suma los minutos de cada día para
/// las estadísticas.
class Pomodoro extends ChangeNotifier {
  Pomodoro._() {
    loadSettings();
  }
  static final instance = Pomodoro._();

  /// Ajustes (se guardan en el dispositivo): minutos de cada fase, cada
  /// cuántos pomodoros toca el descanso largo y si la siguiente fase empieza
  /// sola.
  int focusMinutes = 25,
      restMinutes = 5,
      longRestMinutes = 15,
      roundsToLong = 4;
  bool autoStart = true;
  static const _kMinutes = 'pomodoro_minutos';
  static const _kSettings = 'pomodoro_ajustes';

  /// "Modo pomodoro" activo: desde Empezar hasta Reiniciar (el tomate de
  /// abajo a la izquierda se ve mientras tanto).
  bool active = false;

  Future<void> loadSettings() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_kSettings);
      if (raw == null) return;
      final j = jsonDecode(raw) as Map;
      int v(String k, int d, int min, int max) =>
          ((j[k] as num?)?.toInt() ?? d).clamp(min, max);
      focusMinutes = v('f', 25, 1, 120);
      restMinutes = v('r', 5, 1, 60);
      longRestMinutes = v('l', 15, 1, 90);
      roundsToLong = v('n', 4, 2, 10);
      autoStart = j['a'] != false;
      if (!running) left = total;
      notifyListeners();
    } catch (_) {}
  }

  Future<void> saveSettings() async {
    if (!running) left = total;
    notifyListeners();
    try {
      await (await SharedPreferences.getInstance()).setString(
          _kSettings,
          jsonEncode({
            'f': focusMinutes,
            'r': restMinutes,
            'l': longRestMinutes,
            'n': roundsToLong,
            'a': autoStart,
          }));
    } catch (_) {}
  }

  PomodoroPhase phase = PomodoroPhase.focus;
  int rounds = 0; // pomodoros acabados en esta sesión
  Duration left = const Duration(minutes: 25);
  DateTime? _endsAt;
  Timer? _timer;

  bool get running => _endsAt != null;
  DateTime? get endsAt => _endsAt;

  /// Estado que llega de otro dispositivo (ver PomodoroSync).
  void applyRemote({
    required bool active,
    required PomodoroPhase phase,
    required int rounds,
    required DateTime? endsAt,
    required Duration left,
  }) {
    _timer?.cancel();
    this.active = active;
    this.phase = phase;
    this.rounds = rounds;
    _endsAt = endsAt;
    this.left = endsAt == null ? left : endsAt.difference(DateTime.now());
    if (endsAt != null) {
      _timer =
          Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    }
    notifyListeners();
  }

  Duration get total => Duration(
      minutes: phase == PomodoroPhase.focus
          ? focusMinutes
          : (rounds % roundsToLong == 0 && rounds > 0
              ? longRestMinutes
              : restMinutes));
  double get progress =>
      1 - left.inMilliseconds / total.inMilliseconds.clamp(1, 1 << 31);

  void start() {
    if (running) return;
    active = true;
    _endsAt = DateTime.now().add(left);
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
    notifyListeners();
  }

  void pause() {
    _tick();
    _timer?.cancel();
    _endsAt = null;
    notifyListeners();
  }

  void reset() {
    _timer?.cancel();
    _endsAt = null;
    active = false;
    rounds = 0;
    phase = PomodoroPhase.focus;
    left = total;
    notifyListeners();
  }

  /// Salta a la siguiente fase (o la termina antes de tiempo).
  void skip() => _finish(early: true);

  void _tick() {
    final end = _endsAt;
    if (end == null) return;
    left = end.difference(DateTime.now());
    if (left <= Duration.zero) {
      _finish();
    } else {
      notifyListeners();
    }
  }

  void _finish({bool early = false}) {
    final wasFocus = phase == PomodoroPhase.focus;
    if (wasFocus) {
      final minutes =
          (total - (left.isNegative ? Duration.zero : left)).inMinutes;
      if (minutes > 0) unawaited(_addMinutes(minutes));
      rounds++; // saltar también cuenta: los puntos avanzan
    }
    final keepRunning = running;
    _timer?.cancel();
    _endsAt = null;
    phase = wasFocus ? PomodoroPhase.rest : PomodoroPhase.focus;
    left = total;
    if (!early) {
      unawaited(Reminders.instance.notify(
          wasFocus ? tr('¡Pomodoro terminado!') : tr('Descanso terminado'),
          wasFocus
              ? tr('Tómate un descanso.')
              : tr('A por el siguiente pomodoro.')));
    }
    notifyListeners();
    if (keepRunning && autoStart) start();
  }

  static String _day(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  static Future<Map<String, int>> minutesByDay() async {
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_kMinutes);
      if (raw == null) return {};
      return (jsonDecode(raw) as Map)
          .map((k, v) => MapEntry('$k', (v as num).toInt()));
    } catch (_) {
      return {};
    }
  }

  static Future<void> _addMinutes(int m) async {
    final all = await minutesByDay();
    final k = _day(DateTime.now());
    all[k] = (all[k] ?? 0) + m;
    // Solo los últimos 120 días.
    final keep = all.keys.toList()..sort();
    for (final old in keep.take(math.max(0, keep.length - 120))) {
      all.remove(old);
    }
    await (await SharedPreferences.getInstance())
        .setString(_kMinutes, jsonEncode(all));
  }
}

/// Ajustes del pomodoro, plegados bajo un botón.
class _PomodoroSettings extends StatefulWidget {
  const _PomodoroSettings();

  @override
  State<_PomodoroSettings> createState() => _PomodoroSettingsState();
}

class _PomodoroSettingsState extends State<_PomodoroSettings> {
  bool _open = false;

  Widget _stepper(String label, int value, int min, int max, int step,
      void Function(int) set) {
    final p = Palette.of(context);
    return Row(children: [
      Expanded(child: Text(label)),
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: value <= min ? null : () => set(value - step),
        icon: const Icon(Icons.remove_rounded, size: 18),
      ),
      SizedBox(
        width: 44,
        child: Text('$value',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w800, color: p.accent)),
      ),
      IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: value >= max ? null : () => set(value + step),
        icon: const Icon(Icons.add_rounded, size: 18),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final pomo = Pomodoro.instance;
    void edit(void Function() f) {
      setState(f);
      pomo.saveSettings();
    }

    return Column(children: [
      TextButton.icon(
        onPressed: () => setState(() => _open = !_open),
        icon: AnimatedRotation(
          turns: _open ? 0.5 : 0,
          duration: Anim.medium,
          child: const Icon(Icons.tune_rounded, size: 18),
        ),
        label: Text(tr('Ajustes del pomodoro')),
      ),
      AnimatedSize(
        duration: Anim.medium,
        curve: Anim.curve,
        child: !_open
            ? const SizedBox(width: double.infinity)
            : Column(children: [
                _stepper(tr('Concentración (min)'), pomo.focusMinutes, 5, 120,
                    5, (v) => edit(() => pomo.focusMinutes = v)),
                _stepper(tr('Descanso corto (min)'), pomo.restMinutes, 1, 30, 1,
                    (v) => edit(() => pomo.restMinutes = v)),
                _stepper(tr('Descanso largo (min)'), pomo.longRestMinutes, 5,
                    60, 5, (v) => edit(() => pomo.longRestMinutes = v)),
                _stepper(
                    tr('Pomodoros hasta el descanso largo'),
                    pomo.roundsToLong,
                    2,
                    10,
                    1,
                    (v) => edit(() => pomo.roundsToLong = v)),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(tr('Empezar la siguiente fase sola')),
                  value: pomo.autoStart,
                  onChanged: (v) => edit(() => pomo.autoStart = v),
                ),
              ]),
      ),
    ]);
  }
}

/// El tomate del pomodoro (abajo a la derecha mientras está activo), como
/// el boceto: cuerpo redondo con el color del tema, dos hojas arriba y una
/// pantallita con el tiempo. Tocarlo abre el pomodoro.
class PomodoroTomato extends StatefulWidget {
  const PomodoroTomato(
      {super.key, required this.onTap, this.alwaysVisible = false});
  final VoidCallback onTap;

  /// En el widget de escritorio se ve aunque el pomodoro no haya empezado.
  final bool alwaysVisible;

  @override
  State<PomodoroTomato> createState() => _PomodoroTomatoState();
}

class _PomodoroTomatoState extends State<PomodoroTomato> {
  bool _hover = false;

  /// Tamaño del tomate (el dibujo es un poco más ancho que alto, como la
  /// imagen de referencia).
  static const _w = 124.0, _h = 120.0;

  @override
  Widget build(BuildContext context) {
    final pomo = Pomodoro.instance;
    return ListenableBuilder(
      listenable: pomo,
      builder: (context, _) {
        const colors = TomatoColors.original;
        final visible = pomo.active || widget.alwaysVisible;
        final paused = pomo.active && !pomo.running;
        final screen = _Tomato.screenRect(const Size(_w, _h));
        // Sin Tooltip: el tomate está por encima del Navigator (sin Overlay)
        // y un Tooltip ahí rompía la pantalla entera al pasar el ratón.
        return AnimatedSwitcher(
          duration: Anim.medium,
          transitionBuilder: (c, a) => ScaleTransition(
              scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
              child: FadeTransition(opacity: a, child: c)),
          child: !visible
              ? const SizedBox.shrink(key: ValueKey('sin-tomate'))
              : MouseRegion(
                  key: const ValueKey('tomate'),
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => setState(() => _hover = true),
                  onExit: (_) => setState(() => _hover = false),
                  child: GestureDetector(
                    onTap: widget.onTap,
                    child: AnimatedScale(
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOutBack,
                      scale: _hover ? 1.06 : 1,
                      child: SizedBox(
                        width: _w,
                        height: _h,
                        child: Stack(clipBehavior: Clip.none, children: [
                          // RepaintBoundary: el dibujo no se repinta cada
                          // segundo con los números.
                          const Positioned.fill(
                            child: RepaintBoundary(
                              child: CustomPaint(painter: _Tomato(colors)),
                            ),
                          ),
                          // Los números, centrados dentro de la pantalla.
                          Positioned.fromRect(
                            rect: screen,
                            child: Center(
                              child: Padding(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 6),
                                child: FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(_mmss(pomo.left),
                                      textAlign: TextAlign.center,
                                      style: TextStyle(
                                          decoration: TextDecoration.none,
                                          fontFamily: 'Roboto',
                                          color: colors.digits,
                                          fontSize: 21,
                                          height: 1.0,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.3,
                                          fontFeatures: const [
                                            FontFeature.tabularFigures()
                                          ])),
                                ),
                              ),
                            ),
                          ),
                          // En pausa: un icono de pausa encima del tomate.
                          Positioned(
                            right: -2,
                            top: 6,
                            child: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 260),
                              transitionBuilder: (c, a) => ScaleTransition(
                                  scale: CurvedAnimation(
                                      parent: a, curve: Curves.easeOutBack),
                                  child: FadeTransition(opacity: a, child: c)),
                              child: !paused
                                  ? const SizedBox.shrink(
                                      key: ValueKey('en-marcha'))
                                  : Container(
                                      key: const ValueKey('pausa'),
                                      width: 30,
                                      height: 30,
                                      decoration: BoxDecoration(
                                        color: colors.digits,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                            color: colors.screen, width: 2.5),
                                        boxShadow: [
                                          BoxShadow(
                                              color: Colors.black
                                                  .withValues(alpha: 0.2),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2)),
                                        ],
                                      ),
                                      child: Icon(Icons.pause_rounded,
                                          size: 18, color: colors.screen),
                                    ),
                            ),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
        );
      },
    );
  }
}

/// Colores del tomate: los de la imagen de referencia.
class TomatoColors {
  const TomatoColors(this.body, this.leaf, this.screen, this.digits);
  final Color body, leaf, screen, digits;

  /// Tomate rojo, hojas verde hoja, pantalla crema y números marrón oscuro.
  static const original = TomatoColors(Color(0xFFE05A4B), Color(0xFF88A65C),
      Color(0xFFFDF0DC), Color(0xFF5A3529));
}

/// El tomate de la imagen de referencia, plano y sin bordes: cuerpo ancho,
/// dos hojas redondeadas que salen del rabito y la pantalla con el tiempo.
/// Las coordenadas salen de medir la imagen (0..1 sobre su caja).
class _Tomato extends CustomPainter {
  const _Tomato(this.c);
  final TomatoColors c;

  /// La pantalla crema (para colocar los números justo dentro).
  static Rect screenRect(Size size) => Rect.fromLTRB(size.width * 0.164,
      size.height * 0.405, size.width * 0.836, size.height * 0.72);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    Offset p(double x, double y) => Offset(w * x, h * y);
    void cubic(Path path, Offset a, Offset b, Offset e) =>
        path.cubicTo(a.dx, a.dy, b.dx, b.dy, e.dx, e.dy);

    final body = Path()..moveTo(w * 0.505, h * 0.175);
    cubic(body, p(0.72, 0.14), p(1.0, 0.25), p(1.0, 0.54));
    cubic(body, p(1.0, 0.86), p(0.78, 1.0), p(0.5, 1.0));
    cubic(body, p(0.22, 1.0), p(0.0, 0.86), p(0.0, 0.55));
    cubic(body, p(0.0, 0.25), p(0.29, 0.14), p(0.505, 0.175));
    body.close();
    canvas.drawPath(body, Paint()..color = c.body);

    final leaf = Paint()..color = c.leaf;
    final left = Path()..moveTo(w * 0.506, h * 0.15);
    cubic(left, p(0.46, 0.02), p(0.33, -0.012), p(0.24, 0.008));
    cubic(left, p(0.19, 0.022), p(0.188, 0.08), p(0.22, 0.12));
    cubic(left, p(0.28, 0.20), p(0.40, 0.205), p(0.47, 0.215));
    cubic(left, p(0.49, 0.22), p(0.50, 0.23), p(0.506, 0.238));
    left.close();
    final right = Path()..moveTo(w * 0.506, h * 0.15);
    cubic(right, p(0.55, 0.03), p(0.63, -0.008), p(0.72, 0.004));
    cubic(right, p(0.765, 0.012), p(0.768, 0.048), p(0.742, 0.088));
    cubic(right, p(0.69, 0.16), p(0.61, 0.19), p(0.55, 0.205));
    cubic(right, p(0.53, 0.215), p(0.515, 0.228), p(0.506, 0.238));
    right.close();
    canvas.drawPath(left, leaf);
    canvas.drawPath(right, leaf);
    canvas.drawCircle(p(0.506, 0.22), w * 0.026, leaf);

    canvas.drawRRect(
        RRect.fromRectAndRadius(screenRect(size), Radius.circular(w * 0.093)),
        Paint()..color = c.screen);
  }

  @override
  bool shouldRepaint(_Tomato o) => o.c != c;
}

String _mmss(Duration d) {
  final s = d.inSeconds.clamp(0, 1 << 31);
  return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
}

/// El menú flotante del pomodoro: abierto o cerrado. Tocar el tomate (o la
/// opción del menú) lo abre y, si ya estaba abierto, lo cierra.
final pomodoroPanel = ValueNotifier<bool>(false);

Future<void> showPomodoro(BuildContext context) async =>
    pomodoroPanel.value = !pomodoroPanel.value;

/// Capa por encima de todas las pantallas con el tomate y su menú flotante.
/// Tiene su propio Overlay (para los tooltips) y Material (sin él los textos
/// salían con el subrayado amarillo de depuración).
class PomodoroLayer extends StatefulWidget {
  const PomodoroLayer({super.key});

  @override
  State<PomodoroLayer> createState() => _PomodoroLayerState();
}

class _PomodoroLayerState extends State<PomodoroLayer> {
  late final _entry = OverlayEntry(builder: (_) => const _PomodoroStack());

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        // En la ventanita de la nota rápida no sale el pomodoro.
        valueListenable: DesktopIntegration.instance.captureWindow,
        builder: (_, capturing, child) =>
            Offstage(offstage: capturing, child: child),
        child: Overlay(initialEntries: [_entry]),
      );
}

class _PomodoroStack extends StatelessWidget {
  const _PomodoroStack();

  @override
  Widget build(BuildContext context) {
    final pomo = Pomodoro.instance;
    return Material(
      type: MaterialType.transparency,
      child: ValueListenableBuilder<bool>(
        valueListenable: pomodoroPanel,
        builder: (context, open, _) => ListenableBuilder(
          listenable: pomo,
          builder: (context, _) {
            final narrow = MediaQuery.sizeOf(context).width < 420;
            // En el móvil no hay tomate: el tiempo va en la notificación.
            final tomato = defaultTargetPlatform != TargetPlatform.android;
            return Stack(children: [
              // Tocar fuera lo cierra.
              if (open)
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => pomodoroPanel.value = false,
                  ),
                ),
              Positioned(
                right: narrow ? 12 : 18,
                left: narrow ? 12 : null,
                bottom: pomo.active && tomato ? 146 : 18,
                child: SafeArea(
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 320),
                    reverseDuration: const Duration(milliseconds: 200),
                    switchInCurve: Curves.easeOutBack,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (c, a) => FadeTransition(
                      opacity: CurvedAnimation(
                          parent: a, curve: const Interval(0, 0.6)),
                      child: ScaleTransition(
                        scale: Tween(begin: 0.82, end: 1.0).animate(a),
                        alignment: Alignment.bottomRight,
                        child: c,
                      ),
                    ),
                    child: !open
                        ? const SizedBox.shrink(key: ValueKey('cerrado'))
                        : const _PomodoroPanel(key: ValueKey('abierto')),
                  ),
                ),
              ),
              if (tomato)
                Positioned(
                  right: 18,
                  bottom: 18,
                  child: SafeArea(
                    child: PomodoroTomato(
                        onTap: () =>
                            pomodoroPanel.value = !pomodoroPanel.value),
                  ),
                ),
            ]);
          },
        ),
      ),
    );
  }
}

class _PomodoroPanel extends StatelessWidget {
  const _PomodoroPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final h = MediaQuery.sizeOf(context).height;
    return Container(
      width: 330,
      constraints: BoxConstraints(maxHeight: h - 190),
      decoration: BoxDecoration(
        color: p.card,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: p.separator),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 28,
              spreadRadius: -6,
              offset: const Offset(0, 10)),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!,
        child: const SingleChildScrollView(child: _PomodoroSheet()),
      ),
    );
  }
}

class _PomodoroSheet extends StatelessWidget {
  const _PomodoroSheet();

  @override
  Widget build(BuildContext context) {
    final pomo = Pomodoro.instance;
    return ListenableBuilder(
      listenable: pomo,
      builder: (context, _) {
        final p = Palette.of(context);
        final focus = pomo.phase == PomodoroPhase.focus;
        final color = focus ? p.accent : const Color(0xFF2DD4A7);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Text(tr('Pomodoro'),
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800)),
                const SizedBox(width: 10),
                AnimatedSwitcher(
                  duration: Anim.medium,
                  child: Container(
                    key: ValueKey(focus),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      focus ? tr('Concentración') : tr('Descanso'),
                      style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w700,
                          fontSize: 12.5),
                    ),
                  ),
                ),
                const Spacer(),
                IconButton(
                  tooltip: tr('Cerrar'),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => pomodoroPanel.value = false,
                  icon: const Icon(Icons.close_rounded, size: 20),
                ),
              ]),
              const SizedBox(height: 10),
              SizedBox(
                width: 176,
                height: 176,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: pomo.progress),
                  duration: const Duration(milliseconds: 300),
                  builder: (context, v, _) => CustomPaint(
                    painter: _Ring(v, color, p.separator),
                    child: Center(
                      child: Text(_mmss(pomo.left),
                          style: const TextStyle(
                              fontSize: 40,
                              fontWeight: FontWeight.w800,
                              fontFeatures: [FontFeature.tabularFigures()])),
                    ),
                  ),
                ),
              ).animate().scale(
                  begin: const Offset(0.85, 0.85),
                  curve: Curves.easeOutBack,
                  duration: Anim.slow),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < pomo.roundsToLong; i++)
                    AnimatedContainer(
                      duration: Anim.medium,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i < pomo.rounds % pomo.roundsToLong ||
                                (pomo.rounds > 0 &&
                                    pomo.rounds % pomo.roundsToLong == 0)
                            ? color
                            : p.separator,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  IconButton(
                    tooltip: tr('Reiniciar'),
                    onPressed: pomo.reset,
                    icon: const Icon(Icons.replay_rounded),
                  ),
                  const SizedBox(width: 12),
                  Bouncy(
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: color,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 16),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: pomo.running ? pomo.pause : pomo.start,
                      icon: Icon(pomo.running
                          ? Icons.pause_rounded
                          : Icons.play_arrow_rounded),
                      label: Text(pomo.running ? tr('Pausar') : tr('Empezar'),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton(
                    tooltip: tr('Saltar'),
                    onPressed: pomo.skip,
                    icon: const Icon(Icons.skip_next_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                  trf('{0} min de concentración · {1} de descanso',
                      [pomo.focusMinutes, pomo.restMinutes]),
                  style: TextStyle(color: p.secondary, fontSize: 12.5)),
              const SizedBox(height: 6),
              const _PomodoroSettings(),
            ],
          ),
        );
      },
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring(this.value, this.color, this.track);
  final double value;
  final Color color, track;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(8, 8, size.width - 16, size.height - 16);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, base..color = track);
    canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value.clamp(0.0, 1.0), false,
        base..color = color);
  }

  @override
  bool shouldRepaint(_Ring old) => old.value != value || old.color != color;
}

// ------------------------------------------------------------ estadísticas

/// Datos de productividad de los últimos [days] días (hoy el último).
class ProductivityStats {
  ProductivityStats(this.days, this.done, this.created, this.focus,
      [this.doneTasks = const []]);
  final List<DateTime> days;
  final List<int> done, created, focus;

  /// Las tareas completadas en el periodo, la última primero.
  final List<Note> doneTasks;

  static Future<ProductivityStats> of(NotesRepository repo,
      {int days = 7, DateTime? now}) async {
    final today = now ?? DateTime.now();
    final list = [
      for (var i = days - 1; i >= 0; i--)
        DateTime(today.year, today.month, today.day - i)
    ];
    int at(DateTime utc) {
      final l = utc.toLocal();
      return list.indexOf(DateTime(l.year, l.month, l.day));
    }

    final done = List.filled(days, 0), created = List.filled(days, 0);
    final tasks = <Note>[];
    final seen = <String>{};
    for (final n in [...repo.notes, ...repo.completed]) {
      if (n.vault || !seen.add(n.id)) continue;
      final c = at(n.createdAt);
      if (c >= 0) created[c]++;
      final d = n.doneAt;
      if (n.done && d != null && at(d) >= 0) {
        done[at(d)]++;
        tasks.add(n);
      }
    }
    tasks.sort((a, b) => b.doneAt!.compareTo(a.doneAt!));
    final minutes = await Pomodoro.minutesByDay();
    final focus = [for (final d in list) minutes[Pomodoro._day(d)] ?? 0];
    return ProductivityStats(list, done, created, focus, tasks);
  }
}

Future<void> showProductivity(BuildContext context, NotesRepository repo) =>
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      constraints: BoxConstraints(
          maxWidth: 560, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      builder: (_) => _StatsSheet(repo: repo),
    );

class _StatsSheet extends StatefulWidget {
  const _StatsSheet({required this.repo});
  final NotesRepository repo;

  @override
  State<_StatsSheet> createState() => _StatsSheetState();
}

class _StatsSheetState extends State<_StatsSheet> {
  int _days = 7;
  ProductivityStats? _stats;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final s = await ProductivityStats.of(widget.repo, days: _days);
    if (mounted) setState(() => _stats = s);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final s = _stats;
    int sum(List<int> l) => l.fold(0, (a, b) => a + b);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(children: [
            Expanded(
              child: Text(tr('Productividad'),
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800)),
            ),
            SegmentedButton<int>(
              showSelectedIcon: false,
              segments: [
                ButtonSegment(value: 7, label: Text(tr('Semana'))),
                ButtonSegment(value: 30, label: Text(tr('Mes'))),
              ],
              selected: {_days},
              onSelectionChanged: (v) {
                setState(() => _days = v.first);
                _load();
              },
            ),
          ]),
          const SizedBox(height: 16),
          if (s == null)
            const Padding(
              padding: EdgeInsets.all(40),
              child: Center(child: CircularProgressIndicator()),
            )
          else ...[
            Row(children: [
              _Tile(Icons.task_alt_rounded, tr('Tareas hechas'),
                  '${sum(s.done)}', p.accent),
              const SizedBox(width: 10),
              _Tile(Icons.note_add_outlined, tr('Notas creadas'),
                  '${sum(s.created)}', const Color(0xFFFF8A3D)),
              const SizedBox(width: 10),
              _Tile(Icons.timer_outlined, tr('Concentración'),
                  _hours(sum(s.focus)), const Color(0xFF2DD4A7)),
            ]),
            const SizedBox(height: 22),
            _Bars(tr('Tareas hechas'), s.days, s.done, p.accent),
            _Bars(tr('Notas creadas'), s.days, s.created,
                const Color(0xFFFF8A3D)),
            _Bars(tr('Minutos de concentración'), s.days, s.focus,
                const Color(0xFF2DD4A7)),
            Text(tr('Tareas completadas'),
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: p.secondary)),
            const SizedBox(height: 6),
            if (s.doneTasks.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(tr('Aún no has completado tareas en este periodo.'),
                    style: TextStyle(color: p.secondary)),
              )
            else
              for (final (i, n) in s.doneTasks.take(40).indexed)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.check_circle_rounded, color: p.accent),
                  title: Text(n.title,
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                  trailing: Text(fechaMedia(n.doneAt!),
                      style: TextStyle(color: p.secondary, fontSize: 12)),
                )
                    .animate(delay: (25 * i.clamp(0, 15)).ms)
                    .fadeIn(duration: Anim.medium)
                    .slideX(begin: 0.05),
          ],
        ],
      ),
    );
  }

  static String _hours(int minutes) => minutes < 60
      ? '$minutes min'
      : '${minutes ~/ 60} h ${(minutes % 60).toString().padLeft(2, '0')}';
}

class _Tile extends StatelessWidget {
  const _Tile(this.icon, this.label, this.value, this.color);
  final IconData icon;
  final String label, value;
  final Color color;

  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(height: 8),
              Text(value,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w800)),
              Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12, color: Palette.secondary(context))),
            ],
          ),
        ).animate().fadeIn(duration: Anim.medium).slideY(begin: 0.15),
      );
}

/// Barras por día, que crecen al aparecer.
class _Bars extends StatelessWidget {
  const _Bars(this.title, this.days, this.values, this.color);
  final String title;
  final List<DateTime> days;
  final List<int> values;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final top = values.fold(0, math.max).clamp(1, 1 << 31);
    final p = Palette.of(context);
    final few = days.length <= 7;
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                  color: p.secondary)),
          const SizedBox(height: 8),
          SizedBox(
            height: 96,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < days.length; i++)
                  Expanded(
                    child: Tooltip(
                      message: '${days[i].day}/${days[i].month}: ${values[i]}',
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          TweenAnimationBuilder<double>(
                            tween: Tween(begin: 0, end: values[i] / top),
                            duration: Anim.slow,
                            curve: Curves.easeOutCubic,
                            builder: (_, v, __) => Container(
                              height: 4 + 70 * v,
                              margin: EdgeInsets.symmetric(
                                  horizontal: few ? 8 : 1.5),
                              decoration: BoxDecoration(
                                color: values[i] == 0
                                    ? p.separator
                                    : color.withValues(alpha: 0.85),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                          if (few) ...[
                            const SizedBox(height: 4),
                            Text(diaCorto(days[i]),
                                style: TextStyle(
                                    fontSize: 11, color: p.secondary)),
                          ],
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "L", "M"… del día.
String diaCorto(DateTime d) {
  const es = ['L', 'M', 'X', 'J', 'V', 'S', 'D'];
  const en = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
  return (appLanguage.code == 'en' ? en : es)[d.weekday - 1];
}
