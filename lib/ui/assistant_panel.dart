import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import 'dart:typed_data';

import '../data/ai_assistant.dart';
import 'package:file_selector/file_selector.dart' show openFiles;

import 'note_image.dart' show pickImageBytes;
import '../data/notes_repository.dart';
import 'anim.dart';
import 'format.dart' show fechaMedia;
import 'i18n.dart';
import 'text_menu.dart';
import 'theme.dart';
import 'toast.dart';
import 'update_dialog.dart' show openLink;

/// Abre el asistente: panel a la derecha en pantallas anchas, hoja desde
/// abajo en el móvil.
Future<void> openAssistant(
  BuildContext context,
  AiSession session, {
  required void Function(String id) onOpenNote,
}) async {
  await AiSettings.instance.load();
  if (!context.mounted) return;
  final wide = MediaQuery.sizeOf(context).width >= 700;
  if (wide) {
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: tr('Cerrar'),
      barrierColor: Colors.black.withValues(alpha: 0.18),
      transitionDuration: Anim.slow,
      pageBuilder: (ctx, _, __) => Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
          child: SizedBox(
            width: 430,
            child: Material(
              color: Palette.card(ctx),
              elevation: 18,
              shadowColor: Colors.black54,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: AssistantPanel(
                session: session,
                onOpenNote: (id) {
                  Navigator.of(ctx).pop();
                  onOpenNote(id);
                },
                onClose: () => Navigator.of(ctx).pop(),
              ),
            ),
          ),
        ),
      ),
      transitionBuilder: (ctx, a, _, child) {
        final c = CurvedAnimation(
            parent: a, curve: Anim.curve, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: c,
          child: SlideTransition(
            position: Tween(begin: const Offset(0.12, 0), end: Offset.zero)
                .animate(c),
            child: child,
          ),
        );
      },
    );
  } else {
    await showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Palette.card(context),
      builder: (ctx) => SizedBox(
        height: MediaQuery.sizeOf(ctx).height * 0.88,
        child: Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: AssistantPanel(
            session: session,
            onOpenNote: (id) {
              Navigator.of(ctx).pop();
              onOpenNote(id);
            },
            onClose: () => Navigator.of(ctx).pop(),
          ),
        ),
      ),
    );
  }
}

/// Icono degradado del asistente (✨).
class AiBadge extends StatelessWidget {
  const AiBadge({super.key, this.size = 34});
  final double size;

  @override
  Widget build(BuildContext context) {
    final a = Palette.accent(context);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [a, Color.lerp(a, const Color(0xFF8E4EC6), 0.55)!],
        ),
        boxShadow: [
          BoxShadow(color: a.withValues(alpha: 0.35), blurRadius: 12),
        ],
      ),
      child: Icon(Icons.auto_awesome_rounded,
          size: size * 0.52, color: Colors.white),
    );
  }
}

class AssistantPanel extends StatefulWidget {
  const AssistantPanel({
    super.key,
    required this.session,
    required this.onOpenNote,
    required this.onClose,
  });

  final AiSession session;
  final void Function(String id) onOpenNote;
  final VoidCallback onClose;

  @override
  State<AssistantPanel> createState() => _AssistantPanelState();
}

