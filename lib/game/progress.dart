// Player progress: the saved, versioned record of eras, parts, DNA and
// collections, plus the stat math derived from it.
import 'dart:convert';
import 'dart:math' as math;

import 'data.dart';

class Save {
  int v = 1;
  String char = 'kora';
  String companion = 'lumi';
  int era = 1;
  int unlocked = 0; // highest area index the map allows
  Map<String, bool> beaten = {};
  Map<String, int> dna = {'red': 0, 'green': 0, 'blue': 0, 'gold': 0};
  int biomass = 0;
  int level = 1;
  Map<String, bool> owned = {};
  Map<String, String> equip = {};
  Map<String, bool> ambers = {};
  Map<String, bool> echoes = {};
  Map<String, int> codex = {};
  int bestWave = 0;
  List<String> endings = [];
  Map<String, bool> bosses = {};
  Map<String, bool> eggs = {};
  int rushBest = 0;
  Map<String, double> checkpoint = {}; // areaId -> x of the last nest touched
  bool started = false;

  Map<String, dynamic> toJson() => {
    'v': v,
    'char': char,
    'companion': companion,
    'era': era,
    'unlocked': unlocked,
    'beaten': beaten,
    'dna': dna,
    'biomass': biomass,
    'level': level,
    'owned': owned,
    'equip': equip,
    'ambers': ambers,
    'echoes': echoes,
    'codex': codex,
    'bestWave': bestWave,
    'endings': endings,
    'bosses': bosses,
    'eggs': eggs,
    'rushBest': rushBest,
    'checkpoint': checkpoint,
    'started': started,
  };

  /// Deep copy (the JS `JSON.parse(JSON.stringify(save))`).
  Save copy() => _assign(Save(), jsonDecode(jsonEncode(toJson())) as Map);
}

Save newSave() => Save();

Map<String, T>? _map<T>(dynamic raw, T? Function(dynamic) conv) {
  if (raw is! Map) return null;
  final out = <String, T>{};
  for (final e in raw.entries) {
    final c = conv(e.value);
    if (c != null) out[e.key.toString()] = c;
  }
  return out;
}

bool? _bool(dynamic v) => v is bool ? v : null;
int? _int(dynamic v) => v is num ? v.toInt() : null;
double? _dbl(dynamic v) => v is num ? v.toDouble() : null;
String? _str(dynamic v) => v is String ? v : null;

Save _assign(Save s, Map raw) {
  s.char = _str(raw['char']) ?? s.char;
  s.companion = _str(raw['companion']) ?? s.companion;
  s.era = _int(raw['era']) ?? s.era;
  s.unlocked = _int(raw['unlocked']) ?? s.unlocked;
  s.beaten = _map<bool>(raw['beaten'], _bool) ?? s.beaten;
  final dna = _map<int>(raw['dna'], _int);
  if (dna != null) s.dna = {'red': 0, 'green': 0, 'blue': 0, 'gold': 0, ...dna};
  s.biomass = _int(raw['biomass']) ?? s.biomass;
  s.level = _int(raw['level']) ?? s.level;
  s.owned = _map<bool>(raw['owned'], _bool) ?? s.owned;
  s.equip = _map<String>(raw['equip'], _str) ?? s.equip;
  s.ambers = _map<bool>(raw['ambers'], _bool) ?? s.ambers;
  s.echoes = _map<bool>(raw['echoes'], _bool) ?? s.echoes;
  s.codex = _map<int>(raw['codex'], _int) ?? s.codex;
  s.bestWave = _int(raw['bestWave']) ?? s.bestWave;
  if (raw['endings'] is List) {
    s.endings = (raw['endings'] as List).whereType<String>().toList();
  }
  s.bosses = _map<bool>(raw['bosses'], _bool) ?? s.bosses;
  s.eggs = _map<bool>(raw['eggs'], _bool) ?? s.eggs;
  s.rushBest = _int(raw['rushBest']) ?? s.rushBest;
  s.checkpoint = _map<double>(raw['checkpoint'], _dbl) ?? s.checkpoint;
  s.started = _bool(raw['started']) ?? s.started;
  return s;
}

