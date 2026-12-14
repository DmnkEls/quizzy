import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quizzy/data/storage/json_file_store.dart';

void main() {
  late Directory dir;
  late JsonFileStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('quizzy_store');
    store = JsonFileStore(dir);
  });

  tearDown(() => dir.delete(recursive: true));

  test('write, read, list and delete', () async {
    expect(await store.read('sets/a.json'), isNull);
    await store.write('sets/a.json', {'x': 1});
    await store.write('sets/b.json', [1, 2]);
    expect(await store.read('sets/a.json'), {'x': 1});
    expect(await store.list('sets'), ['a.json', 'b.json']);
    await store.delete('sets/a.json');
    expect(await store.list('sets'), ['b.json']);
  });
}
