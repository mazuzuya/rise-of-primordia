// All game content as plain data, following the GDD: 5 layers, 20 areas +
// Retakan Waktu, 25 enemies, 15 mini bosses, 6 bosses, 31 body parts and the
// 14-creature roster. Systems read these tables; new content is data only.
import 'dart:math' as math;
import 'dart:ui' show Color;

const dnaColors = ['red', 'green', 'blue', 'gold'];
const dnaNames = {
  'red': 'Merah',
  'green': 'Hijau',
  'blue': 'Biru',
  'gold': 'Emas',
};

class Era {
  final int n;
  final String name;
  const Era(this.n, this.name);
}

const eras = [
  Era(1, 'Era Sel'),
  Era(2, 'Era Laut'),
  Era(3, 'Era Pesisir'),
  Era(4, 'Era Darat'),
  Era(5, 'Era Langit'),
];
const eraSize = [0.17, 0.2, 0.22, 0.24, 0.27];

class Layer {
  final int id;
  final String name;
  const Layer(this.id, this.name);
}

const layers = [
  Layer(1, 'Laut Dalam'),
  Layer(2, 'Laut Dangkal'),
  Layer(3, 'Pesisir dan Rawa'),
  Layer(4, 'Daratan'),
  Layer(5, 'Langit'),
  Layer(6, 'Tersembunyi'),
  Layer(7, 'Bumi Retak'),
  Layer(8, 'Inti Komet'),
];

/// Babak 2 (Hujan Meteor) starts at this layer.
const act2Layer = 7;

class SkillDef {
  final String id;
  final String name;
  final double cd;
  const SkillDef(this.id, this.name, this.cd);
}

const organSkills = {
  'kelenjar_panas': SkillDef('vira_terkam', 'Semburan Panas', 10),
  'kantung_racun': SkillDef('kora_duri', 'Sebar Racun', 9),
  'organ_listrik': SkillDef('lumi_kilat', 'Sambaran Organ', 11),
  'organ_gas': SkillDef('lumi_aura', 'Daya Apung', 12),
};

class CharDef {
  final String name, title, role, dna, passive, short, assist, unlock;
  final Color color;
  final double baseHp, baseAtk, baseDef;
  final List<SkillDef> skills;
  final String ultId, ultName;
  const CharDef({
    required this.name,
    required this.title,
    required this.role,
    required this.color,
    required this.dna,
    required this.baseHp,
    required this.baseAtk,
    required this.baseDef,
    required this.passive,
    required this.short,
    required this.skills,
    required this.ultId,
    required this.ultName,
    required this.assist,
    required this.unlock,
  });
}

// Playable lineages.
const chars = <String, CharDef>{
  'vira': CharDef(
    name: 'Vira',
    title: 'Si Gigi Purba',
    role: 'Penyerang',
    color: Color(0xFFE2483D),
    dna: 'red',
    baseHp: 100,
    baseAtk: 15,
    baseDef: 0,
    passive: 'Setiap gigitan memulihkan HP',
    short: 'Gigitan memulihkan HP',
    skills: [
      SkillDef('vira_terkam', 'Terkam', 5),
      SkillDef('vira_gigitan', 'Gigitan Robek', 7),
      SkillDef('vira_raungan', 'Raungan Gentar', 12),
    ],
    ultId: 'vira_ult',
    ultName: 'Rahang Purba',
    assist: 'vira_gigitan',
    unlock: 'Gratis di awal',
  ),
  'kora': CharDef(
    name: 'Kora',
    title: 'Perisai Karang',
    role: 'Tank',
    color: Color(0xFF3FB56F),
    dna: 'green',
    baseHp: 145,
    baseAtk: 11,
    baseDef: 0.1,
    passive: 'Damage masuk -20% saat diam',
    short: 'Lebih tahan saat diam',
    skills: [
      SkillDef('kora_gulung', 'Gulung Cangkang', 5),
      SkillDef('kora_duri', 'Duri Balik', 8),
      SkillDef('kora_pantul', 'Pantulan', 11),
    ],
    ultId: 'kora_ult',
    ultName: 'Benteng Terumbu',
    assist: 'kora_gulung',
    unlock: 'Gratis di awal',
  ),
  'lumi': CharDef(
    name: 'Lumi',
    title: 'Cahaya Abyss',
    role: 'Kontrol',
    color: Color(0xFF38C6E8),
    dna: 'blue',
    baseHp: 110,
    baseAtk: 12,
    baseDef: 0,
    passive: 'Melihat jelas di area gelap',
    short: 'Melihat di gua gelap',
    skills: [
      SkillDef('lumi_kilat', 'Kilat Silau', 6),
      SkillDef('lumi_umpan', 'Umpan Cahaya', 9),
      SkillDef('lumi_aura', 'Aura Pulih', 14),
    ],
    ultId: 'lumi_ult',
    ultName: 'Supernova Laut',
    assist: 'lumi_kilat',
    unlock: 'Gratis di awal',
  ),
};
const charIds = ['vira', 'kora', 'lumi'];

class RosterDef {
  final String id, name, title, role, icon, cell, unlock;
  final String? by;
  final int? eggs;
  final bool codex;
  const RosterDef(
    this.id,
    this.name,
    this.title,
    this.role,
    this.icon,
    this.cell,
    this.unlock, {
    this.by,
    this.eggs,
    this.codex = false,
  });
}

