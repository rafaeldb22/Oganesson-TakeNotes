import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../data/notes_repository.dart';
import 'anim.dart';
import 'theme.dart';
import 'urgency.dart';
import 'i18n.dart';

/// Elegir el color de una nota. Cambia también su barra de tiempo (mecha)
/// y sus barras en el calendario. Se aplica al momento.
Future<void> showNoteColorSheet(
    BuildContext context, NotesRepository repo, String noteId) {
  return showModalBottomSheet<void>(
    context: context,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 520),
    builder: (_) => ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        final current = repo.byId(noteId)?.color;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(tr('Color de la nota'),
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(
                    trf('Colores del tema {0} · también cambia su mecha de tiempo.',
                        [tr(themeSettings.theme.name)]),
                    style: TextStyle(color: Palette.secondary(context))),
                const SizedBox(height: 18),
                if (repo.sameEvents(noteId) case final others
                    when others.isNotEmpty) ...[
                  Text(
                      trf('También cambia los otros {0} eventos «{1}».',
                          [others.length, repo.byId(noteId)!.title]),
                      style: TextStyle(
                          color: Palette.accent(context),
                          fontWeight: FontWeight.w600)),
                  const SizedBox(height: 14),
                ],
                NoteColorPicker(
                  value: current,
                  onChanged: (c) => repo.setColorAll(noteId, c),
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// "Automático" y los 9 tonos del tema puesto (también en la hoja de fechas).
class NoteColorPicker extends StatelessWidget {
  const NoteColorPicker(
      {super.key, required this.value, required this.onChanged});
  final int? value;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final options = <(String, int?)>[
      (tr('Automático'), null),
      ...themeNoteColors
    ];
    final current = value == null ? null : nearestThemeColor(value!);
    Widget swatch(int i, double size) => _Swatch(
          name: tr(options[i].$1),
          color: options[i].$2,
          size: size,
          selected: options[i].$2 == current,
          onTap: () => onChanged(options[i].$2),
        ).animate(delay: (15 * i).ms).fadeIn(duration: Anim.medium).scale(
            begin: const Offset(0.7, 0.7),
            curve: Curves.easeOutBack,
            duration: Anim.slow);
    // Todos en una fila si caben (encogiendo un poco los círculos); si no,
    // dos filas con los mismos círculos, alineados en columnas.
    return LayoutBuilder(builder: (context, c) {
      const gap = 6.0, minSize = 34.0, maxSize = 44.0;
      final n = options.length;
      final one = (c.maxWidth - gap * (n - 1)) / n;
      final perRow = one >= minSize ? n : (n / 2).ceil();
      final size =
          math.min(maxSize, (c.maxWidth - gap * (perRow - 1)) / perRow);
      Widget row(int from) => Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (var i = from; i < from + perRow; i++)
                i < n ? swatch(i, size) : SizedBox(width: size),
            ],
          );
      return Column(mainAxisSize: MainAxisSize.min, children: [
        for (var from = 0; from < n; from += perRow) ...[
          if (from > 0) const SizedBox(height: 12),
          row(from),
        ],
      ]);
    });
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.name,
    required this.color,
    required this.selected,
    required this.onTap,
    this.size = 44,
  });

  final double size;
  final String name;
  final int? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stops = fusePalette(color);
    return Tooltip(
      message: name,
      child: Bouncy(
        pressedScale: 0.85,
        hoverScale: 1.08,
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: Anim.medium,
            curve: Anim.curve,
            width: size,
            height: size,
            padding: EdgeInsets.all(selected ? 3 : 0),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.onSurface
                    : Colors.transparent,
                width: 2,
              ),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: stops,
                ),
              ),
              child: selected
                  ? const Icon(Icons.check_rounded,
                      color: Colors.white, size: 20)
                  : (color == null
                      ? const Icon(Icons.auto_awesome,
                          color: Colors.white, size: 16)
                      : null),
            ),
          ),
        ),
      ),
    );
  }
}
