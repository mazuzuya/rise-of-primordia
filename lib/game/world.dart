// The simulation of one area run: player physics, enemies, bosses, skills,
// pickups and gates. Pure state mutation driven by dt; the renderer only
// reads what is built here. World units: the playfield is 600 units tall.
import 'dart:math' as math;
import 'dart:ui' show Color;

import 'audio.dart';
import 'data.dart';
import 'progress.dart';
import 'sheets.dart';
import 'tweaks.dart';

class LaneDef {
  final double y, s;
  const LaneDef(this.y, this.s);
}

const lanes = [LaneDef(324, 0.72), LaneDef(418, 0.86), LaneDef(513, 1.0)];
const minDepth = -0.48;
const maxDepth = 2.48;
const viewH = 600.0;

int depthBand(double depth) => depth.round().clamp(0, 2);

final _rand = math.Random();
double rnd() => _rand.nextDouble();

double sign(double v) => v > 0 ? 1 : (v < 0 ? -1 : 0);

/// JS Math.round (half up).
double jsRound(double v) => (v + 0.5).floorToDouble();

// ------------------------------------------------------------ seeded rng
// mulberry32, bit-exact with the JS build so every area lays out the same.
const _m32 = 0xFFFFFFFF;
int _imul(int a, int b) {
  a &= _m32;
  b &= _m32;
  final ah = (a >> 16) & 0xffff, al = a & 0xffff;
  final bh = (b >> 16) & 0xffff, bl = b & 0xffff;
  return ((al * bl) + ((((ah * bl + al * bh) & 0xffff) << 16) & _m32)) & _m32;
}

double Function() seededRng(int seed) {
  var a = seed & _m32;
  return () {
    a = (a + 0x6d2b79f5) & _m32;
    var t = a;
    t = _imul(t ^ (t >> 15), t | 1);
    t = (t ^ ((t + _imul(t ^ (t >> 7), t | 61)) & _m32)) & _m32;
    return ((t ^ (t >> 14)) & _m32) / 4294967296;
  };
}

// ------------------------------------------------------------ state
abstract class Actor {
  double get x;
  int get lane;
  double get laneF;
  double get alt;
  double get facing;
}

class Act {
  final String name;
  double t = 0;
  final double dur;
  final Set<String> done = {};
  bool queued = false;
  final String? skill;
  Act(this.name, this.dur, {this.skill});
}

class Player implements Actor {
  @override
  double x;
  @override
  int get lane => depthBand(laneF);
  @override
  double laneF = 1;
  @override
  double alt;
  double vy = 0;
  @override
  double facing = 1;
  double hp;
  double maxHp;
  Stats stats;
  Act? act;
  double animT = 0;
  String anim = 'idle';
  double iframes = 0, dash = 0, dashCd = 0, dashV = 0;
  List<double> skillCd = [0, 0, 0];
  double organCd = 0;
  double ult = 0, compCd = 0, shield = 0, thorns = 0, heal = 0, still = 0;
  int hits = 0;
  bool grounded = true;
  double kx = 0;
  double jumpReq = 0;
  double airT = 0;
  bool pendingEat = false;
  Player({
    required this.x,
    required this.alt,
    required this.hp,
    required this.maxHp,
    required this.stats,
  });
}

class Enemy {
  final int id;
  final String type;
  double x;
  int lane;
  double laneF;
  double alt;
  double baseAlt = 0;
  double hp, maxHp, dmg;
  String state = 'move';
  double t, atkT = 0, atkCd;
  double facing = -1;
  double flash = 0, stun = 0, bleed = 0;
  double poison = 0, poisonT = 0, burn = 0;
  double kx = 0;
  bool dead = false;
  final bool alpha;
  bool struck = false;
  Enemy({
    required this.id,
    required this.type,
    required this.x,
    required this.lane,
    required this.alt,
    required this.hp,
    required this.dmg,
    required this.t,
    required this.atkCd,
    required this.alpha,
  }) : laneF = lane.toDouble(),
       maxHp = hp;
}

class Telegraph {
  final List<int> lanes;
  final String kind; // a | b
  double t = 0;
  final double dur, reach;
  Telegraph(this.lanes, this.kind, this.dur, this.reach);
}

class Boss {
  final int id;
  final String type;
  double x;
  double hp, maxHp;
  int phase = 1;
  String state = 'intro';
  double intro = 1.6, t = 0, cd = 2.2;
  String anim = 'idle';
  double animT = 0, flash = 0, stun = 0;
  Telegraph? tele;
  bool dead = false;
  double deadT = 0;
  double summonCd = 8;
  bool struck = false;
  double phaseTime = 0;
  int attacks = 0;
  Boss({
    required this.id,
    required this.type,
    required this.x,
    required this.hp,
  }) : maxHp = hp;
}

class Projectile {
  final int id;
  final String kind; // shell | spit
  bool friendly;
  double x;
  final double lane, alt;
  double vx, life;
  Set<String> hitIds = {};
  double t = 0;
  double mult;
  final double dmg;
  Projectile({
    required this.id,
    required this.kind,
    required this.friendly,
    required this.x,
    required this.lane,
    required this.alt,
    required this.vx,
    required this.life,
    this.mult = 1,
    this.dmg = 0,
  });
}

class FxItem {
  final int id;
  final String sheet, anim;
  double x, lane, alt;
  final double scale;
  final bool flip;
  double t = 0;
  final String? follow;
  final double dur;
  FxItem(
    this.id,
    this.sheet,
    this.anim,
    this.x,
    this.lane,
    this.alt,
    this.scale,
    this.flip,
    this.follow,
    this.dur,
  );
}

class FloatText {
  final int id;
  final String text;
  final double x, lane, alt;
  double t = 0;
  final Color color;
  final bool big;
  FloatText(
    this.id,
    this.text,
    this.x,
    this.lane,
    this.alt,
    this.color,
    this.big,
  );
}

class Orb {
  final int id;
  final String color;
  double x;
  int lane;
  double alt, vx, vy;
  double t = 0;
  bool done = false;
  Orb(this.id, this.color, this.x, this.lane, this.alt, this.vx, this.vy);
}

class Pickup {
  final int id;
  final String kind; // food_plant | egg | amber | telur_purba | heart
  final String? key;
  final double x;
  final double depth, alt;
  bool taken = false;
  Pickup(this.id, this.kind, this.x, this.depth, this.alt, {this.key});
}

class Gate {
  final int id;
  final double x;
  final String tag;
  final List<int> lanes;
  bool open = false;
  final bool main;
  final double zone;
  double? warned;
  Gate(
    this.id,
    this.x,
    this.tag,
    this.lanes, {
    required this.main,
    this.zone = 0,
  });
}

class SpawnPoint {
  final double x;
  final int lane;
  final String type;
  bool done;
  SpawnPoint(this.x, this.lane, this.type, this.done);
}

class Companion implements Actor {
  final String char;
  @override
  double x;
  @override
  int lane;
  @override
  double laneF;
  @override
  double alt;
  @override
  double facing;
  double t = 0;
  bool fired = false;
  final double dur;
  Companion(
    this.char,
    this.x,
    this.lane,
    this.laneF,
    this.alt,
    this.facing,
    this.dur,
  );
}

class Lure {
  final double x;
  final int lane;
  double t = 0;
  final double life;
  Lure(this.x, this.lane, this.life);
}

class Toast {
  final String text;
  double t;
  Toast(this.text, this.t);
}

class Evolve {
  double t = 0;
  final int from, to;
  Evolve(this.from, this.to);
}

class Wave {
  int n = 0;
  double t;
  bool active = false;
  Wave(this.t);
}

class Rush {
  final List<String> queue;
  int n = 0;
  double t = 0;
  double next;
  Rush(this.queue, this.next);
}

class PendingHit {
  double t;
  final double mult, reach;
  PendingHit(this.t, this.mult, this.reach);
}

class RunStats {
  int kills = 0, eaten = 0;
  final Map<String, int> dna = {'red': 0, 'green': 0, 'blue': 0, 'gold': 0};
}

class Run {
  final String mode; // story | rush | wave
  final int areaIdx;
  final String areaId;
  final String physics; // swim | land | fly
  final double length;
  double t = 0, camX = 0, viewW = 420, shake = 0, hitStop = 0;
  int uid = 1;
  List<Enemy> enemies = [];
  Boss? boss;
  bool bossSpawned = false;
  List<Projectile> projectiles = [];
  List<FxItem> fx = [];
  List<Orb> orbs = [];
  List<FloatText> texts = [];
  List<Pickup> pickups = [];
  List<Gate> gates = [];
  List<SpawnPoint> spawns = [];
  Companion? companion;
  Lure? lure;
  Toast? toast;
  bool nearNest = false;
  bool fossilRead = false;
  double? zetraSpokeAt;
  bool get hasZetra => mode == 'story' && areaId == 'terumbu';
  double get zetraX => nestX - 195;
  double get zetraDepth => 0.85;
  double get fossilX => length * 0.205;
  double get fossilDepth => 1.65;
  double get ventX => length * 0.64;
  double get ventDepth => 1.1;
  double get ventCycle => t % 4.0;
  bool ventHit = false;

  bool get hasTide => mode == 'story' && areaId == 'pantai';
  double get tidePhase => (t % 12) / 3;
  bool get highTide => tidePhase >= 2 && tidePhase < 3;
  bool fighting(String type, {int fromPhase = 1}) =>
      boss != null &&
      boss!.type == type &&
      !boss!.dead &&
      boss!.intro <= 0 &&
      boss!.phase >= fromPhase;
  bool get arenaRockfall =>
      mode == 'story' &&
      (fighting('ignivora', fromPhase: 3) || fighting('omega', fromPhase: 3));
  bool get hasRockfall =>
      mode == 'story' && (areaId == 'kawah' || arenaRockfall);
  bool get invertedGravity => fighting('komet', fromPhase: 2);
  bool get floodedArena => fighting('gulgara', fromPhase: 3);
  double get rockfallClock => arenaRockfall ? boss!.phaseTime : t + 2;
  double get rockfallPhase => rockfallClock % 7;
  bool get rockfallWarning => rockfallPhase >= 2 && rockfallPhase < 3.3;
  bool get rockfallFalling => rockfallPhase >= 2.5 && rockfallPhase < 3.3;
  bool get rockfallImpact => rockfallPhase >= 3.3 && rockfallPhase < 3.65;
  bool get rockfallVisible => rockfallPhase >= 2 && rockfallPhase < 4.55;
  double get rockfallX => arenaRockfall ? boss!.x - 330 : length * 0.76;
  double get rockfallDepth => (rockfallClock ~/ 7).isEven ? 0.45 : 1.85;
  bool rockfallHit = false;