class _AssistantPanelState extends State<AssistantPanel> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  bool _settings = false;

  AiSession get s => widget.session;
  AiSettings get settings => AiSettings.instance;

  @override
  void initState() {
    super.initState();
    s.addListener(_changed);
    settings.addListener(_changed);
    s.confirm = _confirm;
    s.confirmMany = _confirmMany;
    // La conversación de la última vez sigue ahí.
    s.load();
    _settings = !settings.configured;
  }

  @override
  void dispose() {
    s.removeListener(_changed);
    settings.removeListener(_changed);
    s.confirm = (_) async => false;
    s.confirmMany = null;
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(_scroll.position.maxScrollExtent,
            duration: Anim.medium, curve: Anim.curve);
      }
    });
  }

  Future<bool> _confirm(String q) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => _SpaceToApprove(
          onApprove: () => Navigator.pop(ctx, true),
          child: AlertDialog(
            icon: const AiBadge(size: 40),
            content: Text(q, textAlign: TextAlign.center),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(ctx, false),
                  child: Text(tr('No'))),
              FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text(tr('Sí'))),
            ],
          ),
        ),
      ) ==
      true;

  /// Varios cambios en una lista: se aplican todos con un solo botón.
  Future<Set<int>> _confirmMany(List<String> changes) async =>
      await showDialog<Set<int>>(
        context: context,
        builder: (_) => _ChangesDialog(changes: changes),
      ) ??
      const {};

  /// Fotos y archivos adjuntos al próximo mensaje.
  final _photos = <Uint8List>[];
  final _files = <(String, Uint8List)>[];

  bool get _hasAttachments => _photos.isNotEmpty || _files.isNotEmpty;

  /// Adjuntar: fotos (galería/cámara) o cualquier archivo.
  Future<void> _attach(BuildContext btn) async {
    final box = btn.findRenderObject() as RenderBox;
    final at = box.localToGlobal(Offset(0, -8));
    final choice = await showMenu<String>(
      context: context,
      position: RelativeRect.fromLTRB(at.dx, at.dy - 110, at.dx + 1, at.dy),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      items: [
        PopupMenuItem(
          value: 'fotos',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.photo_library_outlined),
            title: Text(tr('Fotos')),
          ),
        ),
        PopupMenuItem(
          value: 'archivos',
          child: ListTile(
            dense: true,
            leading: const Icon(Icons.attach_file_rounded),
            title: Text(tr('Archivos')),
            subtitle: Text(tr('PDF, Word, Excel, texto, audio…')),
          ),
        ),
      ],
    );
    if (!mounted || choice == null) return;
    if (choice == 'fotos') {
      final picked = await pickImageBytes(context);
      if (!mounted || picked.isEmpty) return;
      setState(() => _photos.addAll(picked.take(4 - _photos.length)));
    } else {
      try {
        final picked = await openFiles();
        for (final f in picked.take(6 - _files.length)) {
          final bytes = await f.readAsBytes();
          if (bytes.length > 25 * 1024 * 1024) {
            if (mounted) {
              showToast(
                  context, trf('«{0}» pesa demasiado (máx. 25 MB)', [f.name]),
                  icon: Icons.error_outline_rounded);
            }
            continue;
          }
          _files.add((f.name, bytes));
        }
        if (mounted) setState(() {});
      } catch (_) {
        if (mounted) {
          showToast(context, tr('No se pudo abrir el archivo'),
              icon: Icons.error_outline_rounded);
        }
      }
    }
    _focus.requestFocus();
  }

  void _send([String? text]) {
    final t = text ?? _input.text;
    if ((t.trim().isEmpty && !_hasAttachments) || s.busy) return;
    final photos = List<Uint8List>.of(_photos);
    final files = List<(String, Uint8List)>.of(_files);
    _input.clear();
    setState(() {
      _photos.clear();
      _files.clear();
    });
    s.send(t, photos: photos, files: files);
    _focus.requestFocus();
  }

  String get _modelLabel {
    for (final m in settings.provider.models) {
      if (m.id == settings.model) return m.label;
    }
    return '${settings.provider.label} · ${settings.model}';
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      children: [
        // Cabecera.
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
          child: Row(
            children: [
              const AiBadge(),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('Asistente'),
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800)),
                    Text(
                        settings.configured
                            ? trf('{0} · tu clave', [_modelLabel])
                            : tr('Con tu propia clave de IA'),
                        style: TextStyle(fontSize: 12, color: p.secondary)),
                  ],
                ),
              ),
              if (settings.configured && !_settings && s.past.isNotEmpty)
                PopupMenuButton<int>(
                  tooltip: tr('Conversaciones anteriores'),
                  enabled: !s.busy,
                  icon: const Icon(Icons.history_rounded),
                  onSelected: s.restore,
                  itemBuilder: (_) => [
                    for (final (i, c) in s.past.indexed)
                      PopupMenuItem(
                        value: i,
                        child: ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(Icons.chat_bubble_outline_rounded,
                              size: 19),
                          title: Text('${c['title'] ?? ''}',
                              maxLines: 1, overflow: TextOverflow.ellipsis),
                          subtitle: DateTime.tryParse('${c['at']}') == null
                              ? null
                              : Text(fechaMedia(
                                  DateTime.parse('${c['at']}').toUtc())),
                        ),
                      ),
                  ],
                ),
              if (settings.configured && !_settings && s.messages.isNotEmpty)
                IconButton(
                  tooltip: tr('Nueva conversación'),
                  onPressed: s.busy ? null : s.clear,
                  icon: const Icon(Icons.add_comment_outlined),
                ),
              if (settings.configured)
                IconButton(
                  tooltip: _settings ? tr('Volver al chat') : tr('Ajustes'),
                  onPressed: () => setState(() => _settings = !_settings),
                  icon: AnimatedSwitcher(
                    duration: Anim.medium,
                    transitionBuilder: (c, a) => RotationTransition(
                        turns: Tween(begin: 0.75, end: 1.0).animate(a),
                        child: FadeTransition(opacity: a, child: c)),
                    child: Icon(
                      _settings
                          ? Icons.chat_bubble_outline_rounded
                          : Icons.tune_rounded,
                      key: ValueKey(_settings),
                    ),
                  ),
                ),
              IconButton(
                tooltip: tr('Cerrar'),
                onPressed: widget.onClose,
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
        Divider(height: 1, color: p.separator),
        Expanded(
          child: AnimatedSwitcher(
            duration: Anim.medium,
            transitionBuilder: fadeThrough,
            child: _settings
                ? _KeySetup(
                    key: const ValueKey('ajustes'),
                    onSaved: () => setState(() => _settings = false),
                  )
                : _chat(context),
          ),
        ),
      ],
    );
  }

  Widget _chat(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      key: const ValueKey('chat'),
      children: [
        Expanded(
          child: s.messages.isEmpty
              ? _Welcome(onPick: _send)
              : ListView.builder(
                  controller: _scroll,
                  padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
                  itemCount: s.messages.length + (s.busy ? 1 : 0),
                  itemBuilder: (context, i) {
                    if (i == s.messages.length) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // La respuesta aparece mientras se escribe.
                          if (s.streaming.trim().isNotEmpty)
                            Container(
                              constraints: const BoxConstraints(maxWidth: 340),
                              margin: const EdgeInsets.only(bottom: 8),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 14, vertical: 10),
                              decoration: BoxDecoration(
                                color: p.background,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: _RichText(s.streaming.trimRight()),
                            ),
                          _Thinking(text: s.activity ?? tr('Pensando…')),
                        ],
                      );
                    }
                    final last = i == s.messages.length - 1;
                    return _Bubble(
                      key: ObjectKey(s.messages[i]),
                      message: s.messages[i],
                      repo: s.repo,
                      onOpenNote: widget.onOpenNote,
                      onChanged: () => setState(() {}),
                      // Solo el último error se puede reintentar.
                      onRetry:
                          last && s.messages[i].role == AiRole.error && !s.busy
                              ? s.retryLast
                              : null,
                    );
                  },
                ),
        ),
        // Caja de texto.
        // Al escribir, el borde toma el color del tema con un brillo suave.
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 12),
          child: ListenableBuilder(
            listenable: _focus,
            builder: (context, child) => AnimatedContainer(
              duration: Anim.medium,
              curve: Anim.curve,
              decoration: BoxDecoration(
                color: p.searchFill,
                borderRadius: BorderRadius.circular(22),
                border: Border.all(
                    color: _focus.hasFocus
                        ? p.accent.withValues(alpha: 0.55)
                        : p.separator,
                    width: 1.2),
                boxShadow: [
                  BoxShadow(
                    color:
                        p.accent.withValues(alpha: _focus.hasFocus ? 0.16 : 0),
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(4, 2, 4, 2),
              child: child,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              // Fotos adjuntas, con su ✕.
              AnimatedSize(
                duration: Anim.medium,
                curve: Anim.curve,
                alignment: Alignment.topLeft,
                child: !_hasAttachments
                    ? const SizedBox(width: double.infinity)
                    : SizedBox(
                        height: 72,
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                          children: [
                            for (final (i, (name, _)) in _files.indexed)
                              Padding(
                                key: ValueKey('archivo-$i-$name'),
                                padding: const EdgeInsets.only(right: 8),
                                child: Container(
                                  width: 150,
                                  padding:
                                      const EdgeInsets.fromLTRB(10, 6, 4, 6),
                                  decoration: BoxDecoration(
                                    color: p.card,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(color: p.separator),
                                  ),
                                  child: Row(children: [
                                    Icon(_fileIcon(name),
                                        size: 22, color: p.accent),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(name,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w600)),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      iconSize: 16,
                                      tooltip: tr('Quitar'),
                                      onPressed: () =>
                                          setState(() => _files.removeAt(i)),
                                      icon: const Icon(Icons.close_rounded),
                                    ),
                                  ]),
                                ).animate().fadeIn(duration: Anim.fast).scale(
                                    begin: const Offset(0.85, 0.85),
                                    curve: Curves.easeOutBack,
                                    duration: Anim.medium),
                              ),
                            for (final (i, b) in _photos.indexed)
                              Padding(
                                key: ObjectKey(b),
                                padding: const EdgeInsets.only(right: 8),
                                child: Stack(children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.memory(b,
                                        width: 60,
                                        height: 60,
                                        fit: BoxFit.cover,
                                        cacheWidth: 180),
                                  ),
                                  Positioned(
                                    right: 2,
                                    top: 2,
                                    child: GestureDetector(
                                      onTap: () =>
                                          setState(() => _photos.removeAt(i)),
                                      child: Container(
                                        padding: const EdgeInsets.all(2),
                                        decoration: const BoxDecoration(
                                            color: Colors.black54,
                                            shape: BoxShape.circle),
                                        child: const Icon(Icons.close_rounded,
                                            size: 14, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ]).animate().fadeIn(duration: Anim.fast).scale(
                                    begin: const Offset(0.8, 0.8),
                                    curve: Curves.easeOutBack,
                                    duration: Anim.medium),
                              ),
                          ],
                        ),
                      ),
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  SizedBox(
                    height: _row,
                    child: Builder(
                      builder: (btn) => IconButton(
                        constraints: _btn,
                        padding: EdgeInsets.zero,
                        tooltip: tr('Adjuntar fotos o archivos'),
                        onPressed: s.busy ? null : () => _attach(btn),
                        icon: const Icon(Icons.add_circle_outline_rounded),
                      ),
                    ),
                  ),
                  Expanded(
                    child: CallbackShortcuts(
                      bindings: {
                        // Intro envía; Mayús+Intro, salto de línea.
                        const SingleActivator(LogicalKeyboardKey.enter): _send,
                      },
                      child: TextField(
                        controller: _input,
                        focusNode: _focus,
                        autofocus: autoKeyboard,
                        minLines: 1,
                        maxLines: 5,
                        contextMenuBuilder: textFieldMenu,
                        textInputAction: TextInputAction.newline,
                        onChanged: (_) => setState(() {}),
                        textAlignVertical: TextAlignVertical.center,
                        decoration: InputDecoration(
                          hintText: tr('Pregunta o pide algo…'),
                          border: InputBorder.none,
                          isDense: true,
                          constraints: const BoxConstraints(minHeight: _row),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 10),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(
                    height: _row,
                    // Mientras responde, el botón detiene la respuesta.
                    child: AnimatedScale(
                      scale: _input.text.trim().isEmpty &&
                              !_hasAttachments &&
                              !s.busy
                          ? 0.85
                          : 1,
                      duration: Anim.medium,
                      curve: Curves.easeOutBack,
                      child: AnimatedSwitcher(
                        duration: Anim.medium,
                        switchInCurve: Curves.easeOutBack,
                        switchOutCurve: Curves.easeIn,
                        transitionBuilder: (c, a) => FadeTransition(
                          opacity: a,
                          child: RotationTransition(
                            turns: Tween(begin: -0.12, end: 0.0).animate(a),
                            child: ScaleTransition(scale: a, child: c),
                          ),
                        ),
                        child: s.busy
                            ? IconButton.filledTonal(
                                key: const ValueKey('detener'),
                                constraints: _btn,
                                padding: EdgeInsets.zero,
                                tooltip: tr('Detener'),
                                onPressed: s.cancel,
                                icon: const Icon(Icons.stop_rounded),
                              )
                            : IconButton.filled(
                                key: const ValueKey('enviar'),
                                constraints: _btn,
                                padding: EdgeInsets.zero,
                                tooltip: tr('Enviar'),
                                onPressed: _input.text.trim().isEmpty &&
                                        !_hasAttachments
                                    ? null
                                    : _send,
                                icon: const Icon(Icons.arrow_upward_rounded),
                              ),
                      ),
                    ),
                  ),
                ],
              ),
            ]),
          ),
        ),
      ],
    );
  }

  /// Los dos botones y la caja miden lo mismo (44): todo queda a nivel.
  static const _row = 44.0;
  static const _btn = BoxConstraints.tightFor(width: 40, height: 40);
}

