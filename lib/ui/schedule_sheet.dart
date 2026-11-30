import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../data/notes_repository.dart';
import '../data/recurrence.dart';
import '../data/reminders.dart';
import '../models/note.dart';
import 'anim.dart';
import 'format.dart';
import 'note_color_sheet.dart';
import 'reminder_settings.dart';
import 'smooth_scroll.dart';
import 'theme.dart';
import 'urgency.dart';
import 'i18n.dart';

/// Hoja para poner las fechas de una nota temporal: un calendario pequeño
/// para marcar el día de inicio y el de fin, y una rueda para la hora.
Future<void> showScheduleSheet(
    BuildContext context, NotesRepository repo, String noteId,
    {DateTime? initialDue}) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    constraints: BoxConstraints(
        maxWidth: 520, maxHeight: MediaQuery.sizeOf(context).height * 0.9),
    builder: (_) =>
        _ScheduleSheet(repo: repo, noteId: noteId, initialDue: initialDue),
  );
}

enum _Edge { start, end }

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

/// Redondea a múltiplos de 5 min (lo exige la rueda de la hora).
DateTime _round5(DateTime x) {
  final m = (x.minute / 5).round() * 5;
  return DateTime(x.year, x.month, x.day, x.hour).add(Duration(minutes: m));
}

class _ScheduleSheet extends StatefulWidget {
  const _ScheduleSheet(
      {required this.repo, required this.noteId, this.initialDue});
  final NotesRepository repo;
  final String noteId;
  final DateTime? initialDue;

