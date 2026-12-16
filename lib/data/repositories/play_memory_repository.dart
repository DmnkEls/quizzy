import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../domain/pool/play_memory.dart';

/// Stores the [PlayMemory] so fresh categories and questions are preferred
/// across app starts.
class PlayMemoryRepository {
  PlayMemoryRepository(this.prefs);

  static const String _key = 'play_memory';

  final SharedPreferences prefs;

  PlayMemory load() {
    final raw = prefs.getString(_key);
    if (raw == null) return PlayMemory();
    try {
      final json = jsonDecode(raw);
      return json is Map<String, dynamic>
          ? PlayMemory.fromJson(json)
          : PlayMemory();
    } on FormatException {
      return PlayMemory();
    }
  }

  Future<void> save(PlayMemory memory) =>
      prefs.setString(_key, jsonEncode(memory.toJson()));
}
