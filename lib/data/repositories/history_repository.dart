import '../models/match_record.dart';
import '../storage/json_file_store.dart';

/// Stores finished matches, newest first, at most [maxEntries].
class HistoryRepository {
  HistoryRepository(this.store);

  static const String path = 'history.json';
  static const int maxEntries = 200;

  final JsonFileStore store;

  Future<List<MatchRecord>> load() async {
    final Object? json;
    try {
      json = await store.read(path);
    } on FormatException {
      // A damaged file must not block the app. It is moved aside, so the
      // next match starts a fresh history and the old data can be looked at.
      await store.moveAside(path);
      return const [];
    }
    if (json is! List) return const [];
    // One damaged entry must not block saving new matches or hide the rest.
    final records = <MatchRecord>[];
    for (final entry in json.whereType<Map<String, dynamic>>()) {
      try {
        records.add(MatchRecord.fromJson(entry));
      } on Object {
        continue;
      }
    }
    return records;
  }

  Future<List<MatchRecord>> add(MatchRecord record) async {
    final all = [record, ...await load()].take(maxEntries).toList();
    await store.write(path, all.map((r) => r.toJson()).toList());
    return all;
  }

  Future<void> clear() => store.delete(path);
}
