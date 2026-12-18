// Rise of Primordia — berevolusi sebelum komet jatuh.
// Boot: load the sprite manifest, tuning values and the saved progress,
// then hand everything to the game.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'game/game.dart';
import 'game/sheets.dart';
import 'game/storage.dart';
import 'game/tweaks.dart';
import 'ui/game_view.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Edge to edge like the original: the HUD keeps to the safe area.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.transparent,
    ),
  );

  final sheets = await Sheets.loadFromAssets();
  final tweaks = await Tweaks.loadFromAssets();
  final store = SaveStore();
  // Progress is loaded before the game is built so its setup stays synchronous.
  final saved = await store.load();
  final controller = GameController(
    sheets: sheets,
    tweaks: tweaks,
    store: store,
    savedData: saved,
  );

  runApp(DariSelApp(controller: controller));
}

class DariSelApp extends StatelessWidget {
  final GameController controller;
  const DariSelApp({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Rise of Primordia',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        fontFamily: 'Nunito',
        scaffoldBackgroundColor: const Color(0xFF06202B),
      ),
      home: Material(
        color: const Color(0xFF06202B),
        child: GameView(controller: controller),
      ),
    );
  }
}
