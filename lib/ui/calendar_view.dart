import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/notes_repository.dart';
import '../models/note.dart';
import 'anim.dart';
import 'context_menu.dart';
import 'format.dart';
import 'split.dart';
import 'theme.dart';
import 'time_grid.dart';
import 'urgency.dart';
import 'i18n.dart';

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
DateTime _monday(DateTime d) =>
    DateTime(d.year, d.month, d.day - (d.weekday - 1));
DateTime _plusDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

const _diasSemana = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo'
];

String _capital(String s) => '${s[0].toUpperCase()}${s.substring(1)}';

/// Crear en un día: un evento (solo en el calendario) o una tarea (sale
/// también en Notas, con casilla). Sin [hour], de todo el día.
typedef NewOnDay = void Function(DateTime day, {bool event, int? hour});

/// Menú para crear en un día o a una hora.
Future<void> showCreateOnDayMenu(
    BuildContext context, DateTime day, Offset position, NewOnDay onNew,
    {int? hour}) async {
  final date = trf('{0} de {1}', [day.day, tr(mesesNombre[day.month - 1])]);
  final choice = await showContextMenu(context,
      position: position,
      title: hour == null
          ? '$date · ${tr('Todo el día')}'
          : '$date · ${hm(hour, 0)}',
      entries: [
        MenuEntry('evento', Icons.event_outlined, tr('Nuevo evento'),
            subtitle: tr('Solo en el calendario')),
        MenuEntry('tarea', Icons.task_alt_rounded, tr('Nueva tarea'),
            subtitle: tr('En Notas y en el calendario, con casilla')),
      ]);
  if (choice == null) return;
  onNew(day, event: choice == 'evento', hour: hour);
}

/// Lo que el mes pinta como línea: lo que dura varios días y lo de un día
/// entero (lo que tiene hora solo sale en el panel del día).
bool isMonthLine(Note n) => n.spansDays || n.isAllDay;

/// Cuántas cosas de un día (enteras o con hora) hay cada día del año [year]
/// (vista Año). Lo que dura varios días no cuenta.
Map<DateTime, int> busyDays(List<Note> notes, int year) {
  final out = <DateTime, int>{};
  for (final n in notes) {
    if (n.spansDays) continue;
    final d = _day(n.dueAt!.toLocal());
    if (d.year == year) out[d] = (out[d] ?? 0) + 1;
  }
  return out;
}

enum CalendarMode { year, month, week }

/// Calendario con vistas Año, Mes y Semana. El mes lleva al lado (debajo en
/// el móvil) el día elegido por horas; en el mes solo salen como barras las
/// notas de varios días y las de un día se cuentan en "+N".
class CalendarView extends StatefulWidget {
  const CalendarView({
    super.key,
    required this.repo,
    required this.onOpenNote,
    required this.onNewOnDay,
    required this.onEditDates,
  });

  final NotesRepository repo;
  final void Function(String id) onOpenNote;
  final NewOnDay onNewOnDay;
  final void Function(String id) onEditDates;

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
  static const _prefKey = 'calendario_vista';

  static const _monthsBefore = calendarMonthsBefore;
  static const _monthsCount = calendarMonthsBefore + calendarMonthsAfter + 1;
  static const _weeksBefore = calendarMonthsBefore * 5;
  static const _weeksCount = _weeksBefore + calendarMonthsAfter * 5;

  CalendarMode _mode = CalendarMode.month;

  /// Día elegido (el del panel del día).
  DateTime _selected = _day(DateTime.now());

  /// Al deslizar el panel del día: hacia dónde va (para la animación) y si
  /// el mes de arriba está siguiendo al día (no debe cambiar el elegido).
  int _dayDir = 0;
  bool _followDay = false;

  /// Día anterior o siguiente en el panel; si cambia de mes, el mes le sigue.
  void _stepDay(int delta) {
    final d = _plusDays(_selected, delta);
    setState(() {
      _dayDir = delta;
      _selected = d;
    });
    final page = _pageOf(d);
    if (_mode == CalendarMode.month && page != _page) {
      _followDay = true;
      _goTo(page);
    }
  }