IconData _fileIcon(String name) {
  final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
  return switch (ext) {
    'pdf' => Icons.picture_as_pdf_outlined,
    'doc' || 'docx' || 'odt' || 'rtf' => Icons.description_outlined,
    'xls' || 'xlsx' || 'csv' || 'ods' => Icons.table_chart_outlined,
    'ppt' || 'pptx' => Icons.slideshow_outlined,
    'mp3' ||
    'm4a' ||
    'wav' ||
    'ogg' ||
    'aac' ||
    'flac' =>
      Icons.audiotrack_rounded,
    'png' || 'jpg' || 'jpeg' || 'webp' || 'gif' => Icons.image_outlined,
    _ => Icons.insert_drive_file_outlined,
  };
}

// ------------------------------------------------------------- bienvenida

class _Welcome extends StatelessWidget {
  const _Welcome({required this.onPick});
  final void Function(String) onPick;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final ideas = [
      (Icons.event_note_outlined, tr('¿Qué tengo pendiente esta semana?')),
      (Icons.warning_amber_rounded, tr('¿Tengo alguna tarea vencida?')),
      (Icons.wb_sunny_outlined, tr('Hazme un resumen de mi día')),
      (
        Icons.event_available_outlined,
        tr('Mira mi calendario y crea tareas para prepararlo')
      ),
      (Icons.summarize_outlined, tr('Resume mis notas más recientes')),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 12),
      children: [
        const Center(child: AiBadge(size: 58))
            .animate()
            .scale(
                begin: const Offset(0.7, 0.7),
                curve: Curves.easeOutBack,
                duration: Anim.slow)
            .fadeIn(),
        const SizedBox(height: 16),
        Text(tr('¿En qué te ayudo?'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 6),
        Text(
            tr('Puedo ver tus notas y tareas (nunca las del Vault), crear '
                'notas, poner fechas, moverlas de carpeta y más.'),
            textAlign: TextAlign.center,
            style: TextStyle(color: p.secondary, height: 1.4)),
        const SizedBox(height: 22),
        for (final (i, (icon, text)) in ideas.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Bouncy(
              pressedScale: 0.97,
              child: Material(
                color: p.background,
                borderRadius: BorderRadius.circular(14),
                child: InkWell(
                  borderRadius: BorderRadius.circular(14),
                  onTap: () => onPick(text),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(children: [
                      Icon(icon, size: 19, color: p.accent),
                      const SizedBox(width: 12),
                      Expanded(child: Text(text)),
                      Icon(Icons.north_east_rounded,
                          size: 16, color: p.secondary),
                    ]),
                  ),
                ),
              ),
            )
                .animate(delay: (80 + 60 * i).ms)
                .fadeIn(duration: Anim.medium)
                .slideY(begin: 0.25, curve: Anim.curve),
          ),
      ],
    );
  }
}

