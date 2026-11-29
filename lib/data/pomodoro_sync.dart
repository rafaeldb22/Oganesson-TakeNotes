import 'dart:async';
import 'dart:io' show Platform;
import 'dart:isolate';
import 'dart:ui' show Color, IsolateNameServer;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../ui/focus_tools.dart';
import '../ui/i18n.dart';
import 'reminders.dart';

/// El pomodoro compartido entre tus dispositivos (si lo empiezas en el PC,
/// también corre en el móvil) y, en Android, su notificación fija con el
/// tiempo y los botones de pausa y saltar.
///
/// shortcut: va por un canal "broadcast" de Supabase, sin tabla: un móvil
/// con la app cerrada del todo no se entera hasta que la abre (pide el
/// estado al conectarse). Si hiciera falta, guardar el estado en una tabla.
class PomodoroSync {
  PomodoroSync._();
  static final instance = PomodoroSync._();

  static const _portName = 'oganesson_pomodoro';
  static const notificationId = 0x7ffffff0;

  RealtimeChannel? _channel;
  String? _uid;
  String _sig = '';
  bool _applying = false;
  bool _listening = false;

  /// Hora del último cambio hecho por el usuario (aquí o en otro
  /// dispositivo): gana el estado más reciente.
  int _stamp = 0;
  final _port = ReceivePort();

  Pomodoro get _pomo => Pomodoro.instance;

  /// Empieza a escuchar el pomodoro (notificación) aunque no haya cuenta.
  void start() {
    if (_listening) return;
    _listening = true;
    _pomo.addListener(_changed);
    // Botones de la notificación pulsados con la app en segundo plano.
    IsolateNameServer.removePortNameMapping(_portName);
    IsolateNameServer.registerPortWithName(_port.sendPort, _portName);
    _port.listen((m) => handleAction('$m'));
    // Una notificación de una sesión anterior (app cerrada a la fuerza) se
    // quita o se pone al día.
    unawaited(_showNotification());
  }

  void attach(SupabaseClient client, String uid) {
    start();
    if (_uid == uid) return;
    detach();
    _uid = uid;
    _channel = client
        .channel('pomodoro-$uid',
            opts: const RealtimeChannelConfig(self: false))
        .onBroadcast(event: 'estado', callback: _onRemote)
        .onBroadcast(event: 'hola', callback: (_) => _send())
        .subscribe((status, _) {
      if (status == RealtimeSubscribeStatus.subscribed) {
        unawaited(_channel?.sendBroadcastMessage(
            event: 'hola',
            payload: const {}).catchError((_) => ChannelResponse.error));
      }
    });
  }

  void detach() {
    final c = _channel;
    _channel = null;
    _uid = null;
    if (c != null) unawaited(c.unsubscribe().catchError((_) => ''));
  }

  /// Botón de la notificación: 'pomo_toggle' o 'pomo_skip'.
  void handleAction(String action) {
    switch (action) {
      case 'pomo_toggle':
        _pomo.running ? _pomo.pause() : _pomo.start();
      case 'pomo_skip':
        _pomo.skip();
      case 'pomo_open': // tocar la notificación abre el menú del pomodoro
        pomodoroPanel.value = true;
    }
  }

  String _signature() {
    final p = _pomo;
    return '${p.active}|${p.phase.index}|${p.rounds}|'
        '${p.endsAt?.millisecondsSinceEpoch ?? 'pausa ${p.left.inSeconds}'}';
  }

  void _changed() {
    final sig = _signature();
    if (sig == _sig) return _progress(); // solo pasó un segundo
    _sig = sig;
    if (!_applying) {
      _stamp = DateTime.now().millisecondsSinceEpoch;
      _send();
    }
    unawaited(_showNotification());
  }

  /// La barra de la notificación avanza de 1 % en 1 % (no a cada tick).
  int _bar = -1;
  void _progress() {
    final bar = (_pomo.progress * 100).floor();
    if (bar == _bar || !_pomo.running) return;
    _bar = bar;
    unawaited(_showNotification());
  }

