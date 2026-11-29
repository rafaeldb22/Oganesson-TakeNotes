import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image/image.dart' as img;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../config.dart';
import '../data/accounts.dart';
import '../data/note_images.dart';
import 'friends_sheet.dart' show PersonAvatar;

/// Foto de perfil guardada en la cuenta (`user_metadata.avatar`, una imagen
/// de Storage como las de las notas). null = sin foto.
String? myAvatarSrc() {
  if (AppConfig.demo) return null;
  try {
    final v =
        Supabase.instance.client.auth.currentUser?.userMetadata?['avatar'];
    return v is String && v.isNotEmpty ? v : null;
  } catch (_) {
    return null;
  }
}

/// Miniatura cuadrada (128 px, JPEG en base64) que ven tus amigos. Se
/// ejecuta con `compute`.
String? avatarThumb(Uint8List raw) {
  final decoded = img.decodeImage(raw);
  if (decoded == null) return null;
  final square = img.copyResizeCropSquare(img.bakeOrientation(decoded),
      size: 128, interpolation: img.Interpolation.cubic);
  return base64Encode(img.encodeJpg(square, quality: 78));
}

/// Publica tu foto actual (o su ausencia) para tus amigos, una vez por foto.
Future<void> shareMyAvatar(Accounts api, {Uint8List? bytes}) async {
  if (AppConfig.demo) return;
  final src = myAvatarSrc();
  try {
    final prefs = await SharedPreferences.getInstance();
    const key = 'avatar_compartido';
    if (bytes == null && prefs.getString(key) == (src ?? '')) return;
    String? thumb;
    if (src != null) {
      final raw =
          bytes ?? await NoteImages.instance.load(NoteImages.pathOf(src));
      if (raw == null) return;
      thumb = await compute(avatarThumb, raw);
    }
    await api.setAvatar(thumb);
    await prefs.setString(key, src ?? '');
  } catch (e) {
    debugPrint('Foto para los amigos: $e');
  }
}

/// Tu avatar: la foto si la hay; si no, la inicial de [name] en su color.
/// Cambia con un fundido suave cuando llega o cambia la foto.
class MyAvatar extends StatefulWidget {
  const MyAvatar(
      {super.key, required this.name, this.radius = 18, this.src, this.bytes});
  final String name;
  final double radius;

  /// Para enseñar una foto recién elegida antes de que acabe de subirse.
  final Uint8List? bytes;
  final String? src;

  @override
  State<MyAvatar> createState() => _MyAvatarState();
}

class _MyAvatarState extends State<MyAvatar> {
  Uint8List? _bytes;
  String? _loaded;

  String? get _src => widget.src ?? myAvatarSrc();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(MyAvatar old) {
    super.didUpdateWidget(old);
    if (_src != _loaded) _load();
  }

  Future<void> _load() async {
    final src = _src;
    _loaded = src;
    if (src == null) {
      if (_bytes != null) setState(() => _bytes = null);
      return;
    }
    final b = await NoteImages.instance.load(NoteImages.pathOf(src));
    if (mounted && _loaded == src) setState(() => _bytes = b);
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.radius;
    final bytes = widget.bytes ?? _bytes;
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 320),
      switchInCurve: Curves.easeOutCubic,
      transitionBuilder: (c, a) => FadeTransition(
        opacity: a,
        child: ScaleTransition(
            scale: Tween(begin: 0.92, end: 1.0).animate(a), child: c),
      ),
      child: bytes == null
          ? PersonAvatar(
              key: ValueKey('inicial-${widget.name}'),
              name: widget.name,
              radius: r)
          : ClipOval(
              key: ObjectKey(bytes),
              child: Image.memory(bytes,
                  width: r * 2,
                  height: r * 2,
                  fit: BoxFit.cover,
                  cacheWidth: (r * 2 * 3).round(),
                  gaplessPlayback: true),
            ),
    );
  }
}