// ---------------------------------------------------------------- burbujas

class _Bubble extends StatelessWidget {
  const _Bubble({
    super.key,
    required this.message,
    required this.repo,
    required this.onOpenNote,
    required this.onChanged,
    this.onRetry,
  });

  final AiMessage message;
  final NotesRepository repo;
  final void Function(String id) onOpenNote;
  final VoidCallback onChanged;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final user = message.role == AiRole.user;
    final error = message.role == AiRole.error;
    final err = Theme.of(context).colorScheme.error;
    final fg = user
        ? (ThemeData.estimateBrightnessForColor(p.accent) == Brightness.dark
            ? Colors.white
            : Colors.black)
        : null;

    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 340),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: user
            ? p.accent
            : error
                ? err.withValues(alpha: 0.1)
                : p.background,
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(18),
          topRight: const Radius.circular(18),
          bottomLeft: Radius.circular(user ? 18 : 6),
          bottomRight: Radius.circular(user ? 6 : 18),
        ),
        border: error ? Border.all(color: err.withValues(alpha: 0.4)) : null,
      ),
      child: error
          ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(Icons.error_outline_rounded, size: 18, color: err),
              const SizedBox(width: 8),
              Expanded(child: SelectableText(message.text)),
            ])
          : _RichText(message.text, color: fg),
    );

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment:
            user ? CrossAxisAlignment.end : CrossAxisAlignment.start,
        children: [
          if (message.text.isNotEmpty) bubble,
          // Debajo: reintentar (errores) o copiar (respuestas).
          if (onRetry != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: TextButton.icon(
                onPressed: onRetry,
                style:
                    TextButton.styleFrom(visualDensity: VisualDensity.compact),
                icon: const Icon(Icons.refresh_rounded, size: 18),
                label: Text(tr('Reintentar')),
              ),
            )
          else if (message.role == AiRole.assistant && message.text.isNotEmpty)
            IconButton(
              tooltip: tr('Copiar'),
              visualDensity: VisualDensity.compact,
              iconSize: 16,
              color: p.secondary,
              onPressed: () {
                Clipboard.setData(ClipboardData(text: message.text));
                showToast(context, tr('Respuesta copiada'),
                    icon: Icons.content_copy_rounded);
              },
              icon: const Icon(Icons.content_copy_rounded),
            ),
          if (message.sources.any((id) => repo.byId(id) != null))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final id in message.sources)
                    if (repo.byId(id) case final src?)
                      if (!src.deleted && !src.vault)
                        ActionChip(
                          visualDensity: VisualDensity.compact,
                          avatar:
                              const Icon(Icons.description_outlined, size: 15),
                          label: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 170),
                            child: Text(src.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5)),
                          ),
                          onPressed: () => onOpenNote(id),
                        ),
                ],
              ),
            ),
          // Varios cambios: una sola tarjeta que abre la lista entera, así el
          // chat no se llena de cambios.
          if (message.actions.length == 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _chip(context, message.actions.single),
            )
          else if (message.actions.length > 1)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: _ChangesSummary(
                actions: message.actions,
                onTap: () => _showAll(context),
              ),
            ),
        ],
      )
          .animate()
          .fadeIn(duration: Anim.medium)
          .slideY(begin: 0.15, curve: Anim.curve, duration: Anim.medium),
    );
  }
}

extension on _Bubble {
  Widget _chip(BuildContext context, AiAction a,
          {VoidCallback? after, VoidCallback? refresh}) =>
      _ActionChip(
        action: a,
        exists: a.noteId != null && repo.byId(a.noteId!) != null,
        onOpen: a.noteId == null
            ? null
            : () {
                after?.call();
                onOpenNote(a.noteId!);
              },
        onUndo: a.undo == null || a.undone
            ? null
            : () {
                a.undo!();
                a.undone = true;
                onChanged();
                refresh?.call();
                showToast(context, tr('Cambio deshecho'),
                    icon: Icons.undo_rounded);
              },
      );

