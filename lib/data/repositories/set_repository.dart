import 'package:shared_preferences/shared_preferences.dart';

import '../import/set_importer.dart';
import '../models/question_set.dart';
import '../storage/json_file_store.dart';

/// Loads the bundled default set and the user's own sets, and stores
/// whether each set is enabled (plan section 4.5).
class SetRepository {
  SetRepository({
    required this.store,
    required this.prefs,
    required this.loadDefaultJson,
    this.importer = const SetImporter(),
  });

  static const String defaultAsset = 'assets/sets/default_de.json';
  static const String defaultEnabledKey = 'set_enabled_default';
  static const String setsDir = 'sets';

  final JsonFileStore store;
  final SharedPreferences prefs;

  /// Returns the raw text of the default set asset.
  final Future<String> Function() loadDefaultJson;
  final SetImporter importer;

  QuestionSet? _defaultCache;

  /// Default set first, then own sets, oldest first.
  Future<List<QuestionSet>> loadAll() async {
    final defaultSet = await _loadDefault();
    final own = <QuestionSet>[];
    for (final name in await store.list(setsDir)) {
      // A damaged file must not hide all other sets; it is skipped so the
      // user can still delete it.
      try {
        final json = await store.read('$setsDir/$name');
        if (json is Map<String, dynamic>) own.add(QuestionSet.fromJson(json));
      } on Object {
        continue;
      }
    }
    own.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return [defaultSet, ...own];
  }

  Future<void> setEnabled(String id, bool enabled) async {
    if (id == QuestionSet.defaultId) {
      await prefs.setBool(defaultEnabledKey, enabled);
      return;
    }
    final Object? json;
    try {
      json = await store.read(_path(id));
    } on FormatException {
      return; // Damaged set file: nothing to switch.
    }
    if (json is! Map<String, dynamic>) return;
    final QuestionSet set;
    try {
      set = QuestionSet.fromJson(json).copyWith(enabled: enabled);
    } on TypeError {
      return;
    } on FormatException {
      return;
    }
    await store.write(_path(id), set.toJson());
  }

  Future<void> save(QuestionSet set) async {
    if (set.isDefault) {
      throw StateError('The default set is read-only.');
    }
    await store.write(_path(set.id), set.toJson());
  }

  Future<void> delete(String id) async {
    if (id == QuestionSet.defaultId) {
      throw StateError('The default set cannot be deleted.');
    }
    await store.delete(_path(id));
  }

  Future<QuestionSet> _loadDefault() async {
    final cached = _defaultCache ??= await _parseDefault();
    return cached.copyWith(enabled: prefs.getBool(defaultEnabledKey) ?? true);
  }

  Future<QuestionSet> _parseDefault() async {
    final result = importer.parse(
      await loadDefaultJson(),
      id: QuestionSet.defaultId,
      createdAt: DateTime.utc(2026),
      isDefault: true,
    );
    final set = result.set;
    if (set == null) {
      throw StateError('Default set is invalid: ${result.errors}');
    }
    return set;
  }

  String _path(String id) => '$setsDir/$id.json';
}
