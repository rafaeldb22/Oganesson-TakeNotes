import 'package:flutter_test/flutter_test.dart';
import 'package:notas/models/note.dart';

void main() {
  test('pgText quita lo que Postgres rechaza y deja los emojis enteros', () {
    expect(pgText('hola\u0000mundo'), 'holamundo');
    expect(pgText('roto \uD83D fin'), 'roto  fin');
    expect(pgText('suelto \uDE00'), 'suelto ');
    expect(pgText('bien 😀 ñ'), 'bien 😀 ñ');
  });
}