  /// Deshace del último al primero (un cambio puede depender del anterior).
  void _undoAll(BuildContext context) {
    final pending =
        message.actions.where((a) => a.undo != null && !a.undone).toList();
    for (final a in pending.reversed) {
      a.undo!();
      a.undone = true;
    }
    onChanged();
    showToast(context,
        trn(pending.length, '{0} cambio deshecho', '{0} cambios deshechos'),
        icon: Icons.undo_rounded);
  }

  Future<void> _showAll(BuildContext context) => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        constraints: BoxConstraints(
            maxWidth: 520, maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        builder: (_) => StatefulBuilder(builder: (sheet, setSheet) {
          final p = Palette.of(sheet);
          final actions = message.actions;
          final canUndo = actions.any((a) => a.undo != null && !a.undone);
          return SafeArea(
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              children: [
                Row(children: [
                  _ChangeIcons(actions: actions, size: 34),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(tr('Cambios de la IA'),
                            style: const TextStyle(
                                fontSize: 20, fontWeight: FontWeight.w800)),
                        Text(_ChangesSummary.describe(actions),
                            style: TextStyle(fontSize: 13, color: p.secondary)),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 16),
                // Todas en una tarjeta, separadas por líneas finas.
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: ColoredBox(
                    color: p.background,
                    child: Column(children: [
                      for (final (i, a) in actions.indexed) ...[
                        if (i > 0)
                          Divider(height: 1, indent: 58, color: p.separator),
                        _ChangeRow(
                          action: a,
                          exists:
                              a.noteId != null && repo.byId(a.noteId!) != null,
                          onOpen: a.noteId == null
                              ? null
                              : () {
                                  Navigator.pop(sheet);
                                  onOpenNote(a.noteId!);
                                },
                          onUndo: a.undo == null || a.undone
                              ? null
                              : () {
                                  a.undo!();
                                  a.undone = true;
                                  onChanged();
                                  setSheet(() {});
                                },
                        )
                            .animate(delay: (30 * math.min(i, 12)).ms)
                            .fadeIn(duration: Anim.medium)
                            .slideX(begin: 0.06, curve: Anim.curve),
                      ],
                    ]),
                  ),
                ),
                AnimatedSize(
                  duration: Anim.medium,
                  curve: Anim.curve,
                  child: !canUndo
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: FilledButton.tonalIcon(
                            onPressed: () {
                              _undoAll(context);
                              setSheet(() {});
                            },
                            style: FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14)),
                            ),
                            icon: const Icon(Icons.undo_rounded, size: 18),
                            label: Text(tr('Deshacer todo')),
                          ),
                        ),
                ),
              ],
            ),
          );
        }),
      ).then((_) => onChanged());
}

/// Iconos de los tipos de cambio, montados uno encima de otro (hasta 3).
class _ChangeIcons extends StatelessWidget {
  const _ChangeIcons({required this.actions, this.size = 26});
  final List<AiAction> actions;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final kinds = <String>[];
    for (final a in actions) {
      if (!kinds.contains(a.icon)) kinds.add(a.icon);
      if (kinds.length == 3) break;
    }
    final step = size * 0.62;
    return SizedBox(
      width: size + step * (kinds.length - 1),
      height: size,
      child: Stack(children: [
        for (final (i, k) in kinds.indexed)
          Positioned(
            left: step * i,
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                color: Color.alphaBlend(
                    p.accent.withValues(alpha: 0.16 + 0.06 * i), p.card),
                shape: BoxShape.circle,
                border: Border.all(color: p.card, width: 2),
              ),
              child: Icon(_ActionChip._icons[k] ?? Icons.check_rounded,
                  size: size * 0.5, color: p.accent),
            ),
          ),
      ]),
    );
  }
}

/// Una fila de la lista de cambios: icono, qué hizo, Abrir y Deshacer.
class _ChangeRow extends StatelessWidget {
  const _ChangeRow({
    required this.action,
    required this.exists,
    this.onOpen,
    this.onUndo,
  });
  final AiAction action;
  final bool exists;
  final VoidCallback? onOpen;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final done = action.undone;
    return AnimatedOpacity(
      duration: Anim.medium,
      opacity: done ? 0.55 : 1,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
        child: Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: p.accent.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_ActionChip._icons[action.icon] ?? Icons.check_rounded,
                size: 18, color: p.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(action.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    decoration: done ? TextDecoration.lineThrough : null)),
          ),
          if (done)
            Container(
              margin: const EdgeInsets.only(left: 6, right: 6),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: p.secondary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(tr('Deshecho'),
                  style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: p.secondary)),
            )
          else ...[
            if (onOpen != null && exists)
              IconButton(
                tooltip: tr('Abrir'),
                visualDensity: VisualDensity.compact,
                onPressed: onOpen,
                icon: Icon(Icons.open_in_new_rounded,
                    size: 19, color: p.secondary),
              ),
            if (onUndo != null)
              IconButton(
                tooltip: tr('Deshacer'),
                visualDensity: VisualDensity.compact,
                onPressed: onUndo,
                icon: Icon(Icons.undo_rounded, size: 19, color: p.accent),
              ),
          ],
        ]),
      ),
    );
  }
}

/// Tarjeta "5 cambios" en el chat: los iconos de lo que hizo y un resumen
/// ("3 notas creadas · 2 fechas"). Se toca para verlos todos.
class _ChangesSummary extends StatelessWidget {
  const _ChangesSummary({required this.actions, required this.onTap});
  final List<AiAction> actions;
  final VoidCallback onTap;

  static const _kinds = <String, (String, String)>{
    'note_add': ('{0} nota creada', '{0} notas creadas'),
    'alarm': ('{0} fecha', '{0} fechas'),
    'event_busy': ('{0} fecha quitada', '{0} fechas quitadas'),
    'task_alt': ('{0} completada', '{0} completadas'),
    'edit': ('{0} editada', '{0} editadas'),
    'folder': ('{0} movida', '{0} movidas'),
    'push_pin': ('{0} fijada', '{0} fijadas'),
    'archive': ('{0} archivada', '{0} archivadas'),
    'delete': ('{0} borrada', '{0} borradas'),
    'palette': ('{0} color', '{0} colores'),
    'link': ('{0} enlace', '{0} enlaces'),
    'attach_file': ('{0} adjunto', '{0} adjuntos'),
  };

