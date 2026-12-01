import 'dart:math';

import '../ui/i18n.dart';

DateTime? _parseDate(Object? v) =>
    v is String && v.isNotEmpty ? DateTime.parse(v).toUtc() : null;

/// Formato antiguo (2.3): al cargar se convierte en casillas de la nota.
class Subtask {
  Subtask({required this.id, required this.text, this.done = false});
  final String id;
  String text;
  bool done;

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done};

  static Subtask? fromJson(Object? v) {
    if (v is! Map || v['id'] is! String) return null;
    return Subtask(
        id: v['id'] as String,
        text: (v['text'] as String?) ?? '',
        done: v['done'] == true);
  }
}

/// Postgres rechaza (error 400) el carácter nulo y las mitades sueltas de un
/// emoji; una sola nota así bloqueaba la subida de todas.
final _badForPg = RegExp(
    '\u0000|[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]');
String pgText(String s) => s.replaceAll(_badForPg, '');

class Note {
  Note({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.updatedAt,
    this.rich,
    this.folderId,
    this.remindAt,
    this.dueAt,
    this.done = false,
    this.color,
    this.pinned = false,
    this.deleted = false,
    this.vault = false,
    this.doneAt,
    this.archived = false,
    this.position,
    List<String>? links,
    this.repeat,
    this.ownerId,
    List<Subtask>? subtasks,
  })  : links = links ?? [],
        subtasks = subtasks ?? [];

  /// Cuenta dueña de la nota (distinta de la mía si me la han compartido).
  String? ownerId;

  /// Repetición de la tarea (ver `RepeatRule`). null = no se repite.
  String? repeat;

  /// Solo para leer notas de la 2.3: el repositorio las pasa a casillas.
  List<Subtask> subtasks;

  /// ¿Tiene casillas de verificación?
  bool get hasChecklist =>
      rich != null &&
      (rich!.contains('"unchecked"') || rich!.contains('"checked"'));

  /// Nota archivada: sale de las listas y se ve en ⋯ → Archivadas.
  bool archived;

  /// Posición en el orden personalizado (arrastrar). null = sin colocar.
  double? position;

  /// Cuándo se marcó como completada (para moverla a "Completadas").
  DateTime? doneAt;

  /// Notas enlazadas a mano (clic derecho → Enlazar), por id.
  List<String> links;

  final String id;

  /// Nota guardada en el Vault: oculta hasta desbloquearlo con la contraseña
  /// maestra (y nunca se muestra en los widgets de Android).
  bool vault;

  /// Color elegido para la nota (ARGB). null = colores por defecto.
  int? color;

  /// Texto plano (para la lista, la búsqueda y el widget).
  String content;

  /// Texto con formato (Delta de Quill en JSON). null = solo texto plano.
  String? rich;

  String? folderId;

  /// Notas temporales: inicio del periodo / primer aviso.
  DateTime? remindAt;

  /// Notas temporales: fecha límite.
  DateTime? dueAt;

  /// Tarea completada (deja de avisar).
  bool done;

  bool pinned;
  bool deleted;
  final DateTime createdAt;
  DateTime updatedAt;

  bool get isTemporal => dueAt != null;

  /// Marca en [links] de las tareas que se completan. Lo normal es que una
  /// nota temporal sea solo de calendario (con avisos, sin completar).
  /// shortcut: va en `links` para no necesitar otra migración; pasar a una
  /// columna si se añaden más opciones por nota.
  static const checkToken = 'opt:check';
  bool get checkable => links.contains(checkToken);

  /// Avisos propios de la tarea, en minutos antes de que acabe (en las de
  /// todo el día, días enteros a la hora de los avisos). Van en `links`
  /// para no necesitar otra migración.
  static const alertsPrefix = 'opt:alerts=';

  /// null = los avisos generales (Ajustes → Avisos); vacío = sin avisos.
  Set<int>? get alerts {
    for (final l in links) {
      if (!l.startsWith(alertsPrefix)) continue;
      final v = l.substring(alertsPrefix.length);
      if (v == 'off') return {};
      return v
          .split(',')
          .map(int.tryParse)
          .whereType<int>()
          .where((m) => m >= 0)
          .toSet();
    }
    return null;
  }

