import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/smart_date.dart';

void main() {
  // Miércoles 2 de diciembre de 2026, 10:00.
  final now = DateTime(2026, 12, 2, 10);
  SmartDate? p(String s) => parseSmartDate(s, now: now);

  test('días con palabras', () {
    expect(p('Dentista mañana')!.due, DateTime(2026, 12, 3));
    expect(p('Dentista mañana')!.title, 'Dentista');
    expect(p('Llamar pasado mañana')!.due, DateTime(2026, 12, 4));
    expect(p('Pagar hoy')!.due, DateTime(2026, 12, 2));
    expect(p('Call mom tomorrow')!.due, DateTime(2026, 12, 3));
    expect(p('Examen el viernes')!.due, DateTime(2026, 12, 4));
    expect(p('Examen el miércoles')!.due, DateTime(2026, 12, 9));
    expect(p('Gym next monday')!.due, DateTime(2026, 12, 7));
    expect(p('Revisar en 3 días')!.due, DateTime(2026, 12, 5));
    expect(p('Revisar en 2 semanas')!.due, DateTime(2026, 12, 16));
    expect(p('Plan la próxima semana')!.due, DateTime(2026, 12, 7));
    expect(p('Cena 24 dic')!.due, DateTime(2026, 12, 24));
    expect(p('Cumple el 5 de enero')!.due, DateTime(2027, 1, 5));
    expect(p('Entrega 15/12')!.due, DateTime(2026, 12, 15));
    expect(p('Entrega 15/12')!.hasTime, isFalse);
  });

  test('horas', () {
    final a = p('Dentista mañana a las 5')!;
    expect(a.due, DateTime(2026, 12, 3, 17));
    expect(a.hasTime, isTrue);
    expect(a.title, 'Dentista');
    expect(p('Reunión a las 9:30')!.due,
        DateTime(2026, 12, 2, 9, 30).add(const Duration(days: 1)),
        reason: 'ya pasó hoy → mañana');
    expect(p('Reunión 17:30')!.due, DateTime(2026, 12, 2, 17, 30));
    expect(p('Call at 5pm friday')!.due, DateTime(2026, 12, 4, 17));
    expect(p('Call at 11am')!.due, DateTime(2026, 12, 2, 11));
    final h = p('Entregar práctica mañana hasta las 12')!;
    expect(h.due, DateTime(2026, 12, 3, 12));
    expect(h.title, 'Entregar práctica');
    expect(p('Pagar antes de las 14:00 el viernes')!.due,
        DateTime(2026, 12, 4, 14));
  });

  test('sin fecha no cambia nada', () {
    expect(p('Comprar 5 huevos'), isNull);
    expect(p('Ideas para el lunes'), isNotNull); // sí es una fecha
    expect(p('Rutina por la mañana'), isNull);
    expect(p('mañana'), isNull, reason: 'sin título no se toca');
    expect(p('Notas de clase'), isNull);
    expect(p('Cita 31/02'), isNull);
  });
}
