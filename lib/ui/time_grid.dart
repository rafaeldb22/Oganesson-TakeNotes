import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/note.dart';
import 'format.dart';
import 'i18n.dart';
import 'smooth_scroll.dart';
import 'theme.dart';
import 'urgency.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

String hm(int h, int m) => '$h:${m.toString().padLeft(2, '0')}';

/// Color de una nota en el calendario (barras del mes y bloques por horas).
Color calendarColor(BuildContext context, Note n) => n.done
    ? Palette.secondary(context)
    : noteShade(n, Palette.accent(context),
        dark: Theme.of(context).brightness == Brightness.dark);

/// Tono del tema de [n] (sin contexto: también para los widgets de Android).
/// Solo tonos del tema (en el café, marrones): el color elegido o, si no
/// tiene, la nota decide cuál de los 9; así se distinguen sin desentonar.
Color noteShade(Note n, Color accent, {required bool dark}) {
  final colors = themeNoteColors;
  // Los eventos con el mismo título (las clases de una asignatura) comparten
  // tono aunque no tengan color elegido.
  final seed =
      n.isCalendarEvent ? n.title.trim().toLowerCase().hashCode : n.id.hashCode;
  var i = seed.abs() % colors.length;
  if (n.color != null) {
    final k = colors.indexWhere((c) => c.$2 == nearestThemeColor(n.color!));
    if (k >= 0) i = k;
  }
  return themeShade(accent, i, dark: dark);
}

/// Texto legible encima de [fill] (pintado sobre la tarjeta).
Color textOn(BuildContext context, Color fill) =>
    Color.alphaBlend(fill, Palette.card(context)).computeLuminance() > 0.5
        ? Colors.black.withValues(alpha: 0.85)
        : Colors.white;

/// ¿Ocupa [n] el día [day]?
bool activeOnDay(Note n, DateTime day) {
  final s = _day(n.periodStart.toLocal());
  final e = _day(n.dueAt!.toLocal());
  return !day.isBefore(s) && !day.isAfter(e);
}

/// Va arriba (todo el día o varios días) en las vistas por horas.
bool isAllDayItem(Note n) => n.spansDays || n.isAllDay;

/// Una nota con hora en un día: minutos desde las 00:00 y su columna cuando
/// se solapa con otras.
class DaySlot {
  DaySlot(this.note, this.start, this.end);
  final Note note;
  final int start, end;
  int col = 0, cols = 1;
}

/// Reparte las notas de [day] como en Google Calendar: arriba las de todo el
/// día y las que duran varios días; el resto en su hora, en columnas si se
/// solapan.
({List<Note> allDay, List<DaySlot> timed}) layoutDay(
    List<Note> notes, DateTime day) {
  final allDay = <Note>[];
  final timed = <DaySlot>[];
  int minutes(DateTime d) => d.hour * 60 + d.minute;
  for (final n in notes) {
    if (isAllDayItem(n)) {
      allDay.add(n);
      continue;
    }
    final due = minutes(n.dueAt!.toLocal());
    // Las de un día con hora: una hora desde esa hora, como en otras apps.
    // Las que tienen inicio y fin, su tramo (como mínimo media hora).
    final single = n.isSingleDay;
    final len = single ? 60 : 30;
    final start =
        (single ? due : minutes(n.periodStart.toLocal())).clamp(0, 1440 - len);
    final end =
        (single || due < start + len ? start + len : due).clamp(0, 1440);
    timed.add(DaySlot(n, start, end));
  }
  timed.sort((a, b) =>
      a.start != b.start ? a.start.compareTo(b.start) : b.end.compareTo(a.end));
  // Grupos de notas que se solapan: cada una en la primera columna libre.
  var group = <DaySlot>[];
  final colEnds = <int>[];
  void close() {
    for (final s in group) {
      s.cols = colEnds.length;
    }
    group = [];
    colEnds.clear();
  }

  for (final s in timed) {
    if (colEnds.isNotEmpty && colEnds.every((e) => e <= s.start)) close();
    var c = colEnds.indexWhere((e) => e <= s.start);
    if (c == -1) {
      colEnds.add(s.end);
      c = colEnds.length - 1;
    } else {
      colEnds[c] = s.end;
    }
    s.col = c;
    group.add(s);
  }
  close();
  return (allDay: allDay, timed: timed);
}

