import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/notes_repository.dart';
import 'package:notas/ui/i18n.dart';
import 'package:notas/ui/schedule_sheet.dart';
import 'package:notas/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  testWidgets('mantener pulsado y arrastrar elige varios días', (t) async {
    appLanguage.code = 'es';
    SharedPreferences.setMockInitialValues({});
    t.view.physicalSize = const Size(600, 1000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final repo = NotesRepository(
        SupabaseClient('http://127.0.0.1:9', 'clave-de-prueba',
            authOptions: const AuthClientOptions(autoRefreshToken: false)),
        'demo')
      ..loaded = true;
    final note = repo.createNote();
    await t.pumpWidget(MaterialApp(
      theme: buildTheme(themeById(''), Brightness.light),
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => showScheduleSheet(context, repo, note.id),
            child: const Text('abrir'),
          ),
        ),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();

    // El calendario abre en el mes de mañana; 15 y 17 salen una sola vez.
    final g = await t.startGesture(t.getCenter(find.text('15')),
        kind: PointerDeviceKind.mouse);
    await t.pump(const Duration(milliseconds: 700));
    await g.moveTo(t.getCenter(find.text('16')));
    await t.pump(const Duration(milliseconds: 50));
    await g.moveTo(t.getCenter(find.text('17')));
    await t.pump(const Duration(milliseconds: 50));
    await g.up();
    await t.pumpAndSettle();

    await t.ensureVisible(find.text('Guardar'));
    await t.pumpAndSettle();
    await t.tap(find.text('Guardar'));
    await t.pumpAndSettle();
    final n = repo.byId(note.id)!;
    expect(n.remindAt!.toLocal().day, 15);
    expect(n.dueAt!.toLocal().day, 17);
    expect(n.isSingleDay, isFalse);

    await t.pumpWidget(const SizedBox());
    repo.dispose();
    await t.pump(const Duration(minutes: 5));
  });
}
