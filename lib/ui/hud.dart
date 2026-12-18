// HUD in an MMORPG layout:
//   top-left  unit frame (portrait, level badge, HP / Ult / XP bars)
//   top-mid   zone plate + minimap of the whole area
//   top-right DNA wallet, menu button, FPS meter (cheat)
//   right     quest tracker (objectives + the comet's approach)
// Overlays: zone entry banner, boss frame, toast, travel + nest buttons.
// Rebuilt every frame from state, so everything here stays cheap.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/data.dart';
import '../game/game.dart';
import '../game/progress.dart';
import '../game/world.dart' show Run, minDepth, maxDepth;
import 'sprites.dart';
import 'theme.dart';

/// Height the header takes (overlays such as the boss bar sit below it).
double hudHeaderHeight(Cq cq) {
  final row = cq.clampMin(40, 11, 48) + 12;
  return cq.w < 520 ? row + 44 : row + 6;
}

class HudHeader extends StatelessWidget {
  const HudHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final cq = Cq.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: g.hud,
      builder: (context, _, _) {
        final run = g.state.run;
        if (run == null) return const SizedBox.shrink();
        final save = g.state.save;
        final narrow = cq.w < 520;
        final areaName = run.mode == 'wave'
            ? 'Gelombang ${run.wave!.n == 0 ? 1 : run.wave!.n}'
            : run.mode == 'rush'
            ? 'Boss Rush ${run.rush!.n + 1}'
            : areas[run.areaIdx].name;
        final zone = IgnorePointer(
          child: _ZoneBlock(run: run, name: areaName),
        );
        return Padding(
          padding: EdgeInsets.fromLTRB(
            cssClamp(6, 2 * cq.cqw, 12),
            cq.clampMin(4, 1.2, 8),
            cssClamp(6, 2 * cq.cqw, 12),
            0,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: IgnorePointer(
                        child: _UnitFrame(run: run, save: save, cq: cq),
                      ),
                    ),
                  ),
                  if (!narrow) ...[
                    const SizedBox(width: 10),
                    SizedBox(width: math.min(cq.w * 0.3, 260), child: zone),
                    const SizedBox(width: 10),
                  ] else
                    const SizedBox(width: 8),
                  _RightCluster(run: run, save: save),
                ],
              ),
              if (narrow) ...[
                const SizedBox(height: 5),
                Center(
                  child: SizedBox(
                    width: math.min(cq.w * 0.62, 260),
                    child: zone,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------ unit frame
/// Compact glass pill: portrait + level, name, HP, ult and XP lines.
class _UnitFrame extends StatelessWidget {
  final Run run;
  final Save save;
  final Cq cq;
  const _UnitFrame({required this.run, required this.save, required this.cq});

  @override
  Widget build(BuildContext context) {
    final p = run.player;
    final portrait = cq.clampMin(40, 11, 48);
    final hpFrac = (p.hp / p.maxHp).clamp(0.0, 1.0);
    final xpFrac = (save.biomass / levelNeed(save.level)).clamp(0.0, 1.0);
    final hpCols = hpFrac > 0.5
        ? const [Color(0xFF5EE38A), Color(0xFF9CF06A)]
        : hpFrac > 0.25
        ? const [Color(0xFFF2B33D), Color(0xFFFFE06A)]
        : const [Color(0xFFE5394A), Color(0xFFFF7A6A)];
    final c = chars[save.char]!;
    final ultFull = p.ult >= 1;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 4, 10, 4),
      decoration: glass(radius: portrait / 2 + 4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Portrait(
            size: portrait,
            sheet: '${save.char.toUpperCase()}_E${save.era}',
            level: save.level,
            color: c.color,
          ),
          const SizedBox(width: 8),
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: math.min(170, cq.w * 0.4)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: c.name,
                          style: body(
                            12,
                            color: Colors.white,
                            weight: FontWeight.w900,
                          ),
                        ),
                        TextSpan(
                          text: '  ${eras[save.era - 1].name}',
                          style: body(
                            10,
                            color: const Color(0xB3FFFFFF),
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    softWrap: false,
                    overflow: TextOverflow.fade,
                  ),
                  const SizedBox(height: 3),
                  SlimBar(
                    frac: hpFrac,
                    colors: hpCols,
                    height: 11,
                    label: '${p.hp.ceil()} / ${p.maxHp.round()}',
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: SlimBar(
                          frac: p.ult.clamp(0.0, 1.0),
                          colors: ultFull
                              ? const [Color(0xFFFFB13D), Color(0xFFFFF0A0)]
                              : const [Color(0xFF2A6FD0), Color(0xFF8FD0FF)],
                          height: 4,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        flex: 2,
                        child: SlimBar(
                          frac: xpFrac,
                          colors: const [Color(0xFF7A3FD0), Color(0xFFD8B0FF)],
                          height: 4,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Portrait extends StatelessWidget {
  final double size;
  final String sheet;
  final int level;
  final Color color;
  const _Portrait({
    required this.size,
    required this.sheet,
    required this.level,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: color.withValues(alpha: 0.9),
                  width: 2,
                ),
                gradient: RadialGradient(
                  center: const Alignment(-0.2, -0.3),
                  colors: [
                    color.withValues(alpha: 0.45),
                    const Color(0xFF0A1424),
                  ],
                ),
              ),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: ClipOval(
                child: AnimPortrait(sheet, 'idle', zoom: 1.25, offY: 0.12),
              ),
            ),
          ),
          Positioned(
            right: -4,
            bottom: -3,
            child: Container(
              constraints: const BoxConstraints(minWidth: 18, minHeight: 16),
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF0B1220),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: color, width: 1.2),
              ),
              alignment: Alignment.center,
              child: Text(
                '$level',
                style: body(
                  9.5,
                  color: Colors.white,
                  weight: FontWeight.w900,
                  height: 1.2,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ zone + minimap
/// Area name over a slim see-through minimap strip.
class _ZoneBlock extends StatelessWidget {
  final Run run;
  final String name;
  const _ZoneBlock({required this.run, required this.name});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          name.toUpperCase(),
          softWrap: false,
          overflow: TextOverflow.fade,
          style:
              body(
                10.5,
                color: const Color(0xE6FFFFFF),
                weight: FontWeight.w900,
              ).copyWith(
                letterSpacing: 1.6,
                shadows: const [
                  Shadow(color: Colors.black, offset: Offset(0, 1)),
                ],
              ),
        ),
        const SizedBox(height: 3),
        Container(
          height: 16,
          decoration: glass(radius: 8, alpha: 0.32),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: CustomPaint(
              painter: _MinimapPainter(
                run,
                g.state.save.beaten[run.areaId] == true,
              ),
              size: Size.infinite,
            ),
          ),
        ),
      ],
    );
  }
}

/// Whole-area strip: depth bands top→bottom, markers for the nest, gates,
/// fossil, ambers, enemies, boss and the player.
class _MinimapPainter extends CustomPainter {
  final Run run;
  final bool cleared;
  _MinimapPainter(this.run, this.cleared);

  static final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    double mx(double x) => 4 + (x / run.length).clamp(0.0, 1.0) * (w - 8);
    double my(double depth) =>
        3 +
        ((depth - minDepth) / (maxDepth - minDepth)).clamp(0.0, 1.0) * (h - 6);
    // Terrain bands.
    _p
      ..style = PaintingStyle.fill
      ..color = const Color(0x2233AACC);
    canvas.drawRect(Rect.fromLTWH(0, h * 0.33, w, h * 0.34), _p);
    // Camera window.
    final camL = mx(run.camX - run.viewW * 0.32),
        camR = mx(run.camX + run.viewW * 0.68);
    _p.color = const Color(0x22FFFFFF);
    canvas.drawRect(Rect.fromLTRB(camL, 0, camR, h), _p);
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0x55FFFFFF);
    canvas.drawRect(Rect.fromLTRB(camL, 0.5, camR, h - 0.5), _p);
    _p.style = PaintingStyle.fill;
    if (run.mode == 'story') {
      // Nest.
      _p.color = C.gold;
      _diamond(canvas, Offset(mx(run.nestX), h / 2), 4);
      // Fossil.
      if (!run.fossilRead) {
        _p.color = const Color(0xFF7FF0FF);
        canvas.drawCircle(
          Offset(mx(run.fossilX), my(run.fossilDepth)),
          2.5,
          _p,
        );
      }
      // Gates.
      for (final gt in run.gates) {
        if (gt.open) continue;
        _p.color = gt.main ? const Color(0xFFFF8A4A) : const Color(0xAAB98AFF);
        final top = gt.lanes.contains(0) ? 0.0 : h * 0.33;
        final bottom = gt.lanes.contains(2) ? h : h * 0.67;
        canvas.drawRect(
          Rect.fromLTRB(mx(gt.x) - 1, top, mx(gt.x) + 1, bottom),
          _p,
        );
      }
      // Pickups of note.
      for (final k in run.pickups) {
        if (k.taken) continue;
        if (k.kind == 'amber' || k.kind == 'telur_purba') {
          _p.color = const Color(0xFFFFB13D);
          canvas.drawCircle(Offset(mx(k.x), my(k.depth)), 2.2, _p);
        } else if (k.kind == 'heart') {
          _p.color = const Color(0xFFFF6A7A);
          canvas.drawCircle(Offset(mx(k.x), my(k.depth)), 1.8, _p);
        }
      }
      // Exit arrows once cleared.
      if (cleared) {
        _p.color = const Color(0xFF7DFF9A);
        _arrow(canvas, Offset(w - 4, h / 2), 1);
      }
      if (run.areaIdx > 0) {
        _p.color = const Color(0x997DFF9A);
        _arrow(canvas, Offset(4, h / 2), -1);
      }
    }
    // Enemies.
    _p.color = const Color(0xFFFF4A4A);
    for (final e in run.enemies) {
      if (e.dead) continue;
      canvas.drawCircle(Offset(mx(e.x), my(e.laneF)), 1.6, _p);
    }
    // Boss / boss arena.
    final b = run.boss;
    if (b != null && !b.dead) {
      _p.color = const Color(0xFFFF2A2A);
      canvas.drawCircle(Offset(mx(b.x), h / 2), 4, _p);
    } else if (run.mode == 'story' && !cleared) {
      _p.color = const Color(0x99FF2A2A);
      canvas.drawCircle(Offset(mx(run.length - 150), h / 2), 3, _p);
    }
    // Player.
    final pp = Offset(mx(run.player.x), my(run.player.laneF));
    _p.color = const Color(0xFF05090F);
    canvas.drawCircle(pp, 4.2, _p);
    _p.color = const Color(0xFFFFFFFF);
    canvas.drawCircle(pp, 3, _p);
  }

  void _diamond(Canvas c, Offset o, double r) => c.drawPath(
    Path()
      ..moveTo(o.dx, o.dy - r)
      ..lineTo(o.dx + r, o.dy)
      ..lineTo(o.dx, o.dy + r)
      ..lineTo(o.dx - r, o.dy)
      ..close(),
    _p,
  );

  void _arrow(Canvas c, Offset tip, double dir) => c.drawPath(
    Path()
      ..moveTo(tip.dx, tip.dy)
      ..lineTo(tip.dx - 5 * dir, tip.dy - 4)
      ..lineTo(tip.dx - 5 * dir, tip.dy + 4)
      ..close(),
    _p,
  );

  @override
  bool shouldRepaint(_MinimapPainter old) => true;
}

// ------------------------------------------------------------ right cluster
class _RightCluster extends StatelessWidget {
  final Run run;
  final Save save;
  const _RightCluster({required this.run, required this.save});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final cq = Cq.of(context);
    final h = cq.clampMin(40, 11, 48);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IgnorePointer(
              child: AnimatedScale(
                scale: run.dnaPulse > 0 ? 1.06 : 1,
                duration: const Duration(milliseconds: 100),
                child: Container(
                  height: h,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  decoration: glass(radius: h / 2),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final pair in const [
                        ['red', 'green'],
                        ['blue', 'gold'],
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final c in pair) ...[
                              CellIcon('PROPS', 'dna_$c', size: 12),
                              SizedBox(
                                width: 28,
                                child: Text(
                                  '${save.dna[c] ?? 0}',
                                  softWrap: false,
                                  style:
                                      body(
                                        10,
                                        color: Colors.white,
                                        weight: FontWeight.w900,
                                        height: 1.3,
                                      ).copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                ),
                              ),
                            ],
                          ],
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: g.pause,
              child: Container(
                width: h,
                height: h,
                decoration: glass(radius: h / 2),
                alignment: Alignment.center,
                child: const SizedBox(
                  width: 18,
                  height: 18,
                  child: CustomPaint(painter: _MenuIcon()),
                ),
              ),
            ),
          ],
        ),
        if (g.state.cheats.showFps) ...[
          const SizedBox(height: 4),
          IgnorePointer(child: _FpsMeter(stats: g.stats)),
        ],
      ],
    );
  }
}

