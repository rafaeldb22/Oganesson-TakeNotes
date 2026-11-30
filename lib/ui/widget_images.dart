import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/note.dart';
import 'calendar_widget_image.dart' show WidgetTaskRow;
import 'format.dart';
import 'i18n.dart';
import 'theme.dart';
import 'time_grid.dart' show activeOnDay, noteShade;
import 'urgency.dart';

/// Contenidos de los widgets de Android que se dibujan como imagen (igual
/// que el del calendario): Tareas, Próxima tarea y Notas fijadas. Solo usan
/// widgets simples (sin animaciones ni Material) porque se pintan fuera de
/// pantalla.

/// Una imagen de widget: tamaño lógico en el que se dibuja y clave con la
/// que se guarda (la lee el proveedor de Kotlin).
class WidgetImageSpec {
  const WidgetImageSpec(this.key, this.size);
  final String key;
  final Size size;
}

class WidgetSpecs {
  static const tareasS = WidgetImageSpec('tareas_img_s', Size(170, 170));
  static const tareasM = WidgetImageSpec('tareas_img_m', Size(360, 180));
  static const tareasL = WidgetImageSpec('tareas_img_l', Size(360, 380));
  static const proximaW = WidgetImageSpec('proxima_img_w', Size(260, 110));
  static const proximaS = WidgetImageSpec('proxima_img_s', Size(180, 180));
  static const fijadasM = WidgetImageSpec('fijadas_img_m', Size(360, 180));
  static const fijadasL = WidgetImageSpec('fijadas_img_l', Size(360, 380));
  static const semanaM = WidgetImageSpec('semana_img_m', Size(360, 180));
  static const semanaL = WidgetImageSpec('semana_img_l', Size(360, 380));
}

DateTime _d(DateTime x) => DateTime(x.year, x.month, x.day);

/// Tarjeta base de los widgets: fondo del tema y esquinas redondeadas.
Widget _card(NotasColors colors, Widget child,
        {EdgeInsets padding = const EdgeInsets.fromLTRB(14, 12, 14, 10)}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Container(
        padding: padding,
        decoration: BoxDecoration(
          color: colors.card,
          borderRadius: BorderRadius.circular(22),
        ),
        child: child,
      ),
    );

Widget _header(String title, String? trailing, Color fg, NotasColors colors,
        {IconData? icon}) =>
    Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: colors.accent),
          const SizedBox(width: 5),
        ],
        Expanded(
          child: Text(title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: fg, fontSize: 13, fontWeight: FontWeight.w800)),
        ),
        if (trailing != null)
          Text(trailing,
              style: TextStyle(
                  color: colors.accent,
                  fontSize: 11,
                  fontWeight: FontWeight.w800)),
      ],
    );

Color _fg(bool dark) => dark ? Colors.white : const Color(0xFF151515);

// ------------------------------------------------------------- Tareas

/// Widget "Tareas": las de hoy primero y después las próximas, con su
/// mecha. Se adapta al alto disponible (mete tantas filas como quepan).
class TasksWidgetImage extends StatelessWidget {
  const TasksWidgetImage({
    super.key,
    required this.notes,
    required this.colors,
    required this.dark,
  });

  final List<Note> notes; // temporales sin completar
  final NotasColors colors;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = _fg(dark);
    final today = _d(DateTime.now());
    final pending = notes.toList()
      ..sort((a, b) => a.dueAt!.compareTo(b.dueAt!));
    bool activeToday(Note n) =>
        !today.isBefore(_d(n.periodStart.toLocal())) &&
        !today.isAfter(_d(n.dueAt!.toLocal()));
    final todays = pending.where(activeToday).toList();
    final rest = pending.where((n) => !activeToday(n)).toList();

    return _card(
      colors,
      LayoutBuilder(builder: (context, c) {
        const rowH = 39.0, headH = 24.0, labelH = 16.0;
        var room = c.maxHeight - headH;
        final rows = <Widget>[];
        Widget label(String t) => Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(t.toUpperCase(),
                  style: TextStyle(
                      color: colors.secondary,
                      fontSize: 8.5,
                      letterSpacing: 0.8,
                      fontWeight: FontWeight.w800)),
            );
        void addRows(List<Note> list) {
          for (final n in list) {
            if (room < rowH) return;
            rows.add(Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: WidgetTaskRow(note: n, fg: fg, colors: colors),
            ));
            room -= rowH;
          }
        }

        if (pending.isEmpty) {
          rows.add(Expanded(
            child: Center(
              child: Text(tr('Sin tareas pendientes'),
                  style: TextStyle(color: colors.secondary, fontSize: 11)),
            ),
          ));
        } else {
          if (todays.isEmpty) {
            rows.add(Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Text(tr('Nada para hoy'),
                  style: TextStyle(color: colors.secondary, fontSize: 10.5)),
            ));
            room -= labelH;
          }
          addRows(todays);
          if (rest.isNotEmpty && room >= rowH + labelH) {
            rows.add(label(tr('Próximas')));
            room -= labelH;
            addRows(rest);
          }
        }
        return ClipRect(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(tr('Tareas'), '${pending.length}', fg, colors,
                  icon: Icons.task_alt_rounded),
              const SizedBox(height: 8),
              ...rows,
            ],
          ),
        );
      }),
    );
  }
}

