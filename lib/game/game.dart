// Composition root: owns the run state and wires world (simulation),
// renderer (canvas), ui (widgets: screens/HUD), input and audio together.
// Named actions here are what the UI and update call.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'audio.dart';
import 'data.dart';
import 'progress.dart';
import 'render.dart';
import 'sheets.dart';
import 'storage.dart';
import 'tweaks.dart';
import 'world.dart';

double cssClamp(double lo, double pref, double hi) =>
    math.max(lo, math.min(pref, hi));

/// Sizes of the touch-control band, shared by the controls widget and the
/// playfield math (the field is everything above the controls).
class ControlsMetrics {
  final double cqmin, cqw;
  ControlsMetrics(Size app)
    : cqmin = math.min(app.width, app.height) / 100,
      cqw = app.width / 100;
  double get padTop => 8;
  double get padBottom => cssClamp(8, 2 * cqmin, 14);
  double get padX => cssClamp(8, 3 * cqw, 16);
  double get joy => cssClamp(100, 30 * cqmin, 148);
  double get btn => cssClamp(44, 13.5 * cqmin, 62);
  double get attack => cssClamp(68, 22 * cqmin, 100);
  double get gap => cssClamp(6, 2 * cqmin, 12);
  double get actionsH => btn + gap + math.max(btn, attack);
  double get contentH => math.max(joy, actionsH);

  /// Height of the band inside the safe area (border-top included).
  double get height => 1 + padTop + contentH + padBottom;
}

/// Rolling frame-time stats for the FPS overlay and the frame tests.
class FrameStats {
  double avgDt = 1 / 60;
  double worstDt = 0;
  double _worstWindow = 0, _windowT = 0;
  double buildMs = 0, rasterMs = 0;
  int frames = 0;
  double get fps => avgDt > 0 ? 1 / avgDt : 0;

  void record(double dt) {
    frames++;
    avgDt += (dt - avgDt) * 0.08;
    _worstWindow = math.max(_worstWindow, dt);
    _windowT += dt;
    if (_windowT >= 1) {
      worstDt = _worstWindow;
      _worstWindow = 0;
      _windowT = 0;
    }
  }

  void recordTiming(double build, double raster) {
    buildMs += (build - buildMs) * 0.1;
    rasterMs += (raster - rasterMs) * 0.1;
  }
}

class GameController extends ChangeNotifier {
  final Sheets sheets;
  final Tweaks tweaks;
  final SaveStore store;
  final GameAudio audio = GameAudio();
  late final World world;
  late final GameRenderer renderer;
  late final GameState state;

  /// Ticks once per rendered frame (painters and the HUD listen to it).
  final ValueNotifier<int> frame = ValueNotifier(0);

  /// Widget HUD/controls tick: every other game frame (30 Hz) so the widget
  /// tree is rebuilt half as often as the canvas; [pokeHud] forces one now.
  final ValueNotifier<int> hud = ValueNotifier(0);
  void pokeHud() => hud.value++;
  final FrameStats stats = FrameStats();

  /// MMO-style zone entry banner ("Lapisan 2 · Terumbu Pelangi").
  String zoneTitle = '', zoneSub = '';
  double zoneAt = -10;

  /// Fade-to-black between areas walked into from the map edge.
  double travelFade = 0;

  // UI-only state that survives screen rebuilds.
  String nestTab = 'tubuh';
  String? rosterPreview;
  String? expansionPreview;
  int expansionPreviewEra = 1;
  int? selArea;

  // Layout, written by the view each build.
  Size appSize = const Size(400, 800);
  EdgeInsets safe = EdgeInsets.zero;

