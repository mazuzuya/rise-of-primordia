// Image loading and sprite-sheet drawing. Big animation sheets (4k px) are
// decoded once at a smaller size so phones keep memory in check; frame rects
// from sheets.json are scaled by the same factor.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'dart:ui' show BlendMode, Canvas, FilterQuality, Paint, Rect;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One animation of a sheet: frames are [cx, cy, cw, ch, ax, ay] in source px
/// (a = foot anchor). A frame may be null.
class Anim {
  final double fps;
  final bool loop;
  final List<List<double>?> f;
  const Anim(this.fps, this.loop, this.f);
}

class SheetData {
  final Map<String, Anim> anims;
  final Map<String, List<double>> cells;
  final double? surfaceY;
  const SheetData(this.anims, this.cells, this.surfaceY);
}

class SheetEntry {
  String status = 'loading';
  ui.Image? src;
  final double scale;
  int used;
  int w = 0, h = 0;

  /// Tight atlas: source frame (by identity) → its rect in [src] (decoded px).
  /// Null when the sheet is drawn straight from the decoded image.
  Map<List<double>, Rect>? packed;
  late Future<SheetEntry> future;

  Rect srcRect(List<double> f) {
    final r = packed?[f];
    if (r != null) return r;
    return Rect.fromLTWH(
      f[0] * scale,
      f[1] * scale,
      f[2] * scale,
      f[3] * scale,
    );
  }

  SheetEntry(this.scale, this.used);
}

// Downscale per sheet family: what each is shown at on a phone.
double _scaleFor(String key) {
  if (RegExp(
    r'^(VIRA|KORA|LUMI|ZETRA|TOX|GRUMA|SKIV|PYRA|AERIS|MYCO|KRAGA|FERRO|PRIMA|NOX|VESTA|EON)_E',
  ).hasMatch(key)) {
    return 0.62;
  }
  if (key.startsWith('BOSS') || key.startsWith('MINIBOSS')) return 0.72;
  if (key.startsWith('ENEMIES')) return 0.5;
  if (key.startsWith('FX_')) return 0.5;
  return 1;
}

const _maxLiveBig = 9;

List<double>? _rect(dynamic v) =>
    v is List ? v.map((e) => (e as num).toDouble()).toList() : null;

class Sheets extends ChangeNotifier {
  final Map<String, SheetData> data;
  final Map<String, String> paths; // key -> asset path (assets.json src)
  final Map<String, SheetEntry> _cache = {};
  int _useTick = 0;

  Sheets._(this.data, this.paths);

  static Future<Sheets> loadFromAssets() async {
    final sheetsRaw =
        jsonDecode(await rootBundle.loadString('assets/json/sheets.json'))
            as Map<String, dynamic>;
    final assetsRaw =
        jsonDecode(await rootBundle.loadString('assets/json/assets.json'))
            as Map<String, dynamic>;
    final data = <String, SheetData>{};
    sheetsRaw.forEach((key, v) {
      final m = v as Map<String, dynamic>;
      final anims = <String, Anim>{};
      (m['anims'] as Map<String, dynamic>? ?? {}).forEach((name, a) {
        final am = a as Map<String, dynamic>;
        anims[name] = Anim(
          (am['fps'] as num).toDouble(),
          am['loop'] == true,
          (am['f'] as List).map(_rect).toList(),
        );
      });
      final cells = <String, List<double>>{};
      (m['cells'] as Map<String, dynamic>? ?? {}).forEach(
        (name, c) => cells[name] = _rect(c)!,
      );
      data[key] = SheetData(anims, cells, (m['surfaceY'] as num?)?.toDouble());
    });
    final paths = <String, String>{};
    assetsRaw.forEach((key, v) {
      final src = (v as Map<String, dynamic>)['src'];
      if (src is String) paths[key] = src;
    });
    return Sheets._(data, paths);
  }

  Future<SheetEntry> load(String key) {
    final existing = _cache[key];
    if (existing != null) {
      existing.used = ++_useTick;
      return existing.future;
    }
    final entry = SheetEntry(_scaleFor(key), ++_useTick);
    _cache[key] = entry;
    entry.future = _decode(key, entry);
    return entry.future;
  }

  /// Decodes started (tests watch this for eviction thrash).
  int decodes = 0;