  String? get hazardSheet => switch (areaId) {
    'ventilasi' || 'kawah' => 'VENT_HAZARD',
    'rawa' || 'gua' => 'SPORE_HAZARD',
    'badai' => 'STORM_HAZARD',
    _ => null,
  };

  String get hazardAnim => switch (hazardSheet) {
    'SPORE_HAZARD' => 'release',
    'STORM_HAZARD' => 'strike',
    _ => 'eruption',
  };

  String get hazardResistance => switch (hazardSheet) {
    'SPORE_HAZARD' => 'tahan_racun',
    'STORM_HAZARD' => 'listrik',
    _ => 'panas',
  };

  double get terrainStart => length * 0.54;
  double get terrainEnd => length * 0.68;

  bool get inTerrain =>
      mode == 'story' &&
      player.x >= terrainStart &&
      player.x <= terrainEnd &&
      player.laneF > 0.68;

  int? returnRoute(Save save) {
    if (mode != 'story' ||
        boss != null ||
        !fossilRead ||
        (player.x - fossilX).abs() > 115 ||
        (player.laneF - fossilDepth).abs() > 0.5) {
      return null;
    }
    for (final (a, b, tag) in returnRoutes) {
      final other = areaId == a ? b : (areaId == b ? a : null);
      if (other != null &&
          save.beaten[other] == true &&
          save.beaten[areaId] == true &&
          equippedTags(save).contains(tag)) {
        final i = areaIndex[other]!;
        if (areaBlockers(save, i).isEmpty) return i;
      }
    }
    return null;
  }

  String? over; // win | lose
  Evolve? evolve;
  bool finalChoice = false;
  Wave? wave;
  final RunStats stats = RunStats();
  bool dark;
  Rush? rush;
  late Player player;
  double nestX = 0;
  PendingHit? pendingHit;
  double dnaPulse = 0;
  double clearT = 0;
  double loseT = 0;
  bool handled = false;
  bool evolveApplied = false;
  bool evolvePreview = false;
  int? evolvedTo;
  Run({
    required this.mode,
    required this.areaIdx,
    required this.areaId,
    required this.physics,
    required this.length,
    required this.dark,
  });
}

class InputState {
  double mx = 0, my = 0, altitude = 0, joyX = 0, joyY = 0;
  bool attackHeld = false;
  final List<String> queue = [];
  bool pauseReq = false;
}

class GameResult {
  final String kind; // win | lose | wave | rush | ending
  final int kills, eaten, area;
  final Map<String, int> dna;
  final int near, waves, n;
  final bool best, all, evolved, firstClear;
  final String? part, newChar, finalId;
  final int? unlock;
  const GameResult({
    required this.kind,
    this.kills = 0,
    this.eaten = 0,
    this.area = 0,
    this.dna = const {},
    this.near = 0,
    this.waves = 0,
    this.n = 0,
    this.best = false,
    this.all = false,
    this.evolved = false,
    this.firstClear = false,
    this.part,
    this.newChar,
    this.finalId,
    this.unlock,
  });
}

/// Debug / testing switches (Cheat panel). Never saved.
class Cheats {
  bool god = false;
  bool oneHit = false;
  bool noCooldown = false;
  bool showFps = false;
  double timeScale = 1;
  bool get any => god || oneHit || noCooldown || timeScale != 1;
}

/// Evolution cinematic: the new form is applied at [evolveApplyAt] (hidden by
/// the flash) and the results open after [evolveEndAt].
const evolveApplyAt = 1.9;
const evolveEndAt = 4.0;

class GameState {
  final Cheats cheats = Cheats();
  String? screen = 'screen:title';
  double clock = 0;
  Save save;
  Run? run;
  GameResult? result;
  final InputState input = InputState();
  String nestMsg = '';
  GameState(this.save);
}

class Src {
  final bool melee, skill, bleed;
  bool crit;
  Src({this.melee = false, this.skill = false, this.bleed = false})
    : crit = false;
}

// ------------------------------------------------------------ world
class World {
  final Sheets sheets;
  final GameAudio audio;
  final void Function(Object pattern) haptic;
  final Tweaks tweaks;
  final void Function(String ev) onEvent;

  World({
    required this.sheets,
    required this.audio,
    required this.haptic,
    required this.tweaks,
    required this.onEvent,
  });

  double _t(String k) => tweaks.number(k);

  String charSheet(String char, int era) => '${char.toUpperCase()}_E$era';
  double animDur(String key, String name) {
    final d = sheets.duration(sheets.anim(key, name));
    return d == 0 ? 0.8 : d;
  }

  // ---------------------------------------------------------------- build
  Run buildRun(GameState state, int areaIdx, [String mode = 'story']) {
    final save = state.save;
    final area = areas[areaIdx];
    final stats = computeStats(save);
    final r = seededRng(1234 + areaIdx * 977);
    final run = Run(
      mode: mode,
      areaIdx: areaIdx,
      areaId: area.id,
      physics: area.mode,
      length: mode == 'story' ? area.length : 1500,
      dark: area.dark && !hasLight(save),
    );
    run.fossilRead = save.echoes[area.id] == true;
    // Saved checkpoints identify the nest; its coordinates come from the current map.
    final atNest = mode == 'story' && (save.checkpoint[area.id] ?? 0) > 0;
    final startX = mode == 'story' ? (atNest ? area.nestX : 140.0) : 700.0;
    run.player = Player(
      x: startX,
      alt: area.mode == 'land' ? 0 : 24,
      hp: stats.maxHp.toDouble(),
      maxHp: stats.maxHp.toDouble(),
      stats: stats,
    )..laneF = atNest ? 0.35 : 1;
    if (atNest) save.checkpoint[area.id] = area.nestX;
    if (mode == 'story') {
      // Encounters, food, ambers, gates: deterministic per area.
      var x = 520.0;
      while (x < area.length - 900) {
        if ((x - area.nestX).abs() > 220 && (x - area.gateX).abs() > 160) {
          final n = 1 + (r() * (areaIdx >= 2 ? 3 : 2.4)).floor();
          for (var i = 0; i < n; i++) {
            final type = area.enemies[(r() * area.enemies.length).floor()];
            final sx = x + i * 70;
            run.spawns.add(
              SpawnPoint(sx, (r() * 3).floor(), type, sx < startX + 200),
            );
          }
        }
        x += 375 + r() * 250;
      }
      for (var fx = 300.0; fx < area.length - 800; fx += 210 + r() * 160) {
        final egg = r() < 0.28;
        final id = run.uid++;
        final depth = minDepth + 0.18 + r() * (maxDepth - minDepth - 0.36);
        final alt = area.mode == 'land' ? 0.0 : 20 + r() * 60;
        run.pickups.add(Pickup(id, egg ? 'egg' : 'food_plant', fx, depth, alt));
      }
      for (var i = 0; i < area.ambers.length; i++) {
        final a = area.ambers[i];
        final key = '${area.id}-$i';
        if (save.ambers[key] != true) {
          run.pickups.add(
            Pickup(
              run.uid++,
              'amber',
              a.x,
              a.secret ? -0.28 : a.lane.toDouble(),
              area.mode == 'land' ? 10 : 70,
              key: key,
            ),
          );
        }
      }
      if (save.eggs[area.id] != true) {
        run.pickups.add(
          Pickup(
            run.uid++,
            'telur_purba',
            area.eggX,
            area.eggLane.toDouble(),
            area.mode == 'land' ? 10 : 70,
            key: area.id,
          ),
        );
      }
      run.gates.add(
        Gate(run.uid++, area.gateX, area.gateTag, [0, 1, 2], main: true),
      );
      run.gates.add(
        Gate(
          run.uid++,
          area.secretX,
          area.secretTag,
          [0],
          main: false,
          zone: 340,
        ),
      );
      run.nestX = area.nestX;
    } else if (mode == 'rush') {
      final order = bosses.keys.where((b) => save.bosses[b] == true).toList();
      run.rush = Rush(order.isNotEmpty ? order : [area.boss], 1.5);
    } else {
      run.wave = Wave(1.5);
    }
    if (mode == 'story' && areaIdx == 0 && startX == 140) {
      toast(run, 'Bintang Kepunahan sedang mendekat. Ikuti cahaya fosil.', 5);
    }
    run.camX = clampCam(run, run.player.x);
    state.run = run;
    preload(state);
    return run;
  }

  void preload(GameState state) {
    final run = state.run!;
    final area = areas[run.areaIdx];
    final save = state.save;
    for (final k in [
      charSheet(save.char, save.era),
      charSheet(save.companion, save.era),
      ...area.sheets,
      'FX_SKILLS',
      'FX_COMMON',
      area.bg,
      area.ground,
      'PROPS',
      if (run.hasZetra) ...['ZETRA_E2', 'ZETRA_E2_ATTACK'],
      if (run.hasTide) 'TIDE_HAZARD',
      if (run.hasRockfall || (run.mode == 'story' && area.id == 'langit'))
        'ROCKFALL_HAZARD',
      if (run.mode == 'story') 'STORY_FOSSIL',
      if (run.mode == 'story')
        if (run.hazardSheet case final String hazard) hazard,
      'ICONS_SKILLS_C',
    ]) {
      sheets.load(k);
    }
    if (save.era < 5) sheets.load(charSheet(save.char, save.era + 1));
  }

