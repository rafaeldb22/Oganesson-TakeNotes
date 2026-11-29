import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/accounts.dart';
import '../data/notes_repository.dart';
import '../data/vault.dart';
import 'dart:typed_data';

import '../data/note_images.dart';
import 'account_dialogs.dart';
import 'my_avatar.dart';
import 'note_image.dart' show pickImageBytes;
import 'smooth_scroll.dart';
import 'anim.dart';
import 'friends_sheet.dart' show showFriendsSheet;
import 'i18n.dart';
import 'text_menu.dart';
import 'theme.dart';
import 'toast.dart';

/// Cuándo puede volver a cambiarse el @nombre (una vez al día).
/// shortcut: el límite se guarda en los metadatos de la cuenta y lo
/// comprueba la app, no el servidor; si hiciera falta, comprobarlo en
/// `set_username` con `profiles.updated_at`.
DateTime? nextNameChange(Map<String, dynamic>? meta, DateTime now) {
  final last = DateTime.tryParse('${meta?['username_changed_at'] ?? ''}');
  if (last == null) return null;
  final next = last.add(const Duration(days: 1));
  return next.isAfter(now) ? next : null;
}

/// "Tu cuenta": avatar, @nombre, contraseñas y el Vault, en una pantalla.
/// [onAction] ejecuta las opciones del Vault y cerrar sesión ('vault-modo',
/// 'vault-pass', 'vault-pin', 'logout').
Future<void> openAccountScreen(BuildContext context, NotesRepository repo,
        VaultLock vault, Future<void> Function(String) onAction) =>
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (_, __, ___) =>
          _AccountScreen(repo: repo, vault: vault, onAction: onAction),
      // Entra con un fundido y un pequeño zoom (sin saltos): la pantalla de
      // debajo se aleja un poco a la vez.
      transitionsBuilder: (_, a, __, child) {
        final c = CurvedAnimation(
            parent: a,
            curve: Curves.easeOutQuart,
            reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: c,
          child: ScaleTransition(
            scale: Tween(begin: 0.965, end: 1.0).animate(c),
            child: child,
          ),
        );
      },
    ));

class _AccountScreen extends StatefulWidget {
  const _AccountScreen(
      {required this.repo, required this.vault, required this.onAction});
  final NotesRepository repo;
  final VaultLock vault;
  final Future<void> Function(String) onAction;