  /// "3 notas creadas · 2 fechas" (los tres tipos más repetidos).
  static String describe(List<AiAction> actions) {
    final undone = actions.where((a) => a.undone).length;
    if (undone == actions.length) {
      return trn(undone, '{0} deshecho', '{0} deshechos');
    }
    final count = <String, int>{};
    for (final a in actions.where((a) => !a.undone)) {
      count[a.icon] = (count[a.icon] ?? 0) + 1;
    }
    final top = count.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final parts = [
      for (final e in top.take(3))
        trn(e.value, (_kinds[e.key] ?? ('{0} cambio', '{0} cambios')).$1,
            (_kinds[e.key] ?? ('{0} cambio', '{0} cambios')).$2),
      if (undone > 0) trn(undone, '{0} deshecho', '{0} deshechos'),
    ];
    return parts.join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Container(
      constraints: const BoxConstraints(maxWidth: 360),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            p.accent.withValues(alpha: 0.12),
            p.accent.withValues(alpha: 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.accent.withValues(alpha: 0.22)),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 10, 8, 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _ChangeIcons(actions: actions),
                const SizedBox(width: 10),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(trn(actions.length, '{0} cambio', '{0} cambios'),
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 1),
                      Text(describe(actions),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: p.secondary)),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.14),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.chevron_right_rounded,
                      size: 20, color: p.accent),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Texto con un Markdown mínimo: **negrita**, `código`, listas con "-",
/// "*" o numeradas, y títulos (#) en negrita.
class _RichText extends StatelessWidget {
  const _RichText(this.text, {this.color});
  final String text;
  final Color? color;

  List<InlineSpan> _inline(String line) {
    final spans = <InlineSpan>[];
    final re = RegExp(r'\*\*(.+?)\*\*|`([^`]+)`');
    var last = 0;
    for (final m in re.allMatches(line)) {
      if (m.start > last) {
        spans.add(TextSpan(text: line.substring(last, m.start)));
      }
      spans.add(m.group(1) != null
          ? TextSpan(
              text: m.group(1),
              style: const TextStyle(fontWeight: FontWeight.w700))
          : TextSpan(
              text: m.group(2),
              style: TextStyle(
                  fontFamily: 'monospace',
                  backgroundColor:
                      (color ?? Colors.grey).withValues(alpha: 0.15))));
      last = m.end;
    }
    if (last < line.length) spans.add(TextSpan(text: line.substring(last)));
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context)
        .style
        .copyWith(color: color, height: 1.4, fontSize: 14.5);
    final lines = text.split('\n');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final raw in lines)
          if (raw.trim().isEmpty)
            const SizedBox(height: 6)
          else if (RegExp(r'^\s*\d+[.)]\s+').hasMatch(raw))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${RegExp(r'^\s*(\d+)').firstMatch(raw)!.group(1)}.  ',
                      style: style.copyWith(fontWeight: FontWeight.w600)),
                  Expanded(
                    child: Text.rich(
                        TextSpan(
                            children: _inline(raw.replaceFirst(
                                RegExp(r'^\s*\d+[.)]\s+'), ''))),
                        style: style),
                  ),
                ],
              ),
            )
          else if (RegExp(r'^#+\s').hasMatch(raw))
            Text.rich(
                TextSpan(
                    children: _inline(raw.replaceFirst(RegExp(r'^#+\s*'), ''))),
                style: style.copyWith(fontWeight: FontWeight.w800))
          else if (RegExp(r'^\s*[-*•]\s+').hasMatch(raw))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('•  ', style: style),
                  Expanded(
                    child: Text.rich(
                        TextSpan(
                            children: _inline(
                                raw.replaceFirst(RegExp(r'^\s*[-*•]\s+'), ''))),
                        style: style),
                  ),
                ],
              ),
            )
          else
            Text.rich(
                TextSpan(
                    children: _inline(raw.replaceFirst(RegExp(r'^#+\s*'), ''))),
                style: style),
      ],
    );
  }
}

class _ActionChip extends StatelessWidget {
  const _ActionChip({
    required this.action,
    required this.exists,
    this.onOpen,
    this.onUndo,
  });

  final AiAction action;
  final bool exists;
  final VoidCallback? onOpen;
  final VoidCallback? onUndo;

  static const _icons = <String, IconData>{
    'note_add': Icons.note_add_outlined,
    'attach_file': Icons.attach_file_rounded,
    'edit': Icons.edit_note_rounded,
    'alarm': Icons.alarm_on_rounded,
    'event_busy': Icons.event_busy_outlined,
    'task_alt': Icons.task_alt_rounded,
    'folder': Icons.drive_file_move_outline,
    'push_pin': Icons.push_pin_outlined,
    'archive': Icons.archive_outlined,
    'delete': Icons.delete_outline_rounded,
    'palette': Icons.palette_outlined,
    'link': Icons.hub_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return AnimatedOpacity(
      duration: Anim.medium,
      opacity: action.undone ? 0.5 : 1,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 360),
        padding: const EdgeInsets.fromLTRB(10, 4, 4, 4),
        decoration: BoxDecoration(
          color: p.accent.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.accent.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_icons[action.icon] ?? Icons.check_rounded,
                size: 16, color: p.accent),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                action.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    decoration:
                        action.undone ? TextDecoration.lineThrough : null),
              ),
            ),
            if (onOpen != null && exists && !action.undone)
              TextButton(
                onPressed: onOpen,
                style:
                    TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: Text(tr('Abrir')),
              ),
            if (onUndo != null)
              TextButton(
                onPressed: onUndo,
                style:
                    TextButton.styleFrom(visualDensity: VisualDensity.compact),
                child: Text(tr('Deshacer')),
              ),
          ],
        ),
      ),
    );
  }
}

