import 'package:flutter_test/flutter_test.dart';

import 'package:selkedarat/game/audio.dart';
import 'package:selkedarat/game/data.dart';
import 'package:selkedarat/game/progress.dart';
import 'package:selkedarat/game/sheets.dart';
import 'package:selkedarat/game/tweaks.dart';
import 'package:selkedarat/game/world.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // No audio plugin under flutter test; the sound hooks stay silent.
  GameAudio.enabled = false;

  late World world;
  late GameState state;
  late Run run;

  setUp(() async {
    world = World(
      sheets: await Sheets.loadFromAssets(),
      audio: GameAudio(),
      haptic: (_) {},
      tweaks: await Tweaks.loadFromAssets(),
      onEvent: (_) {},
    );
    final save = newSave();
    final stats = computeStats(save);
    final area = areas[1];
    run = Run(
      mode: 'story',
      areaIdx: 1,
      areaId: area.id,
      physics: area.mode,
      length: area.length,
      dark: false,
    );
    run.player = Player(x: 300, alt: 40, hp: 100, maxHp: 100, stats: stats);
    state = GameState(save)..run = run;
  });

  test('depth input stops between zones and elevation has its own axis', () {
    state.input.my = 0.5;
    world.update(state, 0.05);
    final depth = run.player.laneF;
    expect(depth, greaterThan(1));
    expect(depth, lessThan(1.5));

    state.input.my = 0;
    state.input.altitude = 1;
    final alt = run.player.alt;
    world.update(state, 0.05);
    expect(run.player.laneF, depth);
    expect(run.player.alt, greaterThan(alt));
  });

  test('diagonal movement cannot enter a closed secret pocket', () {
    run.gates.add(Gate(1, 250, 'rahang', [0], main: false, zone: 200));
    run.player.laneF = 0.55;
    state.input.my = -1;
    state.input.mx = 1;

    world.update(state, 0.05);

    expect(run.player.laneF, 0.55);
    expect(run.player.x, greaterThan(300));
  });

  test('fossil records survive a save round trip', () {
    run.player.x = run.fossilX;
    run.player.laneF = run.fossilDepth;
    world.update(state, 0.05);

    expect(run.fossilRead, isTrue);
    expect(sanitizeSave(state.save.toJson()).echoes[run.areaId], isTrue);
  });

  test('vent only deals damage during its eruption frame', () {
    run.player.x = run.ventX;
    run.player.laneF = run.ventDepth;
    run.t = 1.8;
    world.update(state, 0.05);
    expect(run.player.hp, 100);

    run.t = 2.1;
    world.update(state, 0.05);
    expect(run.player.hp, lessThan(100));
    final damagedHp = run.player.hp;
    world.update(state, 0.05);
    expect(run.player.hp, damagedHp);
  });

  test('shortcut needs both cleared regions and a matching part', () {
    final area = areas[areaIndex['terumbu']!];
    final shortcutRun = Run(
      mode: 'story',
      areaIdx: area.idx,
      areaId: area.id,
      physics: area.mode,
      length: area.length,
      dark: false,
    );
    shortcutRun.player = run.player
      ..x = shortcutRun.fossilX
      ..laneF = shortcutRun.fossilDepth;
    shortcutRun.fossilRead = true;
    state.save
      ..era = 2
      ..unlocked = areaIndex['arus']!;
    state.save.beaten['terumbu'] = true;
    expect(shortcutRun.returnRoute(state.save), isNull);

    state.save.beaten['arus'] = true;
    expect(shortcutRun.returnRoute(state.save), isNull);

    state.save.equip['penggerak'] = 'sirip_kelp';
    expect(shortcutRun.returnRoute(state.save), areaIndex['arus']);

    shortcutRun.player.laneF = 0;
    expect(shortcutRun.returnRoute(state.save), isNull);
  });

  test('deep water current moves a stationary player inside its footprint', () {
    final area = areas[areaIndex['arus']!];
    final currentRun = Run(
      mode: 'story',
      areaIdx: area.idx,
      areaId: area.id,
      physics: area.mode,
      length: area.length,
      dark: false,
    );
    final x = currentRun.terrainStart + 90;
    currentRun.player = run.player
      ..x = x
      ..laneF = 1;
    state.run = currentRun;
    world.update(state, 0.05);
    expect(currentRun.player.x, lessThan(x));

    currentRun.player
      ..x = x
      ..laneF = 0;
    world.update(state, 0.05);
    expect(currentRun.player.x, x);
  });

  test(
    'the wider depth edges are reachable and still respect full-width gates',
    () {
      run.player.laneF = 0.05;
      state.input.my = -1;
      for (var i = 0; i < 8; i++) {
        world.update(state, 0.05);
      }
      expect(run.player.laneF, minDepth);

      run.gates.add(Gate(1, 410, 'rahang', [0, 1, 2], main: true));
      state.input
        ..my = 1
        ..mx = 1;
      for (var i = 0; i < 30; i++) {
        world.update(state, 0.05);
      }
      expect(run.player.laneF, maxDepth);
      expect(run.player.x, lessThan(410));
    },
  );

  test('high tide pushes at the beach edge and leaves the rear path open', () {
    final area = areas[areaIndex['pantai']!];
    final beach = Run(
      mode: 'story',
      areaIdx: area.idx,
      areaId: area.id,
      physics: area.mode,
      length: area.length,
      dark: false,
    );
    final x = beach.terrainStart + 90;
    beach.player = run.player
      ..x = x
      ..alt = 0
      ..laneF = 1;
    state.run = beach;

    beach.t = 2;
    world.update(state, 0.05);
    expect(beach.player.x, x);
    beach.t = 6;
    world.update(state, 0.05);
    expect(beach.player.x, lessThan(x));
    beach.player
      ..x = x
      ..laneF = 0;
    world.update(state, 0.05);
    expect(beach.player.x, x);
  });

  test(
    'rockfall warning is harmless and the impact damages the marked depth',
    () {
      final area = areas[areaIndex['kawah']!];
      final volcano = Run(
        mode: 'story',
        areaIdx: area.idx,
        areaId: area.id,
        physics: area.mode,
        length: area.length,
        dark: false,
      );
      volcano.player = run.player
        ..x = volcano.rockfallX
        ..laneF = volcano.rockfallDepth;
      state.run = volcano;

      volcano.t = 0.4;
      world.update(state, 0.05);
      expect(volcano.rockfallWarning, isTrue);
      expect(volcano.player.hp, 100);

      volcano.t = 1.3;
      world.update(state, 0.05);
      expect(volcano.rockfallImpact, isTrue);
      expect(volcano.player.hp, lessThan(100));
      final damagedHp = volcano.player.hp;
      world.update(state, 0.05);
      expect(volcano.player.hp, damagedHp);
    },
  );

  test(
    'all story entrances and main gates have a compatible build at arrival',
    () {
      final save = newSave();
      for (final area in areas) {
        if (area.id == 'retakan') {
          for (final region in areas.take(area.idx)) {
            for (var i = 0; i < region.ambers.length; i++) {
              save.ambers['${region.id}-$i'] = true;
            }
          }
        }
        save.equip.clear();
        for (final tag in {...area.req, area.gateTag}) {
          final candidates = parts.entries.where(
            (entry) =>
                entry.value.tag == tag &&
                entry.value.era <= save.era &&
                (entry.value.cost != null || save.owned[entry.key] == true) &&
                !save.equip.containsKey(entry.value.slot),
          );
          expect(candidates, isNotEmpty, reason: '${area.name}: $tag');
          final part = candidates.first;
          save.equip[part.value.slot] = part.key;
        }
        expect(areaBlockers(save, area.idx), isEmpty, reason: area.name);
        expect(equippedTags(save), contains(area.gateTag));
        save.beaten[area.id] = true;
        save.bosses[area.boss] = true;
        if (area.bossReward.part case final String id) {
          save.owned[id] = true;
        }
        save.era = area.bossReward.era ?? save.era;
        save.unlocked = area.idx + 1;
      }
    },
  );

  test('epilogue needs sixty amber and preserves an existing cleared run', () {
    final index = areaIndex['retakan']!;
    final save = state.save
      ..unlocked = index
      ..bosses['omega'] = true;
    for (var i = 0; i < 59; i++) {
      save.ambers['amber-$i'] = true;
    }
    save.ambers['last'] = false;
    expect(areaBlockers(save, index), contains('60 Fosil Amber'));
    save.ambers['last'] = true;
    expect(areaBlockers(save, index), isEmpty);

    save.ambers.clear();
    save.beaten['retakan'] = true;
    expect(areaBlockers(save, index), isEmpty);
  });

  test('Karkinos takes more damage during its recovery window', () {
    final boss = Boss(id: 1, type: 'karkinos', x: 500, hp: 1000)..intro = 0;
    run.boss = boss;
    world.damageBoss(state, 100, melee: true);
    final closed = boss.maxHp - boss.hp;
    boss.state = 'recover';
    final before = boss.hp;
    world.damageBoss(state, 100, melee: true);
    expect(before - boss.hp, greaterThan(closed));
  });

  test('Omega stays at the final choice until the player answers', () {
    final boss = Boss(id: 1, type: 'omega', x: 500, hp: 100)..intro = 0;
    run.boss = boss;
    world.damageBoss(state, 1000);
    expect(state.run!.finalChoice, isTrue);
    expect(boss.hp, 10);
    world.damageBoss(state, 1000);
    expect(boss.hp, 10);
    expect(boss.dead, isFalse);
  });

  test('equipped organ grants an independently timed active skill', () {
    state.save.equip['organ'] = 'organ_listrik';
    expect(world.castOrgan(state), isFalse);
    state.save.era = 4;
    expect(world.castOrgan(state), isTrue);
    expect(run.player.organCd, organSkills['organ_listrik']!.cd);
    expect(run.player.skillCd, everyElement(0));
    expect(world.castOrgan(state), isFalse);
  });

  test(
    'reversed gravity pulls upward and jump pushes away from the ceiling',
    () {
      final area = areas[areaIndex['retakan']!];
      final arena = Run(
        mode: 'story',
        areaIdx: area.idx,
        areaId: area.id,
        physics: area.mode,
        length: area.length,
        dark: false,
      );
      arena.boss = Boss(id: 1, type: 'komet', x: area.length - 150, hp: 100)
        ..hp = 45
        ..intro = 0
        ..phase = 2
        ..state = 'idle'
        ..cd = 30;
      arena.player = run.player
        ..x = area.length - 550
        ..alt = 0;
      state.run = arena;
      for (var i = 0; i < 14; i++) {
        world.update(state, 0.05);
      }
      expect(arena.player.alt, 155);
      expect(arena.player.grounded, isTrue);

      state.input.queue.add('jump');
      world.update(state, 0.05);
      expect(arena.player.alt, lessThan(155));
      expect(arena.player.grounded, isFalse);
    },
  );
}
