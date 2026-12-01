import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

/// Icono de carpeta en un círculo de su color, como PNG: es la imagen de los
/// avisos (en lugar del logo de Oganesson). Se guarda por color.
final _cache = <int, Uint8List>{};

Future<Uint8List?> folderBadgePng(int color, {int size = 128}) async {
  final hit = _cache[color];
  if (hit != null) return hit;
  try {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final s = size.toDouble();
    final base = Color(color);
    c.drawCircle(
        Offset(s / 2, s / 2),
        s / 2,
        Paint()
          ..shader = ui.Gradient.linear(Offset.zero, Offset(s, s), [
            Color.lerp(base, Colors.white, 0.18)!,
            Color.lerp(base, Colors.black, 0.12)!,
          ]));
    final icon = Icons.folder_rounded;
    final tp = TextPainter(
      textDirection: TextDirection.ltr,
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: s * 0.56,
          color: Colors.white,
        ),
      ),
    )..layout();
    tp.paint(c, Offset((s - tp.width) / 2, (s - tp.height) / 2));
    final img = await rec.endRecording().toImage(size, size);
    final data = await img.toByteData(format: ui.ImageByteFormat.png);
    if (data == null) return null;
    return _cache[color] = data.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}

/// Windows quiere la imagen en un archivo: se escribe una vez por color.
Future<Uri?> folderBadgeFile(int color) async {
  final bytes = await folderBadgePng(color);
  if (bytes == null) return null;
  try {
    // Carpeta que el sistema no vacía: Android lee el icono al saltar el aviso.
    final dir = Directory(
        '${(await getApplicationSupportDirectory()).path}/oganesson_avisos');
    await dir.create(recursive: true);
    final f = File(
        '${dir.path}/carpeta_${color.toRadixString(16).padLeft(8, '0')}.png');
    if (!await f.exists()) await f.writeAsBytes(bytes);
    return Uri.file(f.path, windows: Platform.isWindows);
  } catch (_) {
    return null;
  }
}
