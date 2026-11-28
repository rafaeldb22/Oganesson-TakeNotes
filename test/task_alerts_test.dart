import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/reminders.dart';
import 'package:notas/models/note.dart';
import 'package:notas/ui/i18n.dart';

Note _task(DateTime due, {List<String>? links}) => Note(
    id: 'n',
    content: 'Tarea',
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
    remindAt: due.subtract(const Duration(days: 3)).toUtc(),
    dueAt: due.toUtc(),
    links: links ?? []);

void main() {
  setUp(() => appLanguage.code = 'es');
  const p = ReminderPrefs();
  final now = DateTime(2026, 12, 1, 8);

  test('avisos propios de una tarea con hora', () {
    final due = DateTime(2026, 12, 4, 18);
    final n = _task(due, links: ['${Note.alertsPrefix}0,30,1440']);
    expect(n.alerts, {0, 30, 1440});
    final times = [
      for (final (at, _) in reminderTimes(n, p, now)) at.toLocal()
    ];
    expect(times, [
      DateTime(2026, 12, 3, 18),
      DateTime(2026, 12, 4, 17, 30),
      DateTime(2026, 12, 4, 18),
    ]);
  });

  test('todo el día: días antes a la hora de los avisos', () {
    final due = Note.dayEnd(DateTime(2026, 12, 10));
    final n = _task(due, links: ['${Note.alertsPrefix}0,2880']);
    final times = [
      for (final (at, _) in reminderTimes(n, p, now)) at.toLocal()
    ];
    expect(times, [DateTime(2026, 12, 8, 9), DateTime(2026, 12, 10, 9)]);
  });

  test('sin avisos y por defecto', () {
    final due = DateTime(2026, 12, 4, 18);
    expect(
        reminderTimes(_task(due, links: ['${Note.alertsPrefix}off']), p, now),
        isEmpty);
    expect(_task(due).alerts, isNull);
    expect(reminderTimes(_task(due), p, now), isNotEmpty);
  });
}
