import 'package:flutter_test/flutter_test.dart';
import 'package:notas/models/note.dart';
import 'package:notas/ui/calendar_view.dart';
import 'package:notas/ui/time_grid.dart';

Note _n(String id, DateTime start, DateTime due, {List<String>? links}) => Note(
    id: '00000000-0000-4000-8000-${id.padLeft(12, '0')}',
    content: id,
    createdAt: start.toUtc(),
    updatedAt: start.toUtc(),
    remindAt: start.toUtc(),
    dueAt: due.toUtc(),
    links: links);

void main() {
  final day = DateTime(2026, 12, 2);

  test('arriba lo de todo el día y lo de varios días; el resto en su hora', () {
    final allDay = _n('1', Note.dayStart(day), Note.dayEnd(day));
    final multi = _n('2', DateTime(2026, 11, 30, 9), DateTime(2026, 12, 4, 9));
    final at12 = _n('3', Note.dayStart(day), DateTime(2026, 12, 2, 12));
    final range = _n('4', DateTime(2026, 12, 2, 10), DateTime(2026, 12, 2, 11));
    final out = layoutDay([allDay, multi, at12, range], day);
    expect(out.allDay.map((n) => n.content), ['1', '2']);
    expect([
      for (final s in out.timed) (s.note.content, s.start, s.end)
    ], [
      ('4', 600, 660),
      // Vence a las 12: una hora desde las 12.
      ('3', 720, 780),
    ]);
  });

  test('lo que se solapa va en columnas', () {
    final a = _n('a', DateTime(2026, 12, 2, 9), DateTime(2026, 12, 2, 11));
    final b = _n('b', DateTime(2026, 12, 2, 10), DateTime(2026, 12, 2, 12));
    final c = _n('c', DateTime(2026, 12, 2, 13), DateTime(2026, 12, 2, 14));
    final out = layoutDay([a, b, c], day).timed;
    expect([for (final s in out) (s.col, s.cols)], [(0, 2), (1, 2), (0, 1)]);
  });

  test('el mes pinta lo continuo y lo de un día entero, no lo de una hora', () {
    final one = _n('1', Note.dayStart(day), Note.dayEnd(day));
    final two = _n('2', DateTime(2026, 12, 2, 9), DateTime(2026, 12, 2, 10));
    final at12 = _n('4', Note.dayStart(day), DateTime(2026, 12, 2, 12));
    final multi = _n('3', DateTime(2026, 12, 1, 9), DateTime(2026, 12, 3, 9));
    expect([one, two, at12, multi].where(isMonthLine).map((n) => n.content),
        ['1', '3']);
    // El año solo cuenta lo de un día (entero o con hora).
    expect(busyDays([one, two, at12, multi], 2026), {day: 3});
  });

  test('los eventos creados en el calendario no salen como notas', () {
    final e = _n('5', day, day, links: [Note.eventToken]);
    expect(e.isCalendarEvent, isTrue);
    expect(e.isImported, isFalse);
  });

  test('barras de varios días: filas y "+N" de las que no caben', () {
    final days = [for (var i = 0; i < 7; i++) DateTime(2026, 11, 23 + i)];
    DateTime d(int i, [int h = 12]) => DateTime(2026, 11, 23 + i, h);
    final notes = [
      for (var i = 0; i < 7; i++) _n('n$i', d(i % 2, 9), d(5, 18)),
      _n('x', d(-3), d(1)), // empieza la semana anterior
    ];
    final bars = layoutSpans(notes, days);
    // Las que se solapan, cada una en su fila; la que viene de antes, cortada.
    expect(bars.map((b) => b.lane).toSet().length, 8);
    final x = bars.firstWhere((b) => b.note.content == 'x');
    expect((x.first, x.cutStart, x.cutEnd), (0, true, false));
  });

  test('dos barras que no coinciden comparten fila', () {
    final days = [for (var i = 0; i < 7; i++) DateTime(2026, 11, 23 + i)];
    final bars = layoutSpans([
      _n('a', DateTime(2026, 11, 23, 9), DateTime(2026, 11, 24, 9)),
      _n('b', DateTime(2026, 11, 26, 9), DateTime(2026, 11, 27, 9)),
    ], days);
    expect(bars[0].lane, bars[1].lane);
  });

  test('lo que más dura va en la fila 0 (abajo en el mes)', () {
    final days = [for (var i = 0; i < 7; i++) DateTime(2026, 11, 23 + i)];
    final bars = layoutSpans([
      _n('corta', DateTime(2026, 11, 23, 9), DateTime(2026, 11, 24, 9)),
      _n('larga', DateTime(2026, 11, 24, 9), DateTime(2026, 12, 20, 9)),
    ], days);
    final lane = {for (final b in bars) b.note.content: b.lane};
    expect(lane, {'larga': 0, 'corta': 1});
  });
}