// ------------------------------------------------------ Próxima tarea

/// Widget "Próxima tarea": la que vence antes, con una cuenta atrás grande
/// y su mecha.
class NextTaskWidgetImage extends StatelessWidget {
  const NextTaskWidgetImage({
    super.key,
    required this.note,
    required this.colors,
    required this.dark,
    required this.wide,
  });

  final Note? note;
  final NotasColors colors;
  final bool dark;

  /// true = 2x1 (apaisado), false = 2x2.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final fg = _fg(dark);
    final n = note;
    if (n == null) {
      return _card(
        colors,
        Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.celebration_rounded, color: colors.accent, size: 26),
            const SizedBox(height: 6),
            Text(tr('Sin tareas pendientes'),
                textAlign: TextAlign.center,
                style: TextStyle(color: colors.secondary, fontSize: 12)),
          ],
        ),
      );
    }
    final stops = fusePalette(n.color);
    final p = n.progress();
    final color = readableOn(n.isOverdue() ? stops.last : paletteAt(stops, p),
        light: !dark);
    final remaining = tiempoNota(n);

    final bar = ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: wide ? 6 : 7,
        child: Stack(
          children: [
            Container(color: colors.secondary.withValues(alpha: 0.2)),
            FractionallySizedBox(
              widthFactor: p.clamp(0.04, 1.0),
              child: Container(
                decoration:
                    BoxDecoration(gradient: LinearGradient(colors: stops)),
              ),
            ),
          ],
        ),
      ),
    );

    return _card(
      colors,
      padding: EdgeInsets.fromLTRB(14, wide ? 10 : 14, 14, wide ? 10 : 14),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_fire_department_rounded, size: 13, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(tr('Próxima tarea').toUpperCase(),
                    maxLines: 1,
                    style: TextStyle(
                        color: colors.secondary,
                        fontSize: 8.5,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.w800)),
              ),
              Text(fechaNota(n),
                  style: TextStyle(color: colors.secondary, fontSize: 9)),
            ],
          ),
          SizedBox(height: wide ? 4 : 8),
          Text(n.title,
              maxLines: wide ? 1 : 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: fg,
                  fontSize: wide ? 14 : 15,
                  fontWeight: FontWeight.w700,
                  height: 1.15)),
          const Spacer(),
          Text(remaining,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: color,
                  fontSize: wide ? 16 : 20,
                  fontWeight: FontWeight.w800)),
          if (n.showsBar()) ...[
            SizedBox(height: wide ? 5 : 8),
            bar,
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------ Notas fijadas

/// Widget "Notas fijadas": título y comienzo de las notas fijadas (o de
/// las más recientes si no hay ninguna fijada).
class PinnedWidgetImage extends StatelessWidget {
  const PinnedWidgetImage({
    super.key,
    required this.notes,
    required this.pinned,
    required this.colors,
    required this.dark,
  });

  final List<Note> notes;

  /// true si [notes] son las fijadas; false si son las recientes.
  final bool pinned;
  final NotasColors colors;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    final fg = _fg(dark);
    return _card(
      colors,
      LayoutBuilder(builder: (context, c) {
        const rowH = 40.0, headH = 26.0;
        final fit = ((c.maxHeight - headH) / rowH).floor().clamp(1, 20);
        final shown = notes.take(fit).toList();
        return ClipRect(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(pinned ? tr('Fijadas') : tr('Recientes'),
                  '${notes.length}', fg, colors,
                  icon:
                      pinned ? Icons.push_pin_rounded : Icons.history_rounded),
              const SizedBox(height: 8),
              if (shown.isEmpty)
                Expanded(
                  child: Center(
                    child: Text(tr('Sin notas todavía'),
                        style:
                            TextStyle(color: colors.secondary, fontSize: 11)),
                  ),
                )
              else
                for (final (i, n) in shown.indexed) ...[
                  if (i > 0)
                    Container(
                        height: 1,
                        margin: const EdgeInsets.only(bottom: 5),
                        color: colors.separator.withValues(alpha: 0.6)),
                  SizedBox(
                    height: rowH - 6,
                    child: Row(
                      children: [
                        Container(
                          width: 3,
                          height: 26,
                          margin: const EdgeInsets.only(right: 8),
                          decoration: BoxDecoration(
                            color: n.color != null
                                ? themedNoteColor(n.color!)
                                : colors.accent.withValues(alpha: 0.6),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(n.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                      color: fg,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700)),
                              if (n.hasPreview)
                                Text(n.preview,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                        color: colors.secondary, fontSize: 10)),
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(fechaCorta(n.updatedAt),
                            style: TextStyle(
                                color: colors.secondary, fontSize: 9)),
                      ],
                    ),
                  ),
                ],
            ],
          ),
        );
      }),
    );
  }
}