  double clampCam(Run run, double x) {
    final lo = run.viewW * 0.32;
    final hi = run.length - run.viewW * 0.68;
    return math.max(lo, math.min(hi, x));
  }

  // ---------------------------------------------------------------- helpers
  double heroH(GameState state) => state.run!.player.stats.heroH;
  int _areaEra(Run run) => areas[run.areaIdx].era;
  double enemyH(Run run, Enemy e) =>
      600 *
      eraSize[math.min(4, _areaEra(run) - 1)] *
      (enemies[e.type]?.size ?? 0.6) *
      (e.alpha ? 1.25 : 1);
  double bossH(Boss b) => 150 * (bosses[b.type]?.size ?? 1.5);
  int _tier(Run run) => run.areaIdx;

  void toast(Run run, String text, [double dur = 2.2]) =>
      run.toast = Toast(text, dur);

  void addFx(
    Run run,
    String sheet,
    String anim,
    double x,
    double lane,
    double alt, {
    double scale = 1,
    bool flip = false,
    String? follow,
    double startTime = 0,
    double? duration,
  }) {
    final effect = FxItem(
      run.uid++,
      sheet,
      anim,
      x,
      lane,
      alt,
      scale,
      flip,
      follow,
      duration != null ? startTime + duration : animDur(sheet, anim),
    );
    effect.t = startTime;
    run.fx.add(effect);
  }

  void addText(
    Run run,
    String text,
    double x,
    double lane,
    double alt, [
    Color color = const Color(0xFFFFFFFF),
    bool big = false,
  ]) {
    run.texts.add(FloatText(run.uid++, text, x, lane, alt, color, big));
  }

  void shake(Run run, double amt) =>
      run.shake = math.max(run.shake, amt * _t('shakeAmount'));

  Enemy spawnEnemy(
    Run run,
    String type,
    double x,
    int lane, {
    double hpMul = 1,
    bool alpha = false,
  }) {
    final d = enemies[type]!;
    final k = _tier(run);
    final mul = (1 + k * 0.42) * hpMul;
    final e = Enemy(
      id: run.uid++,
      type: type,
      x: x,
      lane: lane,
      alt: d.kind == 'floater' || d.float
          ? 70 + rnd() * 40
          : (run.physics == 'land' ? 0 : 10 + rnd() * 40),
      hp: d.hp * mul,
      dmg: d.dmg * (1 + k * 0.24) * _t('enemyDamage'),
      t: rnd(),
      atkCd: 1 + rnd(),
      alpha: alpha,
    );
    e.baseAlt = e.alt;
    run.enemies.add(e);
    return e;
  }

  // ---------------------------------------------------------------- damage
  void damageEnemy(GameState state, Enemy e, double amount, Src src) {
    final run = state.run!;
    final p = run.player;
    if (e.dead) return;
    final d = enemies[e.type]!;
    var dmg = state.cheats.oneHit ? e.hp + 1 : amount;
    if (d.kind == 'tank' && !src.skill && p.alt < 40 && e.stun <= 0) {
      dmg *= 0.45;
    }
    if (rnd() < p.stats.crit) {
      dmg *= 1.6;
      src.crit = true;
    }
    e.hp -= dmg;
    e.flash = 0.12;
    final sx = sign(e.x - p.x);
    e.kx = (sx == 0 ? 1 : sx) * 8;
    if (src.bleed) e.bleed = 3;
    if (p.stats.effect == 'poison') {
      e.poison = math.min(5, e.poison + 1);
      e.poisonT = 4;
    }
    if (p.stats.effect == 'burn') e.burn = 3;
    if (p.stats.effect == 'shock' && ++p.hits % 5 == 0) {
      e.stun = math.max(e.stun, 0.6);
    }
    p.ult = math.min(1, p.ult + dmg / (p.stats.atk * 40));
    addText(
      run,
      '${jsRound(dmg).toInt()}${src.crit ? '!' : ''}',
      e.x,
      e.lane.toDouble(),
      e.alt + enemyH(run, e) * 0.8,
      src.crit ? const Color(0xFFFFD23F) : const Color(0xFFFFFFFF),
      src.crit,
    );
    if (d.thorns && src.melee && !hasPart(state.save, 'rahang_penghancur')) {
      hurtPlayer(state, e.dmg * 0.35, e.x, true);
    }
    if (e.hp <= 0) killEnemy(state, e, src);
  }

  void killEnemy(GameState state, Enemy e, Src src) {
    final run = state.run!;
    final save = state.save;
    final d = enemies[e.type]!;
    e.dead = true;
    run.stats.kills++;
    addFx(
      run,
      'FX_COMMON',
      'death_puff',
      e.x,
      e.lane.toDouble(),
      e.alt,
      scale: enemyH(run, e) / 220,
    );
    final n = jsRound(
      (1 + (rnd() * 2).floor() + (e.alpha ? 2 : 0)) * _t('dnaDrop'),
    ).toInt();
    final bonus = chars[save.char]!.dna == d.dna ? 1 : 0;
    for (var i = 0; i < n + bonus; i++) {
      dropOrb(run, d.dna, e.x, e.lane, e.alt);
    }
    if (e.alpha || d.dna == 'gold') dropOrb(run, 'gold', e.x, e.lane, e.alt);
    // Hearts: rare, likelier when the player is hurt.
    final p = run.player;
    if (rnd() < (p.hp < p.maxHp * 0.4 ? 0.2 : 0.06)) {
      run.pickups.add(
        Pickup(
          run.uid++,
          'heart',
          e.x,
          e.laneF.clamp(minDepth, maxDepth),
          run.physics == 'land' ? 6 : math.max(20, e.alt),
        ),
      );
    }
    gainBiomass(state, src.melee ? 4 : 2);
    if (src.melee) {
      // A finishing bite turns into eating: GDD pillar "you are what you eat".
      eat(state, e);
    }
    audio.play('hit');
    onEvent('kill');
  }

  void eat(GameState state, Enemy e) {
    final run = state.run!;
    final p = run.player;
    final save = state.save;
    run.stats.eaten++;
    save.codex[e.type] = (save.codex[e.type] ?? 0) + 1;
    gainBiomass(state, 4);
    p.ult = math.min(1, p.ult + 0.06);
    if (save.char == 'vira') healPlayer(run, p.maxHp * 0.05);
    addFx(
      run,
      'FX_COMMON',
      'dna_burst',
      e.x,
      e.lane.toDouble(),
      e.alt + 30,
      scale: 0.6,
    );
    if (p.act == null || p.act!.name == 'attack') p.pendingEat = true;
    audio.play('eat');
    haptic(15);
  }

  void dropOrb(Run run, String color, double x, int lane, double alt) {
    run.orbs.add(
      Orb(
        run.uid++,
        color,
        x + (rnd() - 0.5) * 40,
        lane,
        alt + 30 + rnd() * 40,
        (rnd() - 0.5) * 160,
        120 + rnd() * 120,
      ),
    );
  }

  void gainBiomass(GameState state, int n) {
    final save = state.save;
    save.biomass += n;
    while (save.biomass >= levelNeed(save.level)) {
      save.biomass -= levelNeed(save.level);
      save.level++;
      final run = state.run!;
      final p = run.player;
      final st = computeStats(save);
      final ratio = p.hp / p.maxHp;
      p.stats = st;
      p.maxHp = st.maxHp.toDouble();
      p.hp = math.min(p.maxHp, ratio * p.maxHp + p.maxHp * 0.2);
      toast(run, 'Naik level ${save.level}!');
      addText(
        run,
        'LV ${save.level}',
        p.x,
        p.laneF,
        p.alt + heroH(state),
        const Color(0xFF7DFF9A),
        true,
      );
      audio.play('pickup');
    }
  }

  void healPlayer(Run run, double n) {
    final p = run.player;
    p.hp = math.min(p.maxHp, p.hp + n);
  }

  void hurtPlayer(
    GameState state,
    double amount,
    double fromX, [
    bool minor = false,
  ]) {
    final run = state.run!;
    final p = run.player;
    if (run.over != null || run.evolve != null) return;
    if (state.cheats.god) return;
    if (p.iframes > 0 || p.dash > 0) return;
    if (p.shield > 0) {
      addFx(
        run,
        'FX_COMMON',
        'hit',
        p.x + p.facing * 30,
        p.laneF,
        p.alt + 50,
        scale: 0.5,
      );
      return;
    }
    var dmg = amount * (1 - p.stats.def);
    if (state.save.char == 'kora' && p.still > 0.35) dmg *= 0.8;
    p.hp -= dmg;
    p.iframes = minor ? 0.25 : 0.7;
    final sx = sign(p.x - fromX);
    p.kx = (sx == 0 ? -1 : sx) * (minor ? 60 : 160);
    addText(
      run,
      '-${jsRound(dmg).toInt()}',
      p.x,
      p.laneF,
      p.alt + heroH(state) * 0.9,
      const Color(0xFFFF5A5A),
    );
    shake(run, minor ? 3 : 7);
    audio.play('hurt');
    haptic(minor ? 15 : 35);
    if (p.thorns > 0 && !minor) {
      final near = run.enemies
          .where(
            (e) =>
                !e.dead &&
                (e.x - p.x).abs() < 140 &&
                (e.laneF - p.laneF).abs() < 0.45,
          )
          .toList();
      for (final e in near) {
        damageEnemy(state, e, dmg * 0.6, Src(skill: true));
      }
    }
    if (!minor &&
        (p.act == null ||
            const ['attack', 'eat', 'hurt'].contains(p.act!.name))) {
      startAct(state, 'hurt');
    }
    if (p.hp <= 0) {
      p.hp = 0;
      run.over = 'lose';
      audio.play('lose');
      haptic(const [40, 60, 40]);
      onEvent('lose');
    }
  }

  // ---------------------------------------------------------------- actions
  void startAct(GameState state, String name, {String? skill}) {
    final p = state.run!.player;
    final key = charSheet(state.save.char, state.save.era);
    p.act = Act(name, animDur(key, name), skill: skill);
  }