class _FpsMeter extends StatelessWidget {
  final FrameStats stats;
  const _FpsMeter({required this.stats});
  @override
  Widget build(BuildContext context) {
    final fps = stats.fps;
    final col = fps >= 55
        ? const Color(0xFF7DFF9A)
        : (fps >= 40 ? C.gold : C.red);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: const Color(0xCC000000),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: col, width: 1),
      ),
      child: Text(
        '${fps.toStringAsFixed(0)} FPS  worst ${(stats.worstDt * 1000).toStringAsFixed(1)}ms\n'
        'build ${stats.buildMs.toStringAsFixed(1)}ms  raster ${stats.rasterMs.toStringAsFixed(1)}ms',
        style: body(
          9.5,
          color: col,
          weight: FontWeight.w900,
          height: 1.25,
        ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    );
  }
}

class _MenuIcon extends CustomPainter {
  const _MenuIcon();
  @override
  void paint(Canvas canvas, Size size) {
    final k = size.width / 24;
    final paint = Paint()
      ..color = Colors.white
      ..strokeWidth = 2.4 * k
      ..strokeCap = StrokeCap.round;
    for (final y in [6.0, 12.0, 18.0]) {
      canvas.drawLine(Offset(5 * k, y * k), Offset(19 * k, y * k), paint);
    }
  }