// ------------------------------------------------------------- Semana

/// Widget "Semana": de lunes a domingo en columnas, hoy resaltado, y en cada
/// día sus eventos y tareas como pastillas del color que tienen en el
/// calendario (primero los de todo el día, después por hora).
class WeekWidgetImage extends StatelessWidget {
  const WeekWidgetImage({
    super.key,
    required this.notes,
    required this.colors,
    required this.dark,
    this.now,
  });

  final List<Note> notes; // las del calendario
  final NotasColors colors;
  final bool dark;
  final DateTime? now;

  /// Lo de [day], ordenado: todo el día y varios días primero, después por
  /// hora.
  static List<Note> itemsOn(List<Note> notes, DateTime day) {
    final list = [
      for (final n in notes)
        if (n.dueAt != null && !n.deleted && activeOnDay(n, day)) n
    ];
    // Lo que empieza ese día a una hora va por su hora de inicio; lo de todo
    // el día o lo que viene de días anteriores, arriba.
    int key(Note n) {
      final s = n.periodStart.toLocal();
      final sameDay =
          s.year == day.year && s.month == day.month && s.day == day.day;
      return n.isAllDay || !sameDay ? -1 : s.hour * 60 + s.minute;
    }

    list.sort((a, b) => key(a).compareTo(key(b)));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final fg = _fg(dark);
    final today = _d(now ?? DateTime.now());
    final monday = today.subtract(Duration(days: today.weekday - 1));
    final days = [
      for (var i = 0; i < 7; i++)
        DateTime(monday.year, monday.month, monday.day + i)
    ];
    final sunday = days.last;
    final range = monday.month == sunday.month
        ? '${monday.day}–${sunday.day} ${mesCorto(sunday)}'
        : '${monday.day} ${mesCorto(monday)} – ${sunday.day} ${mesCorto(sunday)}';
    final perDay = [for (final d in days) itemsOn(notes, d)];
    final empty = perDay.every((l) => l.isEmpty);

    return _card(
      colors,
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      LayoutBuilder(builder: (context, c) {
        // Cuántas pastillas caben en cada día con el alto que hay.
        const pill = 20.0, head = 24.0 + 6.0 + 40.0;
        final fit = math.max(1, ((c.maxHeight - head) / pill).floor());
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _header(tr('Semana'), range, fg, colors,
                  icon: Icons.view_week_rounded),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: Stack(children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, d) in days.indexed)
                      Expanded(
                        child: _day(d, d == today, perDay[i], fit, fg,
                            weekend: i >= 5),
                      ),
                  ],
                ),
                if (empty)
                  Align(
                    alignment: const Alignment(0, 0.35),
                    child: Text(tr('Semana libre'),
                        style:
                            TextStyle(color: colors.secondary, fontSize: 11)),
                  ),
              ]),
            ),
          ],
        );
      }),
    );
  }

  Widget _day(DateTime d, bool isToday, List<Note> items, int fit, Color fg,
      {required bool weekend}) {
    final shown = items.length > fit ? fit - 1 : items.length;
    final more = items.length - shown;
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 1.5),
      padding: const EdgeInsets.fromLTRB(2, 3, 2, 3),
      decoration: BoxDecoration(
        color: isToday ? colors.accent.withValues(alpha: 0.10) : null,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          Text(diasIniciales[d.weekday - 1],
              style: TextStyle(
                  color: weekend ? colors.secondary : fg.withValues(alpha: 0.7),
                  fontSize: 9,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Container(
            width: 20,
            height: 20,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isToday ? colors.accent : null,
              shape: BoxShape.circle,
            ),
            child: Text('${d.day}',
                style: TextStyle(
                    color: isToday ? colors.onAccent : fg,
                    fontSize: 11,
                    fontWeight: FontWeight.w800)),
          ),
          const SizedBox(height: 4),
          for (final n in items.take(shown)) _pill(n),
          if (more > 0)
            Text('+$more',
                style: TextStyle(
                    color: colors.secondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _pill(Note n) {
    final fill =
        n.done ? colors.secondary : noteShade(n, colors.accent, dark: dark);
    final text = fill.computeLuminance() > 0.5
        ? Colors.black.withValues(alpha: 0.85)
        : Colors.white;
    return Container(
      height: 17,
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 3),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        color: fill.withValues(alpha: n.done ? 0.35 : 1),
        borderRadius: BorderRadius.circular(5),
      ),
      // Sin la hora: en una columna tan estrecha taparía el nombre.
      child: Text(n.title,
          maxLines: 1,
          overflow: TextOverflow.clip,
          softWrap: false,
          style: TextStyle(
              color: text,
              fontSize: 8.5,
              height: 1.1,
              fontWeight: FontWeight.w700,
              decoration: n.done ? TextDecoration.lineThrough : null)),
    );
  }
}
