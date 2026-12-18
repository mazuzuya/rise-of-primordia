// The game frame: playfield canvas (full bleed), the safe-area layer (HUD,
// controls, boss bar, toast, nest button) and the screens on top.
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/game.dart';
import 'controls.dart';
import 'hud.dart';
import 'screens.dart';
import 'sprites.dart';

class GameView extends StatefulWidget {
  final GameController controller;
  const GameView({super.key, required this.controller});

  @override
  State<GameView> createState() => _GameViewState();
}

class _GameViewState extends State<GameView>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final Ticker _ticker;
  Duration? _last;

  GameController get g => widget.controller;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _ticker = createTicker(_onTick)..start();
  }

  // Real engine frame cost (build = UI thread, raster = GPU thread).
  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      g.stats.recordTiming(
        t.buildDuration.inMicroseconds / 1000,
        t.rasterDuration.inMicroseconds / 1000,
      );
    }
  }

  // The loop owns the clock: time arrives as dt (capped so a stall or a
  // backgrounded app does not jump the simulation).
  void _onTick(Duration elapsed) {
    final last = _last;
    _last = elapsed;
    if (last == null) return;
    final dt = math.min((elapsed - last).inMicroseconds / 1e6, 0.05);
    g.update(dt);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // window blur → drop held input.
    if (s != AppLifecycleState.resumed) g.clearInput();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    g.appSize = mq.size;
    g.safe = mq.padding;
    final m = g.controls;
    return GameScope(
      controller: g,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) g.state.input.pauseReq = true; // Android back = Esc
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            const Positioned.fill(child: RepaintBoundary(child: _Playfield())),
            Positioned(
              left: g.safe.left,
              right: g.safe.right,
              top: g.safe.top,
              child: const RepaintBoundary(child: HudHeader()),
            ),
            Positioned(
              left: g.safe.left,
              right: g.safe.right,
              bottom: 0,
              child: ValueListenableBuilder<int>(
                valueListenable: g.hud,
                builder: (context, _, child) => Visibility(
                  visible: g.state.run != null,
                  maintainSize: true,
                  maintainAnimation: true,
                  maintainState: true,
                  child: child!,
                ),
                child: const RepaintBoundary(child: ControlsBand()),
              ),
            ),
            Positioned.fill(
              child: Padding(
                padding: g.safe,
                child: RepaintBoundary(child: HudOverlays(controlsH: m.height)),
              ),
            ),
            const Positioned.fill(child: RepaintBoundary(child: ScreenLayer())),
          ],
        ),
      ),
    );
  }
}

/// A quick tap on the playfield bites.
class _Playfield extends StatelessWidget {
  const _Playfield();

  @override
  Widget build(BuildContext context) {
    final g = GameScope.of(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (g.state.screen == null) g.queueAction('attack');
      },
      child: CustomPaint(painter: _GamePainter(g), size: Size.infinite),
    );
  }
}

class _GamePainter extends CustomPainter {
  final GameController g;
  _GamePainter(this.g) : super(repaint: g.frame);

  @override
  void paint(Canvas canvas, Size size) {
    g.renderer.render(canvas, size, g.state, g.field());
  }

  @override
  bool shouldRepaint(_GamePainter old) => old.g != g;
}