  @override
  State<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<_ScheduleSheet> {
  final _scroll = SmoothScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  late DateTime _start; // local
  late DateTime _end; // local
  _Edge _editing = _Edge.end;
  late DateTime _month;
  String? _repeat;
  bool _oneDay = false;
  bool _allDay = true;
  bool _checkable = false;
  int? _color;

  /// Avisos de esta tarea: null = los generales, vacío = ninguno.
  Set<int>? _alerts;

  @override
  void initState() {
    super.initState();
    final n = widget.repo.byId(widget.noteId);
    _repeat = n?.repeat;
    _checkable = n?.checkable ?? false;
    _color = n?.color;
    _alerts = n?.alerts;
    unawaited(Reminders.instance.loadPrefs().then((_) {
      if (mounted) setState(() {});
    }));
    // Nota nueva en el calendario: lo normal es un solo día. Un evento de
    // 12:00 a 13:00 también es de un día (con hora de inicio).
    _oneDay = n == null ||
        n.dueAt == null ||
        n.isSingleDay ||
        _d(n.periodStart.toLocal()) == _d(n.dueAt!.toLocal());
    // Sin hora clave salvo que la nota ya tenga una hora exacta.
    _allDay = n?.dueAt == null || n!.isAllDay;
    final now = DateTime.now();
    if (_allDay) {
      _start = _d(n?.remindAt?.toLocal() ?? now);
      _end = _d(n?.dueAt?.toLocal() ??
          widget.initialDue ??
          DateTime(now.year, now.month, now.day + 1));
      if (_end.isBefore(_start)) _start = _end;
    } else {
      _start = _round5(n?.remindAt?.toLocal() ?? now);
      _end = _round5(n!.dueAt!.toLocal());
      if (_end.isBefore(_start)) _end = _start.add(const Duration(hours: 1));
    }
    // Redondear puede pasar la hora al día siguiente.
    if (_oneDay) _start = _sameDayStart(_start);
    _month = DateTime(_end.year, _end.month);
  }

  DateTime get _current => _editing == _Edge.start ? _start : _end;

  /// En un solo día: el inicio en el día del fin, con su hora si la tiene y
  /// es anterior al fin; si no, el principio del día (sin hora de inicio).
  DateTime _sameDayStart(DateTime start) {
    final s =
        DateTime(_end.year, _end.month, _end.day, start.hour, start.minute);
    return _allDay || !s.isBefore(_end) ? _d(_end) : s;
  }

  /// ¿Tiene hora de inicio? (en un día, empezar a las 0:00 es no tenerla).
  bool get _hasStartTime => _start != _d(_start);

  void _setCurrent(DateTime v) {
    setState(() {
      if (_editing == _Edge.start) {
        _start = v;
        if (_oneDay && !_allDay && !_start.isBefore(_end)) {
          final later = _start.add(const Duration(hours: 1));
          _end = _d(later) == _d(_start)
              ? later
              : DateTime(_start.year, _start.month, _start.day, 23, 55);
          if (!_start.isBefore(_end)) _start = _d(_end);
        } else if (_end.isBefore(_start)) {
          _end = _allDay ? _start : _start.add(const Duration(hours: 1));
        }
      } else {
        _end = v;
        if (_oneDay) {
          // El inicio va con el fin; si el fin queda antes, el inicio pasa a
          // una hora antes (sin salirse del día).
          final keep = _sameDayStart(_start);
          if (_hasStartTime && keep == _d(_end) && _end != _d(_end)) {
            final back = _end.subtract(const Duration(hours: 1));
            _start = back.isBefore(_d(_end)) ? _d(_end) : back;
          } else {
            _start = keep;
          }
        } else if (_end.isBefore(_start)) {
          _start = _end;
        }
      }
    });
  }

  void _setOneDay(bool on) {
    setState(() {
      _oneDay = on;
      if (on) {
        _editing = _Edge.end;
        _start = _sameDayStart(_start);
        _month = DateTime(_end.year, _end.month);
      } else {
        final now = _allDay ? _d(DateTime.now()) : _round5(DateTime.now());
        _start = now.isBefore(_end) ? now : _end;
      }
    });
  }

  void _setAllDay(bool on) {
    setState(() {
      _allDay = on;
      if (on) {
        _start = _d(_start);
        _end = _d(_end);
        if (_end.isBefore(_start)) _start = _end;
      } else {
        // Hora por defecto al pasar a una hora exacta.
        _end = DateTime(_end.year, _end.month, _end.day, 20);
      }
    });
  }

  /// "Hoy, todo el día" · "3–8 dic · 6 días" (cambia con animación).
  String get _summary {
    String day(DateTime x) => fechaDia(x);
    String hm(DateTime x) => '${x.hour}:${x.minute.toString().padLeft(2, '0')}';
    if (_oneDay) {
      if (_allDay) return trf('{0}, todo el día', [day(_end)]);
      return _hasStartTime
          ? '${day(_end)}, ${hm(_start)} – ${hm(_end)}'
          : trf('{0} a las {1}', [day(_end), hm(_end)]);
    }
    final days = _d(_end).difference(_d(_start)).inDays + 1;
    return '${day(_start)} – ${day(_end)} · ${trn(days, '{0} día', '{0} días')}';
  }

  DateTime get _savedStart => _allDay ? _d(_start) : _start;
  DateTime get _savedEnd => _allDay ? Note.dayEnd(_end) : _end;

  void _pickDay(DateTime day) {
    if (_oneDay) {
      // Un día: el inicio y el fin se mueven juntos, con sus horas.
      setState(() {
        _end = DateTime(day.year, day.month, day.day, _end.hour, _end.minute);
        _start =
            DateTime(day.year, day.month, day.day, _start.hour, _start.minute);
      });
      return;
    }
    final c = _current;
    _setCurrent(DateTime(day.year, day.month, day.day, c.hour, c.minute));
    // Tras elegir el inicio, pasamos directamente a elegir el fin.
    if (_editing == _Edge.start) setState(() => _editing = _Edge.end);
  }

  /// Mantener pulsado y arrastrar en el calendario: de [a] a [b], varios días.
  void _pickRange(DateTime a, DateTime b) {
    if (a == b && _oneDay) return _pickDay(a);
    final (s, e) = a.isAfter(b) ? (b, a) : (a, b);
    setState(() {
      _oneDay = false;
      _editing = _Edge.end;
      _start = DateTime(s.year, s.month, s.day, _start.hour, _start.minute);
      _end = DateTime(e.year, e.month, e.day, _end.hour, _end.minute);
      if (_end.isBefore(_start)) _end = _start.add(const Duration(hours: 1));
    });
  }

  void _save() {
    widget.repo
        .setSchedule(widget.noteId, remindAt: _savedStart, dueAt: _savedEnd);
    widget.repo.setRepeat(widget.noteId, _repeat);
    widget.repo.setCheckable(widget.noteId, _checkable);
    widget.repo.setAlerts(widget.noteId, _alerts);
    if (_color != widget.repo.byId(widget.noteId)?.color) {
      widget.repo.setColorAll(widget.noteId, _color);
    }
    Reminders.instance.askPermission();
    Navigator.pop(context);
  }

  void _clear() {
    widget.repo.setSchedule(widget.noteId, remindAt: null, dueAt: null);
    widget.repo.setRepeat(widget.noteId, null);
    Navigator.pop(context);
  }

  /// Sube al elegir una hora rápida: la rueda se rehace en esa hora.
  int _wheelKey = 0;

  /// Abierta: 'avisos' o 'repetir' (una sola a la vez, como en TickTick).
  String? _open;

  void _toggle(String id) => setState(() => _open = _open == id ? null : id);

  List<(String?, String)> get _repeats => [
        (null, tr('Nunca')),
        (RepeatRule.daily.id, tr('Cada día')),
        (RepeatRule.weekdays.id, tr('Laborables')),
        (RepeatRule.weekly.id, tr('Cada semana')),
        (RepeatRule.monthly.id, tr('Cada mes')),
        (RepeatRule.yearly.id, tr('Cada año')),
      ];

  @override
  Widget build(BuildContext context) {
    final hadSchedule = widget.repo.byId(widget.noteId)?.dueAt != null;
    final accent = Palette.accent(context);
    final p = Palette.of(context);
    String hm(DateTime x) => '${x.hour}:${x.minute.toString().padLeft(2, '0')}';

    return SafeArea(
      child: SingleChildScrollView(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _stagger([
            Text(tr('Fechas'),
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
            const SizedBox(height: 10),
            _Hero(
              icon: _oneDay
                  ? (_allDay ? Icons.today_rounded : Icons.schedule_rounded)
                  : Icons.date_range_rounded,
              summary: _summary,
              end: _savedEnd,
            ),
            const SizedBox(height: 12),
            // Como TickTick: pestaña Un día / Varios días, calendario y debajo filas que solo se abren si hacen falta.
            _ModeSwitch(
              oneDay: _oneDay,
              onChanged: _setOneDay,
            ),
            AnimatedSize(
              duration: Anim.medium,
              curve: Anim.curve,
              alignment: Alignment.topCenter,
              child: _oneDay
                  ? const SizedBox(width: double.infinity, height: 10)
                  : Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: _EdgeCard(
                              label: tr('Empieza'),
                              icon: Icons.play_arrow_rounded,
                              value: _start,
                              allDay: _allDay,
                              active: _editing == _Edge.start,
                              color: accent.withValues(alpha: 0.75),
                              onTap: () => setState(() {
                                _editing = _Edge.start;
                                _month = DateTime(_start.year, _start.month);
                              }),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                            child: Icon(Icons.arrow_forward_rounded,
                                size: 18, color: Palette.secondary(context)),
                          ),
                          Expanded(
                            child: _EdgeCard(
                              label: tr('Termina'),
                              icon: Icons.flag_rounded,
                              value: _end,
                              allDay: _allDay,
                              active: _editing == _Edge.end,
                              color: accent,
                              onTap: () => setState(() {
                                _editing = _Edge.end;
                                _month = DateTime(_end.year, _end.month);
                              }),
                            ),
                          ),
                        ],
                      ).animate().fadeIn(duration: Anim.medium),
                    ),
            ),
            _MiniCalendar(
              month: _month,
              start: _d(_start),
              end: _d(_end),
              accent: accent,
              onMonth: (m) => setState(() => _month = m),
              onPick: _pickDay,
              onRange: _pickRange,
            ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.swipe_right_alt_rounded,
                      size: 15, color: p.secondary),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                        tr('Mantén pulsado y arrastra para elegir varios días'),
                        style: TextStyle(fontSize: 12, color: p.secondary)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            DecoratedBox(
              decoration: BoxDecoration(
                color: p.background,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(children: [
                _OptionRow(
                  icon: Icons.schedule_rounded,
                  title: tr('Hora'),
                  value: _allDay
                      ? tr('Todo el día')
                      : (_oneDay && !_hasStartTime
                          ? hm(_end)
                          : '${hm(_start)} – ${hm(_end)}'),
                  trailing:
                      Switch(value: !_allDay, onChanged: (v) => _setAllDay(!v)),
                  onTap: () => _setAllDay(!_allDay),
                  body: _allDay
                      ? null
                      : Column(children: [
                          // Un día con hora: se elige qué se ajusta, el
                          // inicio o el fin (cada uno con su hora).
                          if (_oneDay) ...[
                            Row(children: [
                              for (final (edge, label, icon) in [
                                (
                                  _Edge.start,
                                  tr('Empieza'),
                                  Icons.play_arrow_rounded
                                ),
                                (_Edge.end, tr('Termina'), Icons.flag_rounded),
                              ])
                                Expanded(
                                  child: Padding(
                                    padding: EdgeInsets.only(
                                        right: edge == _Edge.start ? 8 : 0),
                                    child: _TimeChip(
                                      label: label,
                                      icon: icon,
                                      time:
                                          edge == _Edge.start && !_hasStartTime
                                              ? tr('Sin hora')
                                              : hm(edge == _Edge.start
                                                  ? _start
                                                  : _end),
                                      active: _editing == edge,
                                      onTap: () =>
                                          setState(() => _editing = edge),
                                    ),
                                  ),
                                ),
                            ]),
                            const SizedBox(height: 10),
                          ],
                          _QuickTimes(
                            value: _current,
                            onPick: (h) {
                              _wheelKey++;
                              _setCurrent(DateTime(_current.year,
                                  _current.month, _current.day, h));
                            },
                          ),
                          const SizedBox(height: 8),
                          _TimeWheel(
                            key: ValueKey((_editing, _wheelKey)),
                            value: _current,
                            onChanged: (t) => _setCurrent(DateTime(
                                _current.year,
                                _current.month,
                                _current.day,
                                t.hour,
                                t.minute)),
                          ),
                        ]),
                ),
                _OptionRow(
                  icon: Icons.notifications_active_outlined,
                  title: tr('Avisos'),
                  value: _AlertsPicker.summary(_alerts, _allDay),
                  open: _open == 'avisos',
                  onTap: () => _toggle('avisos'),
                  body: _open != 'avisos'
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _AlertsPicker(
                              allDay: _allDay,
                              value: _alerts,
                              onChanged: (v) => setState(() => _alerts = v),
                            ),
                            TextButton.icon(
                              onPressed: () => showReminderSettings(context),
                              icon: const Icon(Icons.tune_rounded, size: 17),
                              label: Text(tr('Elegir cuándo avisarme')),
                            ),
                          ],
                        ),
                ),
                _OptionRow(
                  icon: Icons.repeat_rounded,
                  title: tr('Repetir'),
                  value: _repeats
                      .firstWhere((r) => r.$1 == _repeat,
                          orElse: () => _repeats.first)
                      .$2,
                  open: _open == 'repetir',
                  onTap: () => _toggle('repetir'),
                  body: _open != 'repetir'
                      ? null
                      : Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            for (final (id, label) in _repeats)
                              ChoiceChip(
                                label: Text(label),
                                selected: _repeat == id,
                                showCheckmark: false,
                                onSelected: (_) => setState(() {
                                  _repeat = id;
                                  _open = null;
                                }),
                              ),
                          ],
                        ),
                ),
                _OptionRow(
                  icon: Icons.palette_outlined,
                  title: tr('Color'),
                  value: _color == null
                      ? tr('Automático')
                      : tr(themeNoteColors
                          .firstWhere((c) => c.$2 == nearestThemeColor(_color!))
                          .$1),
                  open: _open == 'color',
                  onTap: () => _toggle('color'),
                  body: _open != 'color'
                      ? null
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (widget.repo.sameEvents(widget.noteId)
                                case final others when others.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Text(
                                    trf(
                                        'También cambia los otros {0} eventos «{1}».',
                                        [
                                          others.length,
                                          widget.repo.byId(widget.noteId)!.title
                                        ]),
                                    style: TextStyle(
                                        fontSize: 12.5,
                                        color: p.accent,
                                        fontWeight: FontWeight.w600)),
                              ),
                            NoteColorPicker(
                              value: _color,
                              onChanged: (c) => setState(() => _color = c),
                            ),
                          ],
                        ),
                ),
                _OptionRow(
                  icon: Icons.task_alt_rounded,
                  title: tr('Para completar'),
                  subtitle: _checkable
                      ? tr(
                          'Tarea: se marca como hecha y luego pasa a Completadas.')
                      : tr('Solo calendario: con avisos, sin completar.'),
                  trailing: Switch(
                      value: _checkable,
                      onChanged: (v) => setState(() => _checkable = v)),
                  onTap: () => setState(() => _checkable = !_checkable),
                  last: true,
                ),
              ]),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                if (hadSchedule)
                  TextButton.icon(
                    onPressed: _clear,
                    style: TextButton.styleFrom(
                        foregroundColor: Palette.secondary(context)),
                    icon: const Icon(Icons.event_busy_outlined, size: 18),
                    label: Text(tr('Quitar fechas')),
                  ),
                const Spacer(),
                Bouncy(
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 26, vertical: 14),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: Text(tr('Guardar'),
                        style: TextStyle(fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ]),
        ),
      ),
    );
  }

  /// Al abrir, cada parte entra un poco después de la anterior (subiendo y
  /// apareciendo); después ya no se repite.
  List<Widget> _stagger(List<Widget> children) => [
        for (final (i, c) in children.indexed)
          c
              .animate()
              .fadeIn(
                  delay: Duration(milliseconds: 25 * i),
                  duration: const Duration(milliseconds: 320))
              .slideY(
                  begin: 0.12,
                  delay: Duration(milliseconds: 25 * i),
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutCubic),
      ];
}