// The other 11 lineages of the GDD, with unlock rules.
const rosterExtra = [
  RosterDef(
    'zetra',
    'Zetra',
    'Belut Petir',
    'Penyerang area',
    'ICONS_SKILLS_A',
    'zetra_ult',
    'Kalahkan Anemora',
    by: 'anemora',
  ),
  RosterDef(
    'tox',
    'Tox',
    'Pembawa Bisa',
    'Damage berkala',
    'ICONS_SKILLS_A',
    'tox_ult',
    'Kalahkan Ratu Katak Bisa',
    by: 'ratu_katak',
  ),
  RosterDef(
    'gruma',
    'Gruma',
    'Raksasa Pengunyah',
    'Tank berat',
    'ICONS_SKILLS_A',
    'gruma_ult',
    'Kalahkan Tanduk Pemimpin',
    by: 'tanduk_pemimpin',
  ),
  RosterDef(
    'skiv',
    'Skiv',
    'Penyelinap Bunglon',
    'Pembunuh senyap',
    'ICONS_SKILLS_A',
    'skiv_ult',
    'Kumpulkan 5 Telur Purba',
    eggs: 5,
  ),
  RosterDef(
    'pyra',
    'Pyra',
    'Anak Kawah',
    'Penyerang api',
    'ICONS_SKILLS_B',
    'pyra_ult',
    'Kalahkan Ignivora',
    by: 'ignivora',
  ),
  RosterDef(
    'aeris',
    'Aeris',
    'Penguasa Angin',
    'Jarak jauh',
    'ICONS_SKILLS_B',
    'aeris_ult',
    'Kalahkan Burung Teror Kabut',
    by: 'burung_teror',
  ),
  RosterDef(
    'myco',
    'Myco',
    'Simbion Jamur',
    'Pemanggil',
    'ICONS_SKILLS_B',
    'myco_ult',
    'Kumpulkan 10 Telur Purba',
    eggs: 10,
  ),
  RosterDef(
    'kraga',
    'Kraga',
    'Tentakel Dalam',
    'Penarik',
    'ICONS_SKILLS_B',
    'kraga_ult',
    'Kalahkan Karkinos',
    by: 'karkinos',
  ),
  RosterDef(
    'ferro',
    'Ferro',
    'Sisik Logam',
    'Penembak',
    'ICONS_SKILLS_C',
    'ferro_ult',
    'Kalahkan Gulgara',
    by: 'gulgara',
  ),
  RosterDef(
    'prima',
    'Prima',
    'Sel Pertama',
    'Serba bisa (rahasia)',
    'ICONS_SKILLS_C',
    'prima_ult',
    'Kodeks Spesies 100%',
    codex: true,
  ),
  RosterDef(
    'nox',
    'Nox',
    'Mutan Komet',
    'Kegelapan (rahasia)',
    'ICONS_SKILLS_C',
    'nox_ult',
    'Kalahkan Sang Komet Hidup',
    by: 'komet',
  ),
  RosterDef(
    'vesta',
    'Vesta',
    'Pemakan Bangkai',
    'Bertahan (Babak 2)',
    '',
    'VESTA',
    'Kalahkan Mutagor',
    by: 'mutagor',
  ),
  RosterDef(
    'eon',
    'Eon',
    'Penjaga Zaman',
    'Serba bisa (rahasia)',
    '',
    'EON',
    'Kalahkan Penghapus Zaman',
    by: 'penghapus',
  ),
];

// One representative era per non-playable lineage for the animated roster.
const rosterPreviews = {
  'zetra': 'ZETRA_E2',
  'tox': 'TOX_E3',
  'gruma': 'GRUMA_E4',
  'skiv': 'SKIV_E3',
  'pyra': 'PYRA_E4',
  'aeris': 'AERIS_E3',
  'myco': 'MYCO_E4',
  'kraga': 'KRAGA_E2',
  'ferro': 'FERRO_E4',
  'prima': 'PRIMA_E1',
  'nox': 'NOX_E5',
  'vesta': 'VESTA_E3',
  'eon': 'EON_E5',
};

class SlotDef {
  final String id, name;
  final int era;
  const SlotDef(this.id, this.name, this.era);
}

const slots = [
  SlotDef('badan', 'Badan / Cangkang', 1),
  SlotDef('penggerak', 'Penggerak', 1),
  SlotDef('kepala', 'Kepala / Rahang', 2),
  SlotDef('mata', 'Mata / Sensor', 2),
  SlotDef('ekor', 'Ekor', 2),
  SlotDef('napas', 'Pernapasan', 3),
  SlotDef('kaki', 'Kaki', 3),
  SlotDef('organ', 'Organ khusus', 4),
  SlotDef('mahkota', 'Mahkota', 5),
];

class PartDef {
  final String icon, name, slot, desc;
  final Map<String, int>? cost; // null = reward only
  final Map<String, double> stats;
  final String? tag; // what a gate checks
  final bool light;
  final String? effect;
  const PartDef(
    this.icon,
    this.name,
    this.slot,
    this.cost,
    this.stats,
    this.desc, {
    this.tag,
    this.light = false,
    this.effect,
  });
  int get era => slots.firstWhere((s) => s.id == slot).era;
}