  @override
  bool shouldRepaint(_MenuIcon old) => false;
}

// ------------------------------------------------------------ quest tracker
class _Objective {
  final String text;
  final bool done;
  const _Objective(this.text, [this.done = false]);
}

List<_Objective> _objectives(Run run, Save save) {
  final area = areas[run.areaIdx];
  final out = <_Objective>[];
  if (run.mode == 'wave') {
    return [_Objective('Bertahan dari gelombang ${run.wave!.n}')];
  }
  if (run.mode == 'rush') {
    return [
      _Objective('Kalahkan boss ${run.rush!.n + 1}/${run.rush!.queue.length}'),
    ];
  }
  out.add(_Objective('Baca fosil cerita', run.fossilRead));
  final main = run.gates.where((gt) => gt.main).firstOrNull;
  if (main != null) {
    out.add(_Objective('Gerbang: ${tagName[main.tag] ?? main.tag}', main.open));
  }
  var got = 0;
  for (var k = 0; k < area.ambers.length; k++) {
    if (save.ambers['${area.id}-$k'] == true) got++;
  }
  out.add(
    _Objective('Amber $got/${area.ambers.length}', got >= area.ambers.length),
  );
  if (save.eggs[area.id] != true) out.add(const _Objective('Cari Telur Purba'));
  final cleared = save.beaten[area.id] == true;
  final boss = bosses[area.boss]!;
  out.add(_Objective('Kalahkan ${boss.name.split(',')[0]}', cleared));
  if (cleared && run.areaIdx + 1 < areas.length) {
    out.add(_Objective('Jalan terus ke ${areas[run.areaIdx + 1].name} →'));
  }
  return out;
}