  Map<String, dynamic> encode() => {
        'a': _pomo.active,
        'p': _pomo.phase.index,
        'r': _pomo.rounds,
        'e': _pomo.endsAt?.toUtc().toIso8601String(),
        'l': _pomo.left.inMilliseconds,
        's': _stamp,
      };

  void _send() {
    final c = _channel;
    if (c == null || _stamp == 0) return;
    unawaited(c
        .sendBroadcastMessage(event: 'estado', payload: encode())
        .catchError((_) => ChannelResponse.error));
  }

  void _onRemote(Map<String, dynamic> msg) {
    final m = msg['payload'] is Map
        ? Map<String, dynamic>.from(msg['payload'] as Map)
        : msg;
    applyRemote(m);
  }

  /// Aplica el estado de otro dispositivo si es más reciente que el propio.
  @visibleForTesting
  void applyRemote(Map<String, dynamic> m) {
    final stamp = (m['s'] as num?)?.toInt() ?? 0;
    if (stamp <= _stamp) return;
    _stamp = stamp;
    _applying = true;
    try {
      _pomo.applyRemote(
        active: m['a'] == true,
        phase: PomodoroPhase.values[((m['p'] as num?)?.toInt() ?? 0)
            .clamp(0, PomodoroPhase.values.length - 1)],
        rounds: (m['r'] as num?)?.toInt() ?? 0,
        endsAt: DateTime.tryParse('${m['e'] ?? ''}')?.toLocal(),
        left: Duration(milliseconds: (m['l'] as num?)?.toInt() ?? 0),
      );
    } finally {
      _applying = false;
    }
  }

  /// Android: notificación fija mientras el modo pomodoro está puesto, con
  /// cuenta atrás del sistema (sigue bajando aunque la app esté dormida).
  Future<void> _showNotification() async {
    if (kIsWeb || !Platform.isAndroid) return;
    final plugin = Reminders.instance.plugin;
    await Reminders.instance.init();
    try {
      if (!_pomo.active) {
        await plugin.cancel(notificationId);
        return;
      }
      final focus = _pomo.phase == PomodoroPhase.focus;
      final ends = _pomo.endsAt;
      final left = _pomo.left;
      final mm = '${left.inMinutes.toString().padLeft(2, '0')}:'
          '${(left.inSeconds % 60).toString().padLeft(2, '0')}';
      await plugin.show(
        notificationId,
        '🍅 ${focus ? tr('Concentración') : tr('Descanso')}',
        ends == null
            ? trf('En pausa · quedan {0}', [mm])
            : trf('Quedan {0} min', [(left.inSeconds / 60).ceil()]),
        NotificationDetails(
          android: AndroidNotificationDetails(
            'pomodoro',
            tr('Pomodoro'),
            channelDescription: tr('El tiempo del pomodoro en curso'),
            importance: Importance.low,
            priority: Priority.low,
            ongoing: true,
            autoCancel: false,
            onlyAlertOnce: true,
            silent: true,
            showWhen: ends != null,
            when: ends?.millisecondsSinceEpoch,
            usesChronometer: ends != null,
            chronometerCountDown: true,
            category: AndroidNotificationCategory.stopwatch,
            showProgress: true,
            maxProgress: 100,
            progress: (_pomo.progress * 100).floor().clamp(0, 100),
            subText:
                '${_pomo.rounds % _pomo.roundsToLong}/${_pomo.roundsToLong}',
            color: const Color(0xFFE5533D),
            actions: [
              AndroidNotificationAction(
                  'pomo_toggle', ends == null ? tr('Reanudar') : tr('Pausar'),
                  cancelNotification: false),
              AndroidNotificationAction('pomo_skip', tr('Saltar'),
                  cancelNotification: false),
            ],
          ),
        ),
        payload: 'pomodoro',
      );
    } catch (e) {
      debugPrint('Notificación del pomodoro: $e');
    }
  }
}

/// Botones de la notificación con la app en segundo plano: llegan en otro
/// isolate y se pasan al de la app por su puerto.
@pragma('vm:entry-point')
void pomodoroBackgroundAction(NotificationResponse r) {
  final id = r.actionId;
  if (id == null || !id.startsWith('pomo_')) return;
  IsolateNameServer.lookupPortByName(PomodoroSync._portName)?.send(id);
}
