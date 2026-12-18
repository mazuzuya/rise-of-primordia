// Save game persistence (replaces sdk.gameState.load/save).
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class SaveStore {
  static const _key = 'dari_sel_ke_darat.save';

  Future<Map<String, dynamic>?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_key);
      if (raw == null) return null;
      final v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : null;
    } catch (e) {
      debugPrint('[save] could not be loaded; starting fresh. $e');
      return null;
    }
  }

  Future<void> save(Map<String, dynamic> data) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_key, jsonEncode(data));
    } catch (_) {
      // Saving is best effort, like the JS build.
    }
  }
}
