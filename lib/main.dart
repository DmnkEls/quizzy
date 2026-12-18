import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/diagnostics/crash_log.dart';
import 'core/strings.dart';

Future<void> main() async {
  // Errors that escape the widgets (e.g. from network or file work) are
  // logged and the app keeps running, instead of closing.
  runZonedGuarded(_start, (error, stack) {
    unawaited(CrashLog.record(error, stack));
  });
}

Future<void> _start() async {
  WidgetsFlutterBinding.ensureInitialized();
  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    unawaited(CrashLog.record(details.exception, details.stack));
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    unawaited(CrashLog.record(error, stack));
    return true;
  };
  ErrorWidget.builder = (_) => const Directionality(
    textDirection: TextDirection.ltr,
    child: ColoredBox(
      color: Color(0xFFFFFFFF),
      child: Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(S.genericError, textAlign: TextAlign.center),
        ),
      ),
    ),
  );
  await SystemChrome.setPreferredOrientations(const [
    DeviceOrientation.portraitUp,
  ]);
  runApp(const ProviderScope(child: QuizzyApp()));
}
