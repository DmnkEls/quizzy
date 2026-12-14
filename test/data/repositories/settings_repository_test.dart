import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/repositories/settings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('defaults and persistence', () async {
    SharedPreferences.setMockInitialValues({});
    final repo = SettingsRepository(await SharedPreferences.getInstance());
    final defaults = repo.load();
    expect(defaults.timeLimitSeconds, 20);
    expect(defaults.sound, isTrue);

    await repo.save(
      defaults.copyWith(
        timeLimitSeconds: () => null,
        haptics: false,
        lastPlayerNames: ['Dominik', 'Lena'],
      ),
    );
    final loaded = repo.load();
    expect(loaded.timeLimitSeconds, isNull);
    expect(loaded.haptics, isFalse);
    expect(loaded.lastPlayerNames, ['Dominik', 'Lena']);
  });
}
