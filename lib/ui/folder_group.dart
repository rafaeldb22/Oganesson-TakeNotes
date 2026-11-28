import 'dart:async';

import 'package:flutter/material.dart';

import '../models/note.dart';
import 'anim.dart';
import 'i18n.dart';
import 'theme.dart';

/// Carpeta desplegable dentro de la lista de notas (como las carpetas de
/// pestañas de Zen): cabecera con flecha, icono y nombre; al
/// abrirla, sus notas aparecen debajo, sangradas y con una línea guía.
/// Lo que se arrastra al mover una carpeta (distinto de una nota, que es
/// su id como String: así cada sitio acepta solo lo suyo).
class FolderDrag {
  const FolderDrag(this.id);
  final String id;
}

/// Dónde se suelta una carpeta sobre otra.
enum FolderDrop { before, inside, after }

class FolderGroup extends StatefulWidget {
  const FolderGroup({
    super.key,
    required this.folder,
    required this.expanded,
    required this.onToggle,
    required this.onNewNote,
    required this.onOptions,
    required this.onDropNote,
    this.onDropFolder,
    this.canAcceptFolder,
    this.child,
  });

  /// Se ha soltado otra carpeta encima (antes, dentro o después).
  final void Function(String folderId, FolderDrop where)? onDropFolder;

  /// ¿Se puede soltar esa carpeta aquí? (no dentro de sí misma).
  final bool Function(String folderId)? canAcceptFolder;

  /// Se ha soltado una nota sobre la carpeta: meterla dentro.
  final void Function(String noteId) onDropNote;

  final Folder folder;
  final bool expanded;
  final VoidCallback onToggle;
  final VoidCallback onNewNote;

  /// Opciones de la carpeta: con posición = clic derecho.
  final void Function(Offset? at) onOptions;

  /// Notas de la carpeta (null = vacía).
  final Widget? child;

  @override
  State<FolderGroup> createState() => _FolderGroupState();
}

class _FolderGroupState extends State<FolderGroup> {
  bool _hover = false;
  bool _dropOver = false;
  FolderDrop? _folderOver;
  double _dragMoved = 0;
  Timer? _openTimer;

  FolderDrop _zone(Offset global) {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return FolderDrop.inside;
    final y = box.globalToLocal(global).dy;
    // Solo la cabecera (40 px) decide: arriba antes, abajo después.
    if (y < 11) return FolderDrop.before;
    if (y > 29 && !widget.expanded) return FolderDrop.after;
    return FolderDrop.inside;
  }

  void _armOpen() {
    _openTimer?.cancel();
    if (!widget.expanded) {
      _openTimer = Timer(const Duration(milliseconds: 600), () {
        if (mounted &&
            (_dropOver || _folderOver == FolderDrop.inside) &&
            !widget.expanded) {
          widget.onToggle();
        }
      });
    }
  }

  @override
  void dispose() {
    _openTimer?.cancel();
    super.dispose();
  }

