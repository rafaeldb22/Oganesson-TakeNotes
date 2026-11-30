/// Fechas escritas con palabras, como en Todoist o TickTick:
/// "Dentista mañana a las 5" → mañana a las 17:00, título "Dentista".
/// Entiende español e inglés: hoy/mañana/pasado mañana, días de la semana,
/// "en 3 días", "la próxima semana", "5 dic", "5/12" y horas ("a las 17:30",
/// "at 5pm", "17:30").
class SmartDate {
  const SmartDate(this.title, this.due, {required this.hasTime});

  /// El texto sin la parte de la fecha.
  final String title;

  /// Hora local (con hora) o el día (a las 00:00) si no se dijo hora.
  final DateTime due;
  final bool hasTime;
}

const _l = r'(?<![\p{L}\d])'; // inicio de palabra (también con tildes)
const _r = r'(?![\p{L}\d])'; // fin de palabra

const _weekdays = {
  'lunes': 1,
  'martes': 2,
  'miercoles': 3,
  'miércoles': 3,
  'jueves': 4,
  'viernes': 5,
  'sabado': 6,
  'sábado': 6,
  'domingo': 7,
  'monday': 1,
  'tuesday': 2,
  'wednesday': 3,
  'thursday': 4,
  'friday': 5,
  'saturday': 6,
  'sunday': 7,
};

const _months = {
  'ene': 1,
  'jan': 1,
  'feb': 2,
  'mar': 3,
  'abr': 4,
  'apr': 4,
  'may': 5,
  'jun': 6,
  'jul': 7,
  'ago': 8,
  'aug': 8,
  'sep': 9,
  'oct': 10,
  'nov': 11,
  'dic': 12,
  'dec': 12,
};

/// null si [line] no dice ninguna fecha (o no queda título sin ella).
SmartDate? parseSmartDate(String line, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final low = line.toLowerCase();
  if (low.length != line.length) return null;
  final today = DateTime(at.year, at.month, at.day);
  final cuts = <(int, int)>[];

  RegExpMatch? take(String pattern) {
    final m = RegExp('$_l(?:$pattern)$_r', unicode: true).firstMatch(low);
    if (m == null || cuts.any((c) => m.start < c.$2 && c.$1 < m.end)) {
      return null;
    }
    cuts.add((m.start, m.end));
    return m;
  }

  DateTime plus(int days) =>
      DateTime(today.year, today.month, today.day + days);

  // ---- hora
  int? hour, minute;
  final time =
      take(r'(?:hasta las?|antes de las?|a las?|until|by|at|@) ?(\d{1,2})(?:[:.](\d{2}))? ?(am|pm|h)?') ??
          take(r'(\d{1,2}):(\d{2}) ?(am|pm|h)?') ??
          take(r'(\d{1,2})() ?(am|pm)');
  if (time != null) {
    // Grupos: hora, minutos, am/pm/h.
    final suffix = time.group(3);
    var h = int.parse(time.group(1)!);
    final m = int.tryParse(time.group(2) ?? '') ?? 0;
    if (suffix == 'pm' && h < 12) h += 12;
    if (suffix == 'am' && h == 12) h = 0;
    // "a las 5" casi siempre es por la tarde.
    if (suffix == null && h >= 1 && h <= 7) h += 12;
    if (h > 23 || m > 59) {
      cuts.removeLast();
    } else {
      hour = h;
      minute = m;
    }
  }

  // ---- día
  DateTime? day;
  RegExpMatch? m;
  if (take(r'pasado mañana|day after tomorrow') != null) {
    day = plus(2);
  } else if ((m = take(r'(la |por la )?mañana|tomorrow')) != null) {
    // "por la mañana" es la hora del día, no mañana.
    if (m!.group(1) == null) {
      day = plus(1);
    } else {
      cuts.removeLast();
    }
  }
  if (day == null && take(r'hoy|today|tonight|esta noche|esta tarde') != null) {
    day = today;
  }
  if (day == null &&
      take(r'(?:la )?pr[oó]xima semana|(?:la )?semana que viene|next week') !=
          null) {
    day = plus(8 - today.weekday); // el lunes que viene
  }
  if (day == null &&
      (m = take(r'(?:en|in) (\d{1,3}) (d[ií]as?|days?|semanas?|weeks?)')) !=
          null) {
    final n = int.parse(m!.group(1)!);
    day = plus(m.group(2)!.startsWith(RegExp('s|w')) ? n * 7 : n);
  }
  if (day == null &&
      (m = take('(?:el |este |next |on |el pr[oó]ximo |pr[oó]ximo )?'
              '(${_weekdays.keys.join('|')})')) !=
          null) {
    final diff = (_weekdays[m!.group(1)]! - today.weekday) % 7;
    day = plus(diff == 0 ? 7 : diff);
  }
  if (day == null &&
      (m = take('(?:el )?(\\d{1,2}) (?:de )?(${_months.keys.join('|')})'
              '[\\p{L}]*\\.?')) !=
          null) {
    day = _dayOf(today, _months[m!.group(2)]!, int.parse(m.group(1)!));
    if (day == null) cuts.removeLast();
  }
  if (day == null && (m = take(r'(?:el )?(\d{1,2})/(\d{1,2})')) != null) {
    day = _dayOf(today, int.parse(m!.group(2)!), int.parse(m.group(1)!));
    if (day == null) cuts.removeLast();
  }

  if (day == null && hour == null) return null;

  // ---- título sin la fecha
  var title = line;
  for (final (a, b) in cuts.toList()..sort((x, y) => y.$1.compareTo(x.$1))) {
    title = title.replaceRange(a, b, ' ');
  }
  title = title
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s,;:\-–]+|[\s,;:\-–]+$'), '');
  if (title.isEmpty) return null;

  if (hour == null) return SmartDate(title, day!, hasTime: false);
  var due = DateTime((day ?? today).year, (day ?? today).month,
      (day ?? today).day, hour, minute ?? 0);
  // Solo hora y ya pasó: mañana.
  if (day == null && due.isBefore(at)) {
    due = DateTime(due.year, due.month, due.day + 1, hour, minute ?? 0);
  }
  return SmartDate(title, due, hasTime: true);
}

/// El próximo [d]/[month] (el año que viene si ya pasó); null si no existe.
DateTime? _dayOf(DateTime today, int month, int d) {
  if (month < 1 || month > 12 || d < 1) return null;
  var x = DateTime(today.year, month, d);
  if (x.month != month) return null; // 31 de febrero
  if (x.isBefore(today)) x = DateTime(today.year + 1, month, d);
  return x;
}
