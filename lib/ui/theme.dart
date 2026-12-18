// Game look, ported from styles.css. Display face: Lilita One (chunky,
// matches the bold-outlined painted art); small print: Nunito.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game.dart';

class C {
  static const ink = Color(0xFF0B1520);
  static const panel = Color.fromRGBO(12, 22, 36, 0.88);
  static const panelSolid = Color(0xFF13233A);
  static const edge = Color.fromRGBO(214, 176, 92, 0.75);
  // MMORPG frame metals.
  static const bronze = Color(0xFFB8893A);
  static const bronzeDark = Color(0xFF5A3F15);
  static const goldHi = Color(0xFFFFEDB0);
  static const navyTop = Color(0xFF1B2D48);
  static const navyBottom = Color(0xFF0A1424);
  static const mana = Color(0xFF4FA8FF);
  static const xp = Color(0xFFB57BFF);
  static const teal = Color(0xFF2FD3C4);
  static const gold = Color(0xFFFFCF4A);
  static const red = Color(0xFFFF5A4F);
  static const green = Color(0xFF5FDC6A);
  static const blue = Color(0xFF44B8FF);
  static const pale = Color(0xFFD7F6FF);
  static const subText = Color(0xFFCFEEF6);
  static const smallText = Color(0xFFBFE5EE);
  static const mint = Color(0xFF8FF0E2);
  static const cream = Color(0xFFFFE8A8);
}

/// Container-query units of the game frame (#app = the whole window).
class Cq {
  final double w, h;
  const Cq(this.w, this.h);
  factory Cq.of(BuildContext context) {
    final s = MediaQuery.sizeOf(context);
    return Cq(s.width, s.height);
  }
  double get min => math.min(w, h) / 100;
  double get cqw => w / 100;
  double get cqh => h / 100;
  double clampMin(double lo, double k, double hi) => cssClamp(lo, k * min, hi);
}

TextStyle display(
  double size, {
  Color color = Colors.white,
  double? height,
  double letterSpacing = 0,
  List<Shadow>? shadows,
}) => TextStyle(
  fontFamily: 'LilitaOne',
  fontSize: size,
  color: color,
  height: height,
  letterSpacing: letterSpacing,
  shadows: shadows,
  fontWeight: FontWeight.w400,
);

TextStyle body(
  double size, {
  Color color = Colors.white,
  double? height,
  FontWeight weight = FontWeight.w700,
}) => TextStyle(
  fontFamily: 'Nunito',
  fontSize: size,
  color: color,
  height: height,
  fontWeight: weight,
);

/// Text with an outline painted under the fill (CSS -webkit-text-stroke +
/// paint-order: stroke fill). [stroke] is the full CSS stroke width.
class OutlinedText extends StatelessWidget {
  final String text;
  final TextStyle style;
  final double stroke;
  final Color strokeColor;
  final TextAlign textAlign;
  final int? maxLines;
  final bool softWrap;
  const OutlinedText(
    this.text, {
    super.key,
    required this.style,
    this.stroke = 3,
    this.strokeColor = C.ink,
    this.textAlign = TextAlign.center,
    this.maxLines,
    this.softWrap = true,
  });

  @override
  Widget build(BuildContext context) {
    // The shadow belongs under the outline (CSS paints text-shadow first).
    final strokeStyle = TextStyle(
      fontFamily: style.fontFamily,
      fontSize: style.fontSize,
      fontWeight: style.fontWeight,
      height: style.height,
      letterSpacing: style.letterSpacing,
      fontFeatures: style.fontFeatures,
      shadows: style.shadows,
      foreground: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeJoin = StrokeJoin.round
        ..color = strokeColor,
    );
    final fillStyle = style.copyWith(shadows: const []);
    return Stack(
      alignment: textAlign == TextAlign.left || textAlign == TextAlign.start
          ? Alignment.topLeft
          : Alignment.topCenter,
      children: [
        Text(
          text,
          style: strokeStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          softWrap: softWrap,
        ),
        Text(
          text,
          style: fillStyle,
          textAlign: textAlign,
          maxLines: maxLines,
          softWrap: softWrap,
        ),
      ],
    );
  }
}