  GameController({
    required this.sheets,
    required this.tweaks,
    required this.store,
    Map<String, dynamic>? savedData,
  }) {
    state = GameState(sanitizeSave(savedData));
    world = World(
      sheets: sheets,
      audio: audio,
      haptic: haptic,
      tweaks: tweaks,
      onEvent: (ev) {
        if (ev == 'checkpoint' || ev == 'amber' || ev == 'echo') persist();
        if (ev == 'final') showScreen('screen:final');
      },
    );
    renderer = GameRenderer(sheets, world);

    // Always-needed art, loaded at boot.
    for (final k in ['PROPS', 'ICONS_SKILLS', 'ICONS_PARTS', 'FX_COMMON']) {
      sheets.load(k);
    }
    // Title-screen art: the three current forms and the area backdrop.
    for (final c in ['VIRA', 'KORA', 'LUMI']) {
      sheets.load('${c}_E${state.save.era}');
    }
    final a = areas[math.min(state.save.unlocked, areas.length - 1)];
    sheets.load(a.bg);
    sheets.load(a.ground);

    audio.setMuted(tweaks.flag('muted'));
    audio.setMusic('title');
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    unawaited(audio.dispose());
    frame.dispose();
    super.dispose();
  }

  // ------------------------------------------------------------ platform
  void haptic(Object pattern) {
    try {
      final total = pattern is int
          ? pattern
          : (pattern is List
                ? pattern.whereType<int>().fold<int>(0, (a, b) => a + b)
                : 0);
      if (total <= 15) {
        HapticFeedback.lightImpact();
      } else if (total <= 30) {
        HapticFeedback.mediumImpact();
      } else {
        HapticFeedback.heavyImpact();
      }
    } catch (_) {
      // haptics are optional
    }
  }

  void persist() {
    state.save.started = true;
    store.save(state.save.toJson());
  }

  // ------------------------------------------------------------ layout
  bool get controlsVisible => state.run != null;
  ControlsMetrics get controls => ControlsMetrics(appSize);

  /// Playfield rect (canvas px): everything above the controls band.
  FieldRect field() {
    // Controls float over the scenery, so only part of their height is kept
    // clear for the deepest lane; the rest of the screen shows the world.
    final top = controlsVisible
        ? appSize.height - safe.bottom - controls.height * 0.55
        : appSize.height;
    final h = math.max(120.0, top);
    final w = appSize.width;
    // Keep at least ~440 world units of width; extra height becomes sky.
    final k = math.min(h / 600, w / 440);
    final fh = 600 * k;
    return FieldRect(0, h - fh, w, fh);
  }

  // ------------------------------------------------------------ input
  final Set<PhysicalKeyboardKey> _keys = {};
  int? joyPointer;
  Offset joyKnob = Offset.zero;

  /// Action buttons held down (drawn pressed).
  final Set<String> pressed = {};

  static final _keyMap = <PhysicalKeyboardKey, String>{
    PhysicalKeyboardKey.keyJ: 'attack',
    PhysicalKeyboardKey.keyK: 'dash',
    PhysicalKeyboardKey.shiftLeft: 'dash',
    PhysicalKeyboardKey.shiftRight: 'dash',
    PhysicalKeyboardKey.digit1: 's0',
    PhysicalKeyboardKey.digit2: 's1',
    PhysicalKeyboardKey.digit3: 's2',
    PhysicalKeyboardKey.digit4: 'organ',
    PhysicalKeyboardKey.keyU: 'ult',
    PhysicalKeyboardKey.keyQ: 'comp',
    PhysicalKeyboardKey.space: 'jump',
  };

  bool _onKey(KeyEvent e) {
    final code = e.physicalKey;
    final input = state.input;
    if (e is KeyUpEvent) {
      _keys.remove(code);
      if (code == PhysicalKeyboardKey.keyJ) input.attackHeld = false;
      return false;
    }
    if (e is KeyRepeatEvent && code != PhysicalKeyboardKey.keyJ) {
      _keys.add(code);
      return false;
    }
    audio.unlock();
    _keys.add(code);
    var handled = false;
    final act = _keyMap[code];
    if (act != null && state.screen == null) {
      input.queue.add(act);
      if (code == PhysicalKeyboardKey.keyJ) input.attackHeld = true;
      handled = true;
    }
    if (code == PhysicalKeyboardKey.escape ||
        code == PhysicalKeyboardKey.keyP) {
      input.pauseReq = true;
    }
    return handled;
  }

