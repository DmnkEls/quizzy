import 'package:shared_preferences/shared_preferences.dart';

/// User settings (plan section 4.5 and task 2.13).
class AppSettings {
  const AppSettings({
    this.timeLimitSeconds = 20,
    this.sound = true,
    this.haptics = true,
    this.lastPlayerNames = const [],
    this.netPlayerName = '',
  });

  /// Allowed time limits; `null` means no limit.
  static const List<int?> timeLimitOptions = [10, 20, 30, null];

  final int? timeLimitSeconds;
  final bool sound;
  final bool haptics;
  final List<String> lastPlayerNames;

  /// Name used in networked matches (Duell, Party). Required there.
  final String netPlayerName;

  AppSettings copyWith({
    int? Function()? timeLimitSeconds,
    bool? sound,
    bool? haptics,
    List<String>? lastPlayerNames,
    String? netPlayerName,
  }) => AppSettings(
    netPlayerName: netPlayerName ?? this.netPlayerName,
    timeLimitSeconds: timeLimitSeconds == null
        ? this.timeLimitSeconds
        : timeLimitSeconds(),
    sound: sound ?? this.sound,
    haptics: haptics ?? this.haptics,
    lastPlayerNames: lastPlayerNames ?? this.lastPlayerNames,
  );
}

class SettingsRepository {
  SettingsRepository(this.prefs);

  static const String _timeKey = 'time_limit_seconds';
  static const String _soundKey = 'sound';
  static const String _hapticsKey = 'haptics';
  static const String _namesKey = 'last_player_names';
  static const String _netNameKey = 'net_player_name';

  final SharedPreferences prefs;

  AppSettings load() {
    final time = prefs.getInt(_timeKey);
    return AppSettings(
      // 0 is stored for "no limit".
      timeLimitSeconds: time == null ? 20 : (time == 0 ? null : time),
      sound: prefs.getBool(_soundKey) ?? true,
      haptics: prefs.getBool(_hapticsKey) ?? true,
      lastPlayerNames: prefs.getStringList(_namesKey) ?? const [],
      netPlayerName: prefs.getString(_netNameKey) ?? '',
    );
  }

  Future<void> save(AppSettings settings) async {
    await prefs.setInt(_timeKey, settings.timeLimitSeconds ?? 0);
    await prefs.setBool(_soundKey, settings.sound);
    await prefs.setBool(_hapticsKey, settings.haptics);
    await prefs.setStringList(_namesKey, settings.lastPlayerNames);
    await prefs.setString(_netNameKey, settings.netPlayerName);
  }
}
