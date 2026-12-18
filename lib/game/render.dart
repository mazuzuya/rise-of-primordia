// Canvas renderer: parallax, perspective ground and depth-sorted creatures,
// effect and pickup. Reads state only. One projection (project) owns where
// everything draws.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/animation.dart' show Curves;
import 'package:flutter/painting.dart';

import 'data.dart';
import 'sheets.dart';
import 'world.dart';

/// The play viewport in canvas px.
class FieldRect {
  final double x, y, w, h;
  const FieldRect(this.x, this.y, this.w, this.h);
}

class View {
  final double x, y, w, h, k, viewW, camX;
  const View(this.x, this.y, this.w, this.h, this.k, this.viewW, this.camX);
}

class Proj {
  final double x, y, s;
  const Proj(this.x, this.y, this.s);
}

LaneDef laneY(double lf) {
  final depth = lf.clamp(minDepth, maxDepth);
  final segment = depth < 1 ? 0 : 1;
  final a = lanes[segment];
  final b = lanes[segment + 1];
  final t = depth - segment;
  return LaneDef(a.y + (b.y - a.y) * t, a.s + (b.s - a.s) * t);
}

View viewOf(FieldRect f, Run? run) {
  final k = f.h / viewH;
  return View(f.x, f.y, f.w, f.h, k, f.w / k, run?.camX ?? 0);
}

class _Item {
  final double depth, z;
  final int seq;
  final void Function() fn;
  _Item(this.depth, this.z, this.seq, this.fn);
}

class GameRenderer {
  final Sheets sheets;
  final World world;
  GameRenderer(this.sheets, this.world);

  late Canvas _c;
  double _w = 1, _h = 1;

  Proj project(View v, double x, double lf, [double alt = 0]) {
    final l = laneY(lf);
    final sx = v.x + (v.viewW * 0.32 + (x - v.camX) * l.s) * v.k;
    final sy = v.y + (l.y - alt * l.s) * v.k;
    return Proj(sx, sy, l.s * v.k);
  }

  final Paint _fill = Paint();
  static final Paint _imgPaint = Paint()..filterQuality = FilterQuality.low;
  final Paint _fx = Paint();

  // Cheap deterministic hash for particle placement (no per-frame state).
  static double _hash(double i) {
    final v = math.sin(i * 12.9898) * 43758.5453;
    return v - v.floorToDouble();
  }

  void _rect(double x, double y, double w, double h, Color color) {
    _fill
      ..shader = null
      ..color = color
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.srcOver;
    _c.drawRect(Rect.fromLTWH(x, y, w, h), _fill);
  }

  void _drawBackdrop(Run? run, AreaDef area, View v) {
    final e = sheets.get(area.bg);
    final img = e?.src;
    if (img == null) {
      _rect(0, 0, _w, _h, area.tint);
      return;
    }
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final sc = math.max(_h / ih, (_w / iw) * 0.6);
    final tw = iw * sc;
    final th = ih * sc;
    final y0 = math.min(0.0, v.y + v.h - th + v.h * 0.12);
    var off = -((run != null ? run.camX * v.k * 0.22 : 0.0) % tw);
    if (off > 0) off -= tw;
    final paint = _imgPaint;
    final src = Rect.fromLTWH(0, 0, iw, ih);
    for (var x = off; x < _w; x += tw) {
      _c.drawImageRect(img, src, Rect.fromLTWH(x, y0, tw, th), paint);
    }
    if (y0 + th < _h) _rect(0, y0 + th, _w, _h - y0 - th, area.tint);
  }

  void _drawGround(AreaDef area, View v, Run? run) {
    final e = sheets.get(area.ground);
    final surfaceY = sheets.data[area.ground]?.surfaceY;
    final l = laneY(minDepth);
    final y = v.y + l.y * v.k;
    final img = e?.src;
    if (img == null) {
      _rect(0, y, _w, _h - y, const Color.fromRGBO(0, 0, 0, 0.25));
      return;
    }
    final iw = img.width.toDouble(), ih = img.height.toDouble();
    final tileWu = 760 * l.s;
    final sc = (tileWu * v.k) / iw;
    final tw = iw * sc;
    final surf = (surfaceY ?? 0) * sc;
    final camPx = (run != null ? run.camX : 0.0) * l.s * v.k;
    var off = v.x + v.viewW * 0.32 * v.k - (camPx % tw) - tw * 2;
    while (off > -tw) {
      off -= tw;
    }
    final paint = _imgPaint;
    final src = Rect.fromLTWH(0, 0, iw, ih);
    for (var x = off; x < _w; x += tw * 0.97) {
      _c.drawImageRect(
        img,
        src,
        Rect.fromLTWH(x, y - surf, tw, ih * sc),
        paint,
      );
    }
    final bottom = y - surf + ih * sc;
    if (bottom < _h) {
      final extension = Rect.fromLTRB(0, bottom - 1, _w, _h);
      for (var x = off; x < _w; x += tw * 0.97) {
        _c.drawImageRect(
          img,
          Rect.fromLTWH(0, ih * 0.84, iw, ih * 0.16),
          Rect.fromLTRB(x, bottom - 1, x + tw, _h),
          paint,
        );
      }
      _c.drawRect(
        extension,
        Paint()
          ..shader = ui.Gradient.linear(
            extension.topCenter,
            extension.bottomCenter,
            [
              area.tint.withValues(alpha: 0.05),
              area.tint.withValues(alpha: 0.68),
            ],
          ),
      );
    }
  }

