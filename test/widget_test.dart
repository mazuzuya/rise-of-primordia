// Logic checks for the ported game data (no UI).
import 'package:flutter_test/flutter_test.dart';

import 'package:selkedarat/game/data.dart';
import 'package:selkedarat/game/progress.dart';
import 'package:selkedarat/game/world.dart';

void main() {
  test('areas are generated', () {
    expect(areas, isNotEmpty);
    expect(areas.first.id, 'sup');
  });

  test('seeded rng is deterministic', () {
    final a = seededRng(1234);
    final b = seededRng(1234);
    for (var i = 0; i < 10; i++) {
      expect(a(), b());
    }
  });

  test('new save starts as Kora with Lumi', () {
    final s = sanitizeSave(null);
    expect(s.char, 'kora');
    expect(s.companion, 'lumi');
  });
}