const _p1 = 'ICONS_PARTS';
const _p2 = 'ICONS_PARTS2';
const parts = <String, PartDef>{
  'membran_elastis': PartDef(
    _p1,
    'Membran Elastis',
    'badan',
    {'green': 6},
    {'hp': 0.15},
    'Tahan panas, tembus selaput',
    tag: 'membran',
  ),
  'cangkang_spiral': PartDef(
    _p1,
    'Cangkang Spiral',
    'badan',
    {'green': 16},
    {'def': 0.15, 'hp': 0.2},
    'Pertahanan tebal',
  ),
  'kulit_batu': PartDef(
    _p2,
    'Kulit Batu',
    'badan',
    {'green': 12},
    {'def': 0.12},
    'Kebal gas racun rawa',
    tag: 'tahan_racun',
  ),
  'sisik_logam': PartDef(
    _p2,
    'Sisik Logam',
    'badan',
    {'green': 20, 'gold': 2},
    {'def': 0.22},
    'Zirah sisik paling keras',
  ),
  'sirip_arus': PartDef(
    _p1,
    'Sirip Arus',
    'penggerak',
    {'blue': 6},
    {'spd': 0.18},
    'Sirip renang cepat',
    tag: 'sirip',
  ),
  'sirip_kelp': PartDef(
    _p2,
    'Sirip Kelp',
    'penggerak',
    null,
    {'spd': 0.25},
    'Hadiah Anemora. Melawan arus kuat',
    tag: 'sirip_kuat',
  ),
  'sayap_serangga': PartDef(_p2, 'Sayap Serangga', 'penggerak', null, {
    'spd': 0.2,
    'jump': 0.3,
  }, 'Hadiah Capung Raja. Meluncur pendek'),
  'sayap_purba': PartDef(
    _p1,
    'Sayap Purba',
    'penggerak',
    null,
    {'spd': 0.3},
    'Hadiah Ignivora. Terbang di langit',
    tag: 'sayap',
  ),
  'rahang_penghancur': PartDef(
    _p1,
    'Rahang Penghancur',
    'kepala',
    {'red': 10},
    {'atk': 0.2},
    'Memecah kristal, tembus duri',
    tag: 'rahang',
  ),
  'rahang_penjepit': PartDef(_p2, 'Rahang Penjepit', 'kepala', null, {
    'atk': 0.32,
  }, 'Hadiah Buaya Akar. Gigitan maut'),
  'tanduk_penyeruduk': PartDef(
    _p1,
    'Tanduk Penyeruduk',
    'kepala',
    {'green': 18},
    {'atk': 0.28},
    'Dash menyeruduk musuh',
  ),
  'capit_penjepit': PartDef(_p2, 'Capit Penjepit', 'kepala', null, {
    'atk': 0.22,
    'def': 0.05,
  }, 'Hadiah Kepiting Pengintai'),
  'antena_sensor': PartDef(
    _p2,
    'Antena Sensor',
    'mata',
    {'blue': 8},
    {'crit': 0.08},
    'Merasakan jalan di kegelapan',
    tag: 'sensor',
  ),
  'mata_abyss': PartDef(
    _p1,
    'Mata Abyss',
    'mata',
    null,
    {'crit': 0.18},
    'Hadiah Pemancing Abyss. Gua gelap jadi terang',
    tag: 'sensor',
    light: true,
  ),
  'bioluminesensi': PartDef(
    _p2,
    'Bioluminesensi',
    'mata',
    {'blue': 14},
    {'crit': 0.1},
    'Tubuh bercahaya di area gelap',
    tag: 'sensor',
    light: true,
  ),
  'ekor_cambuk': PartDef(
    _p1,
    'Ekor Cambuk',
    'ekor',
    {'red': 8, 'blue': 4},
    {'atk': 0.1, 'reach': 0.3},
    'Jangkauan serangan lebih jauh',
  ),
  'ekor_penyeimbang': PartDef(
    _p2,
    'Ekor Penyeimbang',
    'ekor',
    {'green': 12},
    {'spd': 0.08},
    'Meniti tebing berangin',
    tag: 'seimbang',
  ),
  'paru_purba': PartDef(
    _p1,
    'Paru Purba',
    'napas',
    null,
    {'hp': 0.3, 'regen': 1},
    'Hadiah Karkinos. Keluar dari air',
    tag: 'paru',
  ),
  'insang': PartDef(
    _p2,
    'Insang',
    'napas',
    {'blue': 8},
    {'regen': 1},
    'Pulih perlahan',
  ),
  'kaki_depan': PartDef(
    _p2,
    'Kaki Depan',
    'kaki',
    {'green': 10},
    {'spd': 0.05},
    'Memanjat akar bakau',
    tag: 'kaki_depan',
  ),
  'kaki_lebar': PartDef(
    _p1,
    'Kaki Lebar',
    'kaki',
    {'green': 12},
    {'spd': 0.08},
    'Menyeberangi lumpur hisap',
    tag: 'kaki_lebar',
  ),
  'kaki_lari': PartDef(
    _p2,
    'Kaki Lari',
    'kaki',
    {'red': 12},
    {'spd': 0.25},
    'Berlari di sabana luas',
    tag: 'kaki_lari',
  ),
  'cakar_panjat': PartDef(
    _p1,
    'Cakar Panjat',
    'kaki',
    {'red': 14},
    {'atk': 0.1, 'spd': 0.12},
    'Memanjat tebing',
    tag: 'panjat',
  ),
  'cakar_penggali': PartDef(
    _p2,
    'Cakar Penggali',
    'kaki',
    {'green': 14},
    {'atk': 0.08},
    'Menggali jalan bawah tanah',
    tag: 'gali',
  ),
  'kaki_belakang': PartDef(_p1, 'Kaki Belakang', 'kaki', null, {
    'spd': 0.22,
    'jump': 0.2,
  }, 'Hadiah Gulgara. Lari dan lompat kuat'),
  'kelenjar_panas': PartDef(
    _p1,
    'Kelenjar Panas',
    'organ',
    {'red': 12, 'green': 8},
    {'def': 0.05},
    'Tahan lava, serangan membakar',
    tag: 'panas',
    effect: 'burn',
  ),
  'kantung_racun': PartDef(
    _p1,
    'Kantung Racun',
    'organ',
    {'red': 10, 'green': 6},
    {'atk': 0.05},
    'Serangan meracuni (tumpuk 5)',
    effect: 'poison',
  ),
  'organ_listrik': PartDef(
    _p1,
    'Organ Listrik',
    'organ',
    {'blue': 16},
    {'atk': 0.12},
    'Menembus badai, menyetrum',
    tag: 'listrik',
    effect: 'shock',
  ),
  'organ_gas': PartDef(_p2, 'Organ Gas Melayang', 'organ', null, {
    'jump': 0.4,
    'spd': 0.1,
  }, 'Hadiah Ubur Langit. Melayang ringan'),
  'mahkota_puncak': PartDef(_p2, 'Mahkota Puncak', 'mahkota', null, {
    'atk': 0.25,
    'hp': 0.25,
  }, 'Hadiah Omega Apex'),
  'mahkota_komet': PartDef(_p2, 'Mahkota Komet', 'mahkota', null, {
    'atk': 0.4,
  }, 'Hadiah Sang Komet Hidup'),
};

const gateFx = {
  'membran': 'gate_membrane',
  'sensor': 'gate_membrane',
  'sirip': 'gate_membrane',
  'sirip_kuat': 'gate_crystal',
  'rahang': 'gate_crystal',
  'paru': 'gate_mud',
  'kaki_depan': 'gate_mud',
  'tahan_racun': 'gate_mud',
  'kaki_lebar': 'gate_mud',
  'kaki_lari': 'gate_mud',
  'gali': 'gate_mud',
  'panjat': 'gate_cloud',
  'seimbang': 'gate_cloud',
  'panas': 'gate_lava',
  'sayap': 'gate_cloud',
  'listrik': 'gate_cloud',
};
const tagName = {
  'membran': 'Membran Elastis',
  'sensor': 'Sensor (Antena/Mata)',
  'sirip': 'Sirip',
  'sirip_kuat': 'Sirip Kelp',
  'rahang': 'Rahang Penghancur',
  'paru': 'Paru Purba',
  'kaki_depan': 'Kaki Depan',
  'tahan_racun': 'Kulit Batu',
  'kaki_lebar': 'Kaki Lebar',
  'kaki_lari': 'Kaki Lari',
  'gali': 'Cakar Penggali',
  'panjat': 'Cakar Panjat',
  'seimbang': 'Ekor Penyeimbang',
  'panas': 'Kelenjar Panas',
  'sayap': 'Sayap Purba',
  'listrik': 'Organ Listrik',
};

