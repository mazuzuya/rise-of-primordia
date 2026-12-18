// Screens: title, Sarang Evolusi (Peta / Tubuh / Tim / Kodeks), pause,
// results, final choice and ending. Rebuilt whenever the controller
// notifies (screen change or an action taken from the screen).
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../game/data.dart';
import '../game/game.dart';
import '../game/progress.dart';
import '../game/world.dart';
import 'sprites.dart';
import 'theme.dart';

class ScreenLayer extends StatelessWidget {
  const ScreenLayer({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return ListenableBuilder(
      listenable: g,
      builder: (context, _) {
        final id = g.state.screen;
        if (id == null) return const SizedBox.shrink();
        return _Screen(id: id);
      },
    );
  }
}

class _Screen extends StatelessWidget {
  final String id;
  const _Screen({required this.id});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final safe = g.safe;
    Decoration bg = const BoxDecoration(
      gradient: RadialGradient(
        radius: 1.1,
        colors: [
          Color.fromRGBO(6, 12, 24, 0.55),
          Color.fromRGBO(2, 5, 12, 0.88),
        ],
      ),
    );
    if (id == 'screen:title') {
      bg = const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color.fromRGBO(4, 18, 26, 0.25),
            Color.fromRGBO(4, 18, 26, 0.75),
          ],
        ),
      );
    } else if (id == 'screen:final') {
      bg = const BoxDecoration(color: Color.fromRGBO(30, 10, 40, 0.72));
    }
    final padding = EdgeInsets.fromLTRB(
      safe.left + 12,
      safe.top + 12,
      safe.right + 12,
      safe.bottom + 12,
    );
    final Widget inner;
    switch (id) {
      case 'screen:title':
        inner = _fill(padding, _title(context, g));
        break;
      case 'screen:nest':
        inner = Padding(
          padding: padding,
          child: _NestScreen(g: g),
        );
        break;
      case 'screen:pause':
        inner = _fill(padding, _pause(context, g));
        break;
      case 'screen:result':
        inner = _fill(padding, _result(context, g));
        break;
      case 'screen:final':
        inner = _fill(padding, _final(context, g));
        break;
      case 'screen:ending':
        inner = _fill(padding, _ending(context, g));
        break;
      case 'screen:cheat':
        inner = Padding(
          padding: padding,
          child: _CheatScreen(g: g),
        );
        break;
      default:
        inner = const SizedBox.shrink();
    }
    // A screen takes every touch (nothing reaches the playfield under it).
    return DecoratedBox(
      decoration: bg,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: SizedBox.expand(child: inner),
      ),
    );
  }

  /// Column that fills the screen (spacers grow) and scrolls if it must.
  Widget _fill(EdgeInsets padding, List<Widget> children) {
    return LayoutBuilder(
      builder: (context, box) {
        return SingleChildScrollView(
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: math.max(0, box.maxHeight - padding.vertical),
            ),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: _gap(children),
              ),
            ),
          ),
        );
      },
    );
  }
}

List<Widget> _gap(List<Widget> items, [double gap = 10]) {
  final out = <Widget>[];
  for (var i = 0; i < items.length; i++) {
    if (i > 0) out.add(SizedBox(height: gap));
    out.add(items[i]);
  }
  return out;
}

const _spacer = Expanded(child: SizedBox.shrink());

Widget _h2(BuildContext context, String text) {
  final cq = Cq.of(context);
  Widget line(bool left) => Expanded(
    child: Container(
      height: 2,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: left
              ? const [Color(0x00FFCF4A), C.gold]
              : const [C.gold, Color(0x00FFCF4A)],
        ),
      ),
    ),
  );
  return Row(
    children: [
      line(true),
      Flexible(
        flex: 4,
        child: OutlinedText(
          text,
          stroke: 6,
          style: display(
            cq.clampMin(22, 7, 34),
            color: C.goldHi,
            height: 1.1,
            letterSpacing: 0.8,
            shadows: const [Shadow(color: Color(0x99FFB020), blurRadius: 14)],
          ),
        ),
      ),
      line(false),
    ],
  );
}

Widget _sub(BuildContext context, String text, {Color color = C.subText}) {
  final cq = Cq.of(context);
  return Text(
    text,
    textAlign: TextAlign.center,
    style: body(cq.clampMin(13, 3.6, 16), color: color),
  );
}

Widget _row(List<Widget> children) => Wrap(
  alignment: WrapAlignment.center,
  crossAxisAlignment: WrapCrossAlignment.center,
  spacing: 12,
  runSpacing: 12,
  children: children,
);

// .evo: flex 1 1 0 with min-height 48 — it gives up its room first when the
// screen is short, so it reports only its minimum to the intrinsic pass.
Widget _evo(String sheet, String anim, {bool rays = false}) => Expanded(
  child: ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 48),
    child: _NoIntrinsic(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 280),
          child: AspectRatio(
            aspectRatio: 1,
            child: rays
                ? Stack(
                    fit: StackFit.expand,
                    children: [const _Rays(), AnimPortrait(sheet, anim)],
                  )
                : AnimPortrait(sheet, anim),
          ),
        ),
      ),
    ),
  ),
);

/// Slowly turning golden rays behind a hero portrait (victory / evolution).
class _Rays extends StatelessWidget {
  const _Rays();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _RaysPainter(GameScope.of(context)));
}