  late PageController _pages = PageController(initialPage: _pageOf(_selected));
  late int _page = _pages.initialPage;
  late int _version = widget.repo.version;

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_onRepo);
    SharedPreferences.getInstance().then((p) {
      final saved = CalendarMode.values
          .where((m) => m.name == p.getString(_prefKey))
          .firstOrNull;
      if (saved != null && mounted && saved != _mode) {
        _setMode(saved, save: false);
      }
    }).catchError((_) {});
  }

  /// Solo cuando cambian las notas: el estado de la sincronización también
  /// avisa y rehacía el calendario entero cada pocos segundos.
  void _onRepo() {
    if (mounted && widget.repo.version != _version) {
      setState(() => _version = widget.repo.version);
    }
  }

  @override
  void dispose() {
    widget.repo.removeListener(_onRepo);
    _pages.dispose();
    super.dispose();
  }

  DateTime get _today => _day(DateTime.now());

  int get _firstYear => calendarRange().first.year;

  int _pageOf(DateTime d) {
    final t = _today;
    return switch (_mode) {
      CalendarMode.year => d.year - _firstYear,
      CalendarMode.month =>
        _monthsBefore + (d.year - t.year) * 12 + d.month - t.month,
      CalendarMode.week => _weeksBefore +
          (_monday(d).difference(_monday(t)).inHours / 168).round(),
    };
  }

  /// Primer día de la página [p].
  DateTime _dateOf(int p) {
    final t = _today;
    return switch (_mode) {
      CalendarMode.year => DateTime(_firstYear + p),
      CalendarMode.month => DateTime(t.year, t.month - _monthsBefore + p, 1),
      CalendarMode.week => _plusDays(_monday(t), (p - _weeksBefore) * 7),
    };
  }

  int get _count => switch (_mode) {
        CalendarMode.year => calendarRange().last.year - _firstYear + 1,
        CalendarMode.month => _monthsCount,
        CalendarMode.week => _weeksCount,
      };

  void _setMode(CalendarMode m, {DateTime? select, bool save = true}) {
    setState(() {
      _mode = m;
      if (select != null) _selected = select;
      _pages.dispose();
      _page = _pageOf(_selected).clamp(0, _count - 1);
      _pages = PageController(initialPage: _page);
    });
    if (!save) return;
    SharedPreferences.getInstance()
        .then((p) => p.setString(_prefKey, m.name))
        .catchError((_) => false);
  }

  void _goTo(int page) => _pages.animateToPage(page.clamp(0, _count - 1),
      duration: Anim.slow, curve: Curves.easeInOutCubic);

  /// Ver un día en el mes, con su panel.
  void _openDay(DateTime d) => _setMode(CalendarMode.month, select: d);

  void _menu(DateTime day, Offset at, {int? hour}) =>
      showCreateOnDayMenu(context, day, at, widget.onNewOnDay, hour: hour);

  String _title() {
    final f = _dateOf(_page);
    String month(int m) => _capital(tr(mesesNombre[m - 1]));
    switch (_mode) {
      case CalendarMode.year:
        return '${f.year}';
      case CalendarMode.month:
        return '${month(f.month)} ${f.year}';
      case CalendarMode.week:
        final b = _plusDays(f, 6);
        if (f.month == b.month) return '${month(f.month)} ${f.year}';
        String short(int m) => month(m).substring(0, 3);
        return f.year == b.year
            ? '${short(f.month)} – ${short(b.month)} ${b.year}'
            : '${short(f.month)} ${f.year} – ${short(b.month)} ${b.year}';
    }
  }

  Widget _modeSwitch(BuildContext context) {
    final p = Palette.of(context);
    Widget item(CalendarMode m, String label) {
      final on = _mode == m;
      return Bouncy(
        pressedScale: 0.94,
        child: GestureDetector(
          onTap: () => on ? null : _setMode(m),
          child: AnimatedContainer(
            duration: Anim.medium,
            curve: Anim.curve,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: on ? p.accent : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: on ? p.onAccent : p.secondary)),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: Palette.searchFill(context),
          borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        item(CalendarMode.year, tr('Año')),
        item(CalendarMode.month, tr('Mes')),
        item(CalendarMode.week, tr('Semana')),
      ]),
    );
  }

  Widget _header(BuildContext context, {required bool narrow}) {
    final onToday = _pageOf(_today) == _page && _selected == _today;
    final title = AnimatedSwitcher(
      duration: Anim.medium,
      layoutBuilder: (current, previous) => Stack(
        alignment: Alignment.centerLeft,
        children: [...previous, if (current != null) current],
      ),
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: SlideTransition(
          position:
              Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a),
          child: c,
        ),
      ),
      child: Text(_title(),
          key: ValueKey(_title()),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
    );
    final nav = Row(mainAxisSize: MainAxisSize.min, children: [
      AnimatedOpacity(
        duration: Anim.fast,
        opacity: onToday ? 0 : 1,
        child: TextButton(
          onPressed: onToday
              ? null
              : () {
                  setState(() => _selected = _today);
                  _goTo(_pageOf(_today));
                },
          child: Text(tr('Hoy')),
        ),
      ),
      Container(
        decoration: BoxDecoration(
          color: Palette.searchFill(context),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: tr('Anterior'),
            onPressed: _page > 0 ? () => _goTo(_page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          ),
          IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: tr('Siguiente'),
            onPressed: _page < _count - 1 ? () => _goTo(_page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          ),
        ]),
      ),
    ]);
    if (narrow) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(18, 12, 10, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [Expanded(child: title), nav]),
          const SizedBox(height: 8),
          _modeSwitch(context),
        ]),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
      child: Row(children: [
        Expanded(child: title),
        const SizedBox(width: 10),
        _modeSwitch(context),
        const SizedBox(width: 6),
        nav,
      ]),
    );
  }

  // Al cambiar de vista, la nueva entra con un fundido y un leve zoom (la
  // anterior se va al momento: su PageController ya no existe).
  Widget _pageView(List<Note> notes, {required bool narrow}) =>
      TweenAnimationBuilder<double>(
        key: ValueKey(_mode),
        tween: Tween(begin: 0, end: 1),
        duration: Anim.medium,
        curve: Curves.easeOutCubic,
        builder: (context, v, child) => Opacity(
          opacity: v,
          child: Transform.scale(scale: 0.97 + 0.03 * v, child: child),
        ),
        child: _modePages(notes, narrow: narrow),
      );

  Widget _modePages(List<Note> notes, {required bool narrow}) =>
      PageView.builder(
        key: ValueKey(_mode),
        controller: _pages,
        itemCount: _count,
        onPageChanged: (p) => setState(() {
          _page = p;
          if (_followDay) {
            _followDay = false;
            return;
          }
          // En el mes, el día elegido pasa a ese mes (hoy si es el actual).
          if (_mode == CalendarMode.month) {
            final d = _dateOf(p);
            _selected =
                d.year == _today.year && d.month == _today.month ? _today : d;
          }
        }),
        itemBuilder: (context, p) {
          final start = _dateOf(p);
          return RepaintBoundary(
            child: switch (_mode) {
              CalendarMode.year => YearGrid(
                  year: start.year,
                  focus: start.year == _selected.year ? _selected.month : 1,
                  notes: notes,
                  onDay: _openDay,
                  onMonth: (m) => _setMode(CalendarMode.month, select: m),
                ),
              CalendarMode.month => MonthGrid(
                  month: start,
                  notes: notes,
                  selected: _selected,
                  compact: narrow,
                  onSelect: (d) => setState(() => _selected = d),
                  onMenu: (d, at) {
                    setState(() => _selected = d);
                    _menu(d, at);
                  },
                  onOpen: widget.onOpenNote,
                  onEditDates: widget.onEditDates,
                ),
              CalendarMode.week => TimeGrid(
                  days: [for (var i = 0; i < 7; i++) _plusDays(start, i)],
                  notes: notes,
                  onOpen: widget.onOpenNote,
                  onEditDates: widget.onEditDates,
                  onToggleDone: (id) => completeTask(context, widget.repo, id),
                  onNewAt: (d, hour, at) => _menu(d, at, hour: hour),
                  onDayTap: _openDay,
                ),
            },
          );
        },
      );

  Widget _dayPanel(List<Note> notes) {
    final dayNotes = [
      for (final n in notes)
        if (activeOnDay(n, _selected)) n
    ];
    // Deslizar con el dedo a los lados pasa al día anterior o siguiente.
    return GestureDetector(
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 250) _stepDay(v < 0 ? 1 : -1);
      },
      child: AnimatedSwitcher(
        duration: Anim.medium,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        layoutBuilder: (current, previous) => Stack(
          fit: StackFit.expand,
          children: [...previous, if (current != null) current],
        ),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: Offset(0.18 * _dayDir, 0), end: Offset.zero)
                .animate(a),
            child: child,
          ),
        ),
        child: KeyedSubtree(
          key: ValueKey(_selected),
          child: _dayColumn(dayNotes),
        ),
      ),
    );
  }

  Widget _dayColumn(List<Note> dayNotes) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _DayHeader(
          day: _selected,
          notes: dayNotes,
          onNew: (at) => _menu(_selected, at),
        ),
        Expanded(
          child: TimeGrid(
            key: ValueKey(_selected),
            days: [_selected],
            notes: dayNotes,
            showHeader: false,
            onOpen: widget.onOpenNote,
            onEditDates: widget.onEditDates,
            onToggleDone: (id) => completeTask(context, widget.repo, id),
            onNewAt: (d, hour, at) => _menu(d, at, hour: hour),
            onDayTap: (_) {},
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final notes = widget.repo.calendarItems;
    return LayoutBuilder(builder: (context, c) {
      final narrow = c.maxWidth < 640;
      Widget body;
      if (_mode != CalendarMode.month) {
        body = _pageView(notes, narrow: narrow);
      } else if (!narrow) {
        // El mes y, al lado, el día elegido por horas.
        body = ResizableSplit(
          storageKey: 'calendario',
          initialFraction: 0.64,
          minLeft: 380,
          maxLeft: 1100,
          minRight: 260,
          left: _pageView(notes, narrow: false),
          right: RepaintBoundary(child: _dayPanel(notes)),
        );
      } else {
        // Móvil: el mes arriba y el día debajo. Si no queda sitio para el
        // día, se desplaza todo junto.
        // Alto para 2 barras bajo el número y el "+N".
        final cellH = ((c.maxWidth - 16) / 7 * 1.25).clamp(64.0, 80.0);
        final month = SizedBox(
            height: cellH * 6 + MonthGrid.weekdaysH,
            child: _pageView(notes, narrow: true));
        final divider = Divider(height: 1, color: Palette.separator(context));
        body = LayoutBuilder(
          builder: (context, cc) => cc.maxHeight - cellH * 6 - 120 >= 300
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [month, divider, Expanded(child: _dayPanel(notes))],
                )
              : ListView(children: [
                  month,
                  divider,
                  SizedBox(height: 460, child: _dayPanel(notes)),
                ]),
        );
      }
      return ColoredBox(
        color: Palette.card(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _header(context, narrow: narrow),
            Expanded(child: body),
          ],
        ),
      );
    });
  }
}