// kind: chaser | floater | turret | spitter | tank. dna = drop colour.
class EnemyDef {
  final String name, sheet, kind, dna, fact;
  final double hp, dmg, speed, size;
  final bool thorns, drain, float;
  const EnemyDef(
    this.name,
    this.sheet,
    this.kind,
    this.hp,
    this.dmg,
    this.speed,
    this.size,
    this.dna,
    this.fact, {
    this.thorns = false,
    this.drain = false,
    this.float = false,
  });
}

const enemies = <String, EnemyDef>{
  'sel_pemangsa': EnemyDef(
    'Sel Pemangsa',
    'ENEMIES_A',
    'chaser',
    24,
    7,
    85,
    0.62,
    'red',
    'Mengejar lurus lalu menempel. Lemah terhadap dash.',
  ),
  'ubur_sengat': EnemyDef(
    'Ubur Sengat',
    'ENEMIES_A',
    'floater',
    30,
    9,
    45,
    0.72,
    'blue',
    'Melayang naik turun, tentakel menyetrum.',
  ),
  'cacing_tabung': EnemyDef(
    'Cacing Tabung',
    'ENEMIES_C',
    'spitter',
    34,
    9,
    0,
    0.7,
    'green',
    'Diam di dasar, menyembur panas. Pindah lajur.',
  ),
  'udang_kilat': EnemyDef(
    'Udang Kilat',
    'ENEMIES_C',
    'chaser',
    22,
    8,
    160,
    0.55,
    'blue',
    'Sangat cepat, kabur setelah menyerang.',
  ),
  'ikan_pemancing': EnemyDef(
    'Ikan Pemancing Kecil',
    'ENEMIES_C',
    'chaser',
    30,
    10,
    70,
    0.6,
    'red',
    'Cahaya umpan memancing ke jebakan.',
  ),
  'ikan_gergaji': EnemyDef(
    'Ikan Gigi Gergaji',
    'ENEMIES_A',
    'chaser',
    26,
    8,
    110,
    0.6,
    'red',
    'Menyerbu berkelompok. Lemah terhadap serangan area.',
  ),
  'bulu_babi': EnemyDef(
    'Bulu Babi Duri',
    'ENEMIES_A',
    'turret',
    46,
    10,
    0,
    0.62,
    'green',
    'Memantulkan gigitan. Pecahkan dengan Rahang Penghancur.',
    thorns: true,
  ),
  'belut_karang': EnemyDef(
    'Belut Karang',
    'ENEMIES_C',
    'chaser',
    34,
    11,
    95,
    0.75,
    'red',
    'Bersembunyi lalu menyergap.',
  ),
  'penyu_batu': EnemyDef(
    'Penyu Cangkang Batu',
    'ENEMIES_C',
    'tank',
    70,
    11,
    40,
    0.72,
    'green',
    'Tahan banting. Serang dari atas.',
  ),
  'cumi_tinta': EnemyDef(
    'Cumi Tinta',
    'ENEMIES_D',
    'spitter',
    36,
    9,
    45,
    0.66,
    'blue',
    'Menyemprot tinta pengabur.',
  ),
  'kepiting_besi': EnemyDef(
    'Kepiting Capit Besi',
    'ENEMIES_A',
    'tank',
    70,
    12,
    40,
    0.72,
    'green',
    'Menangkis dari depan. Lompat lalu serang.',
  ),
  'lintah_rawa': EnemyDef(
    'Lintah Rawa',
    'ENEMIES_D',
    'chaser',
    40,
    10,
    55,
    0.6,
    'red',
    'Menempel dan menghisap HP.',
    drain: true,
  ),
  'katak_ludah': EnemyDef(
    'Katak Ludah',
    'ENEMIES_B',
    'spitter',
    44,
    11,
    30,
    0.62,
    'red',
    'Meludahkan bisa dari jauh.',
  ),
  'nyamuk_purba': EnemyDef(
    'Nyamuk Purba',
    'ENEMIES_D',
    'floater',
    30,
    9,
    90,
    0.55,
    'red',
    'Kawanan terbang yang mengganggu.',
  ),
  'kadal_lumpur': EnemyDef(
    'Kadal Lumpur',
    'ENEMIES_D',
    'chaser',
    50,
    12,
    80,
    0.66,
    'green',
    'Menyelam ke lumpur lalu muncul.',
  ),
  'kumbang_tanduk': EnemyDef(
    'Kumbang Tanduk',
    'ENEMIES_D',
    'chaser',
    60,
    14,
    170,
    0.7,
    'green',
    'Menyeruduk lurus. Hindari ke lajur lain.',
  ),
  'raptor_kecil': EnemyDef(
    'Raptor Kecil',
    'ENEMIES_B',
    'chaser',
    60,
    14,
    150,
    0.78,
    'red',
    'Berburu berkelompok, mengepung.',
  ),
  'laba_laba_gua': EnemyDef(
    'Laba-laba Gua',
    'ENEMIES_E',
    'spitter',
    56,
    13,
    50,
    0.72,
    'red',
    'Memasang jaring dari jauh.',
  ),
  'herbivora_zirah': EnemyDef(
    'Herbivora Berzirah',
    'ENEMIES_E',
    'tank',
    110,
    15,
    40,
    0.9,
    'green',
    'Damai, marah jika diserang.',
  ),
  'kelelawar_lava': EnemyDef(
    'Kelelawar Lava',
    'ENEMIES_B',
    'floater',
    48,
    14,
    70,
    0.66,
    'red',
    'Menukik dari atas, jejak api.',
  ),
  'pteroburung': EnemyDef(
    'Pteroburung Kecil',
    'ENEMIES_B',
    'floater',
    70,
    16,
    90,
    0.7,
    'red',
    'Menukik cepat dari atas layar.',
  ),
  'ubur_awan': EnemyDef(
    'Ubur Awan',
    'ENEMIES_E',
    'floater',
    66,
    15,
    45,
    0.72,
    'blue',
    'Melayang, meledak saat menyerang.',
  ),
  'kumbang_petir': EnemyDef(
    'Kumbang Petir',
    'ENEMIES_E',
    'spitter',
    72,
    16,
    60,
    0.6,
    'blue',
    'Mengisi listrik lalu menembak sinar.',
    float: true,
  ),
  'kadal_angin': EnemyDef(
    'Kadal Angin',
    'ENEMIES_E',
    'floater',
    70,
    15,
    110,
    0.72,
    'green',
    'Meluncur di arus angin.',
  ),
  'pengikut_apex': EnemyDef(
    'Pengikut Apex',
    'ENEMIES_B',
    'chaser',
    150,
    22,
    75,
    0.95,
    'gold',
    'Makhluk campuran pengikut Omega Apex.',
  ),
};