/// Tramo de una barra de todo el día dentro de unos días seguidos.
class SpanBar {
  SpanBar(this.note, this.first, this.last, this.lane,
      {required this.cutStart, required this.cutEnd});
  final Note note;

  /// Columnas (0 = primer día) donde empieza y acaba.
  final int first, last, lane;

  /// Sigue antes del primer día / después del último.
  final bool cutStart, cutEnd;
}

/// Barras de [notes] en los días [days] (seguidos), en filas: cada una en la
/// primera fila libre, por orden de inicio y las más largas primero.
List<SpanBar> layoutSpans(List<Note> notes, List<DateTime> days) {
  final first = days.first, last = days.last;
  final items = <(Note, DateTime, DateTime)>[];
  for (final n in notes) {
    final s = _day(n.periodStart.toLocal()), e = _day(n.dueAt!.toLocal());
    if (e.isBefore(first) || s.isAfter(last)) continue;
    items.add((n, s, e));
  }
  // Lo que más dura primero: se queda en la fila 0 (el mes la pinta abajo,
  // y si no cabe todo, lo corto es lo que pasa al "+N").
  items.sort((x, y) {
    final byLen = y.$3.difference(y.$2).compareTo(x.$3.difference(x.$2));
    if (byLen != 0) return byLen;
    final byStart = x.$2.compareTo(y.$2);
    return byStart != 0 ? byStart : x.$1.id.compareTo(y.$1.id);
  });
  int col(DateTime d) => days.indexWhere((x) => x == d);
  final rows = <List<(int, int)>>[];
  final out = <SpanBar>[];
  for (final (n, s, e) in items) {
    final a = s.isBefore(first) ? 0 : col(s);
    final b = e.isAfter(last) ? days.length - 1 : col(e);
    var lane = rows.indexWhere((r) => r.every((x) => x.$2 < a || x.$1 > b));
    if (lane == -1) {
      rows.add([]);
      lane = rows.length - 1;
    }
    rows[lane].add((a, b));
    out.add(SpanBar(n, a, b, lane,
        cutStart: s.isBefore(first), cutEnd: e.isAfter(last)));
  }
  return out;
}

/// Barra con título de una nota de todo el día o de varios días.
class SpanBarView extends StatelessWidget {
  const SpanBarView({
    super.key,
    required this.bar,
    required this.onOpen,
    required this.onEditDates,
    this.dim = false,
    this.trailing,
    this.fontSize = 10.5,
  });

  final SpanBar bar;
  final VoidCallback onOpen, onEditDates;

  /// Texto pequeño a la derecha ("Todo el día", "Hasta vie 5 dic").
  final String? trailing;
  final double fontSize;