  /// Joystick drag in px from its center; [max] = travel radius.
  void moveJoy(Offset d, double max) {
    var dx = d.dx, dy = d.dy;
    final len = math.sqrt(dx * dx + dy * dy);
    if (len > max) {
      dx *= max / len;
      dy *= max / len;
    }
    joyKnob = Offset(dx, dy);
    final nx = dx / max;
    final ny = dy / max;
    state.input.joyX = nx.abs() < 0.18 ? 0 : nx;
    state.input.joyY = ny.abs() < 0.22 ? 0 : ny;
  }

  void endJoy() {
    joyPointer = null;
    state.input.joyX = 0;
    state.input.joyY = 0;
    joyKnob = Offset.zero;
  }

  void clearInput() {
    _keys.clear();
    pressed.clear();
    final input = state.input;
    input.joyX = 0;
    input.joyY = 0;
    input.attackHeld = false;
    input.queue.clear();
    joyPointer = null;
    joyKnob = Offset.zero;
  }

  // Combined axes, read by update each frame.
  void _poll() {
    bool k(PhysicalKeyboardKey a, PhysicalKeyboardKey b) =>
        _keys.contains(a) || _keys.contains(b);
    final kx =
        (k(PhysicalKeyboardKey.arrowRight, PhysicalKeyboardKey.keyD) ? 1 : 0) -
        (k(PhysicalKeyboardKey.arrowLeft, PhysicalKeyboardKey.keyA) ? 1 : 0);
    final ky =
        (k(PhysicalKeyboardKey.arrowDown, PhysicalKeyboardKey.keyS) ? 1 : 0) -
        (k(PhysicalKeyboardKey.arrowUp, PhysicalKeyboardKey.keyW) ? 1 : 0);
    final input = state.input;
    input.mx = (input.joyX + kx).clamp(-1.0, 1.0);
    input.my = (input.joyY + ky).clamp(-1.0, 1.0);
    final rise =
        pressed.contains('rise') ||
        k(PhysicalKeyboardKey.keyZ, PhysicalKeyboardKey.space);
    final dive =
        pressed.contains('dive') ||
        k(PhysicalKeyboardKey.keyX, PhysicalKeyboardKey.keyC);
    input.altitude = (rise ? 1.0 : 0.0) - (dive ? 1.0 : 0.0);
  }

  void queueAction(String action) {
    audio.unlock();
    state.input.queue.add(action);
  }

  // ------------------------------------------------------------ actions
  void showScreen(String? id) {
    state.screen = id;
    clearInput();
    notifyListeners();
  }

  /// Re-render the open screen after a change made from it.
  void refresh() => notifyListeners();

  bool startArea(int idx, {bool force = false, bool fromFarEdge = false}) {
    final i = math.max(0, math.min(areas.length - 1, idx));
    final blockers = areaBlockers(state.save, i);
    selArea = i;
    if (blockers.isNotEmpty && !force) {
      nestTab = blockers.any((reason) => reason.startsWith('Pasang '))
          ? 'tubuh'
          : 'peta';
      state.nestMsg = '${areas[i].name}: ${blockers.join(' · ')}';
      audio.play('blocked');
      showScreen('screen:nest');
      return false;
    }
    state.nestMsg = '';
    final run = world.buildRun(state, i, 'story');
    _announceZone(i);
    if (fromFarEdge) {
      run.player.x = run.length - 145;
      run.camX = world.clampCam(run, run.player.x);
    }
    state.result = null;
    audio.setMusic(areas[i].mode == 'swim' ? 'sea' : 'land');
    persist();
    showScreen(null);
    return true;
  }

  void startRush() {
    world.buildRun(
      state,
      math.min(state.save.unlocked, areas.length - 2),
      'rush',
    );
    state.result = null;
    audio.setMusic('boss');
    showScreen(null);
  }