  Future<SheetEntry> _decode(String key, SheetEntry entry) async {
    decodes++;
    final path = paths[key];
    if (path == null) {
      debugPrint('[sheets] no asset path for $key');
      entry.status = 'error';
      return entry;
    }
    try {
      final bytes = await rootBundle.load(path);
      final buffer = await ui.ImmutableBuffer.fromUint8List(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );
      final codec = await ui.instantiateImageCodecWithSize(
        buffer,
        getTargetSize: (w, h) {
          entry.w = w;
          entry.h = h;
          if (entry.scale >= 1) return ui.TargetImageSize(width: w, height: h);
          return ui.TargetImageSize(
            width: (w * entry.scale).round(),
            height: (h * entry.scale).round(),
          );
        },
      );
      final frame = await codec.getNextFrame();
      codec.dispose();
      if (!identical(_cache[key], entry)) {
        // Evicted while decoding.
        frame.image.dispose();
        entry.status = 'error';
        return entry;
      }
      var img = frame.image;
      final d = data[key];
      if (entry.scale < 1 && d != null) {
        final atlas = await _repack(img, d, entry);
        if (atlas != null) {
          img.dispose();
          img = atlas;
        }
      }
      if (!identical(_cache[key], entry)) {
        img.dispose();
        entry.status = 'error';
        return entry;
      }
      entry.src = img;
      entry.status = 'ready';
      _evict();
      notifyListeners();
    } catch (e) {
      debugPrint('[sheets] failed to load $key: $e');
      entry.status = 'error';
    }
    return entry;
  }

  /// Animation sheets are mostly transparent grid padding (20–45% content).
  /// Copy only the frames into a tight shelf-packed atlas so each big sheet
  /// costs 2–4× less GPU memory and upload time.
  Future<ui.Image?> _repack(ui.Image img, SheetData d, SheetEntry entry) async {
    final s = entry.scale;
    final frames = <List<double>>[
      for (final a in d.anims.values)
        for (final f in a.f)
          ?f,
      ...d.cells.values,
    ];
    if (frames.isEmpty) return null;
    // Unique integer source boxes (2 px apron so bilinear edges stay clean).
    const pad = 2;
    final boxes = <String, List<int>>{};
    final boxOf = <List<double>, List<int>>{};
    for (final f in frames) {
      final x0 = math.max(0, (f[0] * s).floor() - pad);
      final y0 = math.max(0, (f[1] * s).floor() - pad);
      final x1 = math.min(img.width, ((f[0] + f[2]) * s).ceil() + pad);
      final y1 = math.min(img.height, ((f[1] + f[3]) * s).ceil() + pad);
      if (x1 <= x0 || y1 <= y0) continue;
      final k = '$x0,$y0,$x1,$y1';
      boxOf[f] = boxes.putIfAbsent(k, () => [x0, y0, x1 - x0, y1 - y0, 0, 0]);
    }
    final list = boxes.values.toList()..sort((a, b) => b[3].compareTo(a[3]));
    final area = list.fold<int>(0, (p, b) => p + (b[2] + 1) * (b[3] + 1));
    final maxW = list.fold<int>(0, (p, b) => math.max(p, b[2]));
    final width = math.min(
      img.width,
      math.max(maxW + 1, (math.sqrt(area) * 1.08).ceil()),
    );
    var x = 0, y = 0, rowH = 0;
    for (final b in list) {
      if (x + b[2] > width) {
        x = 0;
        y += rowH + 1;
        rowH = 0;
      }
      b[4] = x;
      b[5] = y;
      x += b[2] + 1;
      rowH = math.max(rowH, b[3]);
    }
    final height = y + rowH;
    // Not worth it (or would not fit): keep the decoded sheet.
    if (height <= 0 || width * height > img.width * img.height * 0.8) {
      return null;
    }
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final p = Paint()
      ..filterQuality = FilterQuality.none
      ..blendMode = BlendMode.src;
    for (final b in list) {
      c.drawImageRect(
        img,
        Rect.fromLTWH(
          b[0].toDouble(),
          b[1].toDouble(),
          b[2].toDouble(),
          b[3].toDouble(),
        ),
        Rect.fromLTWH(
          b[4].toDouble(),
          b[5].toDouble(),
          b[2].toDouble(),
          b[3].toDouble(),
        ),
        p,
      );
    }
    final pic = rec.endRecording();
    final atlas = await pic.toImage(width, height);
    pic.dispose();
    final map = <List<double>, Rect>{};
    boxOf.forEach((f, b) {
      map[f] = Rect.fromLTWH(
        b[4] + (f[0] * s - b[0]),
        b[5] + (f[1] * s - b[1]),
        f[2] * s,
        f[3] * s,
      );
    });
    entry.packed = map;
    packedPx += width * height;
    rawPx += img.width * img.height;
    return atlas;
  }

  /// Pixels kept after packing vs. decoded (tests report the saving).
  int packedPx = 0, rawPx = 0;