/// "Pensando…" con tres puntos que laten.
class _Thinking extends StatelessWidget {
  const _Thinking({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: p.background,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < 3; i++)
                  Container(
                    width: 7,
                    height: 7,
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    decoration:
                        BoxDecoration(color: p.accent, shape: BoxShape.circle),
                  )
                      .animate(
                          onPlay: (c) => c.repeat(reverse: true),
                          delay: (150 * i).ms)
                      .scale(
                          begin: const Offset(0.6, 0.6),
                          end: const Offset(1.1, 1.1),
                          duration: 450.ms,
                          curve: Curves.easeInOut)
                      .fade(begin: 0.4, end: 1),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: AnimatedSwitcher(
              duration: Anim.fast,
              child: Text(text,
                  key: ValueKey(text),
                  style: TextStyle(fontSize: 13, color: p.secondary)),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: Anim.fast);
  }
}

// -------------------------------------------------- configurar la clave

class _KeySetup extends StatefulWidget {
  const _KeySetup({super.key, required this.onSaved});
  final VoidCallback onSaved;

  @override
  State<_KeySetup> createState() => _KeySetupState();
}

class _KeySetupState extends State<_KeySetup> {
  final settings = AiSettings.instance;
  late AiProvider _provider = settings.provider;
  late final _key = TextEditingController(text: settings.apiKey ?? '');
  late String _model = settings.model;
  late final _custom = TextEditingController(
      text: _provider.models.any((m) => m.id == _model) ? '' : _model);
  bool _show = false;
  bool _busy = false;
  String? _error;

  bool get _isCustom => !_provider.models.any((m) => m.id == _model);

  /// Cambiar de proveedor: cada uno guarda su propia clave y su modelo.
  void _pick(AiProvider p) {
    if (p == _provider || _busy) return;
    setState(() {
      _provider = p;
      _key.text = settings.keyFor(p) ?? '';
      _model = settings.modelFor(p);
      _custom.text = p.models.any((m) => m.id == _model) ? '' : _model;
      _error = null;
    });
  }

  @override
  void dispose() {
    _key.dispose();
    _custom.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final key = _key.text.trim();
    final model = _isCustom ? _custom.text.trim() : _model;
    if (key.isEmpty) {
      setState(() => _error = trf('Pega tu clave de {0}.', [_provider.label]));
      return;
    }
    if (model.isEmpty) {
      setState(() => _error = tr('Escribe el nombre del modelo.'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // Si el modelo elegido no tiene cuota gratis en el proyecto de la
      // clave, se prueban los demás y se usa el primero que funcione.
      final working =
          await AiClient.forProvider(_provider).findWorkingModel(key, model);
      await settings.save(provider: _provider, apiKey: key, model: working);
      if (!mounted) return;
      showToast(
          context,
          working == model
              ? tr('Clave guardada. ¡Listo!')
              : trf('Clave guardada. {0} no funciona con tu clave: uso {1}.',
                  [model, working]),
          icon: Icons.check_circle_outline_rounded,
          duration: Duration(seconds: working == model ? 3 : 6));
      widget.onSaved();
    } on AiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _forget() async {
    await settings.forget(_provider);
    _key.clear();
    if (mounted) {
      setState(() {});
      showToast(context, tr('Clave borrada de este dispositivo'),
          icon: Icons.key_off_rounded);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    Widget step(int n, String title, Widget child) => Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.15),
                    shape: BoxShape.circle),
                child: Text('$n',
                    style: TextStyle(
                        color: p.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(height: 8),
                    child,
                  ],
                ),
              ),
            ],
          ),
        );

    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      children: [
        // Proveedor: Gemini (gratis), ChatGPT o Claude (de pago).
        SegmentedButton<AiProvider>(
          segments: [
            for (final pr in AiProvider.values)
              ButtonSegment(value: pr, label: Text(pr.label)),
          ],
          selected: {_provider},
          showSelectedIcon: false,
          onSelectionChanged: (v) => _pick(v.first),
        ),
        const SizedBox(height: 14),
        AnimatedSwitcher(
          duration: Anim.medium,
          child: Text(
            _provider.free
                ? tr('El asistente usa tu propia clave de la API de Gemini '
                    '(gratis con una cuenta de Google). Se guarda cifrada solo '
                    'en este dispositivo.')
                : trf(
                    'El asistente usa tu propia clave de la API de {0}. Es de '
                    'pago: necesitas saldo en tu cuenta (cada pregunta cuesta '
                    'muy poco). Se guarda cifrada solo en este dispositivo.',
                    [_provider.label]),
            key: ValueKey(_provider),
            style: TextStyle(color: p.secondary, height: 1.4),
          ),
        ),
        const SizedBox(height: 18),
        step(
          1,
          trf('Crea tu clave en {0}', [_provider.keySite]),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: () => openLink(context, _provider.keyUrl),
              icon: const Icon(Icons.open_in_new_rounded, size: 18),
              label: Text(trf('Abrir {0}', [_provider.keySite])),
            ),
          ),
        ),
        step(
          2,
          tr('Pega la clave aquí'),
          TextField(
            controller: _key,
            obscureText: !_show,
            enabled: !_busy,
            contextMenuBuilder: textFieldMenu,
            decoration: InputDecoration(
              hintText: _provider.keyHint,
              prefixIcon: const Icon(Icons.key_rounded),
              suffixIcon: IconButton(
                tooltip: _show ? tr('Ocultar') : tr('Mostrar'),
                onPressed: () => setState(() => _show = !_show),
                icon: Icon(_show
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined),
              ),
            ),
          ),
        ),
        step(
          3,
          tr('Elige el modelo'),
          Column(
            children: [
              for (final m in _provider.models)
                _ModelTile(
                  title: m.label,
                  subtitle: tr(m.hint),
                  selected: _model == m.id,
                  onTap: () => setState(() => _model = m.id),
                ),
              _ModelTile(
                title: tr('Otro modelo'),
                subtitle: trf('Escribe su nombre (p. ej. {0})',
                    [_provider.fallbackModels.last]),
                selected: _isCustom,
                onTap: () => setState(() => _model =
                    _custom.text.trim().isEmpty ? '_' : _custom.text.trim()),
              ),
              AnimatedSize(
                duration: Anim.medium,
                curve: Anim.curve,
                child: _isCustom
                    ? Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: TextField(
                          controller: _custom,
                          contextMenuBuilder: textFieldMenu,
                          onChanged: (v) => setState(
                              () => _model = v.trim().isEmpty ? '_' : v.trim()),
                          decoration: InputDecoration(
                              hintText: _provider.fallbackModels.first,
                              isDense: true),
                        ),
                      )
                    : const SizedBox(width: double.infinity),
              ),
            ],
          ),
        ),
        // Privacidad y límites.
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: p.background,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.shield_outlined, size: 18, color: p.secondary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _provider.free
                      ? tr('Para responder, la IA recibe el texto de las notas '
                          'que consulta (nunca las del Vault). En el plan '
                          'gratuito, Google puede usar esos datos para mejorar '
                          'sus productos. El plan gratis tiene un límite de '
                          'peticiones por minuto y por día (se ve en Google AI '
                          'Studio).')
                      : trf(
                          'Para responder, la IA recibe el texto de las notas '
                          'que consulta (nunca las del Vault), y {0} cobra a tu '
                          'cuenta según lo que se use.',
                          [_provider.label]),
                  style: TextStyle(
                      fontSize: 12.5, color: p.secondary, height: 1.4),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: Anim.fast,
          child: _error == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ).animate().shakeX(hz: 5, amount: 3),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            if (settings.configured)
              TextButton.icon(
                onPressed: _busy ? null : _forget,
                icon: const Icon(Icons.key_off_rounded, size: 18),
                label: Text(tr('Borrar clave')),
              ),
            const Spacer(),
            FilledButton.icon(
              onPressed: _busy ? null : _save,
              icon: _busy
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.check_rounded),
              label: Text(tr('Probar y guardar')),
            ),
          ],
        ),
        const SizedBox(height: 22),
        const _MemoryField(),
      ],
    );
  }
}