  /// Días fuera del mes: más apagada.
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final n = bar.note;
    final fill = calendarColor(context, n).withValues(
        alpha: (n.done ? 0.4 : (n.isPast() ? 0.55 : 0.9)) * (dim ? 0.55 : 1));
    final fg = textOn(context, fill);
    const r = Radius.circular(99);
    return Tooltip(
      message: n.title,
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: fill,
        borderRadius: const BorderRadius.all(r),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          onLongPress: onEditDates,
          onSecondaryTap: onEditDates,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: Row(children: [
              if (n.done)
                Padding(
                  padding: const EdgeInsets.only(right: 3),
                  child: Icon(Icons.check_rounded, size: 12, color: fg),
                ),
              Expanded(
                child: Text(
                  n.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  softWrap: false,
                  style: TextStyle(
                    color: fg,
                    fontSize: fontSize,
                    height: 1.1,
                    fontWeight: FontWeight.w600,
                    decoration: n.done ? TextDecoration.lineThrough : null,
                    decorationColor: fg,
                  ),
                ),
              ),
              if (trailing != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Text(trailing!,
                      maxLines: 1,
                      style: TextStyle(
                          color: fg.withValues(alpha: 0.85),
                          fontSize: fontSize - 1)),
                ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Uno o varios días por horas (vistas Día y Semana), como Google Calendar:
/// cabecera con los días, arriba lo de todo el día y debajo las horas.
class TimeGrid extends StatefulWidget {
  const TimeGrid({
    super.key,
    required this.days,
    required this.notes,
    required this.onOpen,
    required this.onEditDates,
    required this.onToggleDone,
    required this.onNewAt,
    required this.onDayTap,
    this.showHeader = true,
  });

  /// Cabecera con los días (el panel del día lleva la suya).
  final bool showHeader;

  /// Días seguidos que se ven (1 o 7).
  final List<DateTime> days;

  /// Todo lo del calendario (se filtra aquí por día).
  final List<Note> notes;
  final void Function(String) onOpen;
  final void Function(String) onEditDates;
  final void Function(String) onToggleDone;

  /// Pulsar un hueco: crear algo ese día (a esa hora; null = todo el día).
  final void Function(DateTime day, int? hour, Offset at) onNewAt;

  /// Pulsar la cabecera de un día (en la semana, abre ese día).
  final void Function(DateTime day) onDayTap;

  @override
  State<TimeGrid> createState() => _TimeGridState();
}

class _TimeGridState extends State<TimeGrid> {
  static const _hour = 52.0;
  static const _top = 8.0;
  static const _bar = 19.0;

  /// Margen de las horas (más estrecho en el móvil).
  double _gutter = 56;

  /// Recuerda la hora vista al pasar de semana o de día.
  static double? _lastOffset;

  late final _scroll = SmoothScrollController(
      initialScrollOffset: _lastOffset ?? _firstHour() * _hour);

  /// Se abre en la primera cita (o un poco antes de ahora, si es antes), y
  /// si no hay ninguna, a las 8.
  int _firstHour() {
    final now = DateTime.now();
    var h = widget.days.contains(_day(now)) ? now.hour - 1 : 24;
    for (final d in widget.days) {
      final timed =
          layoutDay(widget.notes.where((n) => activeOnDay(n, d)).toList(), d)
              .timed;
      if (timed.isNotEmpty && timed.first.start ~/ 60 < h) {
        h = timed.first.start ~/ 60;
      }
    }
    return h == 24 ? 8 : (h - 1).clamp(0, 16);
  }

  // Mueve la línea de "ahora" cada minuto (un fotograma por minuto).
  Timer? _minute;

  void _tickMinute() {
    final now = DateTime.now();
    _minute = Timer(
        Duration(seconds: 60 - now.second, milliseconds: -now.millisecond + 5),
        () {
      if (!mounted) return;
      setState(() {});
      _tickMinute();
    });
  }

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _lastOffset = _scroll.offset);
    _tickMinute();
  }

  @override
  void dispose() {
    _minute?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final inRange = [
      for (final n in widget.notes)
        if (days.any((d) => activeOnDay(n, d))) n
    ];
    final spans = layoutSpans(inRange.where(isAllDayItem).toList(), days);
    final lanes = spans.fold<int>(0, (m, b) => b.lane + 1 > m ? b.lane + 1 : m);
    final line = Palette.separator(context);

    return LayoutBuilder(builder: (context, c) {
      _gutter = c.maxWidth < 640 ? 42 : 56;
      final colW = (c.maxWidth - _gutter) / days.length;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.showHeader) _header(context, colW),
          // Todo el día / varios días: crece lo que haga falta para verlo
          // todo; solo si ocupa más de 2/3 del alto, se desplaza.
          ConstrainedBox(
            constraints: BoxConstraints(maxHeight: c.maxHeight * 0.66),
            child: SingleChildScrollView(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (d) {
                  final i = ((d.localPosition.dx - _gutter) / colW).floor();
                  if (i < 0 || i >= days.length) return;
                  widget.onNewAt(days[i], null, d.globalPosition);
                },
                child: SizedBox(
                  height: lanes * _bar + 8,
                  child: Stack(children: [
                    for (final b in spans)
                      Positioned(
                        // Un solo día: de lado a lado (sin el hueco de las
                        // horas).
                        left: days.length == 1
                            ? 12
                            : _gutter + b.first * colW + 2,
                        width: days.length == 1
                            ? c.maxWidth - 24
                            : (b.last - b.first + 1) * colW - 4,
                        top: 2 + b.lane * _bar,
                        height: _bar - 3,
                        child: SpanBarView(
                          bar: b,
                          // Un solo día: más información en la barra.
                          trailing: days.length > 1
                              ? null
                              : (b.note.spansDays
                                  ? trf('Hasta {0}', [fechaDia(b.note.dueAt!)])
                                  : tr('Todo el día')),
                          onOpen: () => widget.onOpen(b.note.id),
                          onEditDates: () => widget.onEditDates(b.note.id),
                        ),
                      ),
                  ]),
                ),
              ),
            ),
          ),
          Divider(height: 1, color: line),
          Expanded(
            child: SingleChildScrollView(
              controller: _scroll,
              child: _hours(context, inRange, colW),
            ),
          ),
        ],
      );
    });
  }

  Widget _header(BuildContext context, double colW) {
    final today = _day(DateTime.now());
    final accent = Palette.accent(context);
    final p = Palette.of(context);
    return Padding(
      padding: EdgeInsets.only(left: _gutter, top: 4, bottom: 6),
      child: Row(children: [
        for (final d in widget.days)
          SizedBox(
            width: colW,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => widget.onDayTap(d),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(children: [
                  Text(diasCortos[d.weekday - 1].toUpperCase(),
                      style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 0.8,
                          fontWeight: FontWeight.w700,
                          color: d == today ? accent : p.secondary)),
                  const SizedBox(height: 3),
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: d == today ? accent : Colors.transparent,
                        shape: BoxShape.circle),
                    child: Text('${d.day}',
                        style: TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w600,
                            color: d == today ? p.onAccent : null)),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }

  Widget _hours(BuildContext context, List<Note> inRange, double colW) {
    final days = widget.days;
    final line = Palette.separator(context);
    final label = TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        color: Palette.secondary(context));
    double y(num minutes) => _top + minutes / 60 * _hour;
    final now = DateTime.now();
    final nowMin = now.hour * 60 + now.minute;
    final todayCol = days.indexOf(_day(now));
    final nowC = nowColor(context);
    return SizedBox(
      height: _top * 2 + 24 * _hour,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final i = ((d.localPosition.dx - _gutter) / colW).floor();
          if (i < 0 || i >= days.length) return;
          final h = ((d.localPosition.dy - _top) / _hour).floor().clamp(0, 23);
          widget.onNewAt(days[i], h, d.globalPosition);
        },
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var h = 0; h <= 24; h++) ...[
              // La hora que tapa la etiqueta de "ahora" no se pinta.
              if (h > 0 &&
                  h < 24 &&
                  (todayCol < 0 || (h * 60 - nowMin).abs() > 14))
                Positioned(
                  top: y(h * 60) - 7,
                  left: 0,
                  width: _gutter - 10,
                  child:
                      Text(hm(h, 0), textAlign: TextAlign.right, style: label),
                ),
              Positioned(
                top: y(h * 60),
                left: _gutter - 4,
                right: 0,
                child: Container(height: 1, color: line),
              ),
            ],
            if (days.length > 1)
              for (var i = 0; i < days.length; i++)
                Positioned(
                  top: _top,
                  bottom: _top,
                  left: _gutter + i * colW,
                  child: Container(width: 1, color: line),
                ),
            for (var i = 0; i < days.length; i++)
              for (final s in layoutDay(
                      inRange.where((n) => activeOnDay(n, days[i])).toList(),
                      days[i])
                  .timed)
                Positioned(
                  top: y(s.start) + 1,
                  height: ((s.end - s.start) / 60 * _hour - 2)
                      .clamp(18.0, double.infinity),
                  left: _gutter + i * colW + 2 + (colW - 6) * s.col / s.cols,
                  width: (colW - 6) / s.cols - 2,
                  child: TimeBlock(
                    compact: colW < 80,
                    note: s.note,
                    label: s.note.isSingleDay
                        ? hm(s.start ~/ 60, s.start % 60)
                        : '${hm(s.start ~/ 60, s.start % 60)} – '
                            '${hm(s.end ~/ 60, s.end % 60)}',
                    height: (s.end - s.start) / 60 * _hour - 2,
                    onOpen: () => widget.onOpen(s.note.id),
                    onEditDates: () => widget.onEditDates(s.note.id),
                    onToggleDone: () => widget.onToggleDone(s.note.id),
                  ),
                ),
            // La línea de "ahora": sale de la hora (a la izquierda), tenue
            // sobre los días anteriores y casi transparente encima de lo que
            // hay a esa hora, para que se lea bien. Sin círculo.
            if (todayCol >= 0)
              Positioned(
                top: y(nowMin) - 1,
                left: _gutter - 12,
                width: 12 + (todayCol + 1) * colW,
                height: 2,
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _NowLinePainter(
                      color: nowC,
                      // Del inicio de la línea al día de hoy, tenue.
                      faintUntil: 12 + todayCol * colW,
                      // Lo que hay a esta hora hoy, en x desde la línea.
                      under: [
                        for (final b in layoutDay(
                                inRange
                                    .where(
                                        (n) => activeOnDay(n, days[todayCol]))
                                    .toList(),
                                days[todayCol])
                            .timed)
                          if (b.start <= nowMin && nowMin < b.end)
                            (
                              12 +
                                  todayCol * colW +
                                  2 +
                                  (colW - 6) * b.col / b.cols,
                              12 +
                                  todayCol * colW +
                                  2 +
                                  (colW - 6) * b.col / b.cols +
                                  (colW - 6) / b.cols -
                                  2,
                            ),
                      ],
                    ),
                  ),
                ),
              ),
            // La hora de ahora en la columna de las horas.
            if (todayCol >= 0)
              Positioned(
                top: y(nowMin) - 8,
                left: 2,
                width: _gutter - 6,
                height: 16,
                child: IgnorePointer(
                  // Si la columna es estrecha, la hora se encoge para caber
                  // en una línea (antes saltaba a la siguiente).
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    // Pegada a la derecha: la línea sale justo de ella.
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                          color: nowC, borderRadius: BorderRadius.circular(6)),
                      child: Text(hm(now.hour, now.minute),
                          maxLines: 1,
                          softWrap: false,
                          style: label.copyWith(
                              color: textOn(context, nowC),
                              fontSize: 10.5,
                              height: 1.45,
                              fontWeight: FontWeight.w800)),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pinta la línea de "ahora" de 2 px: tenue hasta [faintUntil] (días
/// anteriores de la semana), intensa en el día de hoy y casi transparente en
/// los tramos [under] (encima de una tarea o evento, para no taparlo).
class _NowLinePainter extends CustomPainter {
  const _NowLinePainter(
      {required this.color, required this.faintUntil, required this.under});
  final Color color;
  final double faintUntil;
  final List<(double, double)> under;

  @override
  void paint(Canvas canvas, Size size) {
    final h = size.height;
    void seg(double a, double b, double alpha) {
      if (b <= a) return;
      canvas.drawRect(Rect.fromLTRB(a, 0, b, h),
          Paint()..color = color.withValues(alpha: color.a * alpha));
    }

    // El trozo bajo la etiqueta de la hora, siempre intenso (la une).
    seg(0, 12, 1);
    seg(12, faintUntil, 0.3);
    final cuts = under.toList()..sort((x, y) => x.$1.compareTo(y.$1));
    var x = faintUntil;
    for (final (a, b) in cuts) {
      seg(x, a.clamp(x, size.width), 1);
      seg(a.clamp(x, size.width), b.clamp(x, size.width), 0.28);
      if (b > x) x = b;
    }
    seg(x, size.width, 1);
  }

  @override
  bool shouldRepaint(_NowLinePainter o) =>
      o.color != color ||
      o.faintUntil != faintUntil ||
      o.under.length != under.length ||
      [for (var i = 0; i < under.length; i++) under[i] != o.under[i]]
          .any((d) => d);
}

/// La línea de "ahora": el acento del tema, intenso, para que destaque.
Color nowColor(BuildContext context) {
  final a = HSLColor.fromColor(Palette.accent(context));
  final dark = Theme.of(context).brightness == Brightness.dark;
  return a
      .withSaturation(math.max(a.saturation, 0.55))
      .withLightness(dark ? 0.62 : 0.42)
      .toColor();
}

/// Bloque de una nota con hora.
class TimeBlock extends StatelessWidget {
  const TimeBlock({
    super.key,
    required this.note,
    required this.label,
    required this.height,
    required this.onOpen,
    required this.onEditDates,
    required this.onToggleDone,
    this.compact = false,
  });

  final Note note;
  final String label;
  final double height;
  final VoidCallback onOpen, onEditDates, onToggleDone;

  /// Columna estrecha (semana en el móvil): solo el título, más pequeño.
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final base = calendarColor(context, note);
    // Lo que ya pasó, más apagado (como en Google Calendar).
    final fill =
        base.withValues(alpha: note.done ? 0.35 : (note.isPast() ? 0.55 : 0.9));
    final fg = textOn(context, fill);
    if (compact) {
      return Tooltip(
        message: '${note.title}\n$label',
        child: Material(
          color: fill,
          borderRadius: BorderRadius.circular(4),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            onLongPress: onEditDates,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(3, 2, 2, 2),
              child: Text(note.title,
                  overflow: TextOverflow.clip,
                  style: TextStyle(
                      color: fg,
                      fontSize: 10,
                      height: 1.15,
                      fontWeight: FontWeight.w700,
                      decoration: note.done ? TextDecoration.lineThrough : null,
                      decorationColor: fg)),
            ),
          ),
        ),
      );
    }
    // Bajo: título y hora en una línea.
    final oneLine = height < 40;
    final title = Text(
      note.title,
      maxLines: oneLine ? 1 : ((height - 22) / 16).floor().clamp(1, 6),
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: fg,
        fontSize: 12,
        height: 1.25,
        fontWeight: FontWeight.w700,
        decoration: note.done ? TextDecoration.lineThrough : null,
        decorationColor: fg,
      ),
    );
    final when = Text(label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        softWrap: false,
        style: TextStyle(
            color: fg.withValues(alpha: 0.85), fontSize: 11, height: 1.25));
    return Tooltip(
      message: '${note.title}\n$label',
      waitDuration: const Duration(milliseconds: 600),
      child: Material(
        color: fill,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          onLongPress: onEditDates,
          onSecondaryTap: onEditDates,
          child: Padding(
            padding:
                EdgeInsets.symmetric(horizontal: 6, vertical: oneLine ? 1 : 4),
            child: Row(
              crossAxisAlignment: oneLine
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.start,
              children: [
                if (note.checkable || note.done)
                  InkResponse(
                    onTap: onToggleDone,
                    radius: 14,
                    child: Padding(
                      padding: const EdgeInsets.only(right: 4),
                      child: Icon(
                          note.done
                              ? Icons.check_circle
                              : Icons.radio_button_unchecked,
                          size: 14,
                          color: fg),
                    ),
                  ),
                Expanded(
                  child: oneLine
                      ? Row(children: [
                          Flexible(child: title),
                          const SizedBox(width: 6),
                          Flexible(child: when),
                        ])
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [title, when],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
