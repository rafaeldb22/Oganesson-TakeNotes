import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../data/note_factory.dart';
import '../data/notes_repository.dart';
import '../data/smart_date.dart';
import '../models/note.dart';
import 'anim.dart';
import 'format.dart' show fechaYHora;
import 'i18n.dart';
import 'text_menu.dart';
import 'theme.dart';

/// Ctrl+Alt+N: apuntar algo sin salir de lo que estabas haciendo. Devuelve
/// la nota creada, o null si se cancela.
/// Con [inline] sale como tarjeta flotante encima de la app (que se sigue
/// viendo detrás); si no, ocupa la ventanita propia.
Future<Note?> showQuickCapture(BuildContext context, NotesRepository repo,
        {bool inline = false}) =>
    Navigator.of(context, rootNavigator: true).push<Note>(PageRouteBuilder(
      opaque: !inline,
      barrierColor: inline ? Colors.black.withValues(alpha: 0.28) : null,
      barrierDismissible: inline,
      barrierLabel: tr('Cerrar'),
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (_, __, ___) => !inline
          ? QuickCapture(repo: repo)
          : Center(
              child: Container(
                width: 560,
                height: 300,
                margin: const EdgeInsets.all(24),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 40,
                        offset: const Offset(0, 18)),
                  ],
                ),
                child: QuickCapture(repo: repo),
              ),
            ),
      transitionsBuilder: (_, a, __, child) => FadeTransition(
        opacity: CurvedAnimation(parent: a, curve: Curves.easeOut),
        child: !inline
            ? child
            : ScaleTransition(
                scale: Tween(begin: 0.9, end: 1.0).animate(CurvedAnimation(
                    parent: a,
                    curve: Curves.easeOutBack,
                    reverseCurve: Curves.easeInCubic)),
                child: child,
              ),
      ),
    ));

class QuickCapture extends StatefulWidget {
  const QuickCapture({super.key, required this.repo});
  final NotesRepository repo;

  @override
  State<QuickCapture> createState() => _QuickCaptureState();
}

class _QuickCaptureState extends State<QuickCapture> {
  final _text = TextEditingController();
  bool _done = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _cancel() {
    if (_done) return;
    _done = true;
    Navigator.of(context).pop();
  }

  /// La fecha escrita con palabras se ignora si se quita el chip.
  bool _ignoreDate = false;

  SmartDate? get _date {
    if (_ignoreDate) return null;
    final t = _text.text.trimLeft();
    final cut = t.indexOf('\n');
    return parseSmartDate(cut == -1 ? t : t.substring(0, cut));
  }

  void _save() {
    if (_done || _text.text.trim().isEmpty) return;
    _done = true;
    final date = _date;
    var text = _text.text.trimLeft();
    if (date != null) {
      final cut = text.indexOf('\n');
      text = date.title + (cut == -1 ? '' : text.substring(cut));
    }
    final n = createNoteFrom(widget.repo, text: text);
    if (n != null && date != null) applySmartDate(widget.repo, n.id, date);
    Navigator.of(context).pop(n == null ? null : widget.repo.byId(n.id));
  }

  /// Chip con la fecha detectada ("mañana, 17:00"); la ✕ la descarta.
  Widget _dateChip(NotasColors p) {
    final d = _date;
    if (d == null) return const SizedBox.shrink(key: ValueKey('sin-fecha'));
    final label = fechaYHora(d.due, hasTime: d.hasTime);
    return InputChip(
      key: ValueKey(label),
      avatar: Icon(Icons.event_available_rounded, size: 17, color: p.accent),
      label: Text(label),
      tooltip: tr('Fecha detectada: se pondrá como tarea'),
      deleteIcon: const Icon(Icons.close_rounded, size: 16),
      onDeleted: () => setState(() => _ignoreDate = true),
      side: BorderSide(color: p.accent.withValues(alpha: 0.5)),
      backgroundColor: p.accent.withValues(alpha: 0.1),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final empty = _text.text.trim().isEmpty;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): _cancel,
        const SingleActivator(LogicalKeyboardKey.enter, control: true): _save,
        const SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
            _save,
      },
      child: Scaffold(
        backgroundColor: p.card,
        body: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(children: [
                Icon(Icons.bolt_rounded, size: 20, color: p.accent),
                const SizedBox(width: 6),
                Text(tr('Nota rápida'),
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 15)),
              ]),
              Expanded(
                child: TextField(
                  key: const ValueKey('captura'),
                  controller: _text,
                  autofocus: autoKeyboard,
                  expands: true,
                  maxLines: null,
                  minLines: null,
                  keyboardType: TextInputType.multiline,
                  textAlignVertical: TextAlignVertical.top,
                  contextMenuBuilder: textFieldMenu,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 16, height: 1.4),
                  decoration: InputDecoration(
                    hintText: tr('Escribe y pulsa Ctrl+Intro…'),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AnimatedSwitcher(
                        duration: Anim.medium,
                        transitionBuilder: (c, a) => FadeTransition(
                            opacity: a,
                            child: ScaleTransition(
                                scale: Tween(begin: 0.85, end: 1.0).animate(
                                    CurvedAnimation(
                                        parent: a, curve: Curves.easeOutBack)),
                                child: c)),
                        child: _dateChip(p),
                      ),
                    ),
                  ),
                  TextButton(onPressed: _cancel, child: Text(tr('Cancelar'))),
                  const SizedBox(width: 6),
                  FilledButton(
                    onPressed: empty ? null : _save,
                    child: Text(tr('Guardar')),
                  ),
                ],
              ),
            ],
          ),
        ).animate().fadeIn(duration: Anim.fast),
      ),
    );
  }
}