/// Memoria personalizada: lo que la IA debe saber del usuario y cómo debe
/// responder. Se añade a sus instrucciones.
class _MemoryField extends StatefulWidget {
  const _MemoryField();

  @override
  State<_MemoryField> createState() => _MemoryFieldState();
}

class _MemoryFieldState extends State<_MemoryField> {
  late final _text = TextEditingController(text: AiSettings.instance.memory);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Icon(Icons.psychology_alt_outlined, size: 20, color: p.accent),
          const SizedBox(width: 8),
          Flexible(
            child: Text(tr('Memoria y forma de responder'),
                style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
        ]),
        const SizedBox(height: 4),
        Text(
            tr('Lo que quieres que la IA sepa de ti y cómo quieres que '
                'conteste. Se guarda solo en este dispositivo.'),
            style: TextStyle(color: p.secondary, fontSize: 12.5)),
        const SizedBox(height: 8),
        TextField(
          controller: _text,
          minLines: 3,
          maxLines: 8,
          maxLength: 2000,
          decoration: InputDecoration(
            hintText: tr('Ej.: Estudio Ingeniería. Respóndeme corto y con '
                'listas. Mis entregas van en la carpeta Clase.'),
            filled: true,
            fillColor: p.background,
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none),
          ),
        ),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton.icon(
            onPressed: () async {
              await AiSettings.instance.saveMemory(_text.text);
              if (context.mounted) {
                showToast(context, tr('Memoria guardada'),
                    icon: Icons.psychology_alt_outlined);
              }
            },
            icon: const Icon(Icons.save_outlined, size: 18),
            label: Text(tr('Guardar memoria')),
          ),
        ),
      ],
    );
  }
}

class _ModelTile extends StatelessWidget {
  const _ModelTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? p.accent.withValues(alpha: 0.1) : p.background,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
              color: selected ? p.accent : Colors.transparent, width: 1.4),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                AnimatedSwitcher(
                  duration: Anim.fast,
                  child: Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    key: ValueKey(selected),
                    size: 20,
                    color: selected ? p.accent : p.secondary,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text(subtitle,
                          style: TextStyle(fontSize: 12, color: p.secondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChangesDialog extends StatefulWidget {
  const _ChangesDialog({required this.changes});
  final List<String> changes;

  @override
  State<_ChangesDialog> createState() => _ChangesDialogState();
}

class _ChangesDialogState extends State<_ChangesDialog> {
  late final Set<int> _on = {for (var i = 0; i < widget.changes.length; i++) i};

  @override
  Widget build(BuildContext context) {
    final total = widget.changes.length;
    return _SpaceToApprove(
      onApprove: () {
        if (_on.isNotEmpty) Navigator.pop(context, _on);
      },
      child: AlertDialog(
        icon: const AiBadge(size: 40),
        title: Text(trf('La IA quiere hacer {0} cambios', [total]),
            textAlign: TextAlign.center),
        contentPadding: const EdgeInsets.fromLTRB(8, 12, 8, 0),
        content: SizedBox(
          width: 420,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: total,
            itemBuilder: (_, i) => CheckboxListTile(
              dense: true,
              value: _on.contains(i),
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(widget.changes[i],
                  maxLines: 2, overflow: TextOverflow.ellipsis),
              onChanged: (v) =>
                  setState(() => v == true ? _on.add(i) : _on.remove(i)),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, <int>{}),
              child: Text(tr('Cancelar'))),
          FilledButton(
              onPressed: _on.isEmpty ? null : () => Navigator.pop(context, _on),
              child: Text(_on.length == total
                  ? trf('Aplicar los {0}', [total])
                  : trf('Aplicar {0} de {1}', [_on.length, total]))),
        ],
      ),
    );
  }
}

/// Barra espaciadora = aprobar (atajo rápido, sin mostrarlo en pantalla).
class _SpaceToApprove extends StatelessWidget {
  const _SpaceToApprove({required this.onApprove, required this.child});
  final VoidCallback onApprove;
  final Widget child;

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.space): onApprove,
        },
        child: Focus(autofocus: true, child: child),
      );
}
