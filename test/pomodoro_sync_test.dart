import 'package:flutter_test/flutter_test.dart';
import 'package:notas/data/pomodoro_sync.dart';
import 'package:notas/ui/focus_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('el estado más reciente de otro dispositivo gana', () {
    SharedPreferences.setMockInitialValues({});
    final sync = PomodoroSync.instance;
    final pomo = Pomodoro.instance;
    final ends = DateTime.now().add(const Duration(minutes: 12));
    sync.applyRemote({
      'a': true,
      'p': PomodoroPhase.focus.index,
      'r': 2,
      'e': ends.toUtc().toIso8601String(),
      'l': 0,
      's': 1000,
    });
    expect(pomo.active, isTrue);
    expect(pomo.running, isTrue);
    expect(pomo.rounds, 2);
    expect(pomo.left.inMinutes, inInclusiveRange(11, 12));
    // Un estado más antiguo no lo pisa.
    sync.applyRemote({'a': false, 'p': 0, 'r': 0, 'l': 0, 's': 500});
    expect(pomo.active, isTrue);
    // En pausa desde el otro dispositivo.
    sync.applyRemote({'a': true, 'p': 1, 'r': 2, 'l': 90000, 's': 2000});
    expect(pomo.running, isFalse);
    expect(pomo.phase, PomodoroPhase.rest);
    expect(pomo.left, const Duration(seconds: 90));
    pomo.reset();
  });
}
