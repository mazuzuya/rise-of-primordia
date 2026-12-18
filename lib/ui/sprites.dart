// Sprite art inside widgets: atlas icons (paintCell) and animated
// portraits (paintPortrait) from the JS UI.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game.dart';
import '../game/sheets.dart';

/// An atlas cell centered and contained in the box (pad = inset fraction).
class CellIcon extends StatelessWidget {
  final String sheet, cell;

  /// Box size; null = fill the parent's (tight) box.
  final double? size;
  final double pad;
  const CellIcon(
    this.sheet,
    this.cell, {
    super.key,
    this.size,
    this.pad = 0.06,
  });

  @override
  Widget build(BuildContext context) {
    final sheets = GameScope.of(context).sheets;
    sheets.load(sheet);
    final paint = CustomPaint(painter: _CellPainter(sheets, sheet, cell, pad));
    if (size == null) return SizedBox.expand(child: paint);
    return SizedBox(width: size, height: size, child: paint);
  }
}

class _CellPainter extends CustomPainter {
  final Sheets sheets;
  final String sheet, cell;
  final double pad;
  _CellPainter(this.sheets, this.sheet, this.cell, this.pad)
    : super(repaint: sheets);

  @override
  void paint(Canvas canvas, Size size) {
    sheets.drawCell(
      canvas,
      sheet,
      cell,
      size.width / 2,
      size.height / 2,
      size.width * (1 - pad * 2),
    );
  }

  @override
  bool shouldRepaint(_CellPainter old) =>
      old.sheet != sheet || old.cell != cell || old.pad != pad;
}

/// One animation of a sheet playing on the game clock, framed like the JS
/// paintPortrait (foot at the bottom, sized to the idle height).
class AnimPortrait extends StatelessWidget {
  final String sheet, anim, reference;
  final double zoom, offY, timeScale;
  const AnimPortrait(
    this.sheet,
    this.anim, {
    super.key,
    this.reference = 'idle',
    this.zoom = 1,
    this.offY = 0,
    this.timeScale = 1,
  });

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    g.sheets.load(sheet);
    return CustomPaint(
      painter: _PortraitPainter(
        g,
        sheet,
        anim,
        reference,
        zoom,
        offY,
        timeScale,
      ),
    );
  }
}

class _PortraitPainter extends CustomPainter {
  final GameController g;
  final String sheet, anim, reference;
  final double zoom, offY, timeScale;
  _PortraitPainter(
    this.g,
    this.sheet,
    this.anim,
    this.reference,
    this.zoom,
    this.offY,
    this.timeScale,
  ) : super(repaint: g.hud);

  @override
  void paint(Canvas canvas, Size size) {
    paintPortrait(
      canvas,
      size,
      g.sheets,
      sheet,
      anim,
      g.state.clock * timeScale,
      zoom,
      offY,
      reference: reference,
    );
  }

  @override
  bool shouldRepaint(_PortraitPainter old) =>
      old.sheet != sheet ||
      old.anim != anim ||
      old.reference != reference ||
      old.zoom != zoom ||
      old.offY != offY ||
      old.timeScale != timeScale;
}

void paintPortrait(
  Canvas canvas,
  Size size,
  Sheets sheets,
  String key,
  String anim,
  double t,
  double zoom,
  double offY, {
  String reference = 'idle',
}) {
  final a = sheets.anim(key, anim);
  if (a == null || sheets.touch(key) == null) return;
  final f = a.f[sheets.frameAt(a, t)];
  if (f == null) return;
  final ref = math.max(sheets.refHeight(key, reference), 1.0);
  final refW = sheets.refWidth(key, reference);
  final sc =
      math.min((size.height * 0.86) / ref, (size.width * 0.92) / refW) * zoom;
  // A <canvas> clips to its box; so does this.
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  sheets.drawFrame(
    canvas,
    key,
    f,
    size.width / 2,
    size.height * (0.95 + offY),
    sc,
  );
  canvas.restore();
}

/// Gives widgets access to the running game.
class GameScope extends InheritedWidget {
  final GameController controller;
  const GameScope({super.key, required this.controller, required super.child});

  static GameController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GameScope>()!.controller;

  @override
  bool updateShouldNotify(GameScope old) => old.controller != controller;
}