class _RaysPainter extends CustomPainter {
  final GameController g;
  _RaysPainter(this.g) : super(repaint: g.frame);
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.62;
    final t = g.state.clock;
    final paint = Paint()
      ..shader = RadialGradient(
        colors: const [Color(0x99FFE08A), Color(0x00FFB020)],
      ).createShader(Rect.fromCircle(center: c, radius: r));
    for (var i = 0; i < 12; i++) {
      final a = t * 0.35 + i * math.pi / 6;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + math.cos(a - 0.1) * r, c.dy + math.sin(a - 0.1) * r)
          ..lineTo(c.dx + math.cos(a + 0.1) * r, c.dy + math.sin(a + 0.1) * r)
          ..close(),
        paint,
      );
    }
    canvas.drawCircle(
      c,
      r * 0.45,
      Paint()
        ..shader = RadialGradient(
          colors: const [Color(0x88FFF6D0), Color(0x00FFF6D0)],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.45)),
    );
  }

  @override
  bool shouldRepaint(_RaysPainter old) => false;
}

/// Lineage skill icons: every atlas cell named `<id>_*` except the ultimate.
List<String> rosterSkillCells(GameController g, RosterDef r) {
  final cells = g.sheets.data[r.icon]?.cells.keys ?? const <String>[];
  return [
    for (final c in cells)
      if (c.startsWith('${r.id}_') && c != r.cell) c,
  ];
}

class _NoIntrinsic extends SingleChildRenderObjectWidget {
  const _NoIntrinsic({required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderNoIntrinsic();
}

class _RenderNoIntrinsic extends RenderProxyBox {
  @override
  double computeMinIntrinsicHeight(double width) => 0;
  @override
  double computeMaxIntrinsicHeight(double width) => 0;
}

Widget _statsPanel(GameResult r) {
  final dna = r.dna.values.fold<int>(0, (a, b) => a + b);
  Widget cell(int n, String label) => Expanded(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('$n', style: display(22, height: 1.1)),
        Text(label, style: body(11, color: C.smallText)),
      ],
    ),
  );
  return OrnatePanel(
    title: 'Rekap',
    child: Row(
      children: [
        cell(r.kills, 'Dikalahkan'),
        const SizedBox(width: 6),
        cell(r.eaten, 'Dimakan'),
        const SizedBox(width: 6),
        cell(dna, 'DNA'),
      ],
    ),
  );
}

/// .card (character picker).
class _CharCard extends StatelessWidget {
  final String cid;
  final bool sel;
  final String small;
  final String? badge;
  final VoidCallback onTap;
  const _CharCard({
    required this.cid,
    required this.sel,
    required this.small,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final cq = Cq.of(context);
    final c = chars[cid]!;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
        decoration: slotBox(selected: sel, radius: 12, accent: c.color),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AspectRatio(
                  aspectRatio: 1,
                  child: AnimPortrait(
                    '${cid.toUpperCase()}_E${g.state.save.era}',
                    'idle',
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  c.name,
                  style: display(
                    cq.clampMin(15, 4.4, 20),
                    color: sel ? C.goldHi : Colors.white,
                    height: 1.1,
                  ),
                ),
                Text(
                  c.role.toUpperCase(),
                  style: body(
                    9,
                    color: c.color,
                    weight: FontWeight.w900,
                  ).copyWith(letterSpacing: 1.2),
                ),
                const SizedBox(height: 2),
                Text(
                  small,
                  textAlign: TextAlign.center,
                  style: body(
                    cq.clampMin(10, 2.8, 12),
                    color: C.smallText,
                    height: 1.2,
                  ),
                ),
              ],
            ),
            if (badge != null)
              Positioned(
                top: 3,
                right: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: C.gold,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF2A1503)),
                  ),
                  child: Text(
                    badge!,
                    style: display(11, color: C.ink, height: 1.4),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

Widget _threeCards(List<Widget> cards) => IntrinsicHeight(
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < cards.length; i++) ...[
        if (i > 0) const SizedBox(width: 8),
        Expanded(child: cards[i]),
      ],
    ],
  ),
);

// ------------------------------------------------------------ title
List<Widget> _title(BuildContext context, GameController g) {
  final cq = Cq.of(context);
  final save = g.state.save;
  final logoSize = math.min(math.min(14 * cq.cqw, 11 * cq.cqh), 64.0);
  const shadow = [Shadow(color: C.ink, offset: Offset(0, 4))];
  return [
    _spacer,
    Column(
      children: [
        SizedBox(
          height: math.min(logoSize * 4.2, 46 * cq.cqh),
          child: Image.asset(
            'assets/images/logo.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.medium,
          ),
        ),
        OutlinedText(
          'Dari Sel ke Darat · Berevolusi sebelum komet jatuh',
          stroke: 5,
          style: display(
            logoSize * 0.42,
            color: C.mint,
            height: 1.1,
            letterSpacing: 0.5,
            shadows: shadow,
          ),
        ),
      ],
    ),
    _spacer,
    _threeCards([
      for (final cid in charIds)
        _CharCard(
          cid: cid,
          sel: save.char == cid,
          small: '${chars[cid]!.role} · ${chars[cid]!.short}',
          onTap: tapped(g, () {
            g.selectChar(cid);
            g.refresh();
          }),
        ),
    ]),
    _row([
      BigButton(
        save.started ? 'Lanjut' : 'Mulai',
        onTap: tapped(g, g.startGame),
      ),
    ]),
    Center(
      child: TextButton.icon(
        onPressed: tapped(g, () => g.showScreen('screen:cheat')),
        icon: const Icon(Icons.bug_report, size: 16, color: C.smallText),
        label: Text('Panel Cheat / Uji', style: body(12, color: C.smallText)),
      ),
    ),
  ];
}