class BossReward {
  final int? era;
  final String? part;
  final String? char;
  const BossReward({this.era, this.part, this.char});
}

// key = animation prefix in the sheet. mini = 2-phase guardian.
class BossDef {
  final String name, sheet, key, weak, minion;
  final double hp, dmg, size;
  final BossReward reward;
  final bool mini, split, pull, isFinal, roar;
  const BossDef(
    this.name,
    this.sheet,
    this.key,
    this.hp,
    this.dmg,
    this.size,
    this.weak,
    this.minion,
    this.reward, {
    this.mini = false,
    this.split = false,
    this.pull = false,
    this.isFinal = false,
    this.roar = false,
  });
}

const bosses = <String, BossDef>{
  'glob': BossDef(
    'Glob, Amuba Raksasa',
    'BOSSES_A',
    'glob',
    420,
    12,
    1.5,
    'membran_elastis',
    'sel_pemangsa',
    BossReward(era: 2, part: 'membran_elastis'),
    mini: true,
    split: true,
  ),
  'cacing_pendidih': BossDef(
    'Cacing Pendidih',
    'MINIBOSS_A',
    'cacing_pendidih',
    560,
    14,
    1.4,
    'membran_elastis',
    'cacing_tabung',
    BossReward(part: 'kelenjar_panas'),
    mini: true,
  ),
  'pemancing_abyss': BossDef(
    'Pemancing Abyss',
    'MINIBOSS_A',
    'pemancing_abyss',
    640,
    15,
    1.4,
    'antena_sensor',
    'ikan_pemancing',
    BossReward(part: 'mata_abyss'),
    mini: true,
  ),
  'anemora': BossDef(
    'Anemora, Ratu Kelp',
    'MINIBOSS_C',
    'anemora',
    900,
    16,
    1.7,
    'sirip_arus',
    'ubur_sengat',
    BossReward(part: 'sirip_kelp', char: 'zetra'),
    pull: true,
  ),
  'moray_kembar': BossDef(
    'Moray Kembar',
    'MINIBOSS_A',
    'moray_kembar',
    860,
    17,
    1.4,
    'rahang_penghancur',
    'belut_karang',
    BossReward(part: 'ekor_cambuk'),
    mini: true,
  ),
  'amonit_tua': BossDef(
    'Amonit Tua',
    'MINIBOSS_A',
    'amonit_tua',
    940,
    17,
    1.4,
    'rahang_penghancur',
    'penyu_batu',
    BossReward(part: 'cangkang_spiral'),
    mini: true,
  ),
  'hiu_gergaji': BossDef(
    'Hiu Gergaji Purba',
    'MINIBOSS_A',
    'hiu_gergaji',
    1000,
    19,
    1.4,
    'sirip_kelp',
    'ikan_gergaji',
    BossReward(part: 'sirip_arus'),
    mini: true,
  ),
  'karkinos': BossDef(
    'Karkinos, Kepiting Kristal',
    'BOSSES_A',
    'karkinos',
    1400,
    20,
    1.7,
    'rahang_penghancur',
    'ikan_gergaji',
    BossReward(era: 3, part: 'paru_purba', char: 'kraga'),
  ),
  'kepiting_pengintai': BossDef(
    'Kepiting Pengintai',
    'MINIBOSS_B',
    'kepiting_pengintai',
    1300,
    21,
    1.45,
    'kaki_depan',
    'kepiting_besi',
    BossReward(part: 'capit_penjepit'),
    mini: true,
  ),
  'buaya_akar': BossDef(
    'Buaya Akar',
    'MINIBOSS_B',
    'buaya_akar',
    1450,
    23,
    1.5,
    'kulit_batu',
    'lintah_rawa',
    BossReward(part: 'rahang_penjepit'),
    mini: true,
  ),
  'ratu_katak': BossDef(
    'Ratu Katak Bisa',
    'MINIBOSS_B',
    'ratu_katak',
    1550,
    23,
    1.5,
    'kulit_batu',
    'katak_ludah',
    BossReward(part: 'kantung_racun', char: 'tox'),
    mini: true,
    pull: true,
  ),
  'gulgara': BossDef(
    'Gulgara, Mulut Rawa',
    'BOSSES_A',
    'gulgara',
    2200,
    25,
    1.75,
    'kaki_lebar',
    'katak_ludah',
    BossReward(era: 4, part: 'kaki_belakang', char: 'ferro'),
    pull: true,
  ),
  'capung_raja': BossDef(
    'Capung Raja',
    'MINIBOSS_B',
    'capung_raja',
    2000,
    26,
    1.45,
    'kaki_lari',
    'nyamuk_purba',
    BossReward(part: 'sayap_serangga'),
    mini: true,
  ),
  'tanduk_pemimpin': BossDef(
    'Tanduk Pemimpin',
    'MINIBOSS_B',
    'tanduk_pemimpin',
    2200,
    28,
    1.55,
    'tanduk_penyeruduk',
    'kumbang_tanduk',
    BossReward(part: 'tanduk_penyeruduk', char: 'gruma'),
    mini: true,
  ),
  'kelabang_batu': BossDef(
    'Kelabang Batu',
    'MINIBOSS_C',
    'kelabang_batu',
    2400,
    28,
    1.5,
    'cakar_penggali',
    'laba_laba_gua',
    BossReward(part: 'cakar_penggali'),
    mini: true,
  ),
  'burung_teror': BossDef(
    'Burung Teror Kabut',
    'MINIBOSS_C',
    'burung_teror',
    2500,
    30,
    1.55,
    'ekor_penyeimbang',
    'raptor_kecil',
    BossReward(part: 'ekor_penyeimbang', char: 'aeris'),
    mini: true,
  ),
  'ignivora': BossDef(
    'Ignivora, Kadal Inti Bumi',
    'BOSSES_B',
    'ignivora',
    3200,
    31,
    1.8,
    'kelenjar_panas',
    'kelelawar_lava',
    BossReward(era: 5, part: 'sayap_purba', char: 'pyra'),
  ),
  'ubur_langit': BossDef(
    'Ubur Langit Raksasa',
    'MINIBOSS_C',
    'ubur_langit',
    3000,
    32,
    1.55,
    'organ_listrik',
    'ubur_awan',
    BossReward(part: 'organ_gas'),
    mini: true,
  ),
  'elang_petir': BossDef(
    'Elang Petir Kembar',
    'MINIBOSS_C',
    'elang_petir',
    3300,
    34,
    1.5,
    'sayap_purba',
    'kumbang_petir',
    BossReward(part: 'organ_listrik'),
    mini: true,
  ),
  'omega': BossDef(
    'Omega Apex',
    'BOSSES_B',
    'omega',
    5200,
    38,
    1.9,
    'organ_listrik',
    'pengikut_apex',
    BossReward(part: 'mahkota_puncak'),
    isFinal: true,
    roar: true,
  ),
  // ---- Babak 2
  'mutagor': BossDef(
    'Mutagor, Raja Mutan',
    'BOSSES_EXP_A',
    'mutagor',
    7600,
    46,
    1.9,
    'sisik_logam',
    'pengikut_apex',
    BossReward(char: 'vesta'),
    roar: true,
  ),
  'kriovora': BossDef(
    'Kriovora, Mamut Gading Es',
    'BOSSES_EXP_A',
    'kriovora',
    8800,
    50,
    2.0,
    'kelenjar_panas',
    'herbivora_zirah',
    BossReward(),
    roar: true,
  ),
  'pecahan': BossDef(
    'Sang Pecahan, Inti Komet',
    'BOSSES_EXP_B',
    'pecahan',
    10500,
    55,
    1.9,
    'mahkota_komet',
    'kumbang_petir',
    BossReward(),
    roar: true,
  ),
  'penghapus': BossDef(
    'Penghapus Zaman',
    'BOSSES_EXP_B',
    'penghapus',
    13000,
    62,
    2.0,
    'mahkota_puncak',
    'pengikut_apex',
    BossReward(char: 'eon'),
    roar: true,
  ),
  'komet': BossDef(
    'Sang Komet Hidup',
    'BOSS_KOMET',
    'komet',
    6500,
    42,
    1.8,
    'mahkota_puncak',
    'pengikut_apex',
    BossReward(part: 'mahkota_komet', char: 'nox'),
  ),
};

