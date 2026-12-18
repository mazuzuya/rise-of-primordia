// Touch controls: joystick (left) and the action grid (right):
//   s0 s1 s2 ult
//   comp dash [attack]
// Buttons act on pointer down, like the JS build.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/data.dart';
import '../game/progress.dart' show slotOpen;
import 'sprites.dart';
import 'theme.dart';

class ControlsBand extends StatelessWidget {
  const ControlsBand({super.key});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final m = g.controls;
    return ValueListenableBuilder<int>(
      valueListenable: g.hud,
      builder: (context, _, _) {
        final run = g.state.run;
        final save = g.state.save;
        final c = chars[save.char]!;
        final p = run?.player;
        final organ = slotOpen(save, 'organ')
            ? organSkills[save.equip['organ']]
            : null;
        Widget act(String id, double size, Widget Function() inner) =>
            _ActButton(
              id: id,
              size: size,
              pressed: g.pressed.contains(id),
              child: inner(),
            );
        final s = m.btn;
        // No band: the controls float over the scenery.
        return Padding(
          padding: EdgeInsets.fromLTRB(
            m.padX,
            m.padTop,
            m.padX,
            m.padBottom + g.safe.bottom,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              _Joystick(size: m.joy),
              if (run != null)
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    act(
                      run.physics == 'land' ? 'jump' : 'rise',
                      s * 0.77,
                      () => const Icon(Icons.arrow_upward, size: 20),
                    ),
                    if (run.physics != 'land') ...[
                      SizedBox(height: m.gap),
                      act(
                        'dive',
                        s * 0.77,
                        () => const Icon(Icons.arrow_downward, size: 20),
                      ),
                    ],
                    if (organ != null) ...[
                      SizedBox(height: m.gap),
                      Tooltip(
                        message: organ.name,
                        child: act(
                          'organ',
                          s * 0.77,
                          () => _SkillFace(
                            icon: organ.id,
                            cd: (p?.organCd ?? 0) / organ.cd,
                            cdSecs: p?.organCd ?? 0,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              const SizedBox(width: 8),
              // Narrow phones: the action grid scales down instead of overflowing.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.bottomRight,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (var i = 0; i < 3; i++) ...[
                            act(
                              's$i',
                              s,
                              () => _SkillFace(
                                icon: c.skills[i].id,
                                cd: p == null
                                    ? 0
                                    : p.skillCd[i] / c.skills[i].cd,
                                cdSecs: p?.skillCd[i] ?? 0,
                              ),
                            ),
                            SizedBox(width: m.gap),
                          ],
                          act(
                            'ult',
                            s,
                            () => _UltFace(
                              icon: c.ultId,
                              u: p?.ult ?? 0,
                              size: s,
                              clock: g.state.clock,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: m.gap),
                      SizedBox(
                        height: math.max(s, m.attack),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            act(
                              'comp',
                              s,
                              () => _CompFace(
                                char: save.companion,
                                era: save.era,
                                cd: p == null ? 0 : p.compCd / 14,
                              ),
                            ),
                            SizedBox(width: m.gap),
                            act(
                              'dash',
                              s,
                              () => _IconFace(
                                icon: 'dash',
                                cd: p == null ? 0 : p.dashCd / 1.1,
                              ),
                            ),
                            SizedBox(width: m.gap),
                            SizedBox(
                              width: s * 2 + m.gap,
                              child: Center(
                                child: act(
                                  'attack',
                                  m.attack,
                                  () => const _IconFace(icon: 'bite'),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ------------------------------------------------------------ joystick
class _Joystick extends StatelessWidget {
  final double size;
  const _Joystick({required this.size});

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final center = Offset(size / 2, size / 2);
    final max = size * 0.36;
    final knob = (size - 6) * 0.44;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        g.audio.unlock();
        g.joyPointer = e.pointer;
        g.moveJoy(e.localPosition - center, max);
      },
      onPointerMove: (e) {
        if (e.pointer == g.joyPointer) g.moveJoy(e.localPosition - center, max);
      },
      onPointerUp: (e) {
        if (e.pointer == g.joyPointer) g.endJoy();
      },
      onPointerCancel: (e) {
        if (e.pointer == g.joyPointer) g.endJoy();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    radius: 0.7071,
                    colors: [
                      Color.fromRGBO(255, 255, 255, 0.04),
                      Color.fromRGBO(8, 14, 26, 0.32),
                    ],
                  ),
                  border: Border.all(
                    color: const Color.fromRGBO(255, 255, 255, 0.26),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            const Positioned.fill(child: CustomPaint(painter: _JoyArrows())),
            Positioned(
              left: center.dx - knob / 2 + g.joyKnob.dx,
              top: center.dy - knob / 2 + g.joyKnob.dy,
              width: knob,
              height: knob,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const RadialGradient(
                    center: Alignment(-0.2, -0.3),
                    radius: 0.885,
                    colors: [Color(0xEEFFFFFF), Color(0x99C8D6E8)],
                  ),
                  border: Border.all(
                    color: const Color(0x66FFFFFF),
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JoyArrows extends CustomPainter {
  const _JoyArrows();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color.fromRGBO(255, 255, 255, 0.35);
    final w = size.width, h = size.height;
    const inset = 1.5 + 7.0; // border + offset
    void tri(Offset a, Offset b, Offset c) => canvas.drawPath(
      Path()
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy)
        ..lineTo(c.dx, c.dy)
        ..close(),
      paint,
    );
    // Each CSS arrow is a 12px border box whose coloured half points outward.
    tri(
      Offset(w / 2, inset),
      Offset(w / 2 - 6, inset + 6),
      Offset(w / 2 + 6, inset + 6),
    ); // up
    tri(
      Offset(w / 2, h - inset),
      Offset(w / 2 - 6, h - inset - 6),
      Offset(w / 2 + 6, h - inset - 6),
    ); // down
    tri(
      Offset(inset, h / 2),
      Offset(inset + 6, h / 2 - 6),
      Offset(inset + 6, h / 2 + 6),
    ); // left
    tri(
      Offset(w - inset, h / 2),
      Offset(w - inset - 6, h / 2 - 6),
      Offset(w - inset - 6, h / 2 + 6),
    ); // right
  }

  @override
  bool shouldRepaint(_JoyArrows old) => false;
}

// ------------------------------------------------------------ buttons
class _ActButton extends StatelessWidget {
  final String id;
  final double size;
  final bool pressed;
  final Widget child;
  const _ActButton({
    required this.id,
    required this.size,
    required this.pressed,
    required this.child,
  });

  static const _faces = {
    'attack': ([Color(0xFFFF7A4C), Color(0xFF8E1F18)], Color(0xFFFFE1D2)),
    'comp': (
      [Color(0xFF2E6A86), Color(0xFF0B2233)],
      Color.fromRGBO(230, 250, 255, 0.75),
    ),
    'ult': ([Color(0xFF8A6A1C), Color(0xFF2A1A04)], Color(0xFFFFE9A8)),
  };

  static const _ring = {'attack': Color(0xCCFF9A6C), 'ult': Color(0xCCFFD86A)};

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    final face =
        _faces[id] ??
        (
          const [Color(0xFF23415E), Color(0xFF0A1626)],
          const Color.fromRGBO(230, 250, 255, 0.75),
        );
    void up() {
      g.pressed.remove(id);
      g.pokeHud();
      if (id == 'attack') g.state.input.attackHeld = false;
    }

    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (_) {
        g.pressed.add(id);
        g.pokeHud();
        if (id == 'attack') g.state.input.attackHeld = true;
        g.queueAction(id);
      },
      onPointerUp: (_) => up(),
      onPointerCancel: (_) => up(),
      onPointerMove: (e) {
        // pointerleave: a finger sliding off the button releases it.
        final r = Offset.zero & Size(size, size);
        if (!r.contains(e.localPosition) && g.pressed.contains(id)) up();
      },
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // Floating glass disc tinted by the action, thin light ring.
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.2, -0.4),
                    radius: 0.95,
                    colors: [
                      face.$1[0].withValues(alpha: pressed ? 0.85 : 0.6),
                      face.$1[1].withValues(alpha: pressed ? 0.75 : 0.45),
                    ],
                  ),
                  border: Border.all(
                    color: _ring[id] ?? const Color(0x47FFFFFF),
                    width: 1.5,
                  ),
                ),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(3),
                child: AnimatedScale(
                  scale: pressed ? 0.88 : 1,
                  duration: Duration.zero,
                  child: child,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Icon inset 12% (76% box) with an optional cooldown sweep.
class _IconFace extends StatelessWidget {
  final String icon;
  final double cd;
  const _IconFace({required this.icon, this.cd = 0});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final inner = box.maxWidth;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: inner * 0.12,
              top: inner * 0.12,
              child: CellIcon('ICONS_SKILLS', icon, size: inner * 0.76),
            ),
            if (cd > 0)
              Positioned.fill(child: CustomPaint(painter: _CdSweep(cd))),
          ],
        );
      },
    );
  }
}

class _SkillFace extends StatelessWidget {
  final String icon;
  final double cd, cdSecs;
  const _SkillFace({
    required this.icon,
    required this.cd,
    required this.cdSecs,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _IconFace(icon: icon, cd: cd),
        if (cdSecs > 0)
          Center(
            child: OutlinedText(
              '${cdSecs.ceil()}',
              style: display(15),
              softWrap: false,
            ),
          ),
      ],
    );
  }
}

class _UltFace extends StatelessWidget {
  final String icon;
  final double u, size, clock;
  const _UltFace({
    required this.icon,
    required this.u,
    required this.size,
    required this.clock,
  });

  @override
  Widget build(BuildContext context) {
    final full = u >= 1;
    final glow = full ? (1 - math.cos(clock / 0.8 * 2 * math.pi)) / 2 : 0.0;
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.expand,
      children: [
        if (glow > 0)
          Positioned(
            left: -3,
            top: -3,
            right: -3,
            bottom: -3,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Color.fromRGBO(255, 210, 80, 0.85 * glow),
                    blurRadius: 22 * glow,
                    spreadRadius: 6 * glow,
                  ),
                ],
              ),
            ),
          ),
        // .ring: inset -6px around the padding box, masked to a band.
        Positioned(
          left: -6,
          top: -6,
          right: -6,
          bottom: -6,
          child: CustomPaint(painter: _UltRing((u * 100).floor() / 100)),
        ),
        _IconFace(icon: icon),
      ],
    );
  }
}

class _CompFace extends StatelessWidget {
  final String char;
  final int era;
  final double cd;
  const _CompFace({required this.char, required this.era, required this.cd});

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: LayoutBuilder(
        builder: (context, box) {
          final inner = box.maxWidth;
          return Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: inner * 0.04,
                top: inner * 0.04,
                width: inner * 0.92,
                height: inner * 0.92,
                child: AnimPortrait(
                  '${char.toUpperCase()}_E$era',
                  'idle',
                  zoom: 1.1,
                  offY: 0.04,
                  timeScale: 0.7,
                ),
              ),
              if (cd > 0)
                Positioned.fill(child: CustomPaint(painter: _CdSweep(cd))),
              Positioned(
                left: 0,
                right: 0,
                bottom: 2,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    decoration: BoxDecoration(
                      color: C.panelSolid,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      chars[char]!.name,
                      softWrap: false,
                      style: display(10, height: 1.3),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// conic-gradient(rgba(5,14,20,.72) cd*360deg, transparent 0), from the top.
class _CdSweep extends CustomPainter {
  final double f;
  _CdSweep(this.f);
  @override
  void paint(Canvas canvas, Size size) {
    if (f <= 0) return;
    final r = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: size.width / 2 + 1,
    );
    canvas.drawArc(
      r,
      -math.pi / 2,
      2 * math.pi * f.clamp(0.0, 1.0),
      true,
      Paint()..color = const Color.fromRGBO(5, 14, 20, 0.72),
    );
  }

  @override
  bool shouldRepaint(_CdSweep old) => old.f != f;
}

class _UltRing extends CustomPainter {
  final double u;
  _UltRing(this.u);
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width;
    final c = size.center(Offset.zero);
    final outer = s / 2;
    final inner =
        0.6 * s * math.sqrt2 / 2; // mask: transparent 60% of farthest-corner
    final band = outer - inner;
    final rect = Rect.fromCircle(center: c, radius: inner + band / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = band;
    paint.color = const Color.fromRGBO(255, 255, 255, 0.12);
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint);
    if (u > 0) {
      paint.color = C.gold;
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * u.clamp(0.0, 1.0),
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_UltRing old) => old.u != u;
}
