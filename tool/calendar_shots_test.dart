// Capturas del calendario (Mes, Semana y Día; PC y móvil) con datos de
// ejemplo, para revisar el diseño sin abrir la app:
//
//   flutter test tool/calendar_shots_test.dart   →  build/calendar_shots/*.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/notes_repository.dart';
import 'package:notas/models/note.dart';
import 'package:notas/ui/calendar_view.dart';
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

void _seed(NotesRepository repo) {
  final t = DateTime.now();
  final mon = DateTime(t.year, t.month, t.day - (t.weekday - 1));
  DateTime at(int d, [int h = 0, int m = 0]) =>
      DateTime(mon.year, mon.month, mon.day + d, h, m);
  void add(String text, DateTime start, DateTime due,
      {bool event = false, int? color, bool done = false}) {
    final n = repo.createNote(
        remindAt: start.toUtc(),
        dueAt: due.toUtc(),
        links: [event ? Note.eventToken : Note.checkToken]);
    repo.updateContent(n.id, text);
    if (color != null) n.color = color;
    if (done) n.done = true;
  }

  for (final d in [0, 2, 3, 4]) {
    add('Cálculo · Clase magistral', at(d, 10), at(d, 12),
        event: true, color: 0xFF3D6FB6);
  }
  for (final d in [1, 3]) {
    add('Programación 1 · Prácticas', at(d, 8), at(d, 10),
        event: true, color: 0xFF8E5BA8);
  }
  add('Álgebra · Laboratorio', at(1, 10), at(1, 12),
      event: true, color: 0xFF8A9A3B);
  add('Fundamentos de empresa', at(3, 12), at(3, 14),
      event: true, color: 0xFFE8772E);
  add('Tutoría', at(3, 11), at(3, 12), event: true);
  add('Entregar resumen de álgebra', Note.dayStart(at(2)), at(2, 12));
  add('Llamar al dentista', Note.dayStart(at(4)), at(4, 17), done: true);
  add('Programación · Práctica 5', at(-3, 9), Note.dayEnd(at(5)),
      color: 0xFFD9534F);
  add('IC · Práctica 5', at(0, 9), at(14, 9), color: 0xFFD99A00);
  add('Verificar Search Console', at(-2), Note.dayEnd(at(25)));
  add('Día de la Constitución', Note.dayStart(at(6)), Note.dayEnd(at(6)),
      event: true, color: 0xFF3E8E6A);
  add('Peluquería', Note.dayStart(at(5)), at(5, 11, 30), event: true);
  add('Cumpleaños de Ana', Note.dayStart(at(9)), Note.dayEnd(at(9)),
      event: true, color: 0xFFD86F8E);
  add('Examen de álgebra', at(9, 8), at(9, 10), event: true);
  add('Repaso tema 4', Note.dayStart(at(9)), at(9, 20));
}

void main() {
  setUpAll(_loadFonts);

  for (final (name, size) in [
    ('pc', const Size(1180, 820)),
    ('movil', const Size(390, 844)),
  ]) {
    for (final mode in CalendarMode.values) {
      for (final dark in [false, true]) {
        testWidgets('$name ${mode.name} ${dark ? 'oscuro' : 'claro'}',
            (tester) async {
          // ignore: invalid_use_of_visible_for_testing_member
          SharedPreferences.setMockInitialValues(
              {'flutter.calendario_vista': mode.name});
          tester.view.physicalSize = size * 2;
          tester.view.devicePixelRatio = 2;
          addTearDown(tester.view.reset);
          final repo = NotesRepository(
              SupabaseClient('http://127.0.0.1:9', 'clave',
                  authOptions:
                      const AuthClientOptions(autoRefreshToken: false)),
              'demo');
          repo.loaded = true;
          _seed(repo);
          await tester.pumpWidget(RepaintBoundary(
            key: _root,
            child: MaterialApp(
              debugShowCheckedModeBanner: false,
              theme: buildTheme(themeById(''),
                  dark ? Brightness.dark : Brightness.light),
              home: Scaffold(
                body: SafeArea(
                  child: CalendarView(
                    repo: repo,
                    onOpenNote: (_) {},
                    onNewOnDay: (_, {event = false, hour}) {},
                    onEditDates: (_) {},
                  ),
                ),
              ),
            ),
          ));
          for (var i = 0; i < 12; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          await tester.runAsync(() async {
            final b = _root.currentContext!.findRenderObject()
                as RenderRepaintBoundary;
            final image = await b.toImage(pixelRatio: 1);
            final data = await image.toByteData(format: ui.ImageByteFormat.png);
            Directory('build/calendar_shots').createSync(recursive: true);
            File('build/calendar_shots/$name-${mode.name}-${dark ? 'oscuro' : 'claro'}.png')
                .writeAsBytesSync(data!.buffer.asUint8List());
          });
          await tester.pumpWidget(const SizedBox());
          repo.dispose();
          await tester.pump(const Duration(minutes: 5));
        });
      }
    }
  }
}