/// Mes: 6 semanas. Líneas finas para lo que dura varios días y lo de un día
/// entero; lo que tiene hora solo sale en el panel del día.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.month,
    required this.notes,
    required this.selected,
    required this.onSelect,
    required this.onMenu,
    required this.onOpen,
    required this.onEditDates,
    this.compact = false,
  });

  final DateTime month;
  final List<Note> notes;
  final DateTime selected;
  final void Function(DateTime) onSelect;

  /// Menú para crear algo ese día (en [Offset], posición en la pantalla).
  final void Function(DateTime, Offset) onMenu;
  final void Function(String) onOpen;
  final void Function(String) onEditDates;

  /// Móvil: celdas más bajas.
  final bool compact;

  static const weekdaysH = 22.0;

  double get _numberH => compact ? 30 : 38;
  double get _bar => compact ? 6 : 8; // fila de cada línea
  double get _line => compact ? 3.5 : 4.5; // grosor

  @override
  Widget build(BuildContext context) {
    final gridStart = _monday(DateTime(month.year, month.month, 1));
    final gridEnd = _plusDays(gridStart, 41);
    final inGrid = notes.where((n) {
      final s = _day(n.periodStart.toLocal());
      final e = _day(n.dueAt!.toLocal());
      return !e.isBefore(gridStart) && !s.isAfter(gridEnd);
    }).toList();
    final lines = inGrid.where(isMonthLine).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Column(children: [
        SizedBox(
          height: weekdaysH,
          child: Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: Text(diasIniciales[i],
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: Palette.secondary(context)
                            .withValues(alpha: i >= 5 ? 0.6 : 1))),
              ),
          ]),
        ),
        Expanded(
          child: LayoutBuilder(builder: (context, c) {
            final cellH = c.maxHeight / 6;
            final colW = c.maxWidth / 7;
            return Column(children: [
              for (var w = 0; w < 6; w++)
                _week(context, _plusDays(gridStart, w * 7), lines, cellH, colW),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _week(BuildContext context, DateTime monday, List<Note> lines,
      double cellH, double colW) {
    final days = [for (var i = 0; i < 7; i++) _plusDays(monday, i)];
    final bars = layoutSpans(lines, days);
    final lanes = bars.fold<int>(0, (m, b) => b.lane >= m ? b.lane + 1 : m);
    // Todas caben: si hay muchas, se juntan (y adelgazan) en vez de ocultarse.
    final room = cellH - _numberH - 7;
    final step = lanes == 0 ? _bar : (room / lanes).clamp(2.0, _bar);
    final thick = (step - (step > 4 ? 2 : 0.8)).clamp(1.2, _line);
    return SizedBox(
      height: cellH,
      child: Stack(children: [
        Row(children: [
          for (var i = 0; i < 7; i++) Expanded(child: _cell(context, days[i])),
        ]),
        // Líneas finas y sin toque propio: pulsar la celda elige el día y el
        // panel del día muestra sus nombres. Las que cruzan el día elegido
        // resaltan; el resto se apaga un poco.
        for (final b in bars)
          if (cellH - 7 - thick - b.lane * step >= _numberH - 4)
            Positioned(
              // Todas con el mismo margen y de abajo arriba: lo más largo,
              // abajo del todo.
              left: b.first * colW + 6,
              right: (6 - b.last) * colW + 6,
              top: cellH - 7 - thick - b.lane * step,
              height: thick,
              child: IgnorePointer(
                child: _SpanLine(
                  note: b.note,
                  hot: !selected.isBefore(days[b.first]) &&
                      !selected.isAfter(days[b.last]),
                  dim: days
                      .sublist(b.first, b.last + 1)
                      .every((d) => d.month != month.month),
                ),
              ),
            ),
      ]),
    );
  }

  Widget _cell(BuildContext context, DateTime day) {
    final p = Palette.of(context);
    final inMonth = day.month == month.month;
    final isToday = day == _day(DateTime.now());
    final isSel = day == selected;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      // Pulsar un día lo elige; pulsar el elegido (o mantener / clic
      // derecho) abre el menú para crear.
      onTapUp: (d) => isSel ? onMenu(day, d.globalPosition) : onSelect(day),
      onLongPressStart: (d) => onMenu(day, d.globalPosition),
      onSecondaryTapUp: (d) => onMenu(day, d.globalPosition),
      child: AnimatedContainer(
        duration: Anim.fast,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: isSel ? p.accent.withValues(alpha: 0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSel ? p.accent.withValues(alpha: 0.7) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: Column(children: [
          SizedBox(height: compact ? 2 : 4),
          AnimatedContainer(
            duration: Anim.fast,
            width: compact ? 24 : 28,
            height: compact ? 24 : 28,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isToday ? p.accent : Colors.transparent,
              shape: BoxShape.circle,
            ),
            child: Text('${day.day}',
                style: TextStyle(
                  fontSize: compact ? 12.5 : 13.5,
                  fontWeight:
                      isToday || isSel ? FontWeight.w800 : FontWeight.w500,
                  color: isToday
                      ? p.onAccent
                      : (inMonth ? null : p.secondary.withValues(alpha: 0.45)),
                )),
          ),
        ]),
      ),
    );
  }
}

/// Línea fina de algo que dura varios días, con su color.
class _SpanLine extends StatelessWidget {
  const _SpanLine({
    required this.note,
    required this.hot,
    required this.dim,
  });

  final Note note;
  final bool hot, dim;

  @override
  Widget build(BuildContext context) {
    final a = (note.done || note.isPast() ? 0.45 : 1.0) *
        (hot ? 1 : 0.55) *
        (dim ? 0.5 : 1);
    const r = Radius.circular(99);
    return AnimatedContainer(
      duration: Anim.fast,
      decoration: BoxDecoration(
        color: calendarColor(context, note).withValues(alpha: a),
        borderRadius: const BorderRadius.all(r),
      ),
    );
  }
}

/// Año: los 12 meses en pequeño. Cada día con algo se tiñe (más cuanto más
/// hay); pulsar un día lo abre en el mes.
class YearGrid extends StatefulWidget {
  const YearGrid({
    super.key,
    required this.year,
    required this.notes,
    required this.onDay,
    required this.onMonth,
    this.focus = 1,
  });

  final int year;
  final List<Note> notes;
  final void Function(DateTime) onDay;
  final void Function(DateTime) onMonth;

  /// Mes (1-12) que se ve al abrir, centrado si se puede.
  final int focus;

  @override
  State<YearGrid> createState() => _YearGridState();
}

class _YearGridState extends State<YearGrid> {
  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final year = widget.year, onDay = widget.onDay, onMonth = widget.onMonth;
    final busy = busyDays(widget.notes, year);
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth < 520 ? 2 : (c.maxWidth < 900 ? 3 : 4);
      // La primera vez, con el mes que toca a la vista.
      _scroll ??= () {
        final cellW = (c.maxWidth - 24 - (cols - 1) * 10) / cols;
        final rowH = cellW / 0.92 + 10;
        final rows = (12 / cols).ceil();
        final top = 4 + (widget.focus - 1) ~/ cols * rowH;
        final max = 4 + rows * rowH - 10 + 24 - c.maxHeight;
        final want = top - (c.maxHeight - rowH) / 2;
        return ScrollController(
            initialScrollOffset: max <= 0 ? 0 : want.clamp(0.0, max));
      }();
      return GridView.builder(
        controller: _scroll,
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: cols,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 0.92,
        ),
        itemCount: 12,
        itemBuilder: (context, m) => _MiniMonth(
          month: DateTime(year, m + 1),
          busy: busy,
          onDay: onDay,
          onMonth: onMonth,
        ),
      );
    });
  }
}