  bool _inLaneReach(Run run, Enemy e, double reach, [double laneTol = 0.45]) {
    final p = run.player;
    final dx = (e.x - p.x) * p.facing;
    return (e.laneF - p.laneF).abs() < laneTol &&
        dx > -30 &&
        dx < reach &&
        (e.alt - p.alt).abs() < 120;
  }

  bool _bossInReach(Run run, double reach) {
    final b = run.boss;
    if (b == null || b.dead) return false;
    final p = run.player;
    return (b.x - p.x).abs() < reach + bossH(b) * 0.35;
  }

  void damageBoss(GameState state, double amount, {bool melee = false}) {
    final run = state.run!;
    final b = run.boss;
    if (b == null || b.dead || b.intro > 0 || run.finalChoice) return;
    final def = bosses[b.type]!;
    final hasWeakness = hasPart(state.save, def.weak);
    var dmg = state.cheats.oneHit
        ? b.maxHp * 0.12
        : amount * (hasWeakness ? 1.4 : 1);
    if (b.type == 'karkinos' && b.state != 'recover' && !hasWeakness) {
      dmg *= melee ? 0.35 : 0.6;
    }
    if (b.type == 'kepiting_pengintai' && run.hasTide && run.highTide) {
      dmg *= 0.45;
    }
    if (rnd() < run.player.stats.crit) dmg *= 1.6;
    b.hp -= dmg;
    b.flash = 0.12;
    run.player.ult = math.min(
      1,
      run.player.ult + dmg / (run.player.stats.atk * 55),
    );
    addText(
      run,
      '${jsRound(dmg).toInt()}',
      b.x - 30,
      1,
      bossH(b) * 0.6 + rnd() * 40,
      const Color(0xFFFFE08A),
    );
    if (melee && state.save.char == 'vira') {
      healPlayer(run, run.player.maxHp * 0.01);
    }
    if (def.isFinal &&
        run.mode == 'story' &&
        b.hp <= b.maxHp * 0.1 &&
        !run.finalChoice &&
        !b.dead) {
      b.hp = b.maxHp * 0.1;
      run.finalChoice = true;
      onEvent('final');
      return;
    }
    if (b.hp <= 0) killBoss(state);
  }

  bool meleeHit(
    GameState state,
    double mult, {
    double reachMul = 1,
    bool skill = false,
    bool bleed = false,
    double laneTol = 0.45,
  }) {
    final run = state.run!;
    final p = run.player;
    final reach = heroH(state) * 0.85 * p.stats.reach * reachMul;
    var hit = false;
    for (final e in List.of(run.enemies)) {
      if (!e.dead && _inLaneReach(run, e, reach, laneTol)) {
        damageEnemy(
          state,
          e,
          p.stats.atk * mult,
          Src(melee: !skill, skill: skill, bleed: bleed),
        );
        hit = true;
      }
    }
    if (_bossInReach(run, reach)) {
      damageBoss(state, p.stats.atk * mult, melee: true);
      hit = true;
    }
    for (final g in run.gates) {
      if (!g.open &&
          g.lanes.contains(jsRound(p.laneF).toInt()) &&
          (g.x - p.x).abs() < reach + 40) {
        tryGate(state, g, true);
      }
    }
    if (hit) {
      run.hitStop = 0.05;
      shake(run, 2.5);
      addFx(
        run,
        'FX_COMMON',
        'hit',
        p.x + p.facing * reach * 0.7,
        p.laneF,
        p.alt + heroH(state) * 0.45,
        scale: 0.45,
      );
      audio.play('bite');
      haptic(12);
    }
    return hit;
  }

  void areaHit(
    GameState state,
    double mult,
    double radius, {
    double? x,
    double? lanes,
    double stun = 0,
    bool bleed = false,
    double bossMul = 1,
  }) {
    final run = state.run!;
    final p = run.player;
    final cx = x ?? p.x;
    for (final e in List.of(run.enemies)) {
      if (e.dead) continue;
      if ((e.x - cx).abs() > radius) continue;
      if (lanes != null && (e.laneF - p.laneF).abs() > lanes + 0.4) continue;
      damageEnemy(state, e, p.stats.atk * mult, Src(skill: true, bleed: bleed));
      if (stun > 0) e.stun = math.max(e.stun, stun);
    }
    final b = run.boss;
    if (b != null && !b.dead && (b.x - cx).abs() < radius + bossH(b) * 0.4) {
      damageBoss(state, p.stats.atk * mult * bossMul);
      if (stun > 0) b.stun = math.max(b.stun, stun * 0.35);
    }
  }

  bool castSkill(GameState state, int i) {
    final run = state.run!;
    final p = run.player;
    final c = chars[state.save.char]!;
    if (i >= c.skills.length) return false;
    final sk = c.skills[i];
    if (p.skillCd[i] > 0 || run.over != null || _busy(p, true)) return false;
    p.skillCd[i] = sk.cd;
    startAct(state, 'skill', skill: sk.id);
    audio.play('skill');
    haptic(20);
    return true;
  }

  bool castOrgan(GameState state) {
    final run = state.run!;
    final p = run.player;
    final part = state.save.equip['organ'];
    final skill = organSkills[part];
    if (skill == null ||
        !slotOpen(state.save, 'organ') ||
        p.organCd > 0 ||
        run.over != null ||
        _busy(p, true)) {
      return false;
    }
    p.organCd = skill.cd;
    startAct(state, 'skill', skill: part);
    audio.play('skill');
    haptic(20);
    return true;
  }

  void triggerSkill(GameState state, String id, [Actor? from]) {
    final run = state.run!;
    final p = run.player;
    final h = heroH(state);
    final Actor fx = from ?? p;
    final facing = from != null ? from.facing : p.facing;
    switch (id) {
      case 'kelenjar_panas':
        addFx(
          run,
          'FX_COMMON',
          'hit',
          p.x + facing * 105,
          p.laneF,
          p.alt + h * 0.3,
          scale: h / 130,
          flip: facing < 0,
        );
        areaHit(state, 1.5, 190, x: p.x + facing * 105, lanes: 0.45);
        break;
      case 'kantung_racun':
        addFx(
          run,
          'FX_SKILLS',
          'kora_duri',
          p.x + facing * 85,
          p.laneF,
          p.alt + h * 0.3,
          scale: h / 170,
          flip: facing < 0,
        );
        areaHit(state, 1.1, 155, x: p.x + facing * 85, lanes: 0.65);
        break;
      case 'organ_listrik':
        addFx(
          run,
          'FX_SKILLS',
          'lumi_kilat',
          p.x + facing * 80,
          p.laneF,
          p.alt + h * 0.35,
          scale: h / 140,
          flip: facing < 0,
        );
        areaHit(state, 1.25, 240, stun: 1.7, x: p.x + facing * 80, lanes: 0.7);
        break;
      case 'organ_gas':
        p.shield = math.max(p.shield, 2.5);
        p.vy = 440;
        p.grounded = false;
        addFx(
          run,
          'FX_SKILLS',
          'lumi_aura',
          p.x,
          p.laneF,
          p.alt,
          scale: h / 170,
          follow: 'player',
        );
        break;
      case 'vira_terkam':
        p.dash = 0.22;
        p.dashV = 700 * facing;
        p.iframes = math.max(p.iframes, 0.3);
        addFx(
          run,
          'FX_SKILLS',
          id,
          p.x + facing * h * 0.8,
          p.laneF,
          p.alt + h * 0.35,
          scale: h / 260,
          flip: facing < 0,
        );
        run.pendingHit = PendingHit(0.12, 2.0, 2.2);
        break;
      case 'vira_gigitan':
        addFx(
          run,
          'FX_SKILLS',
          id,
          fx.x + facing * h * 0.7,
          fx.lane.toDouble(),
          fx.alt + h * 0.3,
          scale: h / 240,
          flip: facing < 0,
        );
        meleeHit(state, 2.4, reachMul: 1.4, skill: true, bleed: true);
        break;
      case 'vira_raungan':
        addFx(
          run,
          'FX_SKILLS',
          id,
          fx.x,
          fx.lane.toDouble(),
          fx.alt + h * 0.4,
          scale: h / 150,
          flip: facing < 0,
        );
        areaHit(state, 0.8, 320, stun: 2.2, x: fx.x);
        shake(run, 6);
        break;
      case 'kora_gulung':
        run.projectiles.add(
          Projectile(
            id: run.uid++,
            kind: 'shell',
            friendly: true,
            x: fx.x + facing * h * 0.5,
            lane: fx.laneF,
            alt: fx.alt + h * 0.25,
            vx: 480 * facing,
            life: 1.3,
            mult: 1.8,
          ),
        );
        break;
      case 'kora_duri':
        addFx(
          run,
          'FX_SKILLS',
          id,
          p.x,
          p.laneF,
          p.alt + h * 0.3,
          scale: h / 170,
        );
        areaHit(state, 1.5, 190, lanes: 1);
        p.thorns = 3;
        break;
      case 'kora_pantul':
        p.shield = 3.5;
        addFx(
          run,
          'FX_SKILLS',
          id,
          p.x,
          p.laneF,
          p.alt + h * 0.15,
          scale: h / 200,
          follow: 'player',
        );
        break;
      case 'lumi_kilat':
        addFx(
          run,
          'FX_SKILLS',
          id,
          fx.x + facing * h * 0.6,
          fx.lane.toDouble(),
          fx.alt + h * 0.45,
          scale: h / 140,
        );
        areaHit(state, 1.0, 300, stun: 2.6, x: fx.x + facing * 60);
        break;
      case 'lumi_umpan':
        final lx = p.x + facing * 200;
        run.lure = Lure(lx, p.lane, 3);
        addFx(
          run,
          'FX_SKILLS',
          id,
          lx,
          p.laneF,
          p.alt + h * 0.6,
          scale: h / 200,
        );
        break;
      case 'lumi_aura':
        p.heal = 3;
        addFx(
          run,
          'FX_SKILLS',
          id,
          p.x,
          p.laneF,
          p.alt,
          scale: h / 170,
          follow: 'player',
        );
        break;
    }
  }

