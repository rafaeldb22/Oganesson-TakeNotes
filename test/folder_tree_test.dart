import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/notes_repository.dart';
import 'package:notas/models/note.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

NotesRepository _repo() => NotesRepository(
    SupabaseClient('http://127.0.0.1:9', 'k',
        authOptions: const AuthClientOptions(autoRefreshToken: false)),
    'demo')
  ..loaded = true;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('subcarpetas: crear, mover, ordenar y borrar sin perder notas', () {
    final r = _repo();
    final a = r.createFolder('A');
    final b = r.createFolder('B');
    final c = r.createFolder('C', parentId: a.id);
    expect(r.childrenOf(null).map((f) => f.name), ['A', 'B']);
    expect(r.childrenOf(a.id).map((f) => f.name), ['C']);

    // No se puede meter A dentro de su propia subcarpeta.
    expect(r.moveFolder(a.id, parentId: c.id), isFalse);
    expect(r.folderInside(c.id, a.id), isTrue);

    // B dentro de A, antes de C.
    expect(r.moveFolder(b.id, parentId: a.id, beforeId: c.id), isTrue);
    expect(r.childrenOf(a.id).map((f) => f.name), ['B', 'C']);
    expect(r.childrenOf(null).map((f) => f.name), ['A']);

    // Reordenar arriba del todo.
    r.moveFolder(c.id, parentId: null);
    r.moveFolder(c.id, parentId: null, beforeId: a.id);
    expect(r.childrenOf(null).map((f) => f.name), ['C', 'A']);

    // Al borrar A, B y su nota suben a donde estaba A.
    final n = r.createNote(folderId: b.id);
    final m = r.createNote(folderId: a.id);
    r.deleteFolder(a.id);
    expect(r.childrenOf(null).map((f) => f.name), containsAll(['C', 'B']));
    expect(r.byId(n.id)!.folderId, b.id);
    expect(r.byId(m.id)!.folderId, isNull);
    r.dispose();
  });

  test('sin la migración 014 se conserva el árbol local', () {
    final local = Folder(
        id: 'x',
        name: 'Hija',
        parentId: 'p',
        position: 2,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026));
    final row = local.toRow(tree: false);
    expect(row.containsKey('parent_id'), isFalse);
    final back = Folder.fromRow(row);
    expect(back.treeKnown, isFalse);
    expect(Folder.fromRow(local.toRow()).parentId, 'p');
  });
}
