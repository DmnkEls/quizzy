import 'dart:io';

import 'package:path_provider/path_provider.dart';

/// Keeps the last errors that reached the app-wide error handlers in a text
/// file in the documents folder, so a crash can be looked at afterwards.
/// Nothing leaves the device.
abstract final class CrashLog {
  static const String fileName = 'crash_log.txt';
  static const int maxBytes = 64 * 1024;

  static Future<void> record(Object error, StackTrace? stack) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final file = File('${dir.path}${Platform.pathSeparator}$fileName');
      var text = await file.exists() ? await file.readAsString() : '';
      if (text.length > maxBytes) {
        text = text.substring(text.length - maxBytes ~/ 2);
      }
      final entry =
          '${DateTime.now().toIso8601String()} ${error.runtimeType}: $error\n'
          '${stack ?? ''}\n';
      await file.writeAsString('$text$entry', flush: true);
    } on Object {
      // Logging must never cause a new error.
    }
  }
}