class _MiniMonth extends StatelessWidget {
  const _MiniMonth({
    required this.month,
    required this.busy,
    required this.onDay,
    required this.onMonth,
  });

  final DateTime month;
  final Map<DateTime, int> busy;
  final void Function(DateTime) onDay;
  final void Function(DateTime) onMonth;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final today = _day(DateTime.now());
    final start = _monday(month);
    final isThisMonth = month.year == today.year && month.month == today.month;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
      decoration: BoxDecoration(
        color: isThisMonth ? p.accent.withValues(alpha: 0.06) : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => onMonth(month),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
            child: Text(_capital(tr(mesesNombre[month.month - 1])),
                style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isThisMonth ? p.accent : null)),
          ),
        ),
        const SizedBox(height: 4),
        Row(children: [
          for (final d in diasIniciales)
            Expanded(
              child: Text(d,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w700,
                      color: p.secondary)),
            ),
        ]),
        const SizedBox(height: 2),
        Expanded(
          child: Column(children: [
            for (var w = 0; w < 6; w++)
              Expanded(
                child: Row(children: [
                  for (var i = 0; i < 7; i++)
                    Expanded(
                        child: _dayCell(
                            context, _plusDays(start, w * 7 + i), today)),
                ]),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _dayCell(BuildContext context, DateTime d, DateTime today) {
    if (d.month != month.month) return const SizedBox();
    final p = Palette.of(context);
    final n = busy[d] ?? 0;
    final isToday = d == today;
    return Tooltip(
      message: n == 0
          ? fechaDia(d)
          : '${fechaDia(d)} · ${trn(n, '{0} evento o tarea', '{0} eventos y tareas')}',
      waitDuration: const Duration(milliseconds: 500),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: () => onDay(d),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 26, maxHeight: 26),
            child: AspectRatio(
              aspectRatio: 1,
              child: Container(
                margin: const EdgeInsets.all(1),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isToday
                      ? p.accent
                      : (n == 0
                          ? null
                          : p.accent.withValues(
                              alpha: (0.08 + 0.06 * n).clamp(0.08, 0.32))),
                ),
                child: FittedBox(
                  child: Padding(
                    padding: const EdgeInsets.all(2),
                    child: Text('${d.day}',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: n > 0 || isToday
                                ? FontWeight.w800
                                : FontWeight.w400,
                            color: isToday
                                ? p.onAccent
                                : (n > 0 ? null : p.secondary))),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cabecera del día elegido: día de la semana, fecha, qué hay (eventos,
/// tareas, pendientes) y botón para crear algo ese día.
class _DayHeader extends StatelessWidget {
  const _DayHeader(
      {required this.day, required this.notes, required this.onNew});
  final DateTime day;
  final List<Note> notes;
  final void Function(Offset at) onNew;

  @override
  Widget build(BuildContext context) {
    final sameYear = day.year == DateTime.now().year;
    final events = notes.where((n) => n.isCalendarEvent).length;
    final tasks = notes.length - events;
    final pending = notes.where((n) => n.checkable && !n.done).length;
    final parts = [
      if (events > 0) trn(events, '{0} evento', '{0} eventos'),
      if (tasks > 0) trn(tasks, '{0} tarea', '{0} tareas'),
      if (pending > 0) trf('{0} por hacer', [pending]),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 14, 10),
      child: Row(children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr(_diasSemana[day.weekday - 1]).toUpperCase(),
                  style: TextStyle(
                      fontSize: 11.5,
                      letterSpacing: 1.2,
                      fontWeight: FontWeight.w700,
                      color: Palette.accent(context))),
              const SizedBox(height: 2),
              Text(
                  sameYear
                      ? trf('{0} de {1}',
                          [day.day, tr(mesesNombre[day.month - 1])])
                      : trf('{0} de {1} de {2}',
                          [day.day, tr(mesesNombre[day.month - 1]), day.year]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text(parts.isEmpty ? tr('Día libre') : parts.join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Palette.secondary(context), fontSize: 13)),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Builder(
          builder: (context) => Bouncy(
            child: IconButton.filledTonal(
              tooltip: tr('Nuevo evento o tarea'),
              onPressed: () {
                final box = context.findRenderObject() as RenderBox;
                onNew(box.localToGlobal(box.size.bottomLeft(Offset.zero)));
              },
              icon: const Icon(Icons.add_rounded),
            ),
          ),
        ),
      ]),
    );
  }
}