// ------------------------------------------------------------ nest
class _NestScreen extends StatelessWidget {
  final GameController g;
  const _NestScreen({required this.g});

  @override
  Widget build(BuildContext context) {
    final cq = Cq.of(context);
    final state = g.state;
    final save = state.save;
    final amb = save.ambers.length;
    final eggs = save.eggs.length;
    if (g.selArea == null || g.selArea! > areas.length - 1) {
      g.selArea = state.run != null
          ? state.run!.areaIdx
          : math.min(save.unlocked, areas.length - 1);
    }
    final selArea = g.selArea!;

    final tabs = Row(
      children: [
        for (final (i, t) in const [
          ('peta', 'Peta'),
          ('tubuh', 'Tubuh'),
          ('tim', 'Tim'),
          ('kodeks', 'Kodeks'),
        ].indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tapped(g, () {
                g.nestTab = t.$1;
                g.refresh();
              }),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10),
                  ),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: g.nestTab == t.$1
                        ? const [Color(0xFF7A5520), Color(0xFF3A250A)]
                        : const [Color(0xFF1B2D48), Color(0xFF0A1424)],
                  ),
                  border: Border.all(
                    color: g.nestTab == t.$1
                        ? C.gold
                        : C.bronze.withValues(alpha: 0.6),
                    width: g.nestTab == t.$1 ? 2 : 1.2,
                  ),
                ),
                child: Center(
                  heightFactor: 1,
                  child: Text(
                    t.$2,
                    textAlign: TextAlign.center,
                    style: display(
                      cq.clampMin(13, 3.8, 16),
                      color: g.nestTab == t.$1 ? C.goldHi : C.subText,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );

    final Widget bodyContent = switch (g.nestTab) {
      'tubuh' => _tubuh(context),
      'peta' => _peta(context, selArea),
      'tim' => _tim(context),
      _ => _kodeks(context),
    };

    final blocked = areaBlockers(save, selArea).isNotEmpty;
    final run = state.run;
    final goRow = _row([
      if (run != null && run.mode == 'story' && run.over == null)
        BigButton('Kembali', alt: true, onTap: tapped(g, g.resume)),
      BigButton(
        '${blocked ? 'Terkunci' : 'Berangkat'}: ${areas[selArea].name}',
        dim: blocked,
        onTap: tapped(g, () => g.startArea(selArea)),
      ),
    ]);

    return OrnatePanel(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _gap([
          _h2(context, 'Sarang Evolusi'),
          _sub(
            context,
            '${chars[save.char]!.name} · ${eras[save.era - 1].name} · Lv ${save.level} · Amber $amb/${areas.length * 3} · Telur $eggs',
          ),
          _dnaRow(save),
          if (state.nestMsg.isNotEmpty)
            _sub(context, state.nestMsg, color: const Color(0xFFFFD2A8)),
          tabs,
          Expanded(
            child: SingleChildScrollView(
              key: PageStorageKey('nest-${g.nestTab}'),
              padding: const EdgeInsets.only(bottom: 4),
              child: bodyContent,
            ),
          ),
          goRow,
        ]),
      ),
    );
  }