  bool castUlt(GameState state) {
    final run = state.run!;
    final p = run.player;
    if (p.ult < 1 || run.over != null || _busy(p, true)) return false;
    p.ult = 0;
    startAct(state, 'ultimate');
    p.iframes = math.max(p.iframes, 1.2);
    audio.play('ult');
    haptic(const [30, 40, 30]);
    return true;
  }

  void triggerUlt(GameState state) {
    final run = state.run!;
    final p = run.player;
    final h = heroH(state);
    final id = chars[state.save.char]!.ultId;
    final centerX = run.camX + run.viewW * 0.18;
    shake(run, 14);
    if (id == 'vira_ult') {
      addFx(run, 'FX_COMMON', id, centerX, 1, 120, scale: 1.9);
      areaHit(state, 6, run.viewW, x: centerX, bossMul: 1);
    } else if (id == 'kora_ult') {
      addFx(run, 'FX_COMMON', id, p.x, p.laneF, p.alt - 10, scale: h / 110);
      p.shield = 5;
      p.thorns = 5;
      areaHit(state, 3.2, 260);
    } else {
      addFx(run, 'FX_COMMON', id, centerX, 1, 140, scale: 2.0);
      areaHit(state, 4, run.viewW, x: centerX, stun: 4);
    }
  }

  bool callCompanion(GameState state) {
    final run = state.run!;
    final p = run.player;
    if (p.compCd > 0 || run.over != null) return false;
    p.compCd = 14;
    final comp = state.save.companion;
    run.companion = Companion(
      comp,
      p.x - p.facing * heroH(state) * 0.9,
      p.lane,
      p.laneF,
      p.alt + (run.physics == 'land' ? 0 : 20),
      p.facing,
      animDur(charSheet(comp, state.save.era), 'skill'),
    );
    audio.play('skill');
    return true;
  }

  bool doDash(GameState state) {
    final run = state.run!;
    final p = run.player;
    if (p.dashCd > 0 ||
        run.over != null ||
        (p.act != null && const ['ultimate', 'skill'].contains(p.act!.name))) {
      return false;
    }
    p.dash = 0.26;
    p.dashV = 620 * p.facing * (0.9 + p.stats.spd * 0.2);
    p.dashCd = 1.1;
    p.iframes = math.max(p.iframes, 0.38);
    startAct(state, 'dash');
    addFx(
      run,
      'FX_COMMON',
      'dash_burst',
      p.x - p.facing * 40,
      p.laneF,
      p.alt + heroH(state) * 0.3,
      scale: heroH(state) / 230,
      flip: p.facing < 0,
    );
    audio.play('dash');
    if (hasPart(state.save, 'tanduk_penyeruduk')) {
      run.pendingHit = PendingHit(0.1, 1.4, 1.6);
    }
    return true;
  }

  bool doAttack(GameState state) {
    final run = state.run!;
    final p = run.player;
    if (run.over != null) return false;
    final act = p.act;
    if (act != null &&
        act.name != 'hurt' &&
        act.name != 'dash' &&
        act.name != 'eat') {
      if (act.name == 'attack') act.queued = true;
      return false;
    }
    startAct(state, 'attack');
    return true;
  }

  bool _busy(Player p, bool strict) =>
      p.act != null &&
      (strict ? const ['skill', 'ultimate'].contains(p.act!.name) : true);

  // ---------------------------------------------------------------- gates & pickups
  bool tryGate(GameState state, Gate g, [bool fromAttack = false]) {
    final run = state.run!;
    final tags = equippedTags(state.save);
    if (tags.contains(g.tag)) {
      g.open = true;
      addFx(
        run,
        'FX_COMMON',
        'hit',
        g.x,
        g.lanes[0] == 0 && g.lanes.length == 1 ? 0.0 : 1.0,
        80,
        scale: 1.2,
      );
      addFx(
        run,
        'FX_COMMON',
        'death_puff',
        g.x,
        g.lanes.length == 1 ? 0.0 : 1.0,
        30,
        scale: 1.1,
      );
      shake(run, 8);
      audio.play('gate');
      haptic(30);
      toast(run, g.main ? 'Jalan terbuka!' : 'Jalan rahasia terbuka!');
      return true;
    }
    if (g.warned == null || run.t - g.warned! > 2.5) {
      g.warned = run.t;
      toast(
        run,
        'Butuh ${tagName[g.tag]}${fromAttack ? '' : ' — pasang di Sarang'}',
      );
      audio.play('blocked');
    }
    return false;
  }

  // ---------------------------------------------------------------- bosses
  void spawnBoss(GameState state, [String? typeOverride]) {
    final run = state.run!;
    final area = areas[run.areaIdx];
    final type = typeOverride ?? area.boss;
    final def = bosses[type]!;
    sheets.load(def.sheet);
    if (type == 'cacing_pendidih') sheets.load('VENT_HAZARD');
    sheets.load(enemies[def.minion]!.sheet);
    final hp =
        def.hp *
        _t('bossHp') *
        (run.mode == 'rush' ? 1 + run.rush!.n * 0.1 : 1);
    run.boss = Boss(id: run.uid++, type: type, x: run.length - 150, hp: hp);
    run.bossSpawned = true;
    for (final sp in run.spawns) {
      sp.done = true;
    }
    shake(run, 10);
    audio.play('roar');
    audio.setMusic('boss');
    haptic(const [40, 50, 40]);
    toast(run, def.name, 2.6);
    sheets.load(charSheet(state.save.char, math.min(5, state.save.era + 1)));
  }

  // Guardians drawn with fewer rows fall back: roar → attack_b → attack_a → attack.
  static const _fallback = {
    'roar': ['roar', 'attack_b', 'attack_a', 'attack'],
    'attack_b': ['attack_b', 'attack_a', 'attack'],
    'attack_a': ['attack_a', 'attack'],
    'idle': ['idle'],
  };
  String bossAnimName(Boss b, String name) {
    final def = bosses[b.type]!;
    for (final n in _fallback[name] ?? [name]) {
      if (sheets.anim(def.sheet, '${def.key}_$n') != null) {
        return '${def.key}_$n';
      }
    }
    return '${def.key}_idle';
  }

  void _updateBoss(GameState state, double dt) {
    final run = state.run!;
    final b = run.boss;
    if (b == null) return;
    final def = bosses[b.type]!;
    final p = run.player;
    b.animT += dt;
    b.flash = math.max(0, b.flash - dt);
    if (b.dead) {
      b.deadT += dt;
      return;
    }
    if (b.intro > 0) {
      b.intro -= dt;
      return;
    }
    if (run.finalChoice) return;
    // Phase changes at 66% and 33%: new pattern, not just more damage.
    var ph = b.hp < b.maxHp * 0.33 ? 3 : (b.hp < b.maxHp * 0.66 ? 2 : 1);
    if (def.mini) ph = b.hp < b.maxHp * 0.5 ? 2 : 1;
    if (ph > b.phase) {
      b.phase = ph;
      b.phaseTime = 0;
      if (run.arenaRockfall) run.rockfallHit = false;
      b.tele = null;
      b.state = 'roar';
      b.t = 0;
      b.anim = 'roar';
      b.animT = 0;
      audio.play('roar');
      shake(run, 9);
      final phaseHint = switch ((b.type, ph)) {
        ('anemora', 2) => 'Arus menarik ke Anemora. Menjauh dari tengah.',
        ('anemora', 3) => 'Akar menyapu sisi arena secara bergantian.',
        ('gulgara', 3) => 'Lumpur naik. Lewati sisi belakang atau lompat.',
        ('ignivora', 3) =>
          'Batu panas jatuh di arena. Perhatikan tanda di tanah.',
        ('omega', 3) => 'Serpihan komet jatuh. Keluar dari tanda benturan.',
        ('komet', 2) || ('komet', 3) =>
          'Gravitasi berbalik. Lompat dari langit-langit untuk turun.',
        _ => 'Fase $ph!',
      };
      toast(run, phaseHint, 3.1);
      if (def.split) {
        final n = ph == 2 ? 2 : 4;
        for (var i = 0; i < n; i++) {
          spawnEnemy(run, 'sel_pemangsa', b.x - 80 - i * 30, i % 3, hpMul: 1.2);
        }
      }
      return;
    }
    b.phaseTime += dt;
    if (b.stun > 0) {
      b.stun -= dt;
      b.anim = 'idle';
      return;
    }
    b.t += dt;
    final speed = 1 + (b.phase - 1) * 0.25;
    if (b.state == 'roar') {
      if (b.t > 1.1) {
        b.state = 'idle';
        b.t = 0;
        b.anim = 'idle';
        b.animT = 0;
      }
      return;
    }
    if (b.state == 'recover') {
      if (b.t >= 1.1) {
        b.state = 'idle';
        b.t = 0;
      }
      return;
    }
    if (b.state == 'idle') {
      b.anim = 'idle';
      b.cd -= dt * speed;
      if (b.phase >= 2) {
        b.summonCd -= dt;
        if (b.summonCd <= 0 && run.enemies.where((e) => !e.dead).length < 3) {
          b.summonCd = 9.0 - b.phase;
          spawnEnemy(run, def.minion, b.x - 120, (rnd() * 3).floor());
        }
      }
      if (b.cd <= 0) {
        final playerZone = p.lane;
        final heavy = rnd() < (b.phase == 1 ? 0.35 : 0.55);
        final safeZones = [
          0,
          1,
          2,
        ].where((zone) => zone != playerZone).toList();
        final safe = safeZones[(rnd() * safeZones.length).floor()];
        var zones = heavy
            ? [0, 1, 2].where((zone) => zone != safe).toList()
            : [playerZone];
        var range = heavy ? 920.0 : 520.0;
        var warning = math.max(0.6, 1.05 - b.phase * 0.12);
        final attack = b.attacks++;
        switch (b.type) {
          case 'cacing_pendidih':
            final hole = attack % 3;
            zones = [hole, if (b.phase >= 2) (hole + 1) % 3];
            range = 850;
            warning = 0.95;
          case 'anemora':
            final sweep = attack.isEven ? 0 : 2;
            zones = [sweep, if (b.phase >= 2) 1];
            range = b.phase >= 3 ? 880 : 700;
          case 'amonit_tua':
          case 'buaya_akar':
            zones = [playerZone];
            range = 900;
            warning = b.phase == 1 ? 1.2 : 0.85;
          case 'elang_petir':
            zones = attack.isEven ? [playerZone] : safeZones;
            range = 820;
            warning = 0.9;
        }
        b.tele = Telegraph(zones, heavy ? 'b' : 'a', warning, range);
        b.state = 'tele';
        b.t = 0;
        audio.play('telegraph');
      }
      return;
    }
    if (b.state == 'tele') {
      b.anim = 'idle';
      if (b.t >= b.tele!.dur) {
        b.state = 'attack';
        b.t = 0;
        b.anim = b.tele!.kind == 'a' ? 'attack_a' : 'attack_b';
        b.animT = 0;
        b.struck = false;
      }
      return;
    }
    if (b.state == 'attack') {
      final a = sheets.anim(def.sheet, bossAnimName(b, b.anim));
      final d = sheets.duration(a);
      final dur = d == 0 ? 0.9 : d;
      if (!b.struck && b.animT >= dur * 0.5) {
        b.struck = true;
        shake(run, 8);
        final pl = p.lane;
        final telegraph = b.tele!;
        if (telegraph.lanes.contains(pl) && b.x - p.x < telegraph.reach) {
          hurtPlayer(
            state,
            def.dmg * (b.tele!.kind == 'b' ? 1.15 : 1) * _t('enemyDamage'),
            b.x,
          );
          if (def.pull && b.tele!.kind == 'a') p.kx = 320;
        }
        if (b.type == 'cacing_pendidih') {
          for (final zone in telegraph.lanes) {
            addFx(
              run,
              'VENT_HAZARD',
              'eruption',
              b.x - 330,
              zone.toDouble(),
              0,
              scale: 0.45,
              startTime: 2,
              duration: 0.75,
            );
          }
        }
        // Omega mimics the player's own skill in phase 2.
        if (def.isFinal && b.phase == 2) {
          addFx(
            run,
            'FX_SKILLS',
            chars[state.save.char]!.skills[0].id,
            p.x,
            pl.toDouble(),
            40,
            scale: 0.8,
            flip: true,
          );
        }
        if (def.isFinal && b.phase == 3) {
          for (final l in b.tele!.lanes) {
            addFx(
              run,
              'FX_COMMON',
              'hit',
              p.x + (rnd() - 0.5) * 120,
              l.toDouble(),
              30,
              scale: 1.2,
            );
          }
        }
      }
      if (b.animT >= dur) {
        b.state = b.type == 'karkinos' ? 'recover' : 'idle';
        b.t = 0;
        b.tele = null;
        b.cd = 1.6 + rnd() * 1.2;
        b.anim = 'idle';
        b.animT = 0;
      }
    }
  }