class AmberSpot {
  final double x;
  final int lane;
  final bool secret;
  const AmberSpot(this.x, this.lane, {this.secret = false});
}

class AreaDef {
  final String id, name, mode, boss, bg, ground, gateTag, secretTag;
  final int layer, idx, era;
  final Color tint;
  final List<String> enemies, req, sheets;
  final double length, nestX, gateX, secretX, eggX;
  final int eggLane;
  final List<AmberSpot> ambers;
  final BossReward bossReward;
  final bool dark;
  final List<String>? reqBosses;
  final int? reqAmber;
  const AreaDef({
    required this.id,
    required this.name,
    required this.layer,
    required this.mode,
    required this.tint,
    required this.enemies,
    required this.boss,
    required this.req,
    required this.idx,
    required this.era,
    required this.bg,
    required this.ground,
    required this.sheets,
    required this.length,
    required this.nestX,
    required this.gateX,
    required this.gateTag,
    required this.secretX,
    required this.secretTag,
    required this.ambers,
    required this.eggX,
    required this.eggLane,
    required this.bossReward,
    this.dark = false,
    this.reqBosses,
    this.reqAmber,
  });
}

class _AreaRow {
  final String id, name, mode, boss, gateTag, secretTag;
  final int layer;
  final int tint;
  final List<String> enemies, req;
  final bool dark;
  final List<String>? reqBosses;
  final int? reqAmber;

  /// Backdrop / ground art borrowed from another area (Babak 2 has none yet).
  final String? art;
  const _AreaRow(
    this.id,
    this.name,
    this.layer,
    this.mode,
    this.tint,
    this.enemies,
    this.boss,
    this.req,
    this.gateTag,
    this.secretTag, {
    this.dark = false,
    this.reqBosses,
    this.reqAmber,
    this.art,
  });
}