/// Plays the tap sound, then runs [onTap] (the JS btn() helper).
VoidCallback tapped(GameController g, VoidCallback onTap) => () {
  g.audio.unlock();
  g.audio.play('tap');
  onTap();
};

/// .big-btn (gold) / .big-btn.alt (teal).
class BigButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool alt;
  final bool dim;
  const BigButton(
    this.label, {
    super.key,
    required this.onTap,
    this.alt = false,
    this.dim = false,
  });

  @override
  Widget build(BuildContext context) {
    final cq = Cq.of(context);
    // Beveled metal plate: gold (primary) or steel-teal (secondary).
    final grad = alt
        ? const [Color(0xFF3E7D93), Color(0xFF1C4458), Color(0xFF10293A)]
        : const [Color(0xFFFFE08A), Color(0xFFE9A93A), Color(0xFF9C5F12)];
    final rim = alt ? const Color(0xFF9FDCEB) : C.goldHi;
    final textColor = alt ? C.goldHi : const Color(0xFF2A1503);
    Widget b = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52, minWidth: 180),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          color: const Color(0xFF1A0F05),
          boxShadow: const [
            BoxShadow(
              color: Color(0xAA000000),
              offset: Offset(0, 4),
              blurRadius: 6,
            ),
          ],
        ),
        padding: const EdgeInsets.all(2),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 26),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: rim, width: 1.5),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: grad,
              stops: const [0, 0.55, 1],
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const _Gem(size: 7),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: display(
                    cq.clampMin(17, 5.0, 24),
                    color: textColor,
                    height: 1.2,
                    letterSpacing: 0.4,
                    shadows: [
                      Shadow(
                        color: alt
                            ? const Color(0xFF000000)
                            : const Color(0x88FFF6D0),
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              const _Gem(size: 7),
            ],
          ),
        ),
      ),
    );
    if (dim) b = ColorFiltered(colorFilter: grayscale(0.7, 0.8), child: b);
    return b;
  }
}

/// Small diamond jewel used as a button / frame ornament.
class _Gem extends StatelessWidget {
  final double size;
  const _Gem({required this.size});
  @override
  Widget build(BuildContext context) => Transform.rotate(
    angle: math.pi / 4,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFAEF6FF), Color(0xFF2C8FB8)],
        ),
        border: Border.all(color: const Color(0xFF2A1503), width: 1),
      ),
    ),
  );
}

/// MMORPG window: navy gradient, double bronze border, jewel corners and an
/// optional title plate on the top edge.
class OrnatePanel extends StatelessWidget {
  final Widget child;
  final String? title;
  final EdgeInsets padding;
  final bool highlight;
  final Color? tint;
  const OrnatePanel({
    super.key,
    required this.child,
    this.title,
    this.padding = const EdgeInsets.all(12),
    this.highlight = false,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final panel = CustomPaint(
      painter: _OrnatePainter(highlight: highlight, tint: tint),
      child: Padding(
        padding:
            padding +
            (title != null ? const EdgeInsets.only(top: 10) : EdgeInsets.zero),
        child: child,
      ),
    );
    if (title == null) return panel;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Padding(padding: const EdgeInsets.only(top: 12), child: panel),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Center(child: TitlePlate(title!)),
        ),
      ],
    );
  }
}