  void killBoss(GameState state) {
    final run = state.run!;
    final b = run.boss!;
    b.dead = true;
    b.hp = 0;
    b.deadT = 0;
    for (final e in List.of(run.enemies)) {
      if (!e.dead) killEnemy(state, e, Src());
    }
    for (var i = 0; i < 6; i++) {
      dropOrb(run, 'gold', b.x - 40, 1, 80);
    }
    addFx(run, 'FX_COMMON', 'death_puff', b.x, 1, 20, scale: 2.2);
    shake(run, 16);
    audio.play('roar');
    haptic(const [50, 40, 80]);
    run.clearT = 2.2;
    state.save.bosses[b.type] =
        (state.save.bosses[b.type] ?? false) || run.mode == 'story';
    if (run.mode == 'rush') {
      run.rush!.n++;
      run.rush!.next = 2.4;
      run.clearT = 9999;
      healPlayer(run, run.player.maxHp * 0.3);
      toast(run, '${run.rush!.n} boss tumbang!');
    }
  }

  // ---------------------------------------------------------------- update
  void update(GameState state, double dt) {
    final run = state.run;
    if (run == null) return;
    run.t += dt;
    if (run.toast != null) {
      run.toast!.t -= dt;
      if (run.toast!.t <= 0) run.toast = null;
    }
    run.shake = math.max(0, run.shake - dt * 30);
    if (run.finalChoice) return; // the final choice screen holds time
    if (run.evolve != null) {
      run.evolve!.t += dt;
      return;
    }
    if (run.hitStop > 0) {
      run.hitStop -= dt;
      dt *= 0.15;
    }
    final p = run.player;
    final input = state.input;
    final area = areas[run.areaIdx];

    // Consume queued one-shot inputs.
    final queued = List.of(input.queue);
    input.queue.clear();
    for (final a in queued) {
      if (a == 'attack') {
        doAttack(state);
      } else if (a == 'dash') {
        doDash(state);
      } else if (a == 's0' || a == 's1' || a == 's2') {
        castSkill(state, int.parse(a.substring(1)));
      } else if (a == 'organ') {
        castOrgan(state);
      } else if (a == 'ult') {
        castUlt(state);
      } else if (a == 'comp') {
        callCompanion(state);
      } else if (a == 'jump') {
        p.jumpReq = 0.15;
      }
    }
    if (input.attackHeld && p.act == null) doAttack(state);

    if (run.over != null) {
      _updateFx(state, dt);
      return;
    }

    // Timers
    p.iframes = math.max(0, p.iframes - dt);
    p.dashCd = math.max(0, p.dashCd - dt);
    p.compCd = math.max(0, p.compCd - dt);
    p.organCd = math.max(0, p.organCd - dt);
    p.shield = math.max(0, p.shield - dt);
    p.thorns = math.max(0, p.thorns - dt);
    for (var i = 0; i < p.skillCd.length; i++) {
      p.skillCd[i] = math.max(0.0, p.skillCd[i] - dt);
    }
    if (p.heal > 0) {
      p.heal -= dt;
      healPlayer(run, p.maxHp * 0.12 * dt);
    }
    if (p.stats.regen > 0) healPlayer(run, p.maxHp * 0.006 * dt);
    if (p.jumpReq > 0) p.jumpReq -= dt;
    if (state.cheats.noCooldown) {
      for (var i = 0; i < p.skillCd.length; i++) {
        p.skillCd[i] = 0;
      }
      p.organCd = 0;
      p.compCd = 0;
      p.dashCd = 0;
      p.ult = 1;
    }

    // Movement
    final spd = 250 * p.stats.spd * _t('playerSpeed');
    final locked =
        p.act != null &&
        const ['ultimate', 'skill', 'eat'].contains(p.act!.name);
    final mx = locked ? 0.0 : input.mx;
    final my = locked ? 0.0 : input.my;
    final altitude = locked ? 0.0 : input.altitude;
    final depthSpeed = p.dash > 0
        ? 4.1
        : (p.act?.name == 'attack' ? 0.9 : 2.55);
    final nextDepth = (p.laneF + my * depthSpeed * dt).clamp(
      minDepth,
      maxDepth,
    );
    final bodyR = heroH(state) * 0.3;
    var depthBlocked = false;
    for (final gate in run.gates) {
      if (gate.open ||
          !gate.lanes.contains(depthBand(nextDepth)) ||
          gate.lanes.contains(p.lane)) {
        continue;
      }
      if (p.x > gate.x - bodyR &&
          p.x < gate.x + gate.zone + bodyR &&
          !tryGate(state, gate)) {
        depthBlocked = true;
        break;
      }
    }
    if (!depthBlocked) p.laneF = nextDepth;
    if (mx.abs() > 0.15) p.facing = sign(mx);
    var vx = mx * spd;
    if (run.inTerrain &&
        run.areaId == 'delta' &&
        p.grounded &&
        !equippedTags(state.save).contains('kaki_lebar')) {
      vx *= 0.55;
    }
    if (p.act?.name == 'attack') vx *= 0.35;
    if (p.dash > 0) {
      p.dash -= dt;
      vx = p.dashV;
    }
    if (p.kx != 0) {
      vx += p.kx;
      p.kx *= math.pow(0.002, dt).toDouble();
      if (p.kx.abs() < 5) p.kx = 0;
    }
    p.still = mx.abs() < 0.1 && my.abs() < 0.1 ? p.still + dt : 0;
    if (run.inTerrain && run.areaId == 'arus') {
      vx -= equippedTags(state.save).contains('sirip_kuat') ? 38 : 120;
    }
    if (run.fighting('anemora', fromPhase: 2) &&
        (p.laneF - 1).abs() < 0.52 &&
        p.dash <= 0) {
      vx += 85;
    }
    if (run.floodedArena &&
        p.laneF > 0.68 &&
        p.alt < 70 &&
        !equippedTags(state.save).contains('kaki_lebar')) {
      vx *= 0.5;
    }
    if (run.hasTide && run.highTide && run.inTerrain && p.alt < 70) {
      vx = vx * 0.68 - 55;
    }
    var nx = p.x + vx * dt;
    // Closed gates block forward and backward crossing.
    for (final g in run.gates) {
      if (g.open || !g.lanes.contains(p.lane)) continue;
      for (final wx in g.zone != 0 ? [g.x, g.x + g.zone] : [g.x]) {
        if (p.x <= wx - bodyR && nx > wx - bodyR && !tryGate(state, g)) {
          nx = wx - bodyR;
        }
        if (p.x >= wx + bodyR && nx < wx + bodyR && !tryGate(state, g)) {
          nx = wx + bodyR;
        }
      }
    }
    var minX = 60.0;
    var maxX = run.length - 60;
    final boss = run.boss;
    if (boss != null && !boss.dead) {
      maxX = boss.x - bossH(boss) * 0.55;
      minX = run.length - math.max(680, run.viewW * 1.05);
    }
    p.x = math.max(minX, math.min(maxX, nx));

    // Vertical: swim / fly hover freely, land uses gravity and jumps.
    final maxAlt = run.physics == 'fly'
        ? 190.0
        : (run.physics == 'swim' ? 140.0 : 999.0);
    if (run.physics == 'land') {
      final gravityDirection = run.invertedGravity ? -1.0 : 1.0;
      final support = run.invertedGravity ? 155.0 : 0.0;
      final atSupport = (p.alt - support).abs() < 0.01;
      final wantJump = p.jumpReq > 0;
      p.grounded = atSupport;
      if (wantJump && atSupport && !locked) {
        p.vy = 640 * p.stats.jump * gravityDirection;
        p.grounded = false;
        p.jumpReq = 0;
        p.airT = 0;
        audio.play('jump');
      }
      p.vy -= 1700 * dt * gravityDirection;
      p.alt += p.vy * dt;
      if ((p.alt - support) * gravityDirection <= 0) {
        p.alt = support;
        p.vy = 0;
        p.grounded = true;
      } else if (run.invertedGravity && p.alt < 0) {
        p.alt = 0;
        p.vy = 0;
      }
    } else {
      final target = altitude * 200;
      p.vy += (target - p.vy) * math.min(1, dt * 6);
      if (altitude.abs() < 0.1) p.vy -= 18 * dt; // gentle sink
      p.alt = math.max(0, math.min(maxAlt, p.alt + p.vy * dt));
      p.grounded = p.alt <= 0.5;
    }

    // Action timeline
    final act = p.act;
    if (act != null) {
      act.t += dt;
      final key = charSheet(state.save.char, state.save.era);
      final a = sheets.anim(key, act.name);
      final fps = a?.fps ?? 12;
      final fr = (act.t * fps).floor();
      if (act.name == 'attack') {
        const hits = [
          [2, 1.0],
          [5, 1.0],
          [8, 1.6],
        ];
        for (var i = 0; i < hits.length; i++) {
          if (fr >= (hits[i][0] as int) && !act.done.contains('$i')) {
            act.done.add('$i');
            meleeHit(state, hits[i][1] as double);
          }
        }
      } else if (act.name == 'skill' && fr >= 4 && !act.done.contains('s')) {
        act.done.add('s');
        triggerSkill(state, act.skill!);
      } else if (act.name == 'ultimate' && fr >= 5 && !act.done.contains('u')) {
        act.done.add('u');
        triggerUlt(state);
      }
      if (identical(p.act, act) && act.t >= act.dur) {
        final q = act.queued;
        p.act = null;
        if (p.pendingEat) {
          p.pendingEat = false;
          startAct(state, 'eat');
        } else if (q) {
          startAct(state, 'attack');
        }
      }
    } else if (p.pendingEat) {
      p.pendingEat = false;
      startAct(state, 'eat');
    }
    final ph = run.pendingHit;
    if (ph != null) {
      ph.t -= dt;
      if (ph.t <= 0) {
        meleeHit(state, ph.mult, reachMul: ph.reach, skill: true);
        run.pendingHit = null;
      }
    }

    // Locomotion animation when no action plays.
    p.animT += dt;
    final String nextAnim;
    if (p.act != null) {
      nextAnim = p.act!.name;
    } else if (!p.grounded && run.physics == 'land') {
      nextAnim = p.vy > 0 ? 'jump' : 'fall';
    } else if (run.physics != 'land' && p.vy > 120) {
      nextAnim = 'jump';
    } else if (run.physics != 'land' && p.vy < -110 && p.alt > 1) {
      nextAnim = 'fall';
    } else if (mx.abs() > 0.15 || my.abs() > 0.3) {
      nextAnim = 'move';
    } else {
      nextAnim = 'idle';
    }
    if (nextAnim != p.anim) {
      p.anim = nextAnim;
      p.animT = p.act != null ? p.act!.t : 0;
    }
    if (p.act != null) p.animT = p.act!.t;

    // Camera
    final camTarget = run.boss != null
        ? math.max(
            clampCam(run, p.x + run.viewW * 0.2),
            run.length - run.viewW * 0.86,
          )
        : p.x + p.facing * 30;
    run.camX +=
        (clampCam(run, camTarget) - run.camX) *
        math.min(1, dt * (run.boss != null ? 3 : 5));

    // Spawns
    for (final s in run.spawns) {
      if (!s.done && s.x < run.camX + run.viewW * 0.75) {
        s.done = true;
        spawnEnemy(
          run,
          s.type,
          math.max(s.x, run.camX + run.viewW * 0.72),
          s.lane,
          alpha: rnd() < 0.08,
        );
      }
    }
    if (run.mode == 'story' &&
        state.save.beaten[area.id] != true &&
        !run.bossSpawned &&
        p.x > run.length - math.min(650, run.viewW * 0.85)) {
      spawnBoss(state);
    }
    if (run.mode == 'wave') _updateWave(state, dt);
    if (run.mode == 'rush') {
      final r = run.rush!;
      r.t += dt;
      if (run.boss == null || run.boss!.dead) {
        r.next -= dt;
        if (r.next <= 0) {
          if (r.n >= r.queue.length) {
            if (run.over == null) {
              run.over = 'win';
              onEvent('win');
            }
          } else {
            run.boss = null;
            spawnBoss(state, r.queue[r.n]);
          }
        }
      }
    }

    _updateEnemies(state, dt);
    _updateBoss(state, dt);
    _updateCompanion(state, dt);
    _updateProjectiles(state, dt);
    _updatePickups(state, dt);
    _updateFx(state, dt);

    if (run.mode == 'story' &&
        !run.fossilRead &&
        (p.x - run.fossilX).abs() < 115 &&
        (p.laneF - run.fossilDepth).abs() < 0.55) {
      run.fossilRead = true;
      state.save.echoes[area.id] = true;
      onEvent('echo');
      toast(run, storyEchoes[area.id]!, 6);
    }

    if (run.mode == 'story' && run.hazardSheet != null) {
      final erupting = run.ventCycle >= 2 && run.ventCycle < 3;
      if (!erupting) run.ventHit = false;
      if (erupting &&
          !run.ventHit &&
          (p.x - run.ventX).abs() < 95 &&
          (p.laneF - run.ventDepth).abs() < 0.42 &&
          p.alt < (run.hazardSheet == 'STORM_HAZARD' ? 195 : 125)) {
        run.ventHit = true;
        final resistant = equippedTags(
          state.save,
        ).contains(run.hazardResistance);
        hurtPlayer(state, p.maxHp * (resistant ? 0.05 : 0.12), run.ventX, true);
      }
    }

    if (run.hasZetra &&
        run.zetraSpokeAt == null &&
        (p.x - run.zetraX).abs() < 95 &&
        (p.laneF - run.zetraDepth).abs() < 0.5) {
      run.zetraSpokeAt = run.t;
      toast(
        run,
        'Zetra — Lihat pantulan sengatku. Cahaya itu menuju gua kristal, lalu ke pantai.',
        6,
      );
    }

    if (run.hasRockfall) {
      if (!run.rockfallImpact) {
        run.rockfallHit = false;
      } else if (!run.rockfallHit &&
          (p.x - run.rockfallX).abs() < 105 &&
          (p.laneF - run.rockfallDepth).abs() < 0.45) {
        run.rockfallHit = true;
        final resistant = equippedTags(state.save).contains('panas');
        hurtPlayer(
          state,
          p.maxHp * (resistant ? 0.08 : 0.16),
          run.rockfallX,
          true,
        );
      }
    }

    // Nest proximity
    run.nearNest =
        run.mode == 'story' && (p.x - run.nestX).abs() < 120 && p.laneF < 0.85;
    if (run.nearNest && state.save.checkpoint[area.id] != run.nestX) {
      state.save.checkpoint[area.id] = run.nestX;
      p.hp = p.maxHp;
      toast(run, 'Sarang Evolusi: HP pulih, progres tersimpan');
      audio.play('pickup');
      onEvent('checkpoint');
    }

    // Boss cleared
    if (run.boss?.dead ?? false) {
      run.clearT -= dt;
      if (run.clearT <= 0 && run.over == null) {
        run.over = 'win';
        onEvent('win');
      }
    }
  }