  // Keep only the most recently used big sheets alive.
  void _evict() {
    final big = _cache.entries
        .where((e) => e.value.scale < 1 && e.value.status == 'ready')
        .toList();
    if (big.length <= _maxLiveBig) return;
    big.sort((a, b) => a.value.used.compareTo(b.value.used));
    for (final e in big.take(big.length - _maxLiveBig)) {
      _cache.remove(e.key);
      e.value.src?.dispose();
      e.value.src = null;
      e.value.status = 'evicted';
    }
  }

  bool ready(String key) => _cache[key]?.status == 'ready';

  SheetEntry? touch(String key) {
    final e = _cache[key];
    if (e != null) {
      e.used = ++_useTick;
    } else {
      load(key);
    }
    return e != null && e.status == 'ready' ? e : null;
  }

  SheetEntry? get(String key) => touch(key);

  Anim? anim(String key, String name) => data[key]?.anims[name];

  // Frame index for an animation at time t (seconds).
  int frameAt(Anim a, double t) {
    final n = a.f.length;
    var i = (t * a.fps).floor();
    i = a.loop ? ((i % n) + n) % n : math.min(i, n - 1);
    return i;
  }

  double duration(Anim? a) => a == null ? 0 : a.f.length / a.fps;

  // Bilinear: sprites are drawn near/above their decoded size, so mipmaps
  // (medium) would only add GPU upload time and memory.
  static final Paint _paint = Paint()..filterQuality = FilterQuality.low;

  /// Draw a frame anchored at (x, y) = foot point.
  bool drawFrame(
    Canvas canvas,
    String key,
    List<double>? f,
    double x,
    double y,
    double scale, {
    bool flip = false,
    double alpha = 1,
    BlendMode blend = BlendMode.srcOver,
  }) {
    final e = touch(key);
    if (e == null || f == null || e.src == null) return false;
    final cx = f[0], cy = f[1], cw = f[2], ch = f[3], ax = f[4], ay = f[5];
    final dw = cw * scale;
    final dh = ch * scale;
    final dx = (cx - ax) * scale;
    final dy = (cy - ay) * scale;
    canvas.save();
    canvas.translate(x, y);
    if (flip) canvas.scale(-1, 1);
    _paint
      ..color = ui.Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0))
      ..blendMode = blend;
    canvas.drawImageRect(
      e.src!,
      e.srcRect(f),
      Rect.fromLTWH(dx, dy, dw, dh),
      _paint,
    );
    canvas.restore();
    return true;
  }

  bool drawAnim(
    Canvas canvas,
    String key,
    String name,
    double t,
    double x,
    double y,
    double scale, {
    bool flip = false,
    double alpha = 1,
    BlendMode blend = BlendMode.srcOver,
  }) {
    final a = anim(key, name);
    if (a == null) return false;
    return drawFrame(
      canvas,
      key,
      a.f[frameAt(a, t)],
      x,
      y,
      scale,
      flip: flip,
      alpha: alpha,
      blend: blend,
    );
  }

  /// Atlas cell drawn centered and contained in a box.
  bool drawCell(
    Canvas canvas,
    String key,
    String name,
    double x,
    double y,
    double size, {
    double alpha = 1,
  }) {
    final e = touch(key);
    final f = data[key]?.cells[name];
    if (e == null || f == null || e.src == null) return false;
    final cw = f[2], ch = f[3];
    final k = size / math.max(cw, ch);
    _paint
      ..color = ui.Color.fromRGBO(0, 0, 0, alpha.clamp(0.0, 1.0))
      ..blendMode = BlendMode.srcOver;
    canvas.drawImageRect(
      e.src!,
      e.srcRect(f),
      Rect.fromLTWH(x - (cw * k) / 2, y - (ch * k) / 2, cw * k, ch * k),
      _paint,
    );
    return true;
  }

  // Reference content height of a sheet's idle/first animation, for sizing.
  final Map<String, double> _refCache = {};
  double refHeight(String key, String name) {
    final id = '$key:$name';
    final cached = _refCache[id];
    if (cached != null) return cached;
    final a = anim(key, name);
    var h = 300.0;
    if (a != null) {
      final hs = a.f.whereType<List<double>>().map((f) => f[3]).toList();
      h = hs.fold<double>(0, (p, c) => p + c) / math.max(1, hs.length);
    }
    _refCache[id] = h;
    return h;
  }

  /// Widest idle frame (portrait framing).
  double refWidth(String key, String name) {
    final a = anim(key, name);
    if (a == null) return 1;
    return a.f
        .whereType<List<double>>()
        .map((f) => f[2])
        .fold<double>(1, math.max);
  }
}