/// Resumen grande arriba: qué se ha elegido y cuánto falta (o desde cuándo
/// venció), en vivo. Cambia con un deslizamiento suave.
class _Hero extends StatefulWidget {
  const _Hero({required this.icon, required this.summary, required this.end});
  final IconData icon;
  final String summary;
  final DateTime end; // local

  @override
  State<_Hero> createState() => _HeroState();
}

class _HeroState extends State<_Hero> {
  // La cuenta atrás se refresca cada 30 s (un fotograma, nada más).
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  Widget _slide(Widget child, Object key) => AnimatedSwitcher(
        duration: Anim.medium,
        switchInCurve: Anim.curve,
        switchOutCurve: Curves.easeIn,
        layoutBuilder: (cur, prev) => Stack(
            alignment: Alignment.centerLeft,
            children: [...prev, if (cur != null) cur]),
        transitionBuilder: (c, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.45), end: Offset.zero)
                .animate(a),
            child: c,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(key), child: child),
      );

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final left = tiempoRestante(widget.end.toUtc());
    final overdue = widget.end.isBefore(DateTime.now());
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            p.accent.withValues(alpha: 0.20),
            p.accent.withValues(alpha: 0.07),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.accent.withValues(alpha: 0.25)),
      ),
      child: Row(children: [
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
          child: AnimatedSwitcher(
            duration: Anim.medium,
            transitionBuilder: (c, a) => RotationTransition(
              turns: Tween(begin: -0.15, end: 0.0).animate(a),
              child: ScaleTransition(scale: a, child: c),
            ),
            child: Icon(widget.icon,
                key: ValueKey(widget.icon), color: p.onAccent, size: 22),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              _slide(
                Text(_capitalize(widget.summary),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                widget.summary,
              ),
              const SizedBox(height: 2),
              _slide(
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                      overdue
                          ? Icons.local_fire_department_rounded
                          : Icons.timer_outlined,
                      size: 14,
                      color: overdue ? p.accent : p.secondary),
                  const SizedBox(width: 4),
                  Flexible(
                    child: Text(_capitalize(left),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: overdue ? p.accent : p.secondary)),
                  ),
                ]),
                left,
              ),
            ],
          ),
        ),
      ]),
    );
  }
}