  Widget _dnaRow(Save save) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final c in dnaColors)
        Container(
          padding: const EdgeInsets.fromLTRB(3, 2, 8, 2),
          decoration: slotBox(radius: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CellIcon('PROPS', 'dna_$c', size: 20),
              const SizedBox(width: 3),
              Text(
                '${save.dna[c] ?? 0}',
                style: display(
                  15,
                  height: 1.2,
                ).copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ),
    ],
  );

  Widget _slotHeader(String text) => Padding(
    padding: const EdgeInsets.only(top: 4),
    child: Row(
      children: [
        Container(width: 3, height: 14, color: C.gold),
        const SizedBox(width: 6),
        Flexible(
          child: Text(text, style: display(15, color: C.goldHi)),
        ),
      ],
    ),
  );

  /// CSS grid auto-fill minmax(min, 1fr) with full-width headers.
  Widget _autoGrid(double minW, double gap, List<Object> items) {
    return LayoutBuilder(
      builder: (context, box) {
        final cols = math.max(1, ((box.maxWidth + gap) / (minW + gap)).floor());
        final rows = <Widget>[];
        var cells = <Widget>[];
        void flush() {
          if (cells.isEmpty) return;
          while (cells.length < cols) {
            cells.add(const SizedBox.shrink());
          }
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < cells.length; i++) ...[
                    if (i > 0) SizedBox(width: gap),
                    Expanded(child: cells[i]),
                  ],
                ],
              ),
            ),
          );
          cells = [];
        }

        for (final it in items) {
          if (it is _Header) {
            flush();
            rows.add(it.child);
          } else {
            cells.add(it as Widget);
            if (cells.length == cols) flush();
          }
        }
        flush();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _gap(rows, gap),
        );
      },
    );
  }

  Widget _tubuh(BuildContext context) {
    final save = g.state.save;
    final items = <Object>[];
    for (final slot in slots) {
      final open = slotOpen(save, slot.id);
      items.add(
        _Header(
          _slotHeader(
            '${slot.name}${open ? '' : ' — terbuka di ${eras[slot.era - 1].name}'}',
          ),
        ),
      );
      for (final e in parts.entries) {
        final pid = e.key;
        final part = e.value;
        if (part.slot != slot.id) continue;
        final owned = save.owned[pid] == true;
        final on = save.equip[slot.id] == pid;
        final st = <Widget>[];
        Widget em(Widget child) => Container(
          padding: const EdgeInsets.symmetric(vertical: 1, horizontal: 7),
          decoration: BoxDecoration(
            color: const Color.fromRGBO(255, 255, 255, 0.12),
            borderRadius: BorderRadius.circular(8),
          ),
          child: child,
        );
        Widget emText(String t) => em(Text(t, style: display(12)));
        if (on) {
          st.add(emText('Terpasang'));
        } else if (owned) {
          st.add(emText('Pasang'));
        } else if (!open) {
          st.add(emText(eras[slot.era - 1].name));
        } else if (part.cost == null) {
          st.add(emText('Hadiah boss'));
        } else {
          st.add(emText(canAfford(save, part.cost) ? 'Buka' : 'Butuh'));
          for (final c in part.cost!.entries) {
            st.add(
              em(
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CellIcon('PROPS', 'dna_${c.key}', size: 14),
                    const SizedBox(width: 1),
                    Text('${c.value}', style: display(12)),
                  ],
                ),
              ),
            );
          }
        }
        Widget b = GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            g.partAction(pid);
            g.refresh();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
            decoration: slotBox(
              selected: on,
              accent: owned ? const Color(0xFF5FDC6A) : null,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Row(
                  children: [
                    CellIcon(part.icon, pid, size: 48),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(part.name, style: display(14, height: 1.15)),
                          const SizedBox(height: 2),
                          Text(
                            part.desc +
                                (part.tag != null
                                    ? ' · Kunci: ${tagName[part.tag]}'
                                    : ''),
                            style: body(11, color: C.smallText, height: 1.2),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: st,
                ),
              ],
            ),
          ),
        );
        if (!open) b = Opacity(opacity: 0.55, child: b);
        items.add(b);
      }
    }
    return _autoGrid(150, 8, items);
  }

  Widget _areaButton(
    BuildContext context, {
    required String title,
    required String small,
    required String right,
    bool sel = false,
    bool locked = false,
    VoidCallback? onTap,
    (String, String)? icon,
  }) {
    Widget b = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 56),
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        decoration: slotBox(selected: sel),
        child: Row(
          children: [
            if (icon != null) ...[
              CellIcon(icon.$1, icon.$2, size: 40),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: display(
                      17,
                      color: sel ? C.goldHi : Colors.white,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(small, style: body(12, color: C.smallText)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(right, textAlign: TextAlign.right, style: display(13)),
          ],
        ),
      ),
    );
    if (locked) b = Opacity(opacity: 0.5, child: b);
    return b;
  }

  Widget _peta(BuildContext context, int selArea) {
    final state = g.state;
    final save = state.save;
    final list = <Widget>[];
    var layer = 0;
    for (var i = 0; i < areas.length; i++) {
      final a = areas[i];
      if (a.layer != layer) {
        layer = a.layer;
        list.add(
          _slotHeader(
            layer >= act2Layer
                ? 'Babak 2 · ${layers[layer - 1].name}'
                : 'Lapisan ${layer <= 5 ? layer : '?'} · ${layers[layer - 1].name}',
          ),
        );
      }
      if ((a.id == 'retakan' || a.layer >= act2Layer || a.id == 'akhir') &&
          save.bosses['omega'] != true) {
        continue;
      }
      final blockers = areaBlockers(save, i);
      var got = 0;
      for (var k = 0; k < a.ambers.length; k++) {
        if (save.ambers['${a.id}-$k'] == true) got++;
      }
      final boss = bosses[a.boss]!;
      list.add(
        _areaButton(
          context,
          title: '${i + 1}. ${a.name}',
          small: blockers.isNotEmpty
              ? blockers.join(' · ')
              : '${boss.mini ? 'Mini boss' : 'Boss'}: ${boss.name.split(',')[0]}${a.dark ? ' · gelap' : ''}',
          right:
              '${save.bosses[a.boss] == true ? '✓ ' : ''}Amber $got/3${save.eggs[a.id] == true ? ' · Telur' : ''}',
          sel: selArea == i,
          locked: blockers.isNotEmpty,
          onTap: tapped(g, () {
            g.selArea = i;
            state.nestMsg = '';
            g.refresh();
          }),
        ),
      );
    }
    list.add(_slotHeader('Mode'));
    if (save.bosses['glob'] == true) {
      list.add(
        _areaButton(
          context,
          title: 'Gelombang Kepunahan',
          small: 'Bertahan tanpa akhir, papan peringkat',
          right: 'Terbaik ${save.bestWave}',
          icon: ('ICONS_SKILLS_C', 'ekspedisi'),
          onTap: tapped(g, g.startWave),
        ),
      );
    }
    final bossCount = [
      'anemora',
      'karkinos',
      'gulgara',
      'ignivora',
      'omega',
    ].where((b) => save.bosses[b] == true).length;
    list.add(
      _areaButton(
        context,
        title: 'Arena Boss Rush',
        small: bossCount >= 3
            ? 'Lawan ulang semua boss yang pernah kalah'
            : 'Terbuka setelah boss ketiga',
        right: 'Terbaik ${save.rushBest}',
        icon: ('ICONS_SKILLS_C', 'boss_rush'),
        locked: bossCount < 3,
        onTap: () {
          if (bossCount >= 3) tapped(g, g.startRush)();
        },
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _gap(list, 8),
    );
  }

  Widget _tim(BuildContext context) {
    final save = g.state.save;
    final eggs2 = save.eggs.length;
    final roster = <Object>[];
    for (final r in rosterExtra) {
      final ok = r.by != null
          ? save.bosses[r.by] == true
          : r.eggs != null
          ? eggs2 >= r.eggs!
          : r.codex
          ? codexComplete(save)
          : false;
      final cq = Cq.of(context);
      final preview = rosterPreviews[r.id];
      final playing = ok && preview != null && g.rosterPreview == r.id;
      roster.add(
        Opacity(
          opacity: ok ? 1 : 0.6,
          child: Container(
            padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
            decoration: slotBox(radius: 12, accent: ok ? C.teal : null),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: FractionallySizedBox(
                    widthFactor: 0.64,
                    child: AspectRatio(
                      aspectRatio: 1,
                      child: preview != null && playing
                          ? AnimPortrait(
                              preview,
                              'move',
                              offY: r.id == 'zetra' ? -0.2 : -0.08,
                            )
                          : r.icon.isEmpty
                          ? AnimPortrait('${r.cell}_E1', 'idle')
                          : CellIcon(r.icon, r.cell),
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  r.name,
                  style: display(cq.clampMin(15, 4.4, 20), height: 1.1),
                ),
                const SizedBox(height: 2),
                Text(
                  ok ? r.title : r.unlock,
                  textAlign: TextAlign.center,
                  style: body(
                    cq.clampMin(10, 2.8, 12),
                    color: C.smallText,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                // The lineage's three signature skills (atlas icons).
                Wrap(
                  spacing: 2,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final cell in rosterSkillCells(g, r))
                      Opacity(
                        opacity: ok ? 1 : 0.35,
                        child: Container(
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF0A1424),
                            border: Border.all(color: C.bronze, width: 1),
                          ),
                          child: CellIcon(r.icon, cell, size: 24),
                        ),
                      ),
                  ],
                ),
                if (ok && preview != null)
                  TextButton(
                    onPressed: tapped(g, () {
                      g.rosterPreview = playing ? null : r.id;
                      g.refresh();
                    }),
                    child: Text(playing ? 'Tutup animasi' : 'Lihat animasi'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _gap([
        _sub(context, 'Karakter utama'),
        _threeCards([
          for (final cid in charIds)
            _CharCard(
              cid: cid,
              sel: save.char == cid,
              small: chars[cid]!.short,
              badge: save.companion == cid ? 'Pendamping' : null,
              onTap: tapped(g, () {
                if (save.char == cid) return;
                g.selectChar(cid);
                g.refresh();
              }),
            ),
        ]),
        _sub(context, 'Pendamping (tombol potret saat bermain)'),
        _row([
          for (final cid in charIds)
            if (cid != save.char)
              BigButton(
                '${chars[cid]!.name}${save.companion == cid ? ' ✓' : ''}',
                alt: true,
                onTap: tapped(g, () {
                  g.setCompanion(cid);
                  g.refresh();
                }),
              ),
        ]),
        _expansionGallery(context),
        _sub(context, 'Garis keturunan lain'),
        _autoGrid(92, 8, roster),
      ]),
    );
  }

  Widget _expansionGallery(BuildContext context) {
    const entries = {
      'vesta': 'Vesta',
      'eon': 'Eon',
      'mutagor': 'Mutagor',
      'kriovora': 'Kriovora',
      'pecahan': 'Sang Pecahan',
      'penghapus': 'Penghapus Zaman',
    };
    final selected = g.expansionPreview;
    final character = selected == 'vesta' || selected == 'eon';
    final sheet = switch (selected) {
      'vesta' ||
      'eon' => '${selected!.toUpperCase()}_E${g.expansionPreviewEra}',
      'mutagor' || 'kriovora' => 'BOSSES_EXP_A',
      'pecahan' || 'penghapus' => 'BOSSES_EXP_B',
      _ => null,
    };
    final anim = character ? 'move' : '${selected}_showcase';
    final profile = switch (selected) {
      'vesta' => 'Pemakan bangkai · pemulihan HP dari bangkai di dekatnya',
      'eon' => 'Garis keturunan rahasia · dua pendamping',
      'mutagor' => 'Lembah Mutan · Raja Mutan',
      'kriovora' => 'Puncak Badai Salju · Mamut Gading Es',
      'pecahan' => 'Inti Komet · Penjaga Babak 2',
      'penghapus' => 'Akhir Zaman · Penjaga rahasia',
      _ => null,
    };
    return OrnatePanel(
      title: 'Galeri Babak 2',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            children: [
              for (final entry in entries.entries)
                ChoiceChip(
                  label: Text(entry.value),
                  selected: selected == entry.key,
                  onSelected: (open) {
                    g.expansionPreview = open ? entry.key : null;
                    g.refresh();
                  },
                ),
            ],
          ),
          if (profile != null) _sub(context, profile),
          if (character)
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 6,
              children: [
                for (final (i, era) in eras.take(5).indexed)
                  ChoiceChip(
                    label: Text(era.name),
                    selected: g.expansionPreviewEra == i + 1,
                    onSelected: (_) {
                      g.expansionPreviewEra = i + 1;
                      g.refresh();
                    },
                  ),
              ],
            ),
          if (sheet != null)
            SizedBox(
              width: 260,
              height: 150,
              child: AnimPortrait(sheet, anim, reference: anim, offY: -0.06),
            ),
        ],
      ),
    );
  }

  Widget _kodeks(BuildContext context) {
    final save = g.state.save;
    final n = enemies.keys.where((e) => (save.codex[e] ?? 0) > 0).length;
    final grid = <Object>[];
    for (final e in enemies.entries) {
      final cnt = save.codex[e.key] ?? 0;
      Widget art = SizedBox(
        width: 72,
        height: 72,
        child: AnimPortrait(e.value.sheet, '${e.key}_move'),
      );
      if (cnt == 0) {
        art = Opacity(
          opacity: 0.6,
          child: ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.black, BlendMode.srcIn),
            child: art,
          ),
        );
      }
      grid.add(
        Container(
          padding: const EdgeInsets.all(6),
          decoration: slotBox(accent: cnt > 0 ? const Color(0xFF7FC0FF) : null),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              art,
              const SizedBox(height: 2),
              Text(
                cnt > 0 ? e.value.name : '???',
                textAlign: TextAlign.center,
                style: display(13, height: 1.15),
              ),
              const SizedBox(height: 2),
              Text(
                cnt > 0
                    ? 'Dimakan $cnt× · ${e.value.fact}'
                    : 'Makan untuk mencatat',
                textAlign: TextAlign.center,
                style: body(10, color: C.smallText, height: 1.2),
              ),
            ],
          ),
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: _gap([
        _sub(context, 'Kodeks Spesies $n/${enemies.length}'),
        _autoGrid(96, 8, grid),
        if (save.echoes.values.any((found) => found)) ...[
          _sub(context, 'Jejak Bintang Kepunahan'),
          for (final area in areas)
            if (save.echoes[area.id] == true)
              Padding(
                padding: const EdgeInsets.all(8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(area.name, style: display(14)),
                    const SizedBox(height: 4),
                    Text(
                      storyEchoes[area.id]!,
                      style: body(12, color: C.smallText),
                    ),
                  ],
                ),
              ),
        ],
      ]),
    );
  }
}

