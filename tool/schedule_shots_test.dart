// Capturas de la hoja «Fechas» (Nota temporal y avisos), PC y móvil, para
// revisar el diseño sin abrir la app:
//
//   flutter test tool/schedule_shots_test.dart   →  build/schedule_shots/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/notes_repository.dart';
import 'package:notas/models/note.dart';
import 'package:notas/ui/schedule_sheet.dart';
import 'package:notas/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final _root = GlobalKey();

Future<void> _loadFonts() async {
  var d = File(Platform.resolvedExecutable).parent;
  while (
      !Directory('${d.path}/bin/cache/artifacts/material_fonts').existsSync()) {
    d = d.parent;
  }
  final all = Directory('${d.path}/bin/cache/artifacts/material_fonts')
      .listSync()
      .whereType<File>()
      .toList();
  Future<void> load(String family, Iterable<File> files) async {
    final loader = FontLoader(family);
    for (final f in files) {
      loader.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    }
    await loader.load();
  }

  await load('Roboto', all.where((f) => f.path.contains('roboto-')));
  await load('MaterialIcons',
      all.where((f) => f.path.toLowerCase().contains('materialicons')));
}

void main() {
  setUpAll(_loadFonts);

  for (final (name, size) in [
    ('pc', const Size(900, 900)),
    ('movil', const Size(390, 844)),
  ]) {
    for (final (kind, timed, multi) in [
      ('dia', false, false),
      ('hora', true, false),
      ('varios', false, true),
    ]) {
      for (final dark in [false, true]) {
        testWidgets('$name $kind ${dark ? 'oscuro' : 'claro'}',
            (tester) async {
          // ignore: invalid_use_of_visible_for_testing_member
          SharedPreferences.setMockInitialValues({});
          tester.view.physicalSize = size * 2;
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final repo = NotesRepository(
              SupabaseClient('http://127.0.0.1:9', 'clave',
                  authOptions:
                      const AuthClientOptions(autoRefreshToken: false)),
              'demo');
          repo.loaded = true;
          final t = DateTime.now();
          final due = timed
              ? DateTime(t.year, t.month, t.day + 2, 12)
              : Note.dayEnd(DateTime(t.year, t.month, t.day + 2));
          final n = repo.createNote(
              remindAt: (multi
                      ? DateTime(t.year, t.month, t.day - 1)
                      : Note.dayStart(due))
                  .toUtc(),
              dueAt: due.toUtc(),
              links: [Note.checkToken]);
          repo.updateContent(n.id, 'Entregar práctica');
          await tester.pumpWidget(RepaintBoundary(
            key: _root,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(themeById(''),
                  dark ? Brightness.dark : Brightness.light),
              home: Scaffold(
                body: Builder(
                  builder: (context) => Center(
                    child: TextButton(
                      onPressed: () => showScheduleSheet(context, repo, n.id),
                      child: const Text('abrir'),
                    ),
                  ),
                ),
              ),
            ),
          ));
          await tester.tap(find.text('abrir'));
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          final error = tester.takeException();
          await tester.runAsync(() async {
            final b = _root.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
            final image = await b.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            Directory('build/schedule_shots').createSync(recursive: true);
            File('build/schedule_shots/$name-$kind-${dark ? 'oscuro' : 'claro'}.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
          });
          expect(error, isNull);
          await tester.pumpWidget(const SizedBox());
          repo.dispose();
          await tester.pump(const Duration(minutes: 5));
        });
      }
    }
  }
}