  @override
  State<_AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<_AccountScreen> {
  late final _api = Accounts(widget.repo.client);
  final _name = TextEditingController();
  String? _username;
  bool _busy = false, _editing = false;
  String? _error;
  final _scroll = SmoothScrollController();

  /// Foto recién elegida (se ve al momento, mientras se sube).
  Uint8List? _photo;
  bool _photoBusy = false;

  User? get _user => Supabase.instance.client.auth.currentUser;

  Future<void> _pickPhoto() async {
    if (AppConfig.demo || _photoBusy) return;
    final picked = await pickImageBytes(context);
    if (!mounted || picked.isEmpty) return;
    final bytes = picked.first;
    setState(() {
      _photo = bytes;
      _photoBusy = true;
    });
    try {
      final src = await NoteImages.instance.add(bytes);
      if (src == null) throw StateError('imagen');
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(data: {'avatar': src}));
      unawaited(shareMyAvatar(_api, bytes: bytes));
      if (mounted) {
        showToast(context, tr('Foto de perfil cambiada'),
            icon: Icons.check_circle_outline_rounded);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _photo = null);
        showToast(context, tr('No se pudo guardar. Revisa la conexión.'),
            icon: Icons.cloud_off_rounded);
      }
    } finally {
      if (mounted) setState(() => _photoBusy = false);
    }
  }

  Future<void> _removePhoto() async {
    setState(() => _photo = null);
    try {
      await Supabase.instance.client.auth
          .updateUser(UserAttributes(data: {'avatar': null}));
      unawaited(shareMyAvatar(_api));
      if (mounted) setState(() {});
    } catch (_) {}
  }

  @override
  void initState() {
    super.initState();
    if (!AppConfig.demo) _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final me = await _api.myUsername();
      if (mounted) {
        setState(() {
          _username = me;
          _name.text = me ?? '';
        });
      }
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    }
  }

  DateTime? get _blockedUntil =>
      nextNameChange(_user?.userMetadata, DateTime.now());

  Future<void> _saveName() async {
    final v = cleanUsername(_name.text);
    if (v == _username) {
      setState(() => _editing = false);
      return;
    }
    if (!validUsername(v)) {
      setState(
          () => _error = tr('Usa de 3 a 20 letras, números o guiones bajos.'));
      return;
    }
    if (_blockedUntil != null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final saved = await _api.setUsername(v);
      await Supabase.instance.client.auth.updateUser(UserAttributes(data: {
        'username_changed_at': DateTime.now().toUtc().toIso8601String(),
      }));
      if (!mounted) return;
      setState(() {
        _username = saved;
        _editing = false;
      });
      showToast(context, trf('Ahora eres @{0}', [saved]),
          icon: Icons.check_circle_outline_rounded);
    } on AccountException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = tr('No se pudo guardar. Revisa la conexión.'));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _section(String title, List<Widget> rows, int i) {
    final p = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 22, 6, 8),
          child: Text(title.toUpperCase(),
              style: TextStyle(
                  fontSize: 11.5,
                  letterSpacing: 0.8,
                  fontWeight: FontWeight.w800,
                  color: p.secondary)),
        ),
        Material(
          color: p.card,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
              side: BorderSide(color: p.separator)),
          child: Column(children: [
            for (final (j, r) in rows.indexed) ...[
              if (j > 0) Divider(height: 1, indent: 56, color: p.separator),
              r,
            ],
          ]),
        ),
      ],
    )
        .animate(delay: (60 * i).ms)
        .fadeIn(duration: Anim.medium)
        .slideY(begin: 0.06, curve: Anim.curve);
  }

  Widget _row(IconData icon, String title,
      {String? subtitle, VoidCallback? onTap, bool danger = false}) {
    final p = Palette.of(context);
    final color = danger ? Theme.of(context).colorScheme.error : null;
    return ListTile(
      leading: Icon(icon, color: color ?? p.accent),
      title: Text(title,
          style: TextStyle(fontWeight: FontWeight.w600, color: color)),
      subtitle: subtitle == null ? null : Text(subtitle),
      trailing: onTap == null || danger
          ? null
          : Icon(Icons.chevron_right_rounded, color: p.secondary),
      onTap: onTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final vault = widget.vault;
    final blocked = _blockedUntil;
    final email = _user?.email;
    return Scaffold(
      backgroundColor: p.background,
      appBar: AppBar(
        title: Text(tr('Tu cuenta')),
        backgroundColor: p.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView(
            controller: _scroll,
            physics: const BouncingScrollPhysics(
                parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(18, 4, 18, 40),
            children: [
              // Perfil.
              Column(children: [
                // Tocar la foto para cambiarla.
                MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: _pickPhoto,
                    child: Stack(clipBehavior: Clip.none, children: [
                      Hero(
                        tag: 'mi-avatar',
                        child: MyAvatar(
                            name: _username ?? '?', radius: 48, bytes: _photo),
                      ),
                      Positioned(
                        right: -2,
                        bottom: -2,
                        child: AnimatedSwitcher(
                          duration: Anim.medium,
                          child: Container(
                            key: ValueKey(_photoBusy),
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: p.accent,
                              shape: BoxShape.circle,
                              border: Border.all(color: p.background, width: 3),
                            ),
                            child: _photoBusy
                                ? Padding(
                                    padding: const EdgeInsets.all(8),
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2, color: p.onAccent))
                                : Icon(Icons.photo_camera_rounded,
                                    size: 17, color: p.onAccent),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
                const SizedBox(height: 12),
                AnimatedSwitcher(
                  duration: Anim.medium,
                  child: Text(
                    _username == null ? '…' : '@$_username',
                    key: ValueKey(_username),
                    style: const TextStyle(
                        fontSize: 24, fontWeight: FontWeight.w800),
                  ),
                ),
                if (email != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(email, style: TextStyle(color: p.secondary)),
                  ),
              ]).animate().fadeIn(duration: Anim.medium).scale(
                  begin: const Offset(0.94, 0.94),
                  curve: Curves.easeOutBack,
                  duration: Anim.slow),
              _section(
                  tr('Perfil'),
                  [
                    _row(Icons.add_a_photo_outlined, tr('Foto de perfil'),
                        subtitle: myAvatarSrc() != null || _photo != null
                            ? tr('Toca para cambiarla')
                            : tr('Añade una foto'),
                        onTap: AppConfig.demo ? null : _pickPhoto),
                    if (myAvatarSrc() != null && !_photoBusy)
                      _row(Icons.hide_image_outlined, tr('Quitar la foto'),
                          onTap: _removePhoto),
                    AnimatedSize(
                      duration: Anim.medium,
                      curve: Anim.curve,
                      alignment: Alignment.topCenter,
                      child: !_editing
                          ? _row(Icons.alternate_email_rounded, tr('Nombre'),
                              subtitle: blocked == null
                                  ? (_username == null ? null : '@$_username')
                                  : trf('Podrás cambiarlo otra vez {0}',
                                      [_when(blocked)]),
                              onTap: AppConfig.demo || blocked != null
                                  ? null
                                  : () => setState(() => _editing = true))
                          : Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  TextField(
                                    controller: _name,
                                    autofocus: true,
                                    autocorrect: false,
                                    maxLength: 21,
                                    contextMenuBuilder: textFieldMenu,
                                    onSubmitted: (_) => _saveName(),
                                    decoration: InputDecoration(
                                      prefixIcon: const Icon(
                                          Icons.alternate_email_rounded,
                                          size: 19),
                                      hintText: tr('Tu @nombre'),
                                      helperText: tr(
                                          'Solo puedes cambiarlo una vez al día.'),
                                      counterText: '',
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                      mainAxisAlignment: MainAxisAlignment.end,
                                      children: [
                                        TextButton(
                                            onPressed: () => setState(() {
                                                  _editing = false;
                                                  _name.text = _username ?? '';
                                                }),
                                            child: Text(tr('Cancelar'))),
                                        const SizedBox(width: 6),
                                        FilledButton(
                                            onPressed: _busy ? null : _saveName,
                                            child: Text(tr('Guardar'))),
                                      ]),
                                ],
                              ),
                            ),
                    ),
                    _row(Icons.group_outlined, tr('Amigos'),
                        subtitle: tr('Comparte notas por @nombre'),
                        onTap: () => showFriendsSheet(context, widget.repo)),
                  ],
                  1),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!,
                      style: TextStyle(
                          color: Theme.of(context).colorScheme.error)),
                ),
              _section(
                  tr('Seguridad'),
                  [
                    _row(Icons.password_rounded, tr('Contraseña de la cuenta'),
                        subtitle: tr('Cambiarla escribiendo la actual'),
                        onTap: () => changeAccountPassword(context)),
                    if (email != null)
                      _row(Icons.mark_email_read_outlined,
                          tr('He olvidado la contraseña'),
                          subtitle: tr('Te mandamos un código al correo'),
                          onTap: () => recoverAccountPassword(context, email)),
                  ],
                  2),
              if (vault.state == VaultState.locked || vault.unlocked)
                ListenableBuilder(
                  listenable: vault,
                  builder: (context, _) => _section(
                      'Vault',
                      [
                        _row(
                            vault.usePin
                                ? Icons.dialpad_rounded
                                : Icons.key_rounded,
                            tr('Abrir el Vault con'),
                            subtitle: vault.usePin
                                ? tr('PIN · toca para usar la contraseña')
                                : tr('Contraseña · toca para usar un PIN'),
                            onTap: () => widget.onAction('vault-modo')),
                        _row(Icons.lock_reset_rounded,
                            tr('Cambiar contraseña del Vault'),
                            onTap: () => widget.onAction('vault-pass')),
                        if (vault.hasPin)
                          _row(Icons.pin_outlined, tr('Cambiar PIN del Vault'),
                              subtitle: tr('Con un código por correo'),
                              onTap: () => widget.onAction('vault-pin')),
                      ],
                      3),
                ),
              _section(
                  tr('Sesión'),
                  [
                    _row(Icons.logout, tr('Cerrar sesión'), danger: true,
                        onTap: () {
                      Navigator.of(context).pop();
                      widget.onAction('logout');
                    }),
                  ],
                  4),
            ],
          ),
        ),
      ),
    );
  }

  String _when(DateTime at) {
    final d = at.difference(DateTime.now());
    if (d.inHours >= 1) return trf('en {0} h', [d.inHours]);
    return trf('en {0} min', [d.inMinutes.clamp(1, 59)]);
  }
}