class _Header {
  final Widget child;
  const _Header(this.child);
}

// ------------------------------------------------------------ pause
List<Widget> _pause(BuildContext context, GameController g) => [
  _spacer,
  _h2(context, 'Jeda'),
  Column(
    children: _gap([
      if (g.state.run case final run?)
        _PauseSummary(g: g, areaIdx: run.areaIdx),
      BigButton('Lanjut', onTap: tapped(g, g.resume)),
      BigButton(
        'Ke Sarang',
        alt: true,
        onTap: tapped(g, () => g.openNest(true)),
      ),
      BigButton(
        g.audio.muted ? 'Suara: Mati' : 'Suara: Nyala',
        alt: true,
        onTap: tapped(g, () {
          g.audio.setMuted(!g.audio.muted);
          g.refresh();
        }),
      ),
      BigButton(
        'Panel Cheat / Uji',
        alt: true,
        onTap: tapped(g, () => g.showScreen('screen:cheat')),
      ),
    ], 12),
  ),
  _spacer,
];

// ------------------------------------------------------------ result
List<Widget> _result(BuildContext context, GameController g) {
  final save = g.state.save;
  final r = g.state.result ?? const GameResult(kind: 'lose');
  final out = <Widget>[_spacer];
  if (r.kind == 'win') {
    out.add(_h2(context, r.evolved ? 'Evolusi!' : 'Kemenangan!'));
    out.add(
      _sub(
        context,
        r.evolved
            ? '${chars[save.char]!.name} kini ${eras[save.era - 1].name}'
            : areas[r.area].name,
      ),
    );
    out.add(
      _evo(
        '${save.char.toUpperCase()}_E${save.era}',
        r.evolved ? 'ultimate' : 'idle',
        rays: true,
      ),
    );
    final lines = <String>[
      if (r.part != null) 'Bagian tubuh baru: ${parts[r.part]!.name}',
      if (r.unlock != null) 'Area terbuka: ${areas[r.unlock!].name}',
      if (r.evolved) 'Slot tubuh baru terbuka di Sarang',
      if (r.newChar != null) 'Garis keturunan terbuka: ${r.newChar}',
    ];
    out.addAll(lines.map((l) => _sub(context, l)));
    out.add(_statsPanel(r));
    out.add(
      _row([
        if (r.area + 1 < areas.length)
          BigButton(
            'Lanjut Jelajah',
            onTap: tapped(g, () => g.startArea(r.area + 1)),
          ),
        BigButton(
          'Ke Sarang',
          alt: true,
          onTap: tapped(g, () => g.openNest(true)),
        ),
      ]),
    );
  } else if (r.kind == 'rush') {
    out.add(
      _h2(context, r.all ? 'Semua Boss Tumbang!' : '${r.n} Boss Tumbang'),
    );
    out.add(
      _sub(context, r.best ? 'Rekor baru!' : 'Terbaik: ${save.rushBest}'),
    );
    out.add(_statsPanel(r));
    out.add(
      _row([
        BigButton('Ulangi', onTap: tapped(g, g.startRush)),
        BigButton(
          'Ke Sarang',
          alt: true,
          onTap: tapped(g, () => g.openNest(true)),
        ),
      ]),
    );
  } else if (r.kind == 'wave') {
    out.add(_h2(context, 'Bertahan ${r.waves} Gelombang'));
    out.add(
      _sub(context, r.best ? 'Rekor baru!' : 'Terbaik: ${save.bestWave}'),
    );
    out.add(_statsPanel(r));
    out.add(
      _row([
        BigButton('Ulangi', onTap: tapped(g, g.startWave)),
        BigButton(
          'Ke Sarang',
          alt: true,
          onTap: tapped(g, () => g.openNest(true)),
        ),
      ]),
    );
  } else {
    out.add(_h2(context, 'Kalah!'));
    out.add(
      _sub(
        context,
        r.near > 0
            ? 'Boss tinggal ${r.near}% HP!'
            : 'DNA yang terkumpul tetap milikmu',
      ),
    );
    out.add(_statsPanel(r));
    out.add(
      _row([
        BigButton('Coba Lagi', onTap: tapped(g, g.retry)),
        BigButton(
          'Ke Sarang',
          alt: true,
          onTap: tapped(g, () => g.openNest(true)),
        ),
      ]),
    );
  }
  out.add(_spacer);
  return out;
}