/// Ribbon-like nameplate (window titles, zone names).
class TitlePlate extends StatelessWidget {
  final String text;
  final double size;
  const TitlePlate(this.text, {super.key, this.size = 14});
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(4),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0xFF6B4A1A), Color(0xFF3A250A)],
      ),
      border: Border.all(color: C.edge, width: 1.5),
      boxShadow: const [
        BoxShadow(
          color: Color(0x99000000),
          blurRadius: 4,
          offset: Offset(0, 2),
        ),
      ],
    ),
    child: Text(
      text,
      softWrap: false,
      style: display(size, color: C.goldHi, height: 1.25, letterSpacing: 0.6),
    ),
  );
}

class _OrnatePainter extends CustomPainter {
  final bool highlight;
  final Color? tint;
  _OrnatePainter({required this.highlight, this.tint});

  static final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(r, const Radius.circular(10));
    // Body.
    _p
      ..style = PaintingStyle.fill
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color.lerp(const Color(0xF01B2D48), tint, tint == null ? 0 : 0.25)!,
          const Color(0xF00A1424),
        ],
      ).createShader(r);
    canvas.drawRRect(outer, _p);
    _p.shader = null;
    // Outer bronze rim + dark inner line + thin gold inner line.
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..color = highlight ? C.gold : C.bronze;
    canvas.drawRRect(outer.deflate(1.25), _p);
    _p
      ..strokeWidth = 1
      ..color = const Color(0xFF05090F);
    canvas.drawRRect(outer.deflate(3), _p);
    _p.color = (highlight ? C.goldHi : C.bronze).withValues(alpha: 0.45);
    canvas.drawRRect(outer.deflate(4.5), _p);
    // Top sheen.
    _p
      ..style = PaintingStyle.fill
      ..shader =
          const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x22FFFFFF), Color(0x00FFFFFF)],
          ).createShader(
            Rect.fromLTWH(0, 0, size.width, math.min(size.height, 26)),
          );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(4, 4, size.width - 8, math.min(size.height - 8, 22)),
        const Radius.circular(7),
      ),
      _p,
    );
    _p.shader = null;
    // Jewel corners.
    for (final c in [
      const Offset(0, 0),
      Offset(size.width, 0),
      Offset(0, size.height),
      Offset(size.width, size.height),
    ]) {
      final cx = c.dx == 0 ? 5.0 : c.dx - 5;
      final cy = c.dy == 0 ? 5.0 : c.dy - 5;
      final d = Path()
        ..moveTo(cx, cy - 5)
        ..lineTo(cx + 5, cy)
        ..lineTo(cx, cy + 5)
        ..lineTo(cx - 5, cy)
        ..close();
      _p
        ..style = PaintingStyle.fill
        ..color = highlight ? C.gold : const Color(0xFFD9B05A);
      canvas.drawPath(d, _p);
      _p
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = const Color(0xFF2A1503);
      canvas.drawPath(d, _p);
    }
  }

  @override
  bool shouldRepaint(_OrnatePainter old) =>
      old.highlight != highlight || old.tint != tint;
}

/// Segmented MMO resource bar with a trailing "damage ghost", gloss and
/// tick marks. Cheap: one CustomPaint, no layout children except the label.
class RpgBar extends StatefulWidget {
  final double frac;
  final List<Color> colors;
  final double height;
  final String? label;
  final int ticks;
  const RpgBar({
    super.key,
    required this.frac,
    required this.colors,
    this.height = 16,
    this.label,
    this.ticks = 10,
  });

  @override
  State<RpgBar> createState() => _RpgBarState();
}

class _RpgBarState extends State<RpgBar> {
  late double _ghost = widget.frac;

  @override
  void didUpdateWidget(RpgBar old) {
    super.didUpdateWidget(old);
    // The ghost holds the old value and then drains toward the real one.
    if (widget.frac >= _ghost) {
      _ghost = widget.frac;
    } else {
      _ghost = math.max(widget.frac, _ghost - 0.008);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bar = CustomPaint(
      size: Size.fromHeight(widget.height),
      painter: _RpgBarPainter(
        widget.frac.clamp(0.0, 1.0),
        _ghost.clamp(0.0, 1.0),
        widget.colors,
        widget.ticks,
      ),
    );
    if (widget.label == null) {
      return SizedBox(height: widget.height, child: bar);
    }
    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          bar,
          Center(
            child: OutlinedText(
              widget.label!,
              stroke: 2.5,
              softWrap: false,
              style: display(math.max(9, widget.height * 0.66), height: 1.0),
            ),
          ),
        ],
      ),
    );
  }
}