String _capitalize(String s) =>
    s.isEmpty ? s : '${s[0].toUpperCase()}${s.substring(1)}';

/// "Un día / Varios días" con una píldora que se desliza al otro lado.
class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.oneDay, required this.onChanged});
  final bool oneDay;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    Widget option(bool value, IconData icon, String label) {
      final on = oneDay == value;
      final fg = on ? p.onAccent : p.secondary;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? null : () => onChanged(value),
          child: Center(
            child: AnimatedDefaultTextStyle(
              duration: Anim.medium,
              curve: Anim.curve,
              // Sobre el estilo heredado: si no, se pierde la letra de la app.
              style: DefaultTextStyle.of(context).style.copyWith(
                    fontSize: 14,
                    fontWeight: on ? FontWeight.w800 : FontWeight.w600,
                    color: fg,
                  ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                TweenAnimationBuilder<Color?>(
                  tween: ColorTween(end: fg),
                  duration: Anim.medium,
                  builder: (context, c, child) =>
                      Icon(icon, size: 18, color: c),
                ),
                const SizedBox(width: 6),
                Flexible(
                    child: Text(label,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
              ]),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(children: [
        AnimatedAlign(
          alignment: oneDay ? Alignment.centerLeft : Alignment.centerRight,
          duration: const Duration(milliseconds: 380),
          curve: Curves.easeOutBack,
          child: FractionallySizedBox(
            widthFactor: 0.5,
            heightFactor: 1,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.accent,
                borderRadius: BorderRadius.circular(11),
                boxShadow: [
                  BoxShadow(
                    color: p.accent.withValues(alpha: 0.35),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
            ),
          ),
        ),
        Row(children: [
          option(true, Icons.today_rounded, tr('Un día')),
          option(false, Icons.date_range_rounded, tr('Varios días')),
        ]),
      ]),
    );
  }
}

/// Horas rápidas encima de la rueda (la que coincide, resaltada).
class _QuickTimes extends StatelessWidget {
  const _QuickTimes({required this.value, required this.onPick});
  final DateTime value;
  final ValueChanged<int> onPick;

  static const _hours = [9, 12, 15, 18, 20];

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(children: [
      for (final (i, h) in _hours.indexed)
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
            child: Bouncy(
              pressedScale: 0.92,
              child: GestureDetector(
                onTap: () => onPick(h),
                child: AnimatedContainer(
                  duration: Anim.medium,
                  curve: Anim.curve,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: value.hour == h && value.minute == 0
                        ? p.accent
                        : p.background,
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Text('$h:00',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: value.hour == h && value.minute == 0
                              ? p.onAccent
                              : null)),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// "Empieza 12:00" / "Termina 13:00": cuál de las dos horas se ajusta.
class _TimeChip extends StatelessWidget {
  const _TimeChip({
    required this.label,
    required this.icon,
    required this.time,
    required this.active,
    required this.onTap,
  });
  final String label, time;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Bouncy(
      pressedScale: 0.96,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Anim.medium,
          curve: Anim.curve,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            color: active ? p.accent : p.card,
            borderRadius: BorderRadius.circular(14),
            border:
                Border.all(color: active ? p.accent : p.separator, width: 1.2),
          ),
          child: Row(children: [
            Icon(icon, size: 16, color: active ? p.onAccent : p.accent),
            const SizedBox(width: 6),
            Expanded(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: active ? p.onAccent : p.secondary)),
            ),
            AnimatedSwitcher(
              duration: Anim.fast,
              child: Text(time,
                  key: ValueKey(time),
                  style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: active ? p.onAccent : null)),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Fila de opciones (como los ajustes de iOS): icono, nombre, valor a la
/// derecha y, si hace falta, su contenido desplegado debajo.
class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.icon,
    required this.title,
    required this.onTap,
    this.value,
    this.subtitle,
    this.trailing,
    this.open,
    this.body,
    this.last = false,
  });
  final IconData icon;
  final String title;
  final VoidCallback onTap;
  final String? value;
  final String? subtitle;
  final Widget? trailing;

  /// Con valor: fila que se despliega (con una flecha que gira).
  final bool? open;
  final Widget? body;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: EdgeInsets.fromLTRB(12, 8, trailing == null ? 12 : 4, 8),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.13),
                    borderRadius: BorderRadius.circular(9),
                  ),
                  child: Icon(icon, size: 17, color: p.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (subtitle != null)
                        AnimatedSwitcher(
                          duration: Anim.fast,
                          child: Text(subtitle!,
                              key: ValueKey(subtitle),
                              style:
                                  TextStyle(fontSize: 12, color: p.secondary)),
                        ),
                    ],
                  ),
                ),
                if (value != null)
                  ConstrainedBox(
                    // El título se queda el resto: el interruptor, a la derecha.
                    constraints: const BoxConstraints(maxWidth: 150),
                    child: AnimatedSwitcher(
                      duration: Anim.fast,
                      child: Text(value!,
                          key: ValueKey(value),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: TextStyle(
                              color: p.secondary,
                              fontWeight: FontWeight.w600,
                              fontSize: 13.5)),
                    ),
                  ),
                if (trailing != null)
                  trailing!
                else if (open != null) ...[
                  const SizedBox(width: 4),
                  AnimatedRotation(
                    turns: open! ? 0.25 : 0,
                    duration: Anim.medium,
                    curve: Anim.curve,
                    child: Icon(Icons.chevron_right_rounded,
                        size: 20, color: p.secondary),
                  ),
                ],
              ]),
            ),
          ),
        ),
        AnimatedSize(
          duration: Anim.medium,
          curve: Anim.curve,
          alignment: Alignment.topCenter,
          child: body == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: body!.animate().fadeIn(duration: Anim.medium),
                ),
        ),
        if (!last)
          Divider(height: 1, thickness: 1, indent: 54, color: p.separator),
      ],
    );
  }
}