// ------------------------------------------------------------ final choice
List<Widget> _final(BuildContext context, GameController g) => [
  _spacer,
  _h2(context, 'Evolusi Terakhir'),
  _sub(
    context,
    'Semua bagian tubuhmu menyala. Pilih bentuk akhir untuk serangan penutup.',
  ),
  Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: _gap([
      for (final f in finalForms)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: tapped(g, () => g.chooseFinal(f.id)),
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFFE9A8), width: 3),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color.fromRGBO(90, 60, 10, 0.9),
                  Color.fromRGBO(40, 20, 5, 0.9),
                ],
              ),
            ),
            child: Row(
              children: [
                CellIcon('ICONS_SKILLS', f.fx, size: 64),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        f.name,
                        style: display(20, color: C.cream, height: 1.1),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        f.desc,
                        style: body(12, color: const Color(0xFFFFECCC)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
    ]),
  ),
  _spacer,
];

// ------------------------------------------------------------ ending
List<Widget> _ending(BuildContext context, GameController g) {
  final save = g.state.save;
  final f =
      finalForms.where((q) => q.id == g.state.result?.finalId).firstOrNull ??
      finalForms[0];
  final epilogue = areaIndex['retakan']!;
  final epilogueBlockers = areaBlockers(save, epilogue);
  final act2 = areaIndex['lembah']!;
  final act2Open = areaBlockers(save, act2).isEmpty;
  return [
    _spacer,
    _h2(context, 'Tamat'),
    _sub(context, f.name),
    _sub(context, f.ending),
    _evo('${save.char.toUpperCase()}_E5', 'ultimate'),
    Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const CellIcon('ICONS_SKILLS_C', 'galeri', size: 32),
        const SizedBox(width: 6),
        _sub(context, 'Galeri ending ${save.endings.length}/3'),
      ],
    ),
    _row([
      for (final q in finalForms)
        Opacity(
          opacity: save.endings.contains(q.id) ? 1 : 0.25,
          child: CellIcon('ICONS_SKILLS', q.fx, size: 56),
        ),
    ]),
    if (epilogueBlockers.isNotEmpty)
      _sub(context, 'Retakan Waktu · ${epilogueBlockers.join(' · ')}'),
    _row([
      if (act2Open)
        BigButton(
          'Babak 2: Hujan Meteor',
          onTap: tapped(g, () => g.startArea(act2)),
        ),
      if (epilogueBlockers.isEmpty)
        BigButton(
          'Masuki Retakan Waktu',
          onTap: tapped(g, () => g.startArea(epilogue)),
        ),
      BigButton(
        'Ke Sarang',
        alt: true,
        onTap: tapped(g, () => g.openNest(true)),
      ),
    ]),
    _spacer,
  ];
}

