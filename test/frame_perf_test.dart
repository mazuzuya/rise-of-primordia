// Frame + feature tests: cheats, hearts, the evolution cinematic, open-world
// edge travel, a per-area frame budget (simulation + canvas recording) and
// HUD layout on several screen sizes.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:selkedarat/game/audio.dart';
import 'package:selkedarat/game/data.dart';
import 'package:selkedarat/game/game.dart';
import 'package:selkedarat/game/progress.dart';
import 'package:selkedarat/game/sheets.dart';
import 'package:selkedarat/game/storage.dart';
import 'package:selkedarat/game/tweaks.dart';
import 'package:selkedarat/game/world.dart';
import 'package:selkedarat/main.dart';

Future<GameController> makeController([Save? save]) async {
  final sheets = await Sheets.loadFromAssets();
  final tweaks = await Tweaks.loadFromAssets();
  return GameController(
    sheets: sheets,
    tweaks: tweaks,
    store: SaveStore(),
    savedData: save?.toJson(),
  );
}

/// Steps the controller like the ticker does (fixed 60 Hz).
void step(GameController g, [int frames = 1]) {
  for (var i = 0; i < frames; i++) {
    g.update(1 / 60);
  }
}

void main() {
  // No audio plugin under flutter test; the sound hooks stay silent.
  GameAudio.enabled = false;
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('cheats', () {
    test(
      'god mode blocks damage, one-hit kills, no-cooldown refills',
      () async {
        final g = await makeController();
        g.startArea(0, force: true);
        final run = g.state.run!;
        final p = run.player;
        g.state.cheats.god = true;
        final hp = p.hp;
        g.world.hurtPlayer(g.state, 50, p.x + 10);
        expect(p.hp, hp);

        g.state.cheats.oneHit = true;
        final e = g.world.spawnEnemy(run, 'sel_pemangsa', p.x + 40, 1);
        g.world.damageEnemy(g.state, e, 1, Src(melee: true));
        expect(e.dead, isTrue);

        g.state.cheats.noCooldown = true;
        p.skillCd[0] = 5;
        p.ult = 0;
        step(g);
        expect(p.skillCd[0], 0);
        expect(p.ult, 1);
      },
    );

    test('cheat actions add DNA, unlock the map and set the era', () async {
      final g = await makeController();
      g.cheatDna(100);
      expect(g.state.save.dna['red'], 100);
      g.cheatUnlockAll();
      expect(g.state.save.unlocked, areas.length - 1);
      expect(areaBlockers(g.state.save, areas.length - 2), isEmpty);
      g.cheatSetEra(2);
      expect(g.state.save.era, 2);
    });

    test('time scale slows the simulation clock', () async {
      final g = await makeController();
      g.startArea(0, force: true);
      g.state.cheats.timeScale = 0.5;
      final t0 = g.state.run!.t;
      step(g, 60);
      expect(g.state.run!.t - t0, closeTo(0.5, 0.02));
    });
  });

  test('a heart pickup heals a quarter of max HP', () async {
    final g = await makeController();
    g.startArea(0, force: true);
    final run = g.state.run!;
    final p = run.player;
    p.hp = p.maxHp * 0.3;
    run.pickups.add(Pickup(run.uid++, 'heart', p.x, p.laneF, p.alt));
    step(g);
    expect(p.hp, greaterThan(p.maxHp * 0.5));
    expect(run.pickups.last.taken, isTrue);
  });

  test(
    'evolution cinematic swaps the form mid-way and hands control back',
    () async {
      final g = await makeController();
      g.startArea(0, force: true);
      expect(g.state.save.era, 1);
      g.cheatEvolve();
      final run = g.state.run!;
      expect(run.evolve, isNotNull);
      step(g, (evolveApplyAt * 60).floor() - 2);
      expect(
        g.state.save.era,
        1,
        reason: 'still the old form before the flash',
      );
      step(g, 6);
      expect(g.state.save.era, 2, reason: 'new form applied under the flash');
      step(g, ((evolveEndAt - evolveApplyAt) * 60).ceil() + 2);
      expect(run.evolve, isNull);
      expect(run.over, isNull);
      expect(g.state.screen, isNull);
    },
  );

  test(
    'a real boss evolution waits for the cinematic before the results',
    () async {
      final g = await makeController();
      g.startArea(0, force: true);
      final run = g.state.run!;
      run.over = 'win';
      step(g);
      expect(run.evolve, isNotNull);
      step(g, (evolveEndAt * 60).floor() - 10);
      expect(g.state.screen, isNull);
      step(g, 20);
      expect(g.state.screen, 'screen:result');
      expect(g.state.result!.evolved, isTrue);
    },
  );

  group('open world', () {
    test('walking off a cleared area streams into the next one', () async {
      final save = newSave()..beaten['sup'] = true;
      save.bosses['glob'] = true;
      save.unlocked = 1;
      save.owned['membran_elastis'] = true;
      save.equip['badan'] = 'membran_elastis';
      final g = await makeController(save);
      g.startArea(0, force: true);
      final run = g.state.run!;
      run.player.x = run.length - 61;
      g.state.input.joyX = 1;
      step(g, 10);
      expect(g.state.run!.areaIdx, 1);
      expect(g.zoneTitle, areas[1].name);
      expect(g.travelFade, greaterThan(0));
    });

    test('walking back off the start returns to the previous area', () async {
      final save = newSave()..unlocked = 1;
      save.beaten['sup'] = true;
      save.owned['membran_elastis'] = true;
      save.equip['badan'] = 'membran_elastis';
      final g = await makeController(save);
      g.startArea(1, force: true);
      g.state.run!.player.x = 70;
      g.state.input.joyX = -1;
      step(g, 20);
      expect(g.state.run!.areaIdx, 0);
      expect(g.state.run!.player.x, greaterThan(areas[0].length - 400));
    });
  });

  // Simulates and records every area under heavy combat. Recording is the
  test(
    'Babak 2 bosses load, play showcase intro, fight and die',
    () async {
      final g = await makeController();
      g.cheatUnlockAll();
      g.state.cheats.god = true;
      const size = Size(412, 915);
      g.appSize = size;
      for (final id in ['lembah', 'salju', 'inti', 'akhir']) {
        final i = areaIndex[id]!;
        g.startArea(i, force: true);
        final def = bosses[areas[i].boss]!;
        await g.sheets.load(def.sheet);
        g.world.spawnBoss(g.state);
        final b = g.state.run!.boss!;
        expect(b.intro, greaterThan(0));
        expect(g.world.bossAnimName(b, 'showcase'), '${def.key}_showcase');
        expect(g.world.bossAnimName(b, 'roar'), '${def.key}_roar');
        expect(g.world.bossAnimName(b, 'attack_a'), '${def.key}_attack');
        for (var f = 0; f < 400; f++) {
          g.update(1 / 60);
          final rec = ui.PictureRecorder();
          g.renderer.render(Canvas(rec), size, g.state, g.field());
          rec.endRecording().dispose();
        }
        expect(b.intro, lessThanOrEqualTo(0), reason: id);
        g.state.cheats.oneHit = true;
        for (var f = 0; f < 600 && !b.dead; f++) {
          g.state.run!.player.x = b.x - 60;
          if (f % 4 == 0) g.queueAction('attack');
          g.update(1 / 60);
        }
        g.state.cheats.oneHit = false;
        expect(b.dead, isTrue, reason: '$id boss should die');
        // ignore: avoid_print
        print('$id: ${def.name} ok');
      }
    },
    timeout: const Timeout(Duration(minutes: 3)),
  );

  test('big sheets are repacked into tight atlases', () async {
    final g = await makeController();
    final e = await g.sheets.load('VIRA_E3');
    expect(e.status, 'ready');
    expect(e.packed, isNotNull);
    expect(
      e.src!.width * e.src!.height,
      lessThan(e.w * e.h * 0.62 * 0.62 * 0.8),
    );
    // Every frame maps inside the atlas.
    for (final a in g.sheets.data['VIRA_E3']!.anims.values) {
      for (final f in a.f) {
        if (f == null) continue;
        final r = e.srcRect(f);
        expect(r.left >= 0 && r.top >= 0, isTrue);
        expect(
          r.right <= e.src!.width + 0.01 && r.bottom <= e.src!.height + 0.01,
          isTrue,
        );
      }
    }
  });

  // UI-thread cost of a frame (rasterising happens on the GPU thread).
  test(
    'frame budget: every area stays under 16.6 ms per frame',
    () async {
      final g = await makeController();
      g.cheatUnlockAll();
      g.state.cheats
        ..god = true
        ..noCooldown = true;
      const size = Size(412, 915);
      g.appSize = size;
      final worst = <String, double>{};
      final avgs = <double>[];
      for (var i = 0; i < areas.length; i++) {
        g.startArea(i, force: true);
        // Decode this area's art so the renderer draws real sprites.
        final run = g.state.run!;
        await Future.wait([
          for (final k in {
            ...areas[i].sheets,
            areas[i].bg,
            areas[i].ground,
            'PROPS',
            'FX_COMMON',
            'FX_SKILLS',
            g.world.charSheet(g.state.save.char, g.state.save.era),
          })
            g.sheets.load(k),
        ]);
        // Crowd the field.
        for (var n = 0; n < 14; n++) {
          g.world.spawnEnemy(
            run,
            areas[i].enemies[n % areas[i].enemies.length],
            run.player.x + 120 + n * 35,
            n % 3,
          );
        }
        final times = <double>[];
        final sw = Stopwatch();
        for (var f = 0; f < 240; f++) {
          g.state.input.joyX = f % 120 < 90 ? 1 : -0.5;
          g.state.input.joyY = math.sin(f / 20);
          if (f % 6 == 0) g.queueAction('attack');
          if (f % 40 == 0) g.queueAction('s${(f ~/ 40) % 3}');
          if (f == 120) g.queueAction('ult');
          sw
            ..reset()
            ..start();
          g.update(1 / 60);
          final rec = ui.PictureRecorder();
          g.renderer.render(Canvas(rec), size, g.state, g.field());
          rec.endRecording().dispose();
          sw.stop();
          if (f >= 10) times.add(sw.elapsedMicroseconds / 1000); // skip warm-up
          if (g.state.screen != null) break; // area cleared / evolved
        }
        times.sort();
        final avg = times.reduce((a, b) => a + b) / times.length;
        final p95 =
            times[(times.length * 0.95).floor().clamp(0, times.length - 1)];
        avgs.add(avg);
        worst[areas[i].id] = p95;
        // ignore: avoid_print
        print(
          '${areas[i].id.padRight(10)} avg ${avg.toStringAsFixed(2)} ms  p95 ${p95.toStringAsFixed(2)} ms  (${times.length} frames)',
        );
        expect(avg, lessThan(16.6), reason: '${areas[i].id} average frame');
      }
      final total = avgs.reduce((a, b) => a + b) / avgs.length;
      // ignore: avoid_print
      print(
        'ALL AREAS avg ${total.toStringAsFixed(2)} ms; worst p95 ${worst.values.reduce(math.max).toStringAsFixed(2)} ms',
      );
    },
    timeout: const Timeout(Duration(minutes: 4)),
  );

  group('HUD layout', () {
    for (final size in const [
      Size(360, 740),
      Size(412, 915),
      Size(915, 412),
      Size(1280, 800),
    ]) {
      testWidgets(
        'no overflow at ${size.width.toInt()}x${size.height.toInt()}',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          late GameController g;
          await tester.runAsync(() async {
            g = await makeController();
            g.cheatUnlockAll();
          });
          g.state.cheats.showFps = true;
          await tester.pumpWidget(DariSelApp(controller: g));
          // Title, cheat panel, nest (each tab), run HUD, pause, boss frame.
          await tester.pump(const Duration(milliseconds: 16));
          g.showScreen('screen:cheat');
          await tester.pump(const Duration(milliseconds: 16));
          for (final tab in ['peta', 'tubuh', 'tim', 'kodeks']) {
            g.nestTab = tab;
            g.showScreen('screen:nest');
            await tester.pump(const Duration(milliseconds: 16));
          }
          g.startArea(3, force: true);
          for (var i = 0; i < 30; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          g.world.spawnBoss(g.state);
          for (var i = 0; i < 10; i++) {
            await tester.pump(const Duration(milliseconds: 16));
          }
          g.pause();
          await tester.pump(const Duration(milliseconds: 16));
          g.resume();
          g.cheatEvolve();
          for (var i = 0; i < 20; i++) {
            await tester.pump(const Duration(milliseconds: 100));
          }
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox());
        },
      );
    }
  });
}