// One row per area. req = tags needed to enter; boss guards the end.
const _areaRows = [
  _AreaRow(
    'sup',
    'Sup Purba',
    1,
    'swim',
    0xFF0B3B45,
    ['sel_pemangsa', 'ubur_sengat'],
    'glob',
    [],
    'membran',
    'rahang',
  ),
  _AreaRow(
    'ventilasi',
    'Ventilasi Hidrotermal',
    1,
    'swim',
    0xFF0A2236,
    ['cacing_tabung', 'sel_pemangsa', 'udang_kilat'],
    'cacing_pendidih',
    ['membran'],
    'sensor',
    'paru',
  ),
  _AreaRow(
    'palung',
    'Palung Gelap',
    1,
    'swim',
    0xFF030A18,
    ['ikan_pemancing', 'udang_kilat', 'ubur_sengat'],
    'pemancing_abyss',
    ['sensor'],
    'sirip',
    'kaki_depan',
    dark: true,
  ),
  _AreaRow(
    'kelp',
    'Hutan Kelp Raksasa',
    1,
    'swim',
    0xFF0B3A34,
    ['ubur_sengat', 'sel_pemangsa', 'ikan_pemancing'],
    'anemora',
    ['sirip'],
    'sensor',
    'tahan_racun',
  ),
  _AreaRow(
    'terumbu',
    'Terumbu Pelangi',
    2,
    'swim',
    0xFF0F4D6A,
    ['ikan_gergaji', 'belut_karang', 'cumi_tinta'],
    'moray_kembar',
    [],
    'rahang',
    'panjat',
  ),
  _AreaRow(
    'amonit',
    'Kuburan Amonit',
    2,
    'swim',
    0xFF0E4450,
    ['penyu_batu', 'bulu_babi', 'belut_karang'],
    'amonit_tua',
    ['rahang'],
    'sirip_kuat',
    'gali',
  ),
  _AreaRow(
    'arus',
    'Arus Pusaran',
    2,
    'swim',
    0xFF0B3C5E,
    ['ikan_gergaji', 'cumi_tinta', 'penyu_batu'],
    'hiu_gergaji',
    ['sirip_kuat'],
    'rahang',
    'sayap',
  ),
  _AreaRow(
    'kristal',
    'Gua Kristal Laut',
    2,
    'swim',
    0xFF03304A,
    ['ikan_gergaji', 'bulu_babi', 'cumi_tinta'],
    'karkinos',
    ['rahang', 'sensor'],
    'rahang',
    'kaki_lebar',
    dark: true,
  ),
  _AreaRow(
    'pantai',
    'Pantai Pasang Surut',
    3,
    'land',
    0xFF3B3A22,
    ['kepiting_besi', 'nyamuk_purba', 'lintah_rawa'],
    'kepiting_pengintai',
    ['paru'],
    'kaki_depan',
    'panas',
  ),
  _AreaRow(
    'bakau',
    'Hutan Bakau',
    3,
    'land',
    0xFF22301A,
    ['lintah_rawa', 'kadal_lumpur', 'katak_ludah'],
    'buaya_akar',
    ['kaki_depan'],
    'tahan_racun',
    'listrik',
  ),
  _AreaRow(
    'rawa',
    'Rawa Beracun',
    3,
    'land',
    0xFF2A2236,
    ['katak_ludah', 'nyamuk_purba', 'lintah_rawa'],
    'ratu_katak',
    ['tahan_racun'],
    'kaki_lebar',
    'seimbang',
  ),
  _AreaRow(
    'delta',
    'Delta Lumpur Hisap',
    3,
    'land',
    0xFF3A3A1A,
    ['kepiting_besi', 'katak_ludah', 'kadal_lumpur'],
    'gulgara',
    ['kaki_lebar'],
    'kaki_lebar',
    'panas',
  ),
  _AreaRow(
    'pakis',
    'Hutan Pakis Raksasa',
    4,
    'land',
    0xFF1F3A1C,
    ['kumbang_tanduk', 'herbivora_zirah', 'raptor_kecil'],
    'capung_raja',
    [],
    'kaki_lari',
    'sayap',
  ),
  _AreaRow(
    'sabana',
    'Sabana Purba',
    4,
    'land',
    0xFF4A2E12,
    ['raptor_kecil', 'herbivora_zirah', 'kumbang_tanduk'],
    'tanduk_pemimpin',
    ['kaki_lari'],
    'kaki_lari',
    'listrik',
  ),
  _AreaRow(
    'gua',
    'Gua Bawah Tanah',
    4,
    'land',
    0xFF140E14,
    ['laba_laba_gua', 'kumbang_tanduk', 'kelelawar_lava'],
    'kelabang_batu',
    ['gali'],
    'gali',
    'sayap',
    dark: true,
  ),
  _AreaRow(
    'tebing',
    'Tebing Kabut',
    4,
    'land',
    0xFF33403C,
    ['raptor_kecil', 'kelelawar_lava', 'laba_laba_gua'],
    'burung_teror',
    ['panjat', 'seimbang'],
    'panas',
    'listrik',
  ),
  _AreaRow(
    'kawah',
    'Kawah Gunung Api',
    4,
    'land',
    0xFF3A1206,
    ['raptor_kecil', 'kelelawar_lava', 'herbivora_zirah'],
    'ignivora',
    ['panas'],
    'panas',
    'listrik',
  ),
  _AreaRow(
    'kanopi',
    'Kanopi Awan',
    5,
    'fly',
    0xFF3C5A7A,
    ['pteroburung', 'ubur_awan', 'kadal_angin'],
    'ubur_langit',
    ['sayap'],
    'listrik',
    'membran',
  ),
  _AreaRow(
    'badai',
    'Puncak Badai',
    5,
    'fly',
    0xFF1C1A3A,
    ['kumbang_petir', 'pteroburung', 'kadal_angin'],
    'elang_petir',
    ['listrik'],
    'listrik',
    'membran',
  ),
  _AreaRow(
    'langit',
    'Mahkota Langit',
    5,
    'fly',
    0xFF2A1640,
    ['pteroburung', 'pengikut_apex', 'kumbang_petir'],
    'omega',
    [],
    'sayap',
    'membran',
    reqBosses: ['anemora', 'karkinos', 'gulgara', 'ignivora'],
  ),
  // ---- Babak 2: Hujan Meteor (after Omega Apex)
  _AreaRow(
    'lembah',
    'Lembah Mutan',
    7,
    'land',
    0xFF2A0F2E,
    ['raptor_kecil', 'kumbang_tanduk', 'laba_laba_gua', 'pengikut_apex'],
    'mutagor',
    [],
    'panas',
    'listrik',
    reqBosses: ['omega'],
    art: 'KAWAH',
  ),
  _AreaRow(
    'salju',
    'Puncak Badai Salju',
    7,
    'land',
    0xFF1E3046,
    ['herbivora_zirah', 'raptor_kecil', 'kumbang_tanduk', 'kadal_angin'],
    'kriovora',
    [],
    'seimbang',
    'panas',
    reqBosses: ['mutagor'],
    art: 'TEBING',
  ),
  _AreaRow(
    'inti',
    'Inti Komet',
    8,
    'fly',
    0xFF2A1030,
    ['pteroburung', 'ubur_awan', 'kumbang_petir', 'pengikut_apex'],
    'pecahan',
    [],
    'listrik',
    'membran',
    reqBosses: ['mutagor', 'kriovora'],
    art: 'LANGIT',
  ),
  _AreaRow(
    'retakan',
    'Retakan Waktu',
    6,
    'land',
    0xFF24082E,
    [
      'pengikut_apex',
      'raptor_kecil',
      'penyu_batu',
      'kumbang_petir',
      'laba_laba_gua',
    ],
    'komet',
    [],
    'listrik',
    'membran',
    reqBosses: ['omega'],
    reqAmber: 60,
  ),
  _AreaRow(
    'akhir',
    'Akhir Zaman',
    6,
    'land',
    0xFF120618,
    [
      'pengikut_apex',
      'raptor_kecil',
      'kumbang_petir',
      'laba_laba_gua',
      'herbivora_zirah',
      'kepiting_besi',
    ],
    'penghapus',
    [],
    'listrik',
    'membran',
    reqBosses: ['komet', 'pecahan'],
    art: 'RETAKAN',
  ),
];

double _jsRound(double v) => (v + 0.5).floorToDouble();

