import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/notes_repository.dart';
import 'package:notas/ui/calendar_view.dart';
import 'package:notas/ui/format.dart';
import 'package:notas/ui/i18n.dart';
import 'package:notas/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('deslizar el panel del día pasa al siguiente y al anterior',
      (t) async {
    appLanguage.code = 'es';
    SharedPreferences.setMockInitialValues({});
    // Móvil: el mes arriba y el día debajo.
    t.view.physicalSize = const Size(400, 900);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = NotesRepository(
        SupabaseClient('http://127.0.0.1:9', 'clave-de-prueba',
            authOptions: const AuthClientOptions(autoRefreshToken: false)),
        'demo')
      ..loaded = true;
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(themeById(''), Brightness.light),
      home: Scaffold(
        body: CalendarView(
          repo: repo,
          onOpenNote: (_) {},
          onNewOnDay: (_, {event = false, hour}) {},
          onEditDates: (_) {},
        ),
      ),
    ));
    await t.pumpAndSettle();

    final now = DateTime.now();
    String label(DateTime d) =>
        trf('{0} de {1}', [d.day, tr(mesesNombre[d.month - 1])]);
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    expect(find.text(label(today)), findsOneWidget);

    // Hacia la izquierda: mañana (aunque sea de otro mes).
    await t.fling(find.text(label(today)), const Offset(-300, 0), 1200);
    await t.pumpAndSettle();
    expect(find.text(label(tomorrow)), findsOneWidget);

    // Hacia la derecha: vuelve a hoy.
    await t.fling(find.text(label(tomorrow)), const Offset(300, 0), 1200);
    await t.pumpAndSettle();
    expect(find.text(label(today)), findsOneWidget);

    await t.pumpWidget(const SizedBox());
    repo.dispose();
    await t.pump(const Duration(minutes: 5));
  });
}