  void startWave() {
    world.buildRun(
      state,
      math.min(state.save.unlocked, areas.length - 2),
      'wave',
    );
    state.result = null;
    audio.setMusic('boss');
    showScreen(null);
  }

  void _announceZone(int i) {
    final a = areas[i];
    zoneTitle = a.name;
    zoneSub = a.layer <= 5
        ? 'Lapisan ${a.layer} · ${layers[a.layer - 1].name}'
        : 'Wilayah Tersembunyi';
    zoneAt = state.clock;
    travelFade = 1;
  }

  /// Open-world edges: walking off a cleared area's end (or back off its
  /// start) streams straight into the neighbouring area.
  void _edgeTravel(Run run) {
    if (run.mode != 'story' ||
        run.over != null ||
        run.evolve != null ||
        state.screen != null) {
      return;
    }
    if (run.boss != null && !run.boss!.dead) return;
    final p = run.player;
    final save = state.save;
    if (p.x >= run.length - 64 &&
        save.beaten[run.areaId] == true &&
        run.areaIdx + 1 < areas.length) {
      final next = run.areaIdx + 1;
      final blockers = areaBlockers(save, next);
      if (blockers.isEmpty) {
        startArea(next);
      } else if (run.toast == null) {
        world.toast(
          run,
          '${areas[next].name} terhalang: ${blockers.join(' · ')}',
          3,
        );
      }
    } else if (p.x <= 62 &&
        run.areaIdx > 0 &&
        p.facing < 0 &&
        state.input.mx < -0.3) {
      startArea(run.areaIdx - 1, fromFarEdge: true);
    }
  }

  // ------------------------------------------------------------ cheats
  void cheatDna([int n = 500]) {
    for (final c in dnaColors) {
      state.save.dna[c] = (state.save.dna[c] ?? 0) + n;
    }
    persist();
    refresh();
  }

  void cheatUnlockAll() {
    final save = state.save;
    save.unlocked = areas.length - 1;
    for (final p in parts.keys) {
      save.owned[p] = true;
    }
    for (final b in bosses.keys) {
      save.bosses[b] = true;
    }
    for (final a in areas) {
      save.beaten[a.id] = true;
    }
    save.era = 5;
    refreshPlayerStats();
    persist();
    refresh();
  }

  void cheatSetEra(int era) {
    state.save.era = era.clamp(1, 5);
    refreshPlayerStats();
    persist();
    refresh();
  }

  void cheatKillAll() {
    final run = state.run;
    if (run == null) return;
    for (final e in run.enemies.where((e) => !e.dead).toList()) {
      world.killEnemy(state, e, Src(skill: true));
    }
    final b = run.boss;
    if (b != null && !b.dead && b.intro <= 0 && !run.finalChoice) {
      b.hp = 1;
      world.damageBoss(state, 10);
    }
  }

  void cheatLevelUp([int n = 5]) {
    if (state.run == null) return;
    for (var i = 0; i < n; i++) {
      world.gainBiomass(state, levelNeed(state.save.level));
    }
  }

  /// Plays the evolution cinematic to the next era without finishing the run.
  void cheatEvolve() {
    final run = state.run;
    if (run == null || run.over != null) return;
    final from = state.save.era;
    final to = from >= 5 ? 1 : from + 1;
    run.evolve = Evolve(from, to);
    run.evolveApplied = false;
    run.evolvePreview = true;
    audio.play('evolve');
    showScreen(null);
  }

  void startGame() {
    if (!state.save.started) {
      startArea(0);
    } else {
      showScreen('screen:nest');
    }
  }

  void retry() {
    final run = state.run;
    if (run == null) {
      startArea(0);
    } else if (run.mode == 'wave') {
      startWave();
    } else if (run.mode == 'rush') {
      startRush();
    } else {
      startArea(run.areaIdx);
    }
  }

  void openNest([bool leaveRun = false]) {
    if (leaveRun && state.run != null) state.run = null;
    persist();
    showScreen('screen:nest');
  }