  /// La cabecera se puede arrastrar: con el ratón al momento y en el móvil
  /// con pulsación larga (si no se mueve, abre las opciones, como antes).
  Widget _draggable(Widget header, Color color) {
    if (widget.onDropFolder == null) return header;
    final feedback = Material(
      color: Colors.transparent,
      child: Container(
        width: 240,
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Palette.of(context).card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color, width: 1.5),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 16,
                offset: const Offset(0, 6)),
          ],
        ),
        child: Row(children: [
          Icon(Icons.folder_rounded, size: 19, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(widget.folder.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
          ),
        ]),
      ),
    );
    final faded = Opacity(opacity: 0.35, child: header);
    final data = FolderDrag(widget.folder.id);
    if (!autoKeyboard) {
      return LongPressDraggable<FolderDrag>(
        data: data,
        feedback: feedback,
        childWhenDragging: faded,
        onDragStarted: () => _dragMoved = 0,
        onDragUpdate: (d) => _dragMoved += d.delta.distance,
        onDraggableCanceled: (_, __) {
          if (_dragMoved < 12) widget.onOptions(null);
        },
        child: header,
      );
    }
    return Draggable<FolderDrag>(
      data: data,
      feedback: feedback,
      childWhenDragging: faded,
      child: header,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final color =
        widget.folder.color == null ? p.accent : Color(widget.folder.color!);
    final open = widget.expanded;

    final header = MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onToggle,
        onLongPress: widget.onDropFolder != null && !autoKeyboard
            ? null
            : () => widget.onOptions(null),
        onSecondaryTapUp: (d) => widget.onOptions(d.globalPosition),
        // Resaltado al pasar el ratón: un velo muy suave del color de la
        // carpeta (no el gris de las tarjetas, que sobre el fondo se veía
        // oscuro), que entra rápido y se va despacio.
        child: AnimatedContainer(
          duration: _hover ? const Duration(milliseconds: 220) : Anim.slow,
          curve: Curves.easeOutCubic,
          height: 40,
          padding: const EdgeInsets.only(left: 4, right: 4),
          decoration: BoxDecoration(
            color: _dropOver || _folderOver == FolderDrop.inside
                ? color.withValues(alpha: 0.16)
                : (_hover
                    ? color.withValues(alpha: 0.07)
                    : color.withValues(alpha: 0)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: _dropOver || _folderOver == FolderDrop.inside
                    ? color.withValues(alpha: 0.7)
                    : Colors.transparent,
                width: 1.2),
          ),
          child: Row(
            children: [
              AnimatedRotation(
                turns: open ? 0.25 : 0,
                duration: Anim.medium,
                curve: Anim.curve,
                child: Icon(Icons.chevron_right_rounded,
                    size: 20, color: p.secondary),
              ),
              const SizedBox(width: 4),
              AnimatedSwitcher(
                duration: Anim.fast,
                transitionBuilder: (c, a) =>
                    ScaleTransition(scale: a, child: c),
                child: Icon(
                  open ? Icons.folder_open_rounded : Icons.folder_rounded,
                  key: ValueKey(open),
                  size: 19,
                  color: color,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(widget.folder.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              // Al pasar el ratón: crear una nota dentro.
              AnimatedSlide(
                duration: Anim.medium,
                curve: Curves.easeOutCubic,
                offset: _hover ? Offset.zero : const Offset(0.3, 0),
                child: AnimatedOpacity(
                  duration: Anim.medium,
                  curve: Curves.easeOutCubic,
                  opacity: _hover ? 1 : 0,
                  child: IgnorePointer(
                    ignoring: !_hover,
                    child: IconButton(
                      tooltip: tr('Nueva nota aquí'),
                      visualDensity: VisualDensity.compact,
                      iconSize: 18,
                      icon: Icon(Icons.add_rounded, color: p.secondary),
                      onPressed: widget.onNewNote,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );

    final body = widget.child == null
        ? Padding(
            padding: const EdgeInsets.fromLTRB(14, 6, 8, 8),
            child: Text(tr('Carpeta vacía'),
                style: TextStyle(color: p.secondary, fontSize: 13)),
          )
        : widget.child!;

    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Soltar una nota en la cabecera la mete en la carpeta; si se
          // mantiene encima un momento, la carpeta se despliega.
          DragTarget<FolderDrag>(
            onWillAcceptWithDetails: (d) =>
                d.data.id != widget.folder.id &&
                (widget.canAcceptFolder?.call(d.data.id) ?? false),
            onMove: (d) {
              final z = _zone(d.offset + const Offset(0, 20));
              if (z != _folderOver) {
                setState(() => _folderOver = z);
                if (z == FolderDrop.inside) _armOpen();
              }
            },
            onLeave: (_) {
              _openTimer?.cancel();
              setState(() => _folderOver = null);
            },
            onAcceptWithDetails: (d) {
              _openTimer?.cancel();
              final z = _folderOver ?? FolderDrop.inside;
              setState(() => _folderOver = null);
              widget.onDropFolder?.call(d.data.id, z);
            },
            builder: (context, _, __) => Stack(children: [
              DragTarget<String>(
                onWillAcceptWithDetails: (_) {
                  setState(() => _dropOver = true);
                  _armOpen();
                  return true;
                },
                onLeave: (_) {
                  _openTimer?.cancel();
                  setState(() => _dropOver = false);
                },
                onAcceptWithDetails: (d) {
                  _openTimer?.cancel();
                  setState(() => _dropOver = false);
                  widget.onDropNote(d.data);
                },
                builder: (context, _, __) => _draggable(header, color),
              ),
              // Línea de inserción antes/después.
              for (final where in [FolderDrop.before, FolderDrop.after])
                Positioned(
                  left: 8,
                  right: 8,
                  top: where == FolderDrop.before ? 0 : null,
                  bottom: where == FolderDrop.after ? 0 : null,
                  child: IgnorePointer(
                    child: AnimatedContainer(
                      duration: Anim.fast,
                      height: _folderOver == where ? 3 : 0,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                ),
            ]),
          ),
          // Contenido con línea guía a la izquierda; se despliega animado.
          ClipRect(
            child: AnimatedSize(
              duration: Anim.medium,
              curve: Anim.curve,
              alignment: Alignment.topCenter,
              child: open
                  ? Container(
                      margin: const EdgeInsets.only(left: 13, top: 4),
                      padding: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(
                              color: color.withValues(alpha: 0.45), width: 2),
                        ),
                      ),
                      child: body,
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ),
        ],
      ),
    );
  }
}