  /// Fin de la barra: las de un solo día acaban a las 24:00 de ese día.
  DateTime? get barEnd {
    final d = dueAt;
    // Solo las de todo el día acaban a medianoche; con hora, a esa hora (una
    // tarea "hoy a las 12" vence a las 12, no a las 00:00).
    if (d == null || !isSingleDay || !isAllDay) return d;
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day + 1).toUtc();
  }

  /// ¿Estamos dentro del día de una nota de un solo día?
  bool isToday([DateTime? now]) {
    if (!isSingleDay) return false;
    final n = (now ?? DateTime.now()).toUtc();
    return !n.isBefore(remindAt!) && n.isBefore(barEnd!);
  }

  /// 00:00 (hora local) del día de [due].
  static DateTime dayStart(DateTime due) {
    final d = due.toLocal();
    return DateTime(d.year, d.month, d.day);
  }

  /// Último minuto (hora local) del día de [due]: así se guarda "todo el día".
  static DateTime dayEnd(DateTime due) {
    final d = due.toLocal();
    return DateTime(d.year, d.month, d.day, 23, 59);
  }

  /// Sin hora clave: vence a las 23:59, que la rueda de horas (de 5 en 5 min)
  /// no permite elegir.
  /// shortcut: se deduce de las fechas para no necesitar otra migración; en
  /// otra zona horaria pasa a verse con hora.
  bool get isAllDay {
    final d = dueAt?.toLocal();
    return d != null && d.hour == 23 && d.minute == 59;
  }

  /// Evento importado (de un `.ics` o de Google Calendar).
  /// shortcut: se reconoce por su id (UUID v5 de `icsNoteId`, las notas usan
  /// v4); añadir una columna si algún día se puede convertir en nota normal.
  bool get isImported => id.length == 36 && id[14] == '5';

  /// Marca en [links] de los eventos creados en el calendario.
  static const eventToken = 'opt:event';

  /// Evento: solo se ve en el calendario, nunca en la lista de notas (pero
  /// se puede abrir y escribir dentro). Los importados también lo son.
  bool get isCalendarEvent => isImported || links.contains(eventToken);

  /// Ocupa más de un día en el calendario (sale como línea en el mes).
  bool get spansDays {
    final d = dueAt;
    if (d == null) return false;
    final s = periodStart.toLocal(), e = d.toLocal();
    return DateTime(s.year, s.month, s.day) != DateTime(e.year, e.month, e.day);
  }

  /// Nota de un solo día: empieza a las 00:00 locales del día en que vence.
  /// shortcut: se guarda en `remindAt` para no necesitar otra migración; si se
  /// abre en otra zona horaria pasa a verse como periodo normal.
  bool get isSingleDay {
    final r = remindAt, d = dueAt;
    return r != null && d != null && r.isAtSameMomentAs(dayStart(d));
  }

  /// Orden en el calendario: primero las de un solo día, luego por fecha.
  static int calendarOrder(Note a, Note b) {
    if (a.isSingleDay != b.isSingleDay) return a.isSingleDay ? -1 : 1;
    return a.dueAt!.compareTo(b.dueAt!);
  }

  /// Las notas de un solo día no muestran la barra hasta ese día.
  bool showsBar([DateTime? now]) =>
      !isSingleDay || !(now ?? DateTime.now()).isBefore(remindAt!);

  /// Inicio del periodo para el calendario y la barra de progreso.
  DateTime get periodStart {
    final s = remindAt ?? createdAt;
    final d = dueAt;
    return d != null && s.isAfter(d) ? d : s;
  }

  /// Fracción del tiempo ya consumido (0 = recién empezada, 1 = vencida).
  double progress([DateTime? now]) {
    final d = barEnd;
    if (d == null) return 0;
    final n = (now ?? DateTime.now()).toUtc();
    final total = d.difference(periodStart).inSeconds;
    if (total <= 0) return n.isBefore(d) ? 0 : 1;
    return (n.difference(periodStart).inSeconds / total).clamp(0.0, 1.0);
  }

  /// Vencida: solo las tareas que se completan (un evento simplemente acaba).
  bool isOverdue([DateTime? now]) =>
      dueAt != null &&
      checkable &&
      !done &&
      (now ?? DateTime.now()).toUtc().isAfter(barEnd!);

  /// Ya pasó su fecha (tarea o evento).
  bool isPast([DateTime? now]) =>
      dueAt != null && (now ?? DateTime.now()).toUtc().isAfter(barEnd!);

  /// Las imágenes ocupan un carácter U+FFFC en el texto plano: no cuentan
  /// para el título ni para la vista previa.
  // Las líneas se calculan una vez por texto (la lista las pide en cada
  // fila que entra en pantalla; con notas largas trocearlas era lento).
  String? _linesOf;
  List<String> _linesMemo = const [];
  List<String> get _lines {
    if (!identical(_linesOf, content)) {
      _linesOf = content;
      _linesMemo = content
          .split('\n')
          .map((l) => l.replaceAll('\uFFFC', '').trim())
          .where((l) => l.isNotEmpty)
          .toList();
    }
    return _linesMemo;
  }

  /// Primera línea con texto = título (como en Notas de iPhone).
  String get title {
    final l = _lines;
    if (l.isNotEmpty) return l.first;
    if (rich?.contains('oga-board') ?? false) return tr('Nota de pizarra');
    if (hasImages) return tr('Imagen');
    return hasFiles ? tr('Adjunto') : tr('Nota nueva');
  }

  /// ¿Tiene alguna imagen?
  bool get hasImages =>
      content.contains('\uFFFC') && (rich == null || rich!.contains('"image"'));

  /// ¿Tiene adjuntos (PDF, archivos, notas de voz)?
  bool get hasFiles => rich?.contains('ogf://') ?? false;

  String get preview {
    final l = _lines;
    return l.length < 2 ? '' : l.sublist(1).join(' ');
  }

  /// La vista previa corta para las listas (una línea): preparar el texto
  /// entero de una nota larga en cada fila hacía ir lento el desplazamiento.
  String get snippet {
    final l = _lines;
    if (l.length < 2) return '';
    final b = StringBuffer();
    for (var i = 1; i < l.length && b.length < 200; i++) {
      if (b.isNotEmpty) b.write(' ');
      b.write(l[i]);
    }
    final s = b.toString();
    return s.length > 200 ? s.substring(0, 200) : s;
  }

  /// ¿Tiene texto además del título?
  bool get hasPreview {
    return _lines.length >= 2;
  }

  bool get isEmpty => content.trim().isEmpty;

  /// [withVault] = false cuando Supabase aún no tiene las columnas de la
  /// migración 005 (`vault`, `links`, `done_at`): el resto se sigue subiendo.
  /// [withArchive] = false si falta la migración 006 (`archived`, `position`).
  /// [withTasks] = false si falta la migración 008 (`repeat`, `subtasks`).
  Map<String, dynamic> toRow(
          {String? userId,
          bool withVault = true,
          bool withArchive = true,
          bool withTasks = true}) =>
      {
        'id': id,
        if ((userId ?? ownerId) != null) 'user_id': userId ?? ownerId,
        'content': pgText(content),
        'rich': rich == null ? null : pgText(rich!),
        'folder_id': folderId,
        if (withVault) 'vault': vault,
        if (withVault) 'links': links,
        if (withVault) 'done_at': doneAt?.toUtc().toIso8601String(),
        if (withArchive) 'archived': archived,
        if (withArchive) 'position': position,
        if (withTasks) 'repeat': repeat,
        if (withTasks) 'subtasks': [for (final t in subtasks) t.toJson()],
        'remind_at': remindAt?.toUtc().toIso8601String(),
        'due_at': dueAt?.toUtc().toIso8601String(),
        'done': done,
        'color': color,
        'pinned': pinned,
        'deleted': deleted,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory Note.fromRow(Map<String, dynamic> r) {
    final updated = DateTime.parse(r['updated_at'] as String).toUtc();
    return Note(
      id: r['id'] as String,
      content: (r['content'] as String?) ?? '',
      rich: r['rich'] as String?,
      folderId: r['folder_id'] as String?,
      remindAt: _parseDate(r['remind_at']),
      dueAt: _parseDate(r['due_at']),
      done: r['done'] == true,
      color: r['color'] is num ? (r['color'] as num).toInt() : null,
      pinned: r['pinned'] == true,
      deleted: r['deleted'] == true,
      vault: r['vault'] == true,
      doneAt: _parseDate(r['done_at']),
      archived: r['archived'] == true,
      position: (r['position'] as num?)?.toDouble(),
      links: r['links'] is List
          ? (r['links'] as List).whereType<String>().toList()
          : null,
      repeat: r['repeat'] as String?,
      ownerId: r['user_id'] as String?,
      subtasks: r['subtasks'] is List
          ? (r['subtasks'] as List)
              .map(Subtask.fromJson)
              .whereType<Subtask>()
              .toList()
          : null,
      createdAt: _parseDate(r['created_at']) ?? updated,
      updatedAt: updated,
    );
  }
}