  void _drawSprite(
    String key,
    String anim,
    double t,
    Proj p,
    double unitsPerSrc,
    bool flip, [
    double alpha = 1,
    double flash = 0,
  ]) {
    final sc = unitsPerSrc * p.s;
    sheets.drawAnim(_c, key, anim, t, p.x, p.y, sc, flip: flip, alpha: alpha);
    if (flash > 0) {
      sheets.drawAnim(
        _c,
        key,
        anim,
        t,
        p.x,
        p.y,
        sc,
        flip: flip,
        alpha: math.min(0.7, flash * 5),
        blend: BlendMode.plus,
      );
    }
  }

  void _shadow(Proj p, double w, [double a = 0.28]) {
    _fill
      ..shader = null
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.srcOver
      ..color = Color.fromRGBO(0, 0, 0, a);
    _c.drawOval(
      Rect.fromCenter(center: Offset(p.x, p.y), width: w * 2, height: w * 0.44),
      _fill,
    );
  }

  void _hpBar(
    double x,
    double y,
    double w,
    double frac, [
    Color color = const Color(0xFFFF5A5A),
  ]) {
    _fill
      ..shader = null
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.srcOver
      ..color = const Color.fromRGBO(10, 20, 30, 0.75);
    _c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - w / 2 - 1.5, y - 1.5, w + 3, 7),
        const Radius.circular(3.5),
      ),
      _fill,
    );
    _fill.color = color;
    _c.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(x - w / 2, y, math.max(0, w * frac), 4),
        const Radius.circular(2),
      ),
      _fill,
    );
  }

  // Outlined display text, baseline at y, centered on x.
  final Map<String, (TextPainter, TextPainter)> _textCache = {};
  void _text(
    String str,
    double x,
    double y,
    double size,
    Color color, [
    double alpha = 1,
  ]) {
    if (alpha <= 0) return;
    // Alpha is baked into cached painters (10 steps): no saveLayer per text.
    final step = (alpha.clamp(0.0, 1.0) * 10).ceil();
    final a = step / 10;
    final key = '$str|${size.toStringAsFixed(1)}|${color.toARGB32()}|$step';
    var pair = _textCache[key];
    if (pair == null) {
      if (_textCache.length > 300) _textCache.clear();
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = math.max(3, size * 0.22)
        ..strokeJoin = StrokeJoin.round
        ..color = Color.fromRGBO(19, 32, 43, a);
      final strokeTp = TextPainter(
        text: TextSpan(
          text: str,
          style: TextStyle(
            fontFamily: 'LilitaOne',
            fontSize: size,
            foreground: stroke,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final fillTp = TextPainter(
        text: TextSpan(
          text: str,
          style: TextStyle(
            fontFamily: 'LilitaOne',
            fontSize: size,
            color: color.withValues(alpha: color.a * a),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      pair = (strokeTp, fillTp);
      _textCache[key] = pair;
    }
    final (strokeTp, fillTp) = pair;
    final base = fillTp.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    final o = Offset(x - fillTp.width / 2, y - base);
    strokeTp.paint(_c, o);
    fillTp.paint(_c, o);
  }

  void _dashedRect(Rect r, Paint paint, double dash, double gap) {
    final path = Path()..addRect(r);
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        _c.drawPath(m.extractPath(d, math.min(d + dash, m.length)), paint);
        d += dash + gap;
      }
    }
  }

  // ------------------------------------------------------------------ main
  void render(Canvas canvas, Size size, GameState state, FieldRect field) {
    _c = canvas;
    _w = size.width;
    _h = size.height;
    final run = state.run;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    final areaIdx = run != null
        ? run.areaIdx
        : math.min(state.save.unlocked, areas.length - 1);
    final area = areas[areaIdx];
    final v = viewOf(field, run);
    if (run != null && run.shake > 0) {
      canvas.translate((rnd() - 0.5) * run.shake, (rnd() - 0.5) * run.shake);
    }
    _drawBackdrop(run, area, v);
    _drawComet(state, area, v, run);
    _drawGround(area, v, run);
    if (run == null) {
      canvas.restore();
      return;
    }
    final p = run.player;
    final save = state.save;
    final pKey = world.charSheet(save.char, save.era);
    final heroH = p.stats.heroH;

    if (run.mode == 'story' &&
        (area.id == 'arus' || area.id == 'delta' || run.hasTide)) {
      final back = project(v, run.terrainStart, 0.68);
      final backEnd = project(v, run.terrainEnd, 0.68);
      final front = project(v, run.terrainStart, maxDepth);
      final frontEnd = project(v, run.terrainEnd, maxDepth);
      final shape = Path()
        ..moveTo(back.x, back.y)
        ..lineTo(backEnd.x, backEnd.y)
        ..lineTo(frontEnd.x, frontEnd.y)
        ..lineTo(front.x, front.y)
        ..close();
      canvas.drawPath(
        shape,
        Paint()
          ..color = switch (area.id) {
            'arus' => const Color(0x553DDDF6),
            'pantai' =>
              run.highTide ? const Color(0x9949CBE9) : const Color(0x223DDDF6),
            _ => const Color(0x88462A31),
          },
      );
      if (area.id == 'arus') {
        for (var i = 0; i < 5; i++) {
          final x =
              run.terrainStart +
              (i * 140 - run.t * 100) % (run.terrainEnd - run.terrainStart);
          final p = project(v, x, 1.15 + (i % 2) * 0.55);
          final paint = Paint()
            ..color = const Color(0xAA92EFFF)
            ..strokeWidth = 2;
          canvas.drawLine(Offset(p.x + 12, p.y), Offset(p.x - 10, p.y), paint);
          canvas.drawLine(
            Offset(p.x - 10, p.y),
            Offset(p.x - 3, p.y - 4),
            paint,
          );
        }
      }
    }

    if (run.floodedArena) {
      final rim = project(v, 0, 0.68).y;
      _rect(
        v.x,
        rim,
        v.w,
        math.max(0, v.y + v.h - rim),
        const Color(0x885E343D),
      );
    }
    if (run.invertedGravity) {
      final ceiling = project(v, 0, 1, 155).y;
      _rect(v.x, ceiling - 3, v.w, 5 * v.k, const Color(0xAA9F69E8));
    }

    final items = <_Item>[];
    void put(double depth, double z, void Function() fn) =>
        items.add(_Item(depth, z, items.length, fn));

    if (run.mode == 'story') {
      put(run.fossilDepth, 0, () {
        final q = project(v, run.fossilX, run.fossilDepth);
        final t = run.fossilRead ? 0.0 : run.t;
        _drawSprite('STORY_FOSSIL', 'pulse', t, q, 0.27, false);
      });
      if (run.hazardSheet case final String hazard) {
        put(run.ventDepth, 0, () {
          final q = project(v, run.ventX, run.ventDepth);
          _drawSprite(hazard, run.hazardAnim, run.ventCycle, q, 0.44, false);
        });
      }
    }

    if (run.hasZetra) {
      put(run.zetraDepth, 5, () {
        final alt = 53 + math.sin(run.t * 3) * 7;
        final q = project(v, run.zetraX, run.zetraDepth, alt);
        final sinceGreeting = run.t - (run.zetraSpokeAt ?? -10);
        if (sinceGreeting < 0.8) {
          _drawSprite(
            'ZETRA_E2_ATTACK',
            'attack',
            sinceGreeting,
            q,
            0.21,
            false,
          );
        } else {
          _drawSprite('ZETRA_E2', 'move', run.t, q, 0.21, p.x < run.zetraX);
        }
        _text('Zetra', q.x, q.y - 68 * q.s, 16, const Color(0xFF9EF4F1));
      });
    }

    if (run.hasTide) {
      for (var i = 0; i < 3; i++) {
        final depth = 1.05 + 0.42 * i;
        put(depth, 1, () {
          final x =
              run.terrainStart +
              (run.terrainEnd - run.terrainStart) * (i + 1) / 4;
          final q = project(v, x, depth);
          _drawSprite(
            'TIDE_HAZARD',
            'wash',
            run.tidePhase,
            q,
            0.53,
            false,
            0.82,
          );
        });
      }
    }

    final rockPhase = run.rockfallPhase;
    if (run.hasRockfall && run.rockfallVisible) {
      final depth = run.rockfallDepth;
      put(depth, 1, () {
        final ground = project(v, run.rockfallX, depth);
        final falling = run.rockfallFalling;
        final warning = run.rockfallWarning;
        if (warning) {
          final bounds = Rect.fromCenter(
            center: Offset(ground.x, ground.y),
            width: 215 * ground.s,
            height: 60 * ground.s,
          );
          canvas.drawOval(bounds, Paint()..color = const Color(0x77FF432D));
          canvas.drawOval(
            bounds,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = const Color(0xFFFFB35D),
          );
        }
        if (falling || !warning) {
          final alt = falling ? 430 * (3.3 - rockPhase) / 0.8 : 0.0;
          final frame = falling
              ? (rockPhase < 2.95 ? 0.0 : 1.0)
              : (run.rockfallImpact ? 2.0 : 3.0);
          final q = project(v, run.rockfallX, depth, alt);
          _drawSprite('ROCKFALL_HAZARD', 'fall', frame, q, 0.49, false);
        }
      });
    }

    // Nest
    if (run.mode == 'story') {
      put(0, -5, () {
        final q = project(v, run.nestX, 0, 0);
        final sz = 190 * q.s;
        if (run.nearNest) {
          final center = Offset(q.x, q.y - sz * 0.4);
          _fill
            ..blendMode = BlendMode.srcOver
            ..style = PaintingStyle.fill
            ..shader = ui.Gradient.radial(center, sz, const [
              Color.fromRGBO(255, 230, 120, 0.55),
              Color.fromRGBO(255, 230, 120, 0),
            ]);
          canvas.drawRect(
            Rect.fromLTWH(q.x - sz, q.y - sz * 1.4, sz * 2, sz * 2),
            _fill,
          );
          _fill.shader = null;
        }
        sheets.drawCell(
          canvas,
          'PROPS',
          'nest',
          q.x,
          q.y - sz * 0.42 + math.sin(run.t * 2) * 2,
          sz,
        );
      });
    }
    // Gates
    for (final g in run.gates) {
      if (g.open) continue;
      final cell = gateFx[g.tag] ?? 'gate_membrane';
      final flat = cell == 'gate_mud' || cell == 'gate_lava';
      for (final l in g.lanes) {
        for (final wx in g.zone != 0 ? [g.x, g.x + g.zone] : [g.x]) {
          put(l.toDouble(), 2, () {
            final q = project(v, wx, l.toDouble(), 0);
            final sz = (flat ? 200 : 175) * q.s * (heroH / 130);
            sheets.drawCell(
              canvas,
              'PROPS',
              cell,
              q.x,
              q.y - (flat ? sz * 0.18 : sz * 0.46),
              sz,
            );
          });
        }
      }
    }
    // Pickups
    for (final k in run.pickups) {
      if (k.taken) continue;
      put(k.depth, 1, () {
        final q = project(
          v,
          k.x,
          k.depth,
          k.alt + math.sin(run.t * 3 + k.id) * 6,
        );
        if (k.kind == 'heart') {
          final beat = 1 + 0.12 * math.pow(math.sin(run.t * 6).abs(), 6);
          final hs = 40 * q.s * beat;
          _fill
            ..blendMode = BlendMode.srcOver
            ..style = PaintingStyle.fill
            ..shader = ui.Gradient.radial(
              Offset(q.x, q.y - hs * 0.5),
              hs,
              const [
                Color.fromRGBO(255, 80, 90, 0.55),
                Color.fromRGBO(255, 80, 90, 0),
              ],
            );
          canvas.drawRect(
            Rect.fromLTWH(q.x - hs, q.y - hs * 1.5, hs * 2, hs * 2),
            _fill,
          );
          _fill.shader = null;
          sheets.drawCell(canvas, 'PROPS', 'heart', q.x, q.y - hs * 0.5, hs);
          return;
        }
        final sz = (k.kind == 'amber' ? 54 : (k.kind == 'egg' ? 44 : 58)) * q.s;
        if (k.kind == 'amber' || k.kind == 'telur_purba') {
          _fill
            ..blendMode = BlendMode.srcOver
            ..style = PaintingStyle.fill
            ..shader = ui.Gradient.radial(
              Offset(q.x, q.y - sz * 0.5),
              sz,
              const [
                Color.fromRGBO(255, 200, 60, 0.6),
                Color.fromRGBO(255, 200, 60, 0),
              ],
            );
          canvas.drawRect(
            Rect.fromLTWH(q.x - sz, q.y - sz * 1.5, sz * 2, sz * 2),
            _fill,
          );
          _fill.shader = null;
        }
        if (k.kind == 'telur_purba') {
          sheets.drawCell(
            canvas,
            'ICONS_SKILLS_C',
            'telur_purba',
            q.x,
            q.y - sz * 0.6,
            sz * 1.15,
          );
        } else {
          sheets.drawCell(canvas, 'PROPS', k.kind, q.x, q.y - sz * 0.5, sz);
        }
      });
    }
    // Enemies
    for (final e in run.enemies) {
      final d = enemies[e.type]!;
      put(e.laneF, 5 + e.alt * 0.01, () {
        final q = project(v, e.x, e.laneF, e.alt);
        final h = world.enemyH(run, e);
        final name = '${e.type}_${e.state == 'attack' ? 'attack' : 'move'}';
        final ref = sheets.refHeight(d.sheet, '${e.type}_move');
        _shadow(
          project(v, e.x, e.laneF, 0),
          h * 0.32 * q.s,
          run.physics == 'land' ? 0.28 : 0.18,
        );
        _drawSprite(
          d.sheet,
          name,
          e.state == 'attack' ? e.atkT : e.t,
          q,
          h / ref,
          e.facing > 0,
          e.stun > 0 ? 0.85 : 1,
          e.flash,
        );
        if (e.alpha) {
          _text(
            'α',
            q.x,
            q.y - h * q.s - 4,
            14 * q.s * 1.4,
            const Color(0xFFFFD23F),
          );
        }
        if (e.hp < e.maxHp) {
          _hpBar(
            q.x,
            q.y - h * q.s - 10,
            math.min(60, h * q.s * 0.6),
            e.hp / e.maxHp,
            e.poison > 0 ? const Color(0xFF9BE34A) : const Color(0xFFFF5A5A),
          );
        }
        if (e.stun > 0) {
          _text(
            '✦',
            q.x + math.sin(run.t * 8) * 8,
            q.y - h * q.s - 14,
            16,
            const Color(0xFFFFF36B),
          );
        }
      });
    }
    // Boss
    final b = run.boss;
    if (b != null) {
      put(1, 6, () {
        final def = bosses[b.type]!;
        final h = world.bossH(b);
        final alt = run.physics == 'land'
            ? 0.0
            : 30 + math.sin(run.t * 1.5) * 10;
        final q = project(v, b.x, 1, alt);
        final ref = sheets.refHeight(def.sheet, '${def.key}_idle');
        final intro = b.intro > 0 ? 1 - b.intro / 1.6 : 1.0;
        final deadFade = b.dead ? math.max(0.0, 1 - b.deadT / 1.4) : 1.0;
        _shadow(project(v, b.x, 1, 0), h * 0.45 * q.s);
        canvas.save();
        canvas.translate(0, (1 - intro) * 80);
        _drawSprite(
          def.sheet,
          b.intro > 0
              ? world.bossAnimName(b, 'showcase')
              : world.bossAnimName(b, b.anim),
          b.animT,
          q,
          h / ref,
          false,
          intro * deadFade,
          b.flash + (b.tele != null ? math.sin(run.t * 30) * 0.06 + 0.06 : 0),
        );
        canvas.restore();
      });
    }
    // Companion
    final c = run.companion;
    if (c != null) {
      put(c.laneF, 7, () {
        final key = world.charSheet(c.char, save.era);
        final q = project(v, c.x, c.laneF, c.alt);
        final ref = sheets.refHeight(key, 'idle');
        final a = c.t < 0.2
            ? c.t / 0.2
            : (c.t > c.dur ? math.max(0.0, 1 - (c.t - c.dur) / 0.3) : 1.0);
        _drawSprite(
          key,
          'skill',
          math.min(c.t, c.dur - 0.01),
          q,
          (heroH * 0.85) / ref,
          c.facing < 0,
          a * 0.95,
        );
      });
    }
    // Player
    put(p.laneF, 8, () {
      final q = project(v, p.x, p.laneF, p.alt);
      final ref = sheets.refHeight(pKey, 'idle');
      final blink =
          p.iframes > 0 && p.dash <= 0 && (run.t * 20).floor() % 2 == 0
          ? 0.45
          : 1.0;
      _shadow(
        project(v, p.x, p.laneF, 0),
        heroH * 0.32 * q.s,
        run.physics == 'land' ? 0.3 : 0.22,
      );
      if (run.evolve != null) {
        _evoQ = q;
        _drawEvolve(state, q, ref);
        return;
      }
      if (p.shield > 0) {
        final ring = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFF7DFFB2).withValues(
            alpha: (0.35 + math.sin(run.t * 10) * 0.1).clamp(0.0, 1.0),
          );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(q.x, q.y - heroH * 0.45 * q.s),
            width: heroH * 1.24 * q.s,
            height: heroH * 1.1 * q.s,
          ),
          ring,
        );
      }
      _drawSprite(pKey, p.anim, p.animT, q, heroH / ref, p.facing < 0, blink);
    });
    // Projectiles
    for (final pr in run.projectiles) {
      put(pr.lane, 9, () {
        final q = project(v, pr.x, pr.lane, pr.alt);
        if (pr.kind == 'shell') {
          final a = sheets.anim('FX_SKILLS', 'kora_gulung');
          if (a != null) {
            sheets.drawFrame(
              canvas,
              'FX_SKILLS',
              a.f[(pr.t * 14).floor() % 8],
              q.x,
              q.y + 30 * q.s,
              (heroH / 300) * q.s,
              flip: pr.vx < 0,
            );
          }
        } else {
          final r = 13 * q.s;
          final oval = Rect.fromCenter(
            center: Offset(q.x, q.y),
            width: r * 2.6,
            height: r * 2,
          );
          final fill = Paint()
            ..shader = ui.Gradient.radial(
              Offset(q.x - r * 0.3, q.y - r * 0.3),
              r,
              const [Color(0xFFE9FF9C), Color(0xFF79C23A), Color(0xFF2F6A1A)],
              const [0.0, 0.6, 1.0],
            );
          canvas.drawOval(oval, fill);
          canvas.drawOval(
            oval,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = const Color(0xFF173610),
          );
        }
      });
    }
    // Effects
    for (final f in run.fx) {
      put(f.lane, 10, () {
        final q = project(v, f.x, f.lane, f.alt);
        sheets.drawAnim(
          canvas,
          f.sheet,
          f.anim,
          f.t,
          q.x,
          q.y,
          f.scale * q.s,
          flip: f.flip,
        );
      });
    }
    // Orbs
    for (final o in run.orbs) {
      put(o.lane.toDouble(), 11, () {
        final q = project(v, o.x, o.lane.toDouble(), o.alt);
        sheets.drawCell(canvas, 'PROPS', 'dna_${o.color}', q.x, q.y, 24 * q.s);
      });
    }

    items.sort((a, other) {
      final depthOrder = a.depth.compareTo(other.depth);
      if (depthOrder != 0) return depthOrder;
      final layerOrder = a.z.compareTo(other.z);
      return layerOrder != 0 ? layerOrder : a.seq.compareTo(other.seq);
    });
    for (final item in items) {
      item.fn();
    }

    // Telegraphs cover the same depth zones used by the hit test.
    final tele = b?.tele;
    if (tele != null) {
      final pulse = 0.18 + 0.14 * math.sin(run.t * 12).abs();
      for (final l in tele.lanes) {
        final front = laneY(l == 2 ? maxDepth : l + 0.5).y;
        final back = laneY(l == 0 ? minDepth : l - 0.5).y;
        final yb = v.y + front * v.k;
        final yt = v.y + back * v.k;
        final start = math.max(
          v.x,
          project(v, b!.x - tele.reach, l.toDouble()).x,
        );
        final end = math.min(v.x + v.w, project(v, b.x, l.toDouble()).x);
        if (end - start < 5) continue;
        _rect(
          start,
          yt,
          end - start,
          yb - yt,
          Color.fromRGBO(255, 60, 40, pulse),
        );
        _dashedRect(
          Rect.fromLTWH(start + 2, yt, end - start - 4, yb - yt),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color.fromRGBO(255, 120, 90, 0.8),
          10,
          8,
        );
        _text('!', start + 18, (yt + yb) / 2 + 10, 30, const Color(0xFFFFDF5A));
      }
    }

    _drawAmbient(run, area, v);

    // Darkness (Gua Kristal) unless Lumi or Mata Abyss lights the way.
    if (run.dark) {
      final q = project(v, p.x, p.laneF, p.alt + heroH * 0.4);
      final r = math.max(v.w, v.h) * 0.55;
      _fill
        ..blendMode = BlendMode.srcOver
        ..style = PaintingStyle.fill
        ..shader = ui.Gradient.radial(
          Offset(q.x, q.y),
          r,
          const [Color.fromRGBO(0, 6, 16, 0), Color.fromRGBO(0, 6, 16, 0.62)],
          const [0.22, 1.0],
        );
      canvas.drawRect(Rect.fromLTWH(0, 0, _w, _h), _fill);
      _fill.shader = null;
    }

    // Floating numbers
    for (final t in run.texts) {
      final q = project(v, t.x, t.lane, t.alt + t.t * 70);
      _text(
        t.text,
        q.x,
        q.y,
        t.big ? 26 : 19,
        t.color,
        1 - math.max(0.0, t.t - 0.5) / 0.4,
      );
    }

    final ev = run.evolve;
    if (ev != null) {
      _drawEvolveOverlay(state, ev, _evoQ ?? project(v, p.x, p.laneF, p.alt));
    }
    canvas.restore();
  }

  Proj? _evoQ;

  // ------------------------------------------------------------------ sky
  /// The Extinction Star: a comet that hangs lower and larger the further the
  /// save has progressed (the clock of the story, always on screen).
  void _drawComet(GameState state, AreaDef area, View v, Run? run) {
    if (area.layer >= 6 || area.mode == 'swim' && area.layer == 1) {
      return; // deep sea: no sky
    }
    final prog = (state.save.unlocked / (areas.length - 1)).clamp(0.0, 1.0);
    final t = state.clock;
    final cam = run?.camX ?? 0;
    final size = (46 + prog * 70) * v.k;
    final cx =
        v.x + v.w * (0.78 - prog * 0.2) - (cam * 0.03 * v.k) % (v.w * 0.1);
    final cy = v.y + v.h * (0.1 + prog * 0.14) + math.sin(t * 0.6) * 3;
    final alpha = area.mode == 'swim' ? 0.75 : 1.0;
    // Trail: three soft tapered strokes toward the upper right.
    final dir = const Offset(0.82, -0.57);
    for (var i = 0; i < 3; i++) {
      final len = size * (2.6 - i * 0.55);
      final end = Offset(cx, cy) + dir * len;
      _fx
        ..shader = ui.Gradient.linear(Offset(cx, cy), end, [
          Color.fromRGBO(255, 170 + i * 30, 90, 0.5 * alpha),
          const Color.fromRGBO(255, 120, 60, 0),
        ])
        ..strokeWidth = size * (0.5 - i * 0.13)
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke
        ..blendMode = BlendMode.plus;
      _c.drawLine(Offset(cx, cy), end, _fx);
    }
    _fx
      ..shader = ui.Gradient.radial(Offset(cx, cy), size * 1.1, [
        Color.fromRGBO(255, 210, 140, 0.55 * alpha),
        const Color.fromRGBO(255, 120, 60, 0),
      ])
      ..style = PaintingStyle.fill;
    _c.drawCircle(Offset(cx, cy), size * 1.1, _fx);
    _fx
      ..shader = null
      ..blendMode = BlendMode.srcOver;
    sheets.drawCell(_c, 'PROPS', 'comet', cx, cy, size, alpha: alpha);
  }

  /// Drifting motes: bubbles underwater, spores/dust on land, wind on the sky
  /// layer. Positions are a pure function of time (no allocation, no state).
  void _drawAmbient(Run run, AreaDef area, View v) {
    final t = run.t;
    const n = 34;
    final swim = area.mode == 'swim';
    final fly = area.mode == 'fly';
    for (var i = 0; i < n; i++) {
      final a = _hash(i + 1.0), b = _hash(i + 7.3), c = _hash(i + 13.1);
      final speed = 12 + 30 * c;
      final par = 0.35 + 0.65 * c; // parallax depth
      var x =
          (a * (v.w + 40) -
              run.camX * v.k * 0.25 * par +
              (fly ? -t * speed * 4 : math.sin(t * 0.7 + i) * 10)) %
          (v.w + 40);
      if (x < 0) x += v.w + 40;
      double y;
      if (swim) {
        y = (b * v.h - t * speed * 1.6) % v.h;
        if (y < 0) y += v.h;
      } else {
        y =
            (b * v.h + math.sin(t * 0.9 + i * 1.7) * 14 + t * speed * 0.35) %
            v.h;
      }
      final px = v.x + x - 20, py = v.y + y;
      final r = (1.2 + 2.6 * c) * v.k;
      if (swim) {
        _fx
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Color.fromRGBO(200, 245, 255, 0.25 + 0.3 * c);
        _c.drawCircle(Offset(px, py), r * 1.4, _fx);
      } else if (fly) {
        _fx
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2
          ..color = Color.fromRGBO(255, 255, 255, 0.12 + 0.2 * c);
        _c.drawLine(Offset(px, py), Offset(px + 18 * par * v.k, py), _fx);
      } else {
        _fx
          ..style = PaintingStyle.fill
          ..color = area.layer == 4 && area.dark
              ? Color.fromRGBO(255, 170, 90, 0.25 + 0.35 * c)
              : Color.fromRGBO(255, 245, 200, 0.18 + 0.3 * c);
        _c.drawCircle(Offset(px, py), r, _fx);
      }
    }
  }

  // ------------------------------------------------------------ evolution
  // 0 → A  : world dims, light rays spin up, DNA spirals into the creature,
  //          the old and new silhouettes flicker faster and faster.
  // A      : white-out flash, shockwave rings, sparks, screen shake.
  // A → E  : the new form roars (ultimate anim) inside a golden aura with
  //          the EVOLUSI! banner.
  static const _dnaCols = [
    Color(0xFFFF5A4F),
    Color(0xFF5FDC6A),
    Color(0xFF44B8FF),
    Color(0xFFFFCF4A),
  ];

  void _drawEvolve(GameState state, Proj q, double ref) {
    final run = state.run!;
    final e = run.evolve!;
    final p = run.player;
    const a = evolveApplyAt;
    final t = e.t;
    final before = t < a;
    double hh(int era) => 600 * eraSize[era - 1];
    final center = Offset(q.x, q.y - hh(before ? e.from : e.to) * 0.45 * q.s);

    // Dim the world behind the creature.
    final dim = t < 0.6
        ? t / 0.6
        : (t < a + 1.2
              ? 1.0
              : math.max(0.0, 1 - (t - a - 1.2) / (evolveEndAt - a - 1.2)));
    _rect(0, 0, _w, _h, Color.fromRGBO(4, 6, 18, 0.72 * dim));

    // Rotating god rays.
    final rayI = before ? (t / a) : math.max(0.0, 1 - (t - a) / 1.6);
    if (rayI > 0) {
      final len =
          math.max(_w, _h) * (before ? 0.5 + 0.4 * rayI : 0.9 + (t - a) * 0.4);
      const rays = 14;
      final rot = t * (before ? 0.6 + t * 0.5 : 0.4);
      _fx
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.plus;
      for (var i = 0; i < rays; i++) {
        final ang = rot + i * 2 * math.pi / rays;
        final w = (i.isEven ? 0.09 : 0.05);
        final p1 = center + Offset(math.cos(ang - w), math.sin(ang - w)) * len;
        final p2 = center + Offset(math.cos(ang + w), math.sin(ang + w)) * len;
        _fx.shader = ui.Gradient.radial(center, len, [
          Color.fromRGBO(255, 236, 160, 0.55 * rayI),
          const Color.fromRGBO(255, 200, 90, 0),
        ]);
        _c.drawPath(
          Path()
            ..moveTo(center.dx, center.dy)
            ..lineTo(p1.dx, p1.dy)
            ..lineTo(p2.dx, p2.dy)
            ..close(),
          _fx,
        );
      }
      _fx
        ..shader = null
        ..blendMode = BlendMode.srcOver;
    }

    // Aura glow.
    final auraR =
        hh(before ? e.from : e.to) *
        q.s *
        (before ? 0.7 + 0.25 * (t / a) : 1.0 + 0.08 * math.sin(t * 8));
    _fx
      ..style = PaintingStyle.fill
      ..blendMode = BlendMode.plus
      ..shader = ui.Gradient.radial(center, auraR, [
        Color.fromRGBO(255, 250, 220, before ? 0.35 + 0.4 * (t / a) : 0.5),
        const Color.fromRGBO(255, 200, 80, 0),
      ]);
    _c.drawCircle(center, auraR, _fx);
    _fx
      ..shader = null
      ..blendMode = BlendMode.srcOver;

    // Sprite: flicker between forms, then the new one.
    final fromKey = world.charSheet(state.save.char, e.from);
    final toKey = world.charSheet(state.save.char, e.to);
    String key;
    double anim;
    String animName;
    var silhouette = 0.0;
    if (before) {
      // Flicker frequency rises from 2 Hz to 16 Hz over the second half.
      final k = ((t - a * 0.45) / (a * 0.55)).clamp(0.0, 1.0);
      final hz = 2 + 14 * k * k;
      final showNew = k > 0 && (t * hz).floor().isOdd;
      key = showNew ? toKey : fromKey;
      animName = 'idle';
      anim = t;
      silhouette = k > 0 ? 0.55 + 0.45 * k : (t / (a * 0.45)) * 0.4;
      sheets.load(toKey);
    } else {
      key = toKey;
      animName = 'ultimate';
      anim = t - a;
      silhouette = math.max(0.0, 1 - (t - a) / 0.35);
    }
    final era = key == toKey ? e.to : e.from;
    final r2 = sheets.refHeight(key, 'idle');
    final pulse = before
        ? 1 + math.sin(t * 18) * 0.035
        : 1 + 0.12 * math.max(0.0, 1 - (t - a) / 0.3);
    final sc = (hh(era) / (r2 == 0 ? ref : r2)) * pulse * q.s;
    if (silhouette > 0.01) {
      // Draw the sprite, then wash it toward white (srcATop keeps the shape).
      final bounds = Rect.fromCircle(
        center: center,
        radius: hh(era) * q.s * 1.4,
      );
      _c.saveLayer(bounds, Paint());
      sheets.drawAnim(
        _c,
        key,
        animName,
        anim,
        q.x,
        q.y,
        sc,
        flip: p.facing < 0,
      );
      _c.drawRect(
        bounds,
        Paint()
          ..color = Color.fromRGBO(255, 252, 230, silhouette.clamp(0.0, 1.0))
          ..blendMode = BlendMode.srcATop,
      );
      _c.restore();
    } else {
      sheets.drawAnim(
        _c,
        key,
        animName,
        anim,
        q.x,
        q.y,
        sc,
        flip: p.facing < 0,
      );
    }

    // DNA helix spiralling inward.
    if (before && t > 0.25) {
      final k = ((t - 0.25) / (a - 0.25)).clamp(0.0, 1.0);
      final maxR = hh(e.from) * q.s * 1.6;
      _fx
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.plus;
      for (var i = 0; i < 28; i++) {
        final ph = _hash(i + 3.0);
        final local = ((k * 1.4 - ph * 0.4)).clamp(0.0, 1.0);
        if (local <= 0 || local >= 1) continue;
        final r = maxR * (1 - local);
        final ang = i * 2.4 + t * (3 + 5 * local);
        final pos =
            center + Offset(math.cos(ang) * r, math.sin(ang) * r * 0.75);
        final col = _dnaCols[i % 4];
        _fx.color = col.withValues(alpha: 0.35);
        _c.drawCircle(pos, 7 * q.s + 4, _fx);
        _fx.color = col;
        _c.drawCircle(pos, 2.5 * q.s + 1.5, _fx);
      }
      _fx.blendMode = BlendMode.srcOver;
    }

    if (t > a - 0.2) {
      sheets.drawAnim(
        _c,
        'FX_COMMON',
        'evolve',
        math.min((t - a + 0.2) * 0.9, 0.99),
        q.x,
        q.y + 10,
        1.1 * q.s,
      );
    }
  }

  void _drawEvolveOverlay(GameState state, Evolve e, Proj q) {
    const a = evolveApplyAt;
    final t = e.t;
    final center = Offset(q.x, q.y - 600 * eraSize[e.to - 1] * 0.45 * q.s);
    // Pre-flash build-up: screen edges warm up.
    if (t < a) {
      final k = (t / a);
      _fx
        ..style = PaintingStyle.fill
        ..shader = ui.Gradient.radial(center, math.max(_w, _h) * 0.8, [
          const Color.fromRGBO(255, 255, 255, 0),
          Color.fromRGBO(255, 230, 150, 0.25 * k * k),
        ]);
      _c.drawRect(Rect.fromLTWH(0, 0, _w, _h), _fx);
      _fx.shader = null;
      // Last 0.25 s: ramp to white.
      final w = ((t - (a - 0.25)) / 0.25).clamp(0.0, 1.0);
      if (w > 0) _rect(0, 0, _w, _h, Color.fromRGBO(255, 253, 240, w));
      return;
    }
    final dt = t - a;
    // White-out fades.
    final flash = math.max(0.0, 1 - dt / 0.55);
    if (flash > 0) _rect(0, 0, _w, _h, Color.fromRGBO(255, 253, 240, flash));
    // Shockwave rings.
    for (var i = 0; i < 3; i++) {
      final rt = dt - i * 0.12;
      if (rt <= 0 || rt > 1.1) continue;
      final r = 30 + rt * math.max(_w, _h) * 0.75;
      _fx
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10 * (1 - rt / 1.1) + 1
        ..color = Color.fromRGBO(255, 236, 170, 0.8 * (1 - rt / 1.1));
      _c.drawCircle(center, r, _fx);
    }
    // Spark burst.
    if (dt < 1.4) {
      _fx
        ..style = PaintingStyle.fill
        ..blendMode = BlendMode.plus;
      for (var i = 0; i < 40; i++) {
        final ang = _hash(i + 0.5) * math.pi * 2;
        final sp = 180 + _hash(i + 9.0) * 420;
        final d = sp * dt * (1 - dt * 0.35);
        final pos =
            center +
            Offset(math.cos(ang) * d, math.sin(ang) * d + dt * dt * 120);
        final life = 1 - dt / 1.4;
        _fx.color = _dnaCols[i % 4].withValues(alpha: life);
        _c.drawCircle(pos, (2 + _hash(i + 4.0) * 3) * (0.5 + life), _fx);
      }
      _fx.blendMode = BlendMode.srcOver;
    }
    // Banner.
    final bannerIn = (dt / 0.35).clamp(0.0, 1.0);
    final bannerOut = ((evolveEndAt - t) / 0.5).clamp(0.0, 1.0);
    final ba = math.min(bannerIn, bannerOut);
    if (ba > 0) {
      final y = _h * 0.24;
      final scale = 1.6 - 0.6 * Curves.easeOutBack.transform(bannerIn);
      final band = Rect.fromLTWH(0, y - 52 * scale, _w, 82 * scale);
      _fx
        ..style = PaintingStyle.fill
        ..shader = ui.Gradient.linear(
          band.centerLeft,
          band.centerRight,
          [
            const Color.fromRGBO(30, 15, 0, 0),
            Color.fromRGBO(30, 15, 0, 0.75 * ba),
            Color.fromRGBO(30, 15, 0, 0.75 * ba),
            const Color.fromRGBO(30, 15, 0, 0),
          ],
          const [0, 0.25, 0.75, 1],
        );
      _c.drawRect(band, _fx);
      _fx.shader = null;
      _rect(_w * 0.15, band.top, _w * 0.7, 2, Color.fromRGBO(255, 207, 74, ba));
      _rect(
        _w * 0.15,
        band.bottom - 2,
        _w * 0.7,
        2,
        Color.fromRGBO(255, 207, 74, ba),
      );
      _text(
        'EVOLUSI!',
        _w / 2,
        y,
        (math.min(_w * 0.11, 52) * scale).roundToDouble(),
        const Color(0xFFFFE08A),
        ba,
      );
      _text(
        eras[e.to - 1].name,
        _w / 2,
        y + 26 * scale,
        20,
        const Color(0xFFBFF6FF),
        ba,
      );
    }
  }
}
