// Tuning values from assets/json/tweaks.json (playerSpeed, enemyDamage,
// bossHp, dnaDrop, shakeAmount, muted). Each entry's "value" is the default.
import 'dart:convert';

import 'package:flutter/services.dart';

class Tweaks {
  final Map<String, Object?> _values;
  Tweaks._(this._values);

  static Future<Tweaks> loadFromAssets() async {
    final raw =
        jsonDecode(await rootBundle.loadString('assets/json/tweaks.json'))
            as Map<String, dynamic>;
    final values = <String, Object?>{};
    raw.forEach((k, v) => values[k] = (v as Map<String, dynamic>)['value']);
    return Tweaks._(values);
  }

  Object? get(String key) => _values[key];

  double number(String key) {
    final v = _values[key];
    return v is num ? v.toDouble() : 1.0;
  }

  bool flag(String key) => _values[key] == true;

  void set(String key, Object? value) => _values[key] = value;
}
