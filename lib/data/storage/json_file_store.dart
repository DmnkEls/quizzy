import 'dart:convert';
import 'dart:io';

/// Reads and writes JSON files below a base directory (the app documents
/// folder in the app, a temp folder in tests). Paths are relative, e.g.
/// `sets/abc.json`. Writes go to a temp file first and are then renamed, so
/// a crash never leaves a half-written file.
class JsonFileStore {
  JsonFileStore(this.baseDirectory);

  final Directory baseDirectory;

  File _file(String relativePath) =>
      File('${baseDirectory.path}${Platform.pathSeparator}$relativePath');

  /// Returns the decoded JSON, or `null` if the file does not exist.
  Future<Object?> read(String relativePath) async {
    final file = _file(relativePath);
    if (!await file.exists()) return null;
    return jsonDecode(await file.readAsString());
  }

  Future<void> write(String relativePath, Object? data) async {
    final file = _file(relativePath);
    await file.parent.create(recursive: true);
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(jsonEncode(data), flush: true);
    await tmp.rename(file.path);
  }

  /// Renames a damaged file to `<name>.broken`, replacing an older copy.
  /// Best effort: a file that cannot be moved is left alone.
  Future<void> moveAside(String relativePath) async {
    try {
      final file = _file(relativePath);
      if (await file.exists()) {
        await file.rename('${file.path}.broken');
      }
    } on FileSystemException {
      // Nothing more to do; the next read reports the same damage again.
    }
  }

  Future<void> delete(String relativePath) async {
    final file = _file(relativePath);
    if (await file.exists()) await file.delete();
  }

  /// Lists the `.json` file names (not paths) inside [relativeDir].
  Future<List<String>> list(String relativeDir) async {
    final dir = Directory(
      '${baseDirectory.path}${Platform.pathSeparator}$relativeDir',
    );
    if (!await dir.exists()) return const [];
    final names = <String>[];
    await for (final entity in dir.list()) {
      if (entity is File && entity.path.endsWith('.json')) {
        names.add(entity.uri.pathSegments.last);
      }
    }
    names.sort();
    return names;
  }
}