Save sanitizeSave(dynamic raw) {
  final s = newSave();
  if (raw is! Map || raw['v'] != 1) return s;
  _assign(s, raw);
  if (!chars.containsKey(s.char)) s.char = 'kora';
  if (!chars.containsKey(s.companion) || s.companion == s.char) {
    s.companion = chars.keys.firstWhere((c) => c != s.char);
  }
  s.era = math.max(1, math.min(5, s.era));
  s.unlocked = math.max(0, math.min(areas.length - 1, s.unlocked));
  for (final c in dnaColors) {
    s.dna[c] = math.max(0, s.dna[c] ?? 0);
  }
  // Migrate older saves (5-area map): bosses by id, unlocked from beaten areas.
  for (final a in areas) {
    if (s.beaten[a.id] == true) s.bosses[a.boss] = true;
  }
  var unlocked = 0;
  for (var i = 0; i < areas.length; i++) {
    if (s.beaten[areas[i].id] == true) {
      unlocked = math.max(unlocked, math.min(areas.length - 1, i + 1));
    }
  }
  s.unlocked = unlocked;
  return s;
}

bool slotOpen(Save save, String slotId) {
  final slot = slots.where((s) => s.id == slotId);
  return (slot.isEmpty ? 9 : slot.first.era) <= save.era;
}

Set<String> equippedTags(Save save) {
  final tags = <String>{};
  for (final e in save.equip.entries) {
    final tag = parts[e.value]?.tag;
    if (slotOpen(save, e.key) && tag != null) tags.add(tag);
  }
  return tags;
}

bool hasPart(Save save, String id) => save.equip.values.contains(id);
bool hasLight(Save save) =>
    save.char == 'lumi' ||
    save.equip.values.any((id) => parts[id]?.light ?? false);

String _bossShort(String id) => bosses[id]!.name.split(',')[0];

// What still blocks entering an area: a list of short reasons (empty = open).
List<String> areaBlockers(Save save, int idx) {
  final a = areas[idx];
  final out = <String>[];
  if (idx > save.unlocked) {
    out.add(idx > 0 ? 'Kalahkan ${_bossShort(areas[idx - 1].boss)}' : '');
  }
  if (a.reqBosses != null) {
    for (final b in a.reqBosses!) {
      if (save.bosses[b] != true) out.add('Kalahkan ${_bossShort(b)}');
    }
  }
  final requiredAmber = a.reqAmber;
  if (requiredAmber != null &&
      save.beaten[a.id] != true &&
      (save.checkpoint[a.id] ?? 0) <= 0) {
    final collected = save.ambers.values.where((found) => found).length;
    if (collected < requiredAmber) out.add('$requiredAmber Fosil Amber');
  }
  if (a.layer == 4 && save.era < 4) out.add('Era Darat');
  final tags = equippedTags(save);
  for (final t in a.req) {
    if (!tags.contains(t)) out.add('Pasang ${tagName[t]}');
  }
  return out.where((s) => s.isNotEmpty).toSet().toList();
}

bool codexComplete(Save save) =>
    enemies.keys.every((e) => (save.codex[e] ?? 0) > 0);

int levelNeed(int lvl) => 18 + lvl * 14;

class Stats {
  final int maxHp;
  final double atk, def, spd, crit, reach, regen, jump, heroH;
  final String? effect;
  const Stats({
    required this.maxHp,
    required this.atk,
    required this.def,
    required this.spd,
    required this.crit,
    required this.reach,
    required this.regen,
    required this.jump,
    required this.effect,
    required this.heroH,
  });
}

int _jsRoundInt(double v) => (v + 0.5).floor();

Stats computeStats(Save save, [String? charId]) {
  final c = chars[charId ?? save.char]!;
  final e = save.era - 1;
  final mod = <String, double>{
    'hp': 0,
    'atk': 0,
    'def': 0,
    'spd': 0,
    'crit': 0,
    'reach': 0,
    'regen': 0,
    'jump': 0,
  };
  String? effect;
  for (final entry in save.equip.entries) {
    final p = parts[entry.value];
    if (p == null || !slotOpen(save, entry.key)) continue;
    for (final s in p.stats.entries) {
      mod[s.key] = (mod[s.key] ?? 0) + s.value;
    }
    if (p.effect != null) effect = p.effect;
  }
  final lvl = 1 + (save.level - 1) * 0.06;
  return Stats(
    maxHp: _jsRoundInt(c.baseHp * (1 + 0.65 * e) * lvl * (1 + mod['hp']!)),
    atk: c.baseAtk * (1 + 0.55 * e) * lvl * (1 + mod['atk']!),
    def: math.min(0.6, c.baseDef + mod['def']!),
    spd: 1 + mod['spd']!,
    crit: 0.06 + mod['crit']!,
    reach: 1 + mod['reach']!,
    regen: mod['regen']!,
    jump: 1 + mod['jump']!,
    effect: effect,
    heroH: 600 * eraSize[e],
  );
}

bool canAfford(Save save, Map<String, int>? cost) {
  if (cost == null) return false;
  return cost.entries.every((e) => (save.dna[e.key] ?? 0) >= e.value);
}