  void _updateEnemies(GameState state, double dt) {
    final run = state.run!;
    final p = run.player;
    for (final e in List.of(run.enemies)) {
      if (e.dead) continue;
      final d = enemies[e.type]!;
      e.t += dt;
      e.flash = math.max(0, e.flash - dt);
      if (e.kx != 0) {
        e.x += e.kx;
        e.kx *= 0.6;
        if (e.kx.abs() < 0.5) e.kx = 0;
      }
      // Damage over time
      var dot = 0.0;
      if (e.bleed > 0) {
        e.bleed -= dt;
        dot += p.stats.atk * 0.35;
      }
      if (e.poison > 0) {
        e.poisonT -= dt;
        dot += p.stats.atk * 0.12 * e.poison;
        if (e.poisonT <= 0) e.poison = 0;
      }
      if (e.burn > 0) {
        e.burn -= dt;
        dot += p.stats.atk * 0.25;
      }
      if (dot != 0) {
        e.hp -= dot * dt;
        if (e.hp <= 0) {
          killEnemy(state, e, Src());
          continue;
        }
      }
      if (e.stun > 0) {
        e.stun -= dt;
        e.state = 'move';
        continue;
      }
      final dx = p.x - e.x;
      final sdx = sign(dx);
      e.facing = sdx == 0 ? -1 : sdx;
      final h = enemyH(run, e);
      final reach = h * 0.75 + heroH(state) * 0.25;
      final sameLane = (e.laneF - p.laneF).abs() < 0.5;
      // Lure overrides targeting.
      final target = run.lure != null ? run.lure!.x : p.x;
      final tdx = target - e.x;
      if (e.state == 'attack') {
        e.atkT += dt;
        final a = sheets.anim(d.sheet, '${e.type}_attack');
        final ad = sheets.duration(a);
        final dur = ad == 0 ? 0.7 : ad;
        if (!e.struck && e.atkT >= dur * 0.5) {
          e.struck = true;
          if (d.kind == 'spitter') {
            run.projectiles.add(
              Projectile(
                id: run.uid++,
                kind: 'spit',
                friendly: false,
                x: e.x + e.facing * h * 0.4,
                lane: e.laneF,
                alt: e.alt + h * 0.35,
                vx: 300 * e.facing,
                life: 2.2,
                dmg: e.dmg,
              ),
            );
          } else if (sameLane &&
              dx.abs() < reach * 1.15 &&
              (p.alt - e.alt).abs() < h * 1.1) {
            hurtPlayer(state, e.dmg, e.x);
          }
        }
        if (e.atkT >= dur) {
          e.state = 'move';
          e.atkCd = 1.2 + rnd() * 1.2;
        }
        continue;
      }
      e.atkCd -= dt;
      if (d.kind != 'turret') {
        e.laneF += (p.laneF - e.laneF) * math.min(1, dt * 1.6);
        e.lane = depthBand(e.laneF);
      }
      if (d.kind == 'floater') {
        e.alt = e.baseAlt + math.sin(e.t * 2) * 22;
        if (run.physics == 'land') e.alt = math.max(e.alt, 70);
        if (tdx.abs() > reach * 0.8) {
          e.x += sign(tdx) * d.speed * dt;
        } else {
          e.alt += (p.alt + 30 - e.alt) * math.min(1, dt * 2);
        }
      } else if (d.kind == 'turret') {
        // stationary
      } else if (d.kind == 'spitter') {
        if (tdx.abs() > 360) e.x += sign(tdx) * d.speed * dt;
      } else {
        final spd = d.speed;
        if (tdx.abs() > reach * 0.7) e.x += sign(tdx) * spd * dt;
        if (run.physics != 'land') {
          e.alt += (p.alt - e.alt) * math.min(1, dt * 0.8);
        }
      }
      // Attack decision
      final inRange = d.kind == 'spitter'
          ? sameLane && dx.abs() < 420
          : sameLane && dx.abs() < reach;
      if (inRange && e.atkCd <= 0 && run.lure == null) {
        e.state = 'attack';
        e.atkT = 0;
        e.struck = false;
      }
      // Turret contact damage
      if (d.kind == 'turret' &&
          sameLane &&
          dx.abs() < h * 0.45 &&
          (p.alt - e.alt).abs() < h * 0.6) {
        hurtPlayer(state, e.dmg * 0.5, e.x, true);
      }
    }
    run.enemies = run.enemies
        .where((e) => !e.dead && e.x > run.camX - run.viewW)
        .toList();
    final lure = run.lure;
    if (lure != null) {
      lure.t += dt;
      if (lure.t >= lure.life) {
        addFx(
          run,
          'FX_COMMON',
          'lumi_ult',
          lure.x,
          lure.lane.toDouble(),
          60,
          scale: 0.5,
        );
        areaHit(state, 2.0, 170, x: lure.x);
        run.lure = null;
      }
    }
  }