/// Avisos de la tarea, como en TickTick o Todoist: varios a la vez con un
/// toque, "Por defecto" (lo de Ajustes → Avisos) o "Sin avisos".
class _AlertsPicker extends StatelessWidget {
  const _AlertsPicker(
      {required this.allDay, required this.value, required this.onChanged});
  final bool allDay;
  final Set<int>? value;
  final ValueChanged<Set<int>?> onChanged;

  static const _timed = [
    (0, 'A la hora'),
    (5, '5 min antes'),
    (15, '15 min antes'),
    (30, '30 min antes'),
    (60, '1 h antes'),
    (120, '2 h antes'),
    (1440, '1 día antes'),
    (2880, '2 días antes'),
    (10080, '1 semana antes'),
  ];
  static const _days = [
    (0, 'El mismo día'),
    (1440, '1 día antes'),
    (2880, '2 días antes'),
    (10080, '1 semana antes'),
  ];

  /// "Por defecto" · "3 avisos" · "Sin avisos" (va en la fila de Avisos).
  static String summary(Set<int>? v, bool allDay) {
    final prefs = Reminders.instance.prefs;
    if (v == null) return tr('Por defecto');
    if (v.isEmpty) return tr('Sin avisos');
    if (allDay && v.length == 1) {
      return trf('A las {0}',
          ['${prefs.hour}:${prefs.minute.toString().padLeft(2, '0')}']);
    }
    return trn(v.length, '{0} aviso', '{0} avisos');
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final v = value;
    final options = allDay ? _days : _timed;
    void toggle(int m) {
      final next = {...?v}..remove(-1);
      if (!next.remove(m)) next.add(m);
      // Sin ninguno elegido, vuelven los avisos generales.
      onChanged(next.isEmpty ? null : next);
    }

    Widget chip(String label, bool on, VoidCallback onTap, {IconData? icon}) =>
        Bouncy(
          pressedScale: 0.93,
          child: AnimatedContainer(
            duration: Anim.medium,
            curve: Anim.curve,
            decoration: BoxDecoration(
              color: on ? p.accent.withValues(alpha: 0.14) : p.background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                  color:
                      on ? p.accent.withValues(alpha: 0.6) : Colors.transparent,
                  width: 1.3),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: onTap,
              child: Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: on ? p.accent : p.secondary),
                    const SizedBox(width: 5),
                  ],
                  Text(label,
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
                          color: on ? p.accent : null)),
                ]),
              ),
            ),
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(spacing: 6, runSpacing: 6, children: [
          chip(tr('Por defecto'), v == null, () => onChanged(null),
              icon: Icons.auto_mode_rounded),
          for (final (m, label) in options)
            chip(tr(label), v?.contains(m) ?? false, () => toggle(m)),
          chip(tr('Sin avisos'), v != null && v.isEmpty, () => onChanged({}),
              icon: Icons.notifications_off_outlined),
        ]),
      ],
    );
  }
}

