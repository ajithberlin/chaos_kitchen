import 'package:flutter_test/flutter_test.dart';

import 'package:chaos_kitchen/game/components/player.dart';

void main() {
  test('right-facing characters reuse the left animation and mirror it', () {
    expect(characterAnimationNameFor('idle_right'), 'idle_left');
    expect(characterAnimationNameFor('walk_right'), 'walk_left');
    expect(characterNeedsHorizontalMirror('idle_right'), isTrue);
    expect(characterNeedsHorizontalMirror('walk_left'), isFalse);
  });

  test('idle-only sheets reuse the matching idle row for walking', () {
    expect(
      characterAnimationNameFor(
        'walk_right',
        available: const ['idle_down', 'idle_left', 'idle_up'],
      ),
      'idle_left',
    );
  });
}