class Folder {
  Folder({
    required this.id,
    required this.name,
    required this.createdAt,
    required this.updatedAt,
    this.color,
    this.deleted = false,
    this.parentId,
    this.position,
    this.treeKnown = true,
  });

  final String id;
  String name;
  int? color;
  bool deleted;
  final DateTime createdAt;
  DateTime updatedAt;

  /// Carpeta que la contiene (null = arriba del todo).
  String? parentId;

  /// Orden entre sus hermanas (null = por fecha de creación).
  double? position;

  /// false si la fila no traía `parent_id` (Supabase sin la migración 014):
  /// entonces se conservan la carpeta madre y el orden de este dispositivo.
  final bool treeKnown;

  /// Para ordenar: la posición elegida o, si no, la fecha de creación.
  double get sortKey => position ?? createdAt.millisecondsSinceEpoch.toDouble();

  Map<String, dynamic> toRow({String? userId, bool tree = true}) => {
        'id': id,
        if (userId != null) 'user_id': userId,
        'name': name,
        'color': color,
        'deleted': deleted,
        if (tree) 'parent_id': parentId,
        if (tree) 'position': position,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory Folder.fromRow(Map<String, dynamic> r) {
    final updated = DateTime.parse(r['updated_at'] as String).toUtc();
    final c = r['color'];
    return Folder(
      id: r['id'] as String,
      name: (r['name'] as String?) ?? '',
      color: c is int ? c : (c is num ? c.toInt() : null),
      deleted: r['deleted'] == true,
      parentId: r['parent_id'] as String?,
      position: (r['position'] as num?)?.toDouble(),
      treeKnown: r.containsKey('parent_id'),
      createdAt: _parseDate(r['created_at']) ?? updated,
      updatedAt: updated,
    );
  }
}

/// UUID v4 sin dependencias externas.
String newNoteId() {
  final r = Random.secure();
  final b = List<int>.generate(16, (_) => r.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}