class _RpgBarPainter extends CustomPainter {
  final double frac, ghost;
  final List<Color> colors;
  final int ticks;
  _RpgBarPainter(this.frac, this.ghost, this.colors, this.ticks);

  static final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final rad = Radius.circular(size.height * 0.35);
    final outer = RRect.fromRectAndRadius(r, rad);
    _p
      ..shader = null
      ..style = PaintingStyle.fill
      ..color = const Color(0xFF05090F);
    canvas.drawRRect(outer, _p);
    final inner = r.deflate(2);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(inner, rad));
    _p.color = const Color(0xFF16202C);
    canvas.drawRect(inner, _p);
    if (ghost > frac) {
      _p.color = const Color(0xCCFFF1C9);
      canvas.drawRect(
        Rect.fromLTWH(
          inner.left + inner.width * frac,
          inner.top,
          inner.width * (ghost - frac),
          inner.height,
        ),
        _p,
      );
    }
    if (frac > 0) {
      final fill = Rect.fromLTWH(
        inner.left,
        inner.top,
        inner.width * frac,
        inner.height,
      );
      _p.shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(fill);
      canvas.drawRect(fill, _p);
      _p.shader = null;
      // Gloss on the upper half.
      _p.color = const Color(0x40FFFFFF);
      canvas.drawRect(
        Rect.fromLTWH(fill.left, fill.top, fill.width, fill.height * 0.42),
        _p,
      );
      // Bright leading edge.
      _p.color = const Color(0xAAFFFFFF);
      canvas.drawRect(
        Rect.fromLTWH(fill.right - 1.5, fill.top, 1.5, fill.height),
        _p,
      );
    }
    if (ticks > 1) {
      _p.color = const Color(0x66000000);
      for (var i = 1; i < ticks; i++) {
        final x = inner.left + inner.width * i / ticks;
        canvas.drawRect(
          Rect.fromLTWH(
            x - 0.5,
            inner.top + inner.height * 0.45,
            1,
            inner.height * 0.55,
          ),
          _p,
        );
      }
    }
    canvas.restore();
    _p
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = C.bronze;
    canvas.drawRRect(outer.deflate(0.75), _p);
  }

  @override
  bool shouldRepaint(_RpgBarPainter old) =>
      old.frac != frac ||
      old.ghost != ghost ||
      old.colors != colors ||
      old.ticks != ticks;
}

/// CSS filter: grayscale(g) brightness(b).
ColorFilter grayscale(double g, double b) {
  final r = 0.2126, gg = 0.7152, bl = 0.0722;
  List<double> row(double rr, double rg, double rb) => [
    rr * b,
    rg * b,
    rb * b,
    0,
    0,
  ];
  final m = <double>[
    ...row(r + (1 - r) * (1 - g), gg - gg * (1 - g), bl - bl * (1 - g)),
    ...row(r - r * (1 - g), gg + (1 - gg) * (1 - g), bl - bl * (1 - g)),
    ...row(r - r * (1 - g), gg - gg * (1 - g), bl + (1 - bl) * (1 - g)),
    0,
    0,
    0,
    1,
    0,
  ];
  return ColorFilter.matrix(m);
}

/// Rounded panel with the edge border (.panel look without padding).
BoxDecoration panelBox({
  double radius = 12,
  Color border = C.edge,
  double width = 2,
  Color color = C.panel,
}) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(radius),
  border: Border.all(color: border, width: width),
);