  void resume() {
    final run = state.run;
    if (run != null && run.over == null) {
      refreshPlayerStats();
      showScreen(null);
    } else {
      showScreen('screen:nest');
    }
  }

  void pause() {
    if (state.run != null && state.screen == null) showScreen('screen:pause');
  }

  void selectChar(String cid) {
    final save = state.save;
    if (!chars.containsKey(cid)) return;
    if (save.companion == cid) save.companion = save.char;
    save.char = cid;
    if (save.companion == cid) {
      save.companion = chars.keys.firstWhere((c) => c != cid);
    }
    refreshPlayerStats();
    persist();
  }

  void setCompanion(String cid) {
    if (cid != state.save.char && chars.containsKey(cid)) {
      state.save.companion = cid;
    }
    persist();
  }

  void partAction(String pid) {
    final save = state.save;
    final part = parts[pid];
    if (part == null) return;
    if (save.equip[part.slot] == pid) {
      save.equip.remove(part.slot);
      audio.play('tap');
    } else if (save.owned[pid] == true) {
      save.equip[part.slot] = pid;
      audio.play('pickup');
    } else if (part.cost != null &&
        part.era <= save.era &&
        canAfford(save, part.cost)) {
      for (final c in part.cost!.entries) {
        save.dna[c.key] = (save.dna[c.key] ?? 0) - c.value;
      }
      save.owned[pid] = true;
      save.equip[part.slot] = pid;
      audio.play('evolve');
      haptic(30);
    } else {
      audio.play('blocked');
      return;
    }
    refreshPlayerStats();
    persist();
  }

  void refreshPlayerStats() {
    final run = state.run;
    if (run == null) return;
    final st = computeStats(state.save);
    final p = run.player;
    final ratio = p.hp / p.maxHp;
    p.stats = st;
    p.maxHp = st.maxHp.toDouble();
    p.hp = math.max(1, jsRound(ratio * st.maxHp));
    run.dark = areas[run.areaIdx].dark && !hasLight(state.save);
    world.preload(state);
  }

  void chooseFinal(String id) {
    final run = state.run;
    final boss = run?.boss;
    if (run == null ||
        boss == null ||
        boss.dead ||
        !run.finalChoice ||
        !finalForms.any((form) => form.id == id)) {
      return;
    }
    if (!state.save.endings.contains(id)) state.save.endings.add(id);
    state.result = GameResult(kind: 'ending', finalId: id);
    run.finalChoice = false;
    final fx = finalForms.firstWhere((form) => form.id == id).fx;
    world.addFx(run, 'FX_COMMON', fx, boss.x - 40, 1, 60, scale: 2.2);
    audio.play('ult');
    world.killBoss(state);
    showScreen(null);
  }