class QuestTracker extends StatelessWidget {
  final Run run;
  final Save save;
  const QuestTracker({super.key, required this.run, required this.save});

  @override
  Widget build(BuildContext context) {
    final obs = _objectives(run, save);
    final prog = (save.unlocked / (areas.length - 1)).clamp(0.0, 1.0);
    return Container(
      width: 160,
      margin: const EdgeInsets.only(right: 8),
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 8),
      decoration: glass(radius: 12, alpha: 0.3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'TUJUAN',
            style: body(
              9.5,
              color: const Color(0xB3FFFFFF),
              weight: FontWeight.w900,
            ).copyWith(letterSpacing: 2),
          ),
          const SizedBox(height: 2),
          for (final o in obs)
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: Text(
                      o.text,
                      textAlign: TextAlign.right,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style:
                          body(
                            11,
                            color: o.done ? const Color(0xFF8FA6B0) : C.pale,
                            weight: FontWeight.w900,
                          ).copyWith(
                            decoration: o.done
                                ? TextDecoration.lineThrough
                                : null,
                            shadows: const [
                              Shadow(color: Colors.black, offset: Offset(0, 1)),
                            ],
                          ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    o.done ? Icons.check_circle : Icons.radio_button_unchecked,
                    size: 11,
                    color: o.done
                        ? const Color(0xFF7DFF9A)
                        : const Color(0xCCFFFFFF),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              Text(
                'Komet ${(prog * 100).round()}%',
                style: body(
                  10,
                  color: const Color(0xFFFFB37A),
                  weight: FontWeight.w900,
                ),
              ),
              const SizedBox(width: 3),
              const CellIcon('PROPS', 'comet', size: 18),
            ],
          ),
          const SizedBox(height: 2),
          SizedBox(
            width: 110,
            child: SlimBar(
              frac: prog,
              colors: const [Color(0xFFD04A1A), Color(0xFFFFC07A)],
              height: 4,
            ),
          ),
        ],
      ),
    );
  }
}