  void _updateCompanion(GameState state, double dt) {
    final run = state.run!;
    final c = run.companion;
    if (c == null) return;
    c.t += dt;
    final p = run.player;
    c.x += (p.x - p.facing * heroH(state) * 0.8 - c.x) * math.min(1, dt * 4);
    c.laneF += (p.laneF - c.laneF) * math.min(1, dt * 8);
    c.lane = p.lane;
    if (!c.fired && c.t > c.dur * 0.4) {
      c.fired = true;
      c.facing = p.facing;
      triggerSkill(state, chars[c.char]!.assist, c);
    }
    if (c.t > c.dur + 0.3) run.companion = null;
  }

  void _updateProjectiles(GameState state, double dt) {
    final run = state.run!;
    final p = run.player;
    for (final pr in List.of(run.projectiles)) {
      pr.t += dt;
      pr.life -= dt;
      pr.x += pr.vx * dt;
      if (pr.friendly) {
        for (final e in List.of(run.enemies)) {
          if (!e.dead &&
              (e.laneF - pr.lane).abs() < 0.5 &&
              (e.x - pr.x).abs() < 50 &&
              !pr.hitIds.contains('${e.id}')) {
            pr.hitIds.add('${e.id}');
            damageEnemy(state, e, p.stats.atk * pr.mult, Src(skill: true));
          }
        }
        final b = run.boss;
        if (b != null &&
            !b.dead &&
            (b.x - pr.x).abs() < bossH(b) * 0.35 &&
            !pr.hitIds.contains('boss')) {
          pr.hitIds.add('boss');
          damageBoss(state, p.stats.atk * pr.mult);
          pr.life = 0;
        }
      } else {
        final h = heroH(state);
        if ((p.laneF - pr.lane).abs() < 0.5 &&
            (p.x - pr.x).abs() < h * 0.35 &&
            (p.alt + h * 0.3 - pr.alt).abs() < h * 0.6) {
          if (p.shield > 0) {
            pr.vx *= -1.3;
            pr.friendly = true;
            pr.hitIds = {};
            pr.mult = 1.5;
          } else if (p.iframes <= 0 && p.dash <= 0) {
            hurtPlayer(state, pr.dmg, pr.x);
            pr.life = 0;
          }
        }
      }
    }
    run.projectiles.removeWhere((pr) => pr.life <= 0);
  }

  void _updatePickups(GameState state, double dt) {
    final run = state.run!;
    final p = run.player;
    final save = state.save;
    final h = heroH(state);
    for (final k in run.pickups) {
      if (k.taken) continue;
      if ((k.depth - p.laneF).abs() < 0.5 &&
          (k.x - p.x).abs() < h * 0.5 &&
          (k.alt - p.alt).abs() < h * 0.8) {
        k.taken = true;
        if (k.kind == 'amber') {
          save.ambers[k.key!] = true;
          toast(run, 'Fosil Amber ditemukan!');
          audio.play('win');
          haptic(const [20, 30, 20]);
          onEvent('amber');
        } else if (k.kind == 'heart') {
          final n = p.maxHp * 0.25;
          healPlayer(run, n);
          addText(
            run,
            '+${jsRound(n).toInt()}',
            p.x,
            p.laneF,
            p.alt + h,
            const Color(0xFF7DFF9A),
            true,
          );
          addFx(
            run,
            'FX_COMMON',
            'dna_burst',
            p.x,
            p.laneF,
            p.alt + h * 0.4,
            scale: 0.5,
          );
          audio.play('pickup');
        } else if (k.kind == 'telur_purba') {
          save.eggs[k.key!] = true;
          toast(run, 'Telur Purba ditemukan! (${save.eggs.length})');
          audio.play('win');
          dropOrb(run, 'gold', k.x, depthBand(k.depth), k.alt);
          onEvent('amber');
        } else {
          final n = k.kind == 'egg' ? 2 : 1;
          for (var i = 0; i < n; i++) {
            dropOrb(run, 'green', k.x, depthBand(k.depth), k.alt);
          }
          gainBiomass(state, k.kind == 'egg' ? 5 : 2);
          if (p.act == null) startAct(state, 'eat');
          audio.play('eat');
        }
      }
    }
    // DNA orbs pop out then home into the player.
    for (final o in run.orbs) {
      o.t += dt;
      if (o.t < 0.35) {
        o.x += o.vx * dt;
        o.alt += o.vy * dt;
        o.vy -= 500 * dt;
      } else {
        final tx = p.x;
        final ta = p.alt + h * 0.5;
        final k = math.min(1.0, dt * (6 + o.t * 10));
        o.x += (tx - o.x) * k;
        o.alt += (ta - o.alt) * k;
        o.lane = p.lane;
        if ((tx - o.x).abs() < 14 && (ta - o.alt).abs() < 18) {
          o.done = true;
          save.dna[o.color] = (save.dna[o.color] ?? 0) + 1;
          run.stats.dna[o.color] = (run.stats.dna[o.color] ?? 0) + 1;
          run.dnaPulse = 0.25;
          audio.play('dna', 0.03);
        }
      }
    }
    run.orbs.removeWhere((o) => o.done);
    if (run.dnaPulse > 0) run.dnaPulse -= dt;
  }

  void _updateFx(GameState state, double dt) {
    final run = state.run!;
    for (final f in run.fx) {
      f.t += dt;
      if (f.follow == 'player') {
        f.x = run.player.x;
        f.lane = run.player.laneF;
        f.alt = run.player.alt;
      }
    }
    run.fx.removeWhere((f) => f.t >= f.dur);
    for (final t in run.texts) {
      t.t += dt;
    }
    run.texts.removeWhere((t) => t.t >= 0.9);
  }

  // ---------------------------------------------------------------- waves
  void _updateWave(GameState state, double dt) {
    final run = state.run!;
    final w = run.wave!;
    final alive = run.enemies.where((e) => !e.dead).length;
    if (w.active && alive == 0) {
      w.active = false;
      w.t = 2;
      healPlayer(run, run.player.maxHp * 0.15);
      toast(run, 'Gelombang ${w.n} selesai!');
      audio.play('pickup');
    }
    if (!w.active) {
      w.t -= dt;
      if (w.t <= 0) {
        w.n++;
        w.active = true;
        final pool = <String>[];
        for (var i = 0; i <= state.save.unlocked; i++) {
          pool.addAll(areas[i].enemies);
        }
        final count = 2 + (w.n * 1.4).floor();
        for (var i = 0; i < count; i++) {
          final side = i % 2 == 0 ? 1 : -1;
          final type = pool[(rnd() * pool.length).floor()];
          spawnEnemy(
            run,
            type,
            run.camX + side * (run.viewW * 0.55 + i * 30) + run.viewW * 0.18,
            (rnd() * 3).floor(),
            hpMul: 1 + w.n * 0.12,
            alpha: w.n > 4 && rnd() < 0.15,
          );
        }
        toast(run, 'Gelombang ${w.n}', 1.4);
      }
    }
  }
}
