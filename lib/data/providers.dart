import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/question_set.dart';
import 'repositories/set_repository.dart';
import 'storage/json_file_store.dart';

/// Shared preferences instance (async, created once).
final sharedPreferencesProvider = FutureProvider<SharedPreferences>(
  (ref) => SharedPreferences.getInstance(),
);

/// JSON store in the app documents folder.
final jsonFileStoreProvider = FutureProvider<JsonFileStore>((ref) async {
  return JsonFileStore(await getApplicationDocumentsDirectory());
});

final setRepositoryProvider = FutureProvider<SetRepository>((ref) async {
  return SetRepository(
    store: await ref.watch(jsonFileStoreProvider.future),
    prefs: await ref.watch(sharedPreferencesProvider.future),
    loadDefaultJson: () => rootBundle.loadString(SetRepository.defaultAsset),
  );
});

/// All sets (default first) with their enabled state.
final setsProvider = AsyncNotifierProvider<SetsNotifier, List<QuestionSet>>(
  SetsNotifier.new,
);

class SetsNotifier extends AsyncNotifier<List<QuestionSet>> {
  @override
  Future<List<QuestionSet>> build() async {
    final repo = await ref.watch(setRepositoryProvider.future);
    return repo.loadAll();
  }

  Future<void> setEnabled(String id, bool enabled) async {
    final repo = await ref.read(setRepositoryProvider.future);
    await repo.setEnabled(id, enabled);
    state = AsyncData(await repo.loadAll());
  }
}