/// Boss frame, toast, zone banner, quest tracker, travel + nest buttons.
class HudOverlays extends StatelessWidget {
  final double controlsH;
  const HudOverlays({super.key, required this.controlsH});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final cq = Cq.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: g.hud,
      builder: (context, _, _) {
        final run = g.state.run;
        final children = <Widget>[];
        if (g.travelFade > 0) {
          children.add(
            Positioned.fill(
              child: IgnorePointer(
                child: ColoredBox(
                  color: Color.fromRGBO(
                    0,
                    0,
                    0,
                    (g.travelFade * 1.2).clamp(0.0, 1.0),
                  ),
                ),
              ),
            ),
          );
        }
        if (run == null) return Stack(children: children);
        final playing = g.state.screen == null;
        final b = run.boss;
        final toast = run.toast != null && playing && run.evolve == null
            ? run.toast!.text
            : '';
        final showNest = run.nearNest && playing && b == null;
        return LayoutBuilder(
          builder: (context, box) {
            // Narrow: unit frame row + zone plate + minimap stacked.
            final headerH = hudHeaderHeight(cq);
            final zt = g.state.clock - g.zoneAt;
            final bannerOn =
                zt >= 0 && zt < 3.2 && g.zoneTitle.isNotEmpty && playing;
            if (playing &&
                run.evolve == null &&
                !bannerOn &&
                box.maxHeight > 420) {
              children.add(
                Positioned(
                  right: 0,
                  top: headerH + (b != null && !b.dead ? 56 : 0),
                  child: IgnorePointer(
                    child: QuestTracker(run: run, save: g.state.save),
                  ),
                ),
              );
            }
            // Area edges stream into the neighbours on their own (open
            // world); only the fossil shortcuts need a button.
            if (playing && run.mode == 'story' && b == null) {
              const fromFarEdge = false;
              final shortcut = run.returnRoute(g.state.save);
              if (shortcut case final int nextArea) {
                children.add(
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: controlsH + 16,
                    child: Center(
                      child: BigButton(
                        'Jalur pintas ke ${areas[nextArea].name}',
                        onTap: tapped(
                          g,
                          () => g.startArea(nextArea, fromFarEdge: fromFarEdge),
                        ),
                      ),
                    ),
                  ),
                );
              }
            }
            if (b != null && !b.dead && playing) {
              children.add(
                Positioned(
                  top: headerH,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: SizedBox(
                        width: math.min(box.maxWidth * 0.86, 380),
                        child: _BossFrame(run: run),
                      ),
                    ),
                  ),
                ),
              );
            }
            // Zone entry banner (3 s): fade in, hold, fade out.
            if (bannerOn) {
              final a = zt < 0.5
                  ? zt / 0.5
                  : (zt > 2.4 ? math.max(0.0, 1 - (zt - 2.4) / 0.8) : 1.0);
              children.add(
                Positioned(
                  top: box.maxHeight * 0.2,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: a,
                      child: Column(
                        children: [
                          Text(
                            g.zoneSub.toUpperCase(),
                            style:
                                body(
                                  cq.clampMin(11, 3, 14),
                                  color: C.mint,
                                  weight: FontWeight.w900,
                                ).copyWith(
                                  letterSpacing: 3,
                                  shadows: const [
                                    Shadow(color: Colors.black, blurRadius: 6),
                                  ],
                                ),
                          ),
                          const SizedBox(height: 2),
                          Container(
                            width: 220 * a + 40,
                            height: 1.5,
                            color: C.gold,
                          ),
                          OutlinedText(
                            g.zoneTitle,
                            stroke: 6,
                            style: display(
                              cq.clampMin(28, 8.5, 46),
                              color: C.goldHi,
                              letterSpacing: 1,
                              shadows: const [
                                Shadow(
                                  color: Color(0xAA000000),
                                  blurRadius: 12,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            width: 220 * a + 40,
                            height: 1.5,
                            color: C.gold,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }
            if (toast.isNotEmpty) {
              children.add(
                Positioned(
                  top: box.maxHeight * 0.36,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Center(
                      child: TweenAnimationBuilder<double>(
                        key: ValueKey(toast),
                        tween: Tween(begin: 0, end: 1),
                        duration: const Duration(milliseconds: 250),
                        curve: Curves.easeOut,
                        builder: (context, t, child) => Opacity(
                          opacity: t,
                          child: Transform.translate(
                            offset: Offset(0, 8 * (1 - t)),
                            child: child,
                          ),
                        ),
                        child: ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: box.maxWidth * 0.86,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 18,
                            ),
                            decoration: glass(radius: 20, alpha: 0.55),
                            child: Text(
                              toast,
                              textAlign: TextAlign.center,
                              style: body(
                                cq.clampMin(13, 3.6, 16),
                                color: Colors.white,
                                weight: FontWeight.w800,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }
            if (showNest) {
              final u = (g.state.clock % 1.2) / 1.2;
              final bob = -4 * (1 - math.cos(u * 2 * math.pi)) / 2;
              children.add(
                Positioned(
                  bottom: controlsH + 10,
                  left: 0,
                  right: 0,
                  child: Center(
                    child: Transform.translate(
                      offset: Offset(0, bob),
                      child: BigButton(
                        'Sarang Evolusi',
                        onTap: () => g.openNest(),
                      ),
                    ),
                  ),
                ),
              );
            }
            return Stack(children: children);
          },
        );
      },
    );
  }
}

class _BossFrame extends StatelessWidget {
  final Run run;
  const _BossFrame({required this.run});

  @override
  Widget build(BuildContext context) {
    final b = run.boss!;
    final def = bosses[b.type]!;
    final frac = (b.hp / b.maxHp).clamp(0.0, 1.0);
    final enraged = frac < (def.mini ? 0.5 : 0.33);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
      decoration: glass(
        radius: 14,
        alpha: 0.38,
        accent: enraged ? const Color(0xFFFF5A5A) : null,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: def.mini
                      ? const Color(0xFF7A4CD0)
                      : const Color(0xFFD0303A),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  def.mini ? 'ELITE' : 'BOSS',
                  style: body(
                    9,
                    color: Colors.white,
                    weight: FontWeight.w900,
                    height: 1.3,
                  ).copyWith(letterSpacing: 1.2),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  def.name,
                  softWrap: false,
                  overflow: TextOverflow.fade,
                  style: body(
                    12.5,
                    color: enraged ? const Color(0xFFFFB0A0) : Colors.white,
                    weight: FontWeight.w900,
                  ),
                ),
              ),
              Text(
                '${(frac * 100).ceil()}%',
                style: body(
                  11,
                  color: const Color(0xCCFFFFFF),
                  weight: FontWeight.w900,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
          if (b.type == 'karkinos' && b.intro <= 0)
            Text(
              b.state == 'recover' ? 'Cangkang terbuka!' : 'Cangkang tertutup',
              style: body(10.5, color: C.smallText),
            ),
          const SizedBox(height: 5),
          SlimBar(
            frac: frac,
            colors: enraged
                ? const [Color(0xFFB0202A), Color(0xFFFF5A3A)]
                : const [Color(0xFFB0202A), Color(0xFFFF8A5A)],
            height: 8,
          ),
        ],
      ),
    );
  }
}
