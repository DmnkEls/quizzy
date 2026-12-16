import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/match_record.dart';
import 'models/question_set.dart';
import '../domain/pool/play_memory.dart';
import 'repositories/history_repository.dart';
import 'repositories/play_memory_repository.dart';
import 'repositories/set_repository.dart';
import 'repositories/settings_repository.dart';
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

  Future<void> save(QuestionSet set) async {
    final repo = await ref.read(setRepositoryProvider.future);
    await repo.save(set);
    state = AsyncData(await repo.loadAll());
  }

  Future<void> delete(String id) async {
    final repo = await ref.read(setRepositoryProvider.future);
    await repo.delete(id);
    state = AsyncData(await repo.loadAll());
  }
}

final historyRepositoryProvider = FutureProvider<HistoryRepository>((
  ref,
) async {
  return HistoryRepository(await ref.watch(jsonFileStoreProvider.future));
});

/// Match history, newest first.
final historyProvider =
    AsyncNotifierProvider<HistoryNotifier, List<MatchRecord>>(
      HistoryNotifier.new,
    );

class HistoryNotifier extends AsyncNotifier<List<MatchRecord>> {
  @override
  Future<List<MatchRecord>> build() async {
    final repo = await ref.watch(historyRepositoryProvider.future);
    return repo.load();
  }

  Future<void> add(MatchRecord record) async {
    await future; // Let the initial load finish first so it can't overwrite.
    final repo = await ref.read(historyRepositoryProvider.future);
    state = AsyncData(await repo.add(record));
  }

  Future<void> clear() async {
    final repo = await ref.read(historyRepositoryProvider.future);
    await repo.clear();
    state = const AsyncData([]);
  }
}

final settingsRepositoryProvider = FutureProvider<SettingsRepository>((
  ref,
) async {
  return SettingsRepository(await ref.watch(sharedPreferencesProvider.future));
});

/// Current settings. Changes are saved right away.
final settingsProvider = AsyncNotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

class SettingsNotifier extends AsyncNotifier<AppSettings> {
  @override
  Future<AppSettings> build() async {
    final repo = await ref.watch(settingsRepositoryProvider.future);
    return repo.load();
  }

  Future<void> change(AppSettings Function(AppSettings) edit) async {
    final repo = await ref.read(settingsRepositoryProvider.future);
    final next = edit(state.value ?? repo.load());
    state = AsyncData(next);
    await repo.save(next);
  }
}

final playMemoryRepositoryProvider = FutureProvider<PlayMemoryRepository>((
  ref,
) async {
  return PlayMemoryRepository(
    await ref.watch(sharedPreferencesProvider.future),
  );
});

/// What was played recently; the same object is updated during matches.
final playMemoryProvider = FutureProvider<PlayMemory>((ref) async {
  final repo = await ref.watch(playMemoryRepositoryProvider.future);
  return repo.load();
});