/// MMO list slot / card: navy gradient with bronze rim (gold + glow if selected).
BoxDecoration slotBox({
  bool selected = false,
  double radius = 10,
  Color? accent,
}) => BoxDecoration(
  borderRadius: BorderRadius.circular(radius),
  gradient: LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: selected
        ? const [Color(0xF0463312), Color(0xF01E1406)]
        : [
            Color.lerp(
              const Color(0xEE1B2D48),
              accent,
              accent == null ? 0 : 0.18,
            )!,
            const Color(0xEE0A1424),
          ],
  ),
  border: Border.all(
    color: selected ? C.gold : (accent ?? C.bronze).withValues(alpha: 0.8),
    width: selected ? 2.5 : 1.5,
  ),
  boxShadow: selected
      ? const [BoxShadow(color: Color(0x88FFCF4A), blurRadius: 12)]
      : const [
          BoxShadow(
            color: Color(0x66000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
);

// ------------------------------------------------------------ modern HUD kit
/// Frosted dark glass: the in-game HUD style (light, see-through, no bezels).
BoxDecoration glass({double radius = 14, Color? accent, double alpha = 0.42}) =>
    BoxDecoration(
      color: Color.fromRGBO(8, 14, 26, alpha),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: (accent ?? Colors.white).withValues(alpha: 0.16),
        width: 1,
      ),
    );

/// Thin pill bar with a draining "ghost" segment and an optional label.
class SlimBar extends StatefulWidget {
  final double frac;
  final List<Color> colors;
  final double height;
  final String? label;
  const SlimBar({
    super.key,
    required this.frac,
    required this.colors,
    this.height = 8,
    this.label,
  });

  @override
  State<SlimBar> createState() => _SlimBarState();
}

class _SlimBarState extends State<SlimBar> {
  late double _ghost = widget.frac;

  @override
  void didUpdateWidget(SlimBar old) {
    super.didUpdateWidget(old);
    _ghost = widget.frac >= _ghost
        ? widget.frac
        : math.max(widget.frac, _ghost - 0.008);
  }

  @override
  Widget build(BuildContext context) {
    final bar = CustomPaint(
      painter: _SlimBarPainter(widget.frac, _ghost, widget.colors),
      size: Size(double.infinity, widget.height),
    );
    final label = widget.label;
    if (label == null) return SizedBox(height: widget.height, child: bar);
    return SizedBox(
      height: widget.height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          bar,
          Center(
            child: Text(
              label,
              softWrap: false,
              style:
                  body(
                    widget.height * 0.72,
                    color: Colors.white,
                    weight: FontWeight.w900,
                    height: 1,
                  ).copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                    shadows: const [
                      Shadow(color: Colors.black, offset: Offset(0, 1)),
                    ],
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SlimBarPainter extends CustomPainter {
  final double frac, ghost;
  final List<Color> colors;
  _SlimBarPainter(this.frac, this.ghost, this.colors);
  static final Paint _p = Paint();

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final rad = Radius.circular(size.height / 2);
    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(r, rad));
    _p
      ..shader = null
      ..color = const Color(0x8C000000);
    canvas.drawRect(r, _p);
    if (ghost > frac) {
      _p.color = const Color(0xCCFFFFFF);
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width * ghost, size.height), _p);
    }
    final fw = size.width * frac.clamp(0.0, 1.0);
    if (fw > 0) {
      final fr = Rect.fromLTWH(0, 0, fw, size.height);
      _p
        ..color = const Color(0xFFFFFFFF)
        ..shader = LinearGradient(colors: colors).createShader(r);
      canvas.drawRRect(RRect.fromRectAndRadius(fr, rad), _p);
      _p
        ..shader = null
        ..color = const Color(0x40FFFFFF);
      canvas.drawRect(Rect.fromLTWH(0, 0, fw, size.height * 0.4), _p);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SlimBarPainter o) =>
      o.frac != frac || o.ghost != ghost || o.colors != colors;
}