final List<AreaDef> areas = List.unmodifiable(
  List.generate(_areaRows.length, (i) {
    final r = _areaRows[i];
    // Areas are long open stretches (about 2x the original JS build).
    final length = 9200.0 + math.min(i, 16) * 260;
    final nestX = _jsRound(length * 0.48);
    final secretX = _jsRound(length * 0.33);
    final b = bosses[r.boss]!;
    final sheets = <String>{
      ...r.enemies.map((e) => enemies[e]!.sheet),
      b.sheet,
      enemies[b.minion]!.sheet,
    }.toList();
    final key = r.art ?? r.id.toUpperCase();
    return AreaDef(
      id: r.id,
      name: r.name,
      layer: r.layer,
      mode: r.mode,
      tint: Color(r.tint),
      enemies: r.enemies,
      boss: r.boss,
      req: r.req,
      idx: i,
      era: math.min(5, r.layer),
      bg: 'BG_$key',
      ground: 'GROUND_$key',
      sheets: sheets,
      length: length,
      nestX: nestX,
      gateX: nestX + 300,
      gateTag: r.gateTag,
      secretX: secretX,
      secretTag: r.secretTag,
      ambers: [
        AmberSpot(_jsRound(length * 0.2), 2),
        AmberSpot(secretX + 110, 0, secret: true),
        AmberSpot(_jsRound(length * 0.74), i % 2 == 1 ? 1 : 0),
      ],
      eggX: _jsRound(length * 0.62),
      eggLane: 0,
      bossReward: b.reward,
      dark: r.dark,
      reqBosses: r.reqBosses,
      reqAmber: r.reqAmber,
    );
  }),
);

final Map<String, int> areaIndex = {
  for (var i = 0; i < areas.length; i++) areas[i].id: i,
};

class FinalForm {
  final String id, name, fx, desc, ending;
  const FinalForm(this.id, this.name, this.fx, this.desc, this.ending);
}

const finalForms = [
  FinalForm(
    'rahang',
    'Rahang Purba',
    'vira_ult',
    'Gigitan terakhir yang menelan komet',
    'Rahang Purba memecah inti komet. Pecahannya padam di laut, dan kawanan keluar dari persembunyian.',
  ),
  FinalForm(
    'karang',
    'Benteng Terumbu',
    'kora_ult',
    'Karang abadi yang menahan kepunahan',
    'Pemain menumbuhkan benteng karang yang membelokkan komet. Terumbu menjadi tempat berlindung bagi para penyintas.',
  ),
  FinalForm(
    'cahaya',
    'Supernova',
    'lumi_ult',
    'Cahaya yang membakar kegelapan Apex',
    'Cahaya Supernova membakar ekor komet. Fajar kembali, dan kawanan mengikuti jejak cahaya pulang.',
  ),
];

// Fossils reveal one part of the story in each region.
const storyEchoes = {
  'lembah':
      'Serpihan komet mengubah semua yang disentuhnya. Mutagor memakan perubahan itu.',
  'salju':
      'Debu tumbukan menutup matahari. Dingin turun lebih cepat dari kawanan bisa berlari.',
  'inti':
      'Inti komet masih berdetak. Sesuatu di dalamnya belajar dari setiap bentuk yang kaumakan.',
  'akhir':
      'Semua zaman bertumpuk di sini. Yang terakhir berdiri akan menulis ulang sejarahnya.',
  'sup':
      'Cahaya merah menembus air. Naluri pertamamu menyuruhmu makan dan bertahan.',
  'ventilasi':
      'Panas dari dasar laut pernah menghidupi koloni ini. Kini panas datang juga dari langit.',
  'palung':
      'Dalam gelap, cahaya bisa menjadi umpan. Ikuti pijar kecil yang tetap menyala.',
  'kelp':
      'Akar Anemora menahan pintu ke laut dangkal. Di sela daunnya, cahaya merah makin besar.',
  'terumbu':
      'Ikan-ikan kecil berlindung di karang. Dari sini, mereka bisa melihat garis pantai.',
  'amonit':
      'Cangkang raksasa merekam pasang terakhir. Arus di depan mulai berubah arah.',
  'arus':
      'Pusaran membawa sisik dari perairan yang lebih dingin. Arusnya menuju gua kristal.',
  'kristal':
      'Kristal Karkinos memantulkan komet. Di balik gua, ada udara yang bisa kauhirup.',
  'pantai':
      'Jejak kaki lama muncul saat air surut. Kawanan pertama mengikuti tepi belakang pantai sampai ke bakau.',
  'bakau':
      'Akar menjaga telur dari ombak. Di balik bakau, kabut membawa bau belerang.',
  'rawa':
      'Gelembung rawa pecah satu per satu. Makhluk kecil berlindung saat udara berubah.',
  'delta':
      'Jejak berhenti di lumpur. Di seberang mulut Gulgara, tanah mulai mengeras.',
  'pakis':
      'Kawanan kecil bergerak ke dataran tinggi. Hujan abu mulai menutupi daun pakis.',
  'sabana':
      'Jejak berat berbelok ke gua. Kawanan itu meninggalkan sabana sebelum abu turun.',
  'gua':
      'Ukiran lama menunjukkan seekor pemangsa yang mengambil bentuk mangsanya.',
  'tebing':
      'Angin mengangkat bulu purba melewati tebing. Jalur menuju kawah tampak di balik kabut.',
  'kawah':
      'Batu panas terus berjatuhan. Kawanan terakhir meninggalkan jejak sayap di abu dan mengikuti arus panas ke awan.',
  'kanopi':
      'Sarang-sarang kosong menghadap langit merah. Sesuatu memburu para penghuni awan.',
  'badai':
      'Dalam kilat terlihat sayap Apex. Ia membawa ciri spesies yang pernah dimangsanya.',
  'langit':
      'Omega Apex menunggu di jalur komet. Seluruh bentuk yang kaupelajari membawamu ke sini.',
  'retakan':
      'Di sini tumbukan sudah terjadi, lalu mulai lagi. Sumbernya bergerak di dalam cahaya.',
};

// Return routes link regions the player has already explored.
const returnRoutes = [
  ('terumbu', 'arus', 'sirip_kuat'),
  ('bakau', 'delta', 'paru'),
  ('pakis', 'tebing', 'panjat'),
  ('kanopi', 'langit', 'sayap'),
];