  // Result handling once a run ends.
  void _finishRun() {
    final run = state.run!;
    final save = state.save;
    final area = areas[run.areaIdx];
    GameResult base(
      String kind, {
      int near = 0,
      int waves = 0,
      int n = 0,
      bool best = false,
      bool all = false,
      bool evolved = false,
      bool firstClear = false,
      String? part,
      String? newChar,
      String? finalId,
      int? unlock,
    }) => GameResult(
      kind: kind,
      kills: run.stats.kills,
      eaten: run.stats.eaten,
      dna: Map.of(run.stats.dna),
      area: run.areaIdx,
      near: near,
      waves: waves,
      n: n,
      best: best,
      all: all,
      evolved: evolved,
      firstClear: firstClear,
      part: part,
      newChar: newChar,
      finalId: finalId,
      unlock: unlock,
    );
    if (run.mode == 'wave') {
      final waves = math.max(0, run.wave!.n - 1);
      final best = waves > save.bestWave;
      save.bestWave = math.max(save.bestWave, waves);
      state.result = base('wave', waves: waves, best: best);
      persist();
      // Leaderboard submit lived in the Playabl SDK; nothing to send here.
      showScreen('screen:result');
      return;
    }
    if (run.mode == 'rush') {
      final n = run.rush!.n;
      final best = n > save.rushBest;
      save.rushBest = math.max(save.rushBest, n);
      state.result = base(
        'rush',
        n: n,
        best: best,
        all: n >= run.rush!.queue.length,
      );
      persist();
      showScreen('screen:result');
      return;
    }
    if (run.over == 'lose') {
      final b = run.boss;
      state.result = base(
        'lose',
        near: b != null && !b.dead
            ? math.max(1, jsRound((b.hp / b.maxHp) * 100).toInt())
            : 0,
      );
      persist();
      showScreen('screen:result');
      return;
    }
    // Win: rewards + evolution.
    final rw = area.bossReward;
    final firstClear = save.beaten[area.id] != true;
    save.beaten[area.id] = true;
    String? part;
    if (rw.part != null && save.owned[rw.part] != true) {
      save.owned[rw.part!] = true;
      part = rw.part;
      final slot = parts[part]!.slot;
      save.equip[slot] = part!;
    }
    int? unlock;
    if (run.areaIdx + 1 < areas.length && save.unlocked < run.areaIdx + 1) {
      save.unlocked = run.areaIdx + 1;
      unlock = save.unlocked;
    }
    save.checkpoint[area.id] = 0;
    persist();
    audio.play('win');
    if (state.result?.kind == 'ending' || area.boss == 'omega') {
      state.result = base('ending', finalId: state.result?.finalId ?? 'rahang');
      showScreen('screen:ending');
      return;
    }
    final newChar = rosterExtra.where((c) => c.by == area.boss).firstOrNull;
    state.result = base(
      'win',
      evolved: run.evolvedTo != null,
      part: part,
      unlock: unlock,
      firstClear: firstClear,
      newChar: firstClear && newChar != null ? newChar.name : null,
    );
    showScreen('screen:result');
  }

  // ------------------------------------------------------------ loop
  void update(double dt) {
    final s = state;
    stats.record(dt);
    dt *= s.cheats.timeScale;
    s.clock += dt;
    if (travelFade > 0) travelFade = math.max(0, travelFade - dt * 1.8);
    _poll();
    if (s.input.pauseReq) {
      s.input.pauseReq = false;
      if (s.screen == null) {
        pause();
      } else if (s.screen == 'screen:pause') {
        resume();
      }
    }
    final run = s.run;
    if (run == null || s.screen != null) {
      s.input.queue.clear();
      _tickFrame();
      return;
    }
    run.viewW = viewOf(field(), run).viewW;
    world.update(s, dt);
    // Boss defeated → evolution sequence before the results.
    if (run.over == 'win' && !run.handled) {
      final rw = areas[run.areaIdx].bossReward;
      if (run.mode == 'story' &&
          rw.era != null &&
          rw.era! > s.save.era &&
          run.evolve == null) {
        run.evolve = Evolve(s.save.era, rw.era!);
        audio.play('evolve');
        haptic(const [30, 50, 30, 50, 60]);
      } else if (run.evolve == null || run.evolve!.t > evolveEndAt) {
        run.handled = true;
        _finishRun();
      }
    }
    final ev = run.evolve;
    if (ev != null && !run.evolveApplied && ev.t > evolveApplyAt) {
      run.evolveApplied = true;
      s.save.era = ev.to;
      if (!run.evolvePreview) run.evolvedTo = ev.to;
      refreshPlayerStats();
      run.player.hp = run.player.maxHp;
      world.shake(run, 14);
      haptic(60);
    }
    // A cheat preview just ends; the run carries on in the new form.
    if (ev != null && run.evolvePreview && ev.t > evolveEndAt) {
      run.evolve = null;
      run.evolvePreview = false;
      persist();
    }
    _edgeTravel(run);
    if (run.over == 'lose' && !run.handled) {
      run.loseT += dt;
      if (run.loseT > 1.1) {
        run.handled = true;
        _finishRun();
      }
    }
    _tickFrame();
  }

  void _tickFrame() {
    frame.value++;
    if (frame.value.isEven || state.run == null || state.screen != null) {
      hud.value++;
    }
  }
}