// ------------------------------------------------------------ pause summary
/// Character sheet strip on the pause menu (MMO "character" pane).
class _PauseSummary extends StatelessWidget {
  final GameController g;
  final int areaIdx;
  const _PauseSummary({required this.g, required this.areaIdx});

  @override
  Widget build(BuildContext context) {
    final save = g.state.save;
    final st = computeStats(save);
    final c = chars[save.char]!;
    Widget stat(String k, String v) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(v, style: display(16, color: C.goldHi, height: 1.1)),
        Text(k, style: body(10, color: C.smallText)),
      ],
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: OrnatePanel(
        title: '${c.name} · Lv ${save.level}',
        child: Row(
          children: [
            SizedBox(
              width: 72,
              height: 72,
              child: AnimPortrait(
                '${save.char.toUpperCase()}_E${save.era}',
                'idle',
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${eras[save.era - 1].name} · ${areas[areaIdx].name}',
                    style: body(12, color: C.mint),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      stat('HP', '${st.maxHp}'),
                      stat('ATK', st.atk.toStringAsFixed(0)),
                      stat('DEF', '${(st.def * 100).round()}%'),
                      stat('KRIT', '${(st.crit * 100).round()}%'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ cheat panel
/// Testing tools: toggles that change the rules and one-shot actions that
/// jump the save forward. Cheats live on GameState and are never saved.
class _CheatScreen extends StatelessWidget {
  final GameController g;
  const _CheatScreen({required this.g});

  @override
  Widget build(BuildContext context) {
    final ch = g.state.cheats;
    final save = g.state.save;
    final inRun = g.state.run != null && g.state.run!.over == null;
    void set(VoidCallback f) {
      f();
      g.audio.play('tap');
      g.refresh();
    }

    Widget toggle(String label, String sub, bool v, ValueChanged<bool> on) =>
        Container(
          margin: const EdgeInsets.only(bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          decoration: slotBox(selected: v),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: display(
                        15,
                        color: v ? C.goldHi : Colors.white,
                        height: 1.3,
                      ),
                    ),
                    Text(sub, style: body(11, color: C.smallText)),
                  ],
                ),
              ),
              Switch(
                value: v,
                activeThumbColor: C.gold,
                onChanged: (x) => set(() => on(x)),
              ),
            ],
          ),
        );

    Widget action(String label, IconData icon, VoidCallback? f) => Opacity(
      opacity: f == null ? 0.4 : 1,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: f == null ? null : () => set(f),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: slotBox(radius: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: C.gold),
              const SizedBox(width: 6),
              Text(label, style: display(13, height: 1.2)),
            ],
          ),
        ),
      ),
    );

    return OrnatePanel(
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _h2(context, 'Panel Cheat'),
          const SizedBox(height: 4),
          _sub(
            context,
            'Untuk pengujian. Tidak disimpan ke save kecuali DNA/area/era.',
          ),
          const SizedBox(height: 8),
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  toggle(
                    'Mode Dewa',
                    'Tidak menerima damage',
                    ch.god,
                    (v) => ch.god = v,
                  ),
                  toggle(
                    'Sekali Pukul',
                    'Musuh mati sekali serang, boss -12%/hit',
                    ch.oneHit,
                    (v) => ch.oneHit = v,
                  ),
                  toggle(
                    'Tanpa Cooldown',
                    'Skill, dash, pendamping, ultimate selalu siap',
                    ch.noCooldown,
                    (v) => ch.noCooldown = v,
                  ),
                  toggle(
                    'Tampilkan FPS',
                    'FPS, frame terburuk, waktu build & raster',
                    ch.showFps,
                    (v) => ch.showFps = v,
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: slotBox(),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Kecepatan waktu',
                          style: display(15, height: 1.3),
                        ),
                        for (final sp in const [0.25, 0.5, 1.0, 2.0])
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: ChoiceChip(
                              label: Text('${sp}x'),
                              selected: ch.timeScale == sp,
                              selectedColor: C.gold,
                              checkmarkColor: C.ink,
                              labelStyle: display(13, color: Colors.white)
                                  .copyWith(
                                    color: WidgetStateColor.resolveWith(
                                      (st) => st.contains(WidgetState.selected)
                                          ? C.ink
                                          : Colors.white,
                                    ),
                                  ),
                              onSelected: (_) => set(() => ch.timeScale = sp),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(8),
                    decoration: slotBox(),
                    child: Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'Era (${eras[save.era - 1].name})',
                          style: display(15, height: 1.3),
                        ),
                        for (var e = 1; e <= 5; e++)
                          Padding(
                            padding: const EdgeInsets.only(left: 4),
                            child: ChoiceChip(
                              label: Text('$e'),
                              selected: save.era == e,
                              selectedColor: C.gold,
                              checkmarkColor: C.ink,
                              labelStyle: display(13, color: Colors.white)
                                  .copyWith(
                                    color: WidgetStateColor.resolveWith(
                                      (st) => st.contains(WidgetState.selected)
                                          ? C.ink
                                          : Colors.white,
                                    ),
                                  ),
                              onSelected: (_) => set(() => g.cheatSetEra(e)),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      action('+500 DNA', Icons.science, () => g.cheatDna()),
                      action('Buka Semua', Icons.lock_open, g.cheatUnlockAll),
                      action(
                        '+5 Level',
                        Icons.trending_up,
                        inRun ? () => g.cheatLevelUp() : null,
                      ),
                      action(
                        'Bunuh Semua',
                        Icons.flash_on,
                        inRun ? g.cheatKillAll : null,
                      ),
                      action(
                        'Pulihkan HP',
                        Icons.favorite,
                        inRun
                            ? () => g.state.run!.player.hp =
                                  g.state.run!.player.maxHp
                            : null,
                      ),
                      action(
                        'Preview Evolusi',
                        Icons.auto_awesome,
                        inRun ? g.cheatEvolve : null,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          _row([
            BigButton(
              inRun ? 'Lanjut Main' : 'Kembali',
              onTap: tapped(
                g,
                () => inRun
                    ? g.resume()
                    : g.showScreen(
                        g.state.run == null ? 'screen:title' : 'screen:nest',
                      ),
              ),
            ),
          ]),
        ],
      ),
    );
  }
}