class _EdgeCard extends StatelessWidget {
  const _EdgeCard({
    required this.label,
    required this.icon,
    required this.value,
    required this.allDay,
    required this.active,
    required this.color,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final DateTime value;
  final bool allDay;
  final bool active;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final d = value;
    final fecha = '${d.day} ${tr(mesesNombre[d.month - 1]).substring(0, 3)}';
    final hora = allDay
        ? tr('Todo el día')
        : '${d.hour}:${d.minute.toString().padLeft(2, '0')}';
    return Bouncy(
      pressedScale: 0.97,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: Anim.medium,
          curve: Anim.curve,
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: active
                ? color.withValues(alpha: 0.12)
                : Palette.background(context),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
                color: active ? color : Colors.transparent, width: 1.5),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(icon, size: 15, color: color),
                  const SizedBox(width: 4),
                  Text(label.toUpperCase(),
                      style: TextStyle(
                          fontSize: 10.5,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w700,
                          color: Palette.secondary(context))),
                ],
              ),
              const SizedBox(height: 6),
              Text(fecha,
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w800)),
              AnimatedSwitcher(
                duration: Anim.medium,
                child: Text(hora,
                    key: ValueKey(allDay),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: active ? color : Palette.secondary(context))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Calendario compacto con el rango inicio→fin resaltado: los días
/// reaccionan al pasar el ratón, el cambio de mes se desliza y la franja del
/// rango tiene los extremos redondeados.
class _MiniCalendar extends StatefulWidget {
  const _MiniCalendar({
    required this.month,
    required this.start,
    required this.end,
    required this.accent,
    required this.onMonth,
    required this.onPick,
    required this.onRange,
  });

  final DateTime month;
  final DateTime start;
  final DateTime end;
  final Color accent;
  final void Function(DateTime) onMonth;
  final void Function(DateTime) onPick;
  final void Function(DateTime from, DateTime to) onRange;

  @override
  State<_MiniCalendar> createState() => _MiniCalendarState();
}

class _MiniCalendarState extends State<_MiniCalendar> {
  DateTime? _hover;
  int _direction = 1; // 1 = mes siguiente, -1 = anterior
  DateTime? _anchor, _dragged; // arrastre: día donde empezó y el último

  @override
  void didUpdateWidget(_MiniCalendar old) {
    super.didUpdateWidget(old);
    if (old.month != widget.month) {
      _direction = widget.month.isAfter(old.month) ? 1 : -1;
    }
  }

  Widget _navButton(IconData icon, VoidCallback? onTap, String tip) {
    final p = Palette.of(context);
    return Tooltip(
      message: tip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Icon(icon,
                size: 20,
                color: onTap == null
                    ? p.secondary.withValues(alpha: 0.3)
                    : p.secondary),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final month = widget.month;
    final range = calendarRange();
    final firstMonth = DateTime(range.first.year, range.first.month);
    final lastMonth = DateTime(range.last.year, range.last.month);
    final canPrev = month.isAfter(firstMonth);
    final canNext = month.isBefore(lastMonth);
    final name = tr(mesesNombre[month.month - 1]);

    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const SizedBox(width: 6),
              Expanded(
                child: AnimatedSwitcher(
                  duration: Anim.medium,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(
                      position: Tween(
                              begin: Offset(0.15 * _direction, 0),
                              end: Offset.zero)
                          .animate(a),
                      child: c,
                    ),
                  ),
                  layoutBuilder: (cur, prev) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...prev, if (cur != null) cur]),
                  child: Text(
                    '${name[0].toUpperCase()}${name.substring(1)} ${month.year}',
                    key: ValueKey(month),
                    style: const TextStyle(
                        fontSize: 15.5, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              _navButton(
                  Icons.chevron_left_rounded,
                  canPrev
                      ? () =>
                          widget.onMonth(DateTime(month.year, month.month - 1))
                      : null,
                  tr('Mes anterior')),
              _navButton(
                  Icons.chevron_right_rounded,
                  canNext
                      ? () =>
                          widget.onMonth(DateTime(month.year, month.month + 1))
                      : null,
                  tr('Mes siguiente')),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final (i, d) in diasIniciales.indexed)
                Expanded(
                  child: Center(
                    child: Text(d,
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: p.secondary
                                .withValues(alpha: i >= 5 ? 0.6 : 1))),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRect(
            child: AnimatedSwitcher(
              duration: Anim.medium,
              switchInCurve: Anim.curve,
              switchOutCurve: Curves.easeIn,
              transitionBuilder: (c, a) {
                final incoming = c.key == ValueKey(month);
                return FadeTransition(
                  opacity: a,
                  child: SlideTransition(
                    position: Tween(
                      begin: Offset((incoming ? 0.25 : -0.25) * _direction, 0),
                      end: Offset.zero,
                    ).animate(a),
                    child: c,
                  ),
                );
              },
              layoutBuilder: (cur, prev) =>
                  Stack(children: [...prev, if (cur != null) cur]),
              child: KeyedSubtree(
                key: ValueKey(month),
                child: _grid(context, month, range),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _grid(BuildContext context, DateTime month,
      ({DateTime first, DateTime last}) range) {
    final p = Palette.of(context);
    final accent = widget.accent;
    final start = widget.start;
    final end = widget.end;
    final first = DateTime(month.year, month.month, 1);
    final gridStart = first.subtract(Duration(days: first.weekday - 1));
    final today = _d(DateTime.now());
    final rangeColor = accent.withValues(alpha: 0.14);

    Widget cell(DateTime day, int column) {
      final inMonth = day.month == month.month;
      final inWindow =
          !day.isBefore(_d(range.first)) && !day.isAfter(_d(range.last));
      final isStart = day == start;
      final isEnd = day == end;
      final inRange = !day.isBefore(start) && !day.isAfter(end);
      final edge = isStart || isEnd;
      final hover = _hover == day && inWindow && !edge;
      // La franja se redondea en los extremos del rango y al principio y
      // fin de cada semana.
      final roundLeft = isStart || column == 0;
      final roundRight = isEnd || column == 6;
      return MouseRegion(
        cursor: inWindow ? SystemMouseCursors.click : SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hover = day),
        onExit: (_) {
          if (_hover == day) setState(() => _hover = null);
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: inWindow ? () => widget.onPick(day) : null,
          child: SizedBox(
            height: 40,
            child: Stack(
              alignment: Alignment.center,
              children: [
                if (inRange && start != end)
                  Positioned.fill(
                    top: 4,
                    bottom: 4,
                    left: isStart ? 6 : 0,
                    right: isEnd ? 6 : 0,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: rangeColor,
                        borderRadius: BorderRadius.horizontal(
                          left: Radius.circular(roundLeft ? 16 : 0),
                          right: Radius.circular(roundRight ? 16 : 0),
                        ),
                      ),
                    ),
                  ),
                AnimatedScale(
                  scale: hover ? 1.08 : 1,
                  duration: Anim.fast,
                  curve: Anim.curve,
                  child: AnimatedContainer(
                    duration: Anim.fast,
                    curve: Anim.curve,
                    width: 32,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: edge
                          ? accent
                          : (hover
                              ? accent.withValues(alpha: 0.16)
                              : Colors.transparent),
                      shape: BoxShape.circle,
                      border: day == today && !edge
                          ? Border.all(color: accent, width: 1.3)
                          : null,
                      boxShadow: edge
                          ? [
                              BoxShadow(
                                color: accent.withValues(alpha: 0.35),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              )
                            ]
                          : null,
                    ),
                    child: Text(
                      '${day.day}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: edge || day == today
                            ? FontWeight.w800
                            : FontWeight.w500,
                        color: edge
                            ? p.onAccent
                            : (!inWindow
                                ? p.secondary.withValues(alpha: 0.25)
                                : (inMonth
                                    ? null
                                    : p.secondary.withValues(alpha: 0.5))),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Mantener pulsado y arrastrar: el día bajo el dedo (o el ratón).
    DateTime? dayAt(Offset o, double width) {
      final col = (o.dx / (width / 7)).floor().clamp(0, 6);
      final row = (o.dy / 40).floor().clamp(0, 5);
      final day = DateTime(
          gridStart.year, gridStart.month, gridStart.day + row * 7 + col);
      return day.isBefore(_d(range.first)) || day.isAfter(_d(range.last))
          ? null
          : day;
    }

    void dragTo(DateTime? day) {
      if (day == null || day == _dragged || _anchor == null) return;
      _dragged = day;
      HapticFeedback.selectionClick();
      widget.onRange(_anchor!, day);
    }

    return LayoutBuilder(
      builder: (context, box) => GestureDetector(
        onLongPressStart: (e) {
          _anchor = _dragged = dayAt(e.localPosition, box.maxWidth);
          if (_anchor == null) return;
          HapticFeedback.mediumImpact();
          widget.onRange(_anchor!, _anchor!);
        },
        onLongPressMoveUpdate: (e) =>
            dragTo(dayAt(e.localPosition, box.maxWidth)),
        onLongPressEnd: (_) => _anchor = _dragged = null,
        child: _weeks(gridStart, cell),
      ),
    );
  }

  Widget _weeks(DateTime gridStart, Widget Function(DateTime, int) cell) {
    return Column(
      children: [
        for (var w = 0; w < 6; w++)
          Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: cell(
                      DateTime(gridStart.year, gridStart.month,
                          gridStart.day + w * 7 + i),
                      i),
                ),
            ],
          ),
      ],
    );
  }
}

/// Selector de hora tipo rueda (24 h, de 5 en 5 minutos). Dos columnas
/// que giran sin fin; con la rueda del ratón el giro se anima suavemente
/// en vez de saltar.
class _TimeWheel extends StatefulWidget {
  const _TimeWheel({super.key, required this.value, required this.onChanged});
  final DateTime value;
  final void Function(DateTime) onChanged;

  @override
  State<_TimeWheel> createState() => _TimeWheelState();
}

class _TimeWheelState extends State<_TimeWheel> {
  static const _itemExtent = 40.0;
  late final FixedExtentScrollController _hours;
  late final FixedExtentScrollController _minutes;

  @override
  void initState() {
    super.initState();
    final v = _round5(widget.value);
    // Índices lejos del 0 para poder girar hacia arriba sin tope.
    _hours = FixedExtentScrollController(initialItem: 24 * 50 + v.hour);
    _minutes =
        FixedExtentScrollController(initialItem: 12 * 50 + v.minute ~/ 5);
  }

  @override
  void dispose() {
    _hours.dispose();
    _minutes.dispose();
    super.dispose();
  }

  void _emit() {
    final h = _hours.selectedItem % 24;
    final m = (_minutes.selectedItem % 12) * 5;
    final v = widget.value;
    widget.onChanged(DateTime(v.year, v.month, v.day, h, m));
  }

  Widget _column(FixedExtentScrollController c, int count, int step) {
    final fg = Theme.of(context).colorScheme.onSurface;
    return _SmoothWheel(
      controller: c,
      child: ListWheelScrollView.useDelegate(
        controller: c,
        itemExtent: _itemExtent,
        diameterRatio: 1.6,
        perspective: 0.004,
        squeeze: 1.05,
        physics: const FixedExtentScrollPhysics(),
        onSelectedItemChanged: (_) => _emit(),
        childDelegate: ListWheelChildLoopingListDelegate(
          children: [
            for (var i = 0; i < count; i++)
              Center(
                child: Text((i * step).toString().padLeft(2, '0'),
                    style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: fg)),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      height: 136,
      decoration: BoxDecoration(
        color: p.background,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Franja de la hora elegida.
          Container(
            height: _itemExtent,
            margin: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          Row(
            children: [
              const Spacer(),
              SizedBox(width: 70, child: _column(_hours, 24, 1)),
              Text(':',
                  style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: p.secondary)),
              SizedBox(width: 70, child: _column(_minutes, 12, 5)),
              const Spacer(),
            ],
          ),
        ],
      ),
    );
  }
}

/// Recoge la rueda del ratón sobre una columna y la gira con animación
/// (los pasos seguidos se acumulan), en vez del salto por defecto.
class _SmoothWheel extends StatefulWidget {
  const _SmoothWheel({required this.controller, required this.child});
  final FixedExtentScrollController controller;
  final Widget child;

  @override
  State<_SmoothWheel> createState() => _SmoothWheelState();
}

class _SmoothWheelState extends State<_SmoothWheel> {
  int? _target;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        widget.child,
        // Encima de la rueda para recibir el evento antes que ella (los
        // arrastres siguen llegando a la rueda).
        Positioned.fill(
          child: Listener(
            behavior: HitTestBehavior.translucent,
            onPointerSignal: (e) {
              if (e is! PointerScrollEvent) return;
              GestureBinding.instance.pointerSignalResolver.register(e, (ev) {
                final dy = (ev as PointerScrollEvent).scrollDelta.dy;
                if (dy == 0) return;
                final c = widget.controller;
                final from = _target ?? c.selectedItem;
                final target = from + (dy > 0 ? 1 : -1);
                _target = target;
                c
                    .animateToItem(target,
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic)
                    .whenComplete(() {
                  if (_target == target) _target = null;
                });
              });
            },
          ),
        ),
      ],
    );
  }
}
