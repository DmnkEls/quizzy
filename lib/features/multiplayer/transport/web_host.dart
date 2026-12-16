import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

import 'lan_transport.dart';

/// Serves the browser player (Safari on an iPhone) on the host. The page is
/// opened by scanning the QR code, no app is needed on that device. The
/// browser talks over a WebSocket on `/ws` with the same messages as the
/// app (plan 13).
class WebHost {
  WebHost({
    required this.host,
    this.port = lanWebPort,
    Future<String> Function(String name)? loadAsset,
  }) : _loadAsset = loadAsset ?? _bundled;

  final LanHost host;
  final int port;
  final Future<String> Function(String name) _loadAsset;
  HttpServer? _server;

  static Future<String> _bundled(String name) =>
      rootBundle.loadString('assets/web/$name');

  static const Map<String, String> _files = {
    'index.html': 'text/html; charset=utf-8',
    'app.js': 'application/javascript; charset=utf-8',
    'style.css': 'text/css; charset=utf-8',
  };

  Future<void> start() async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    _server = server;
    server.listen(_handle, onError: (Object _) {});
  }

  Future<void> close() async {
    await _server?.close(force: true);
    _server = null;
  }

  Future<void> _handle(HttpRequest request) async {
    final path = request.uri.path;
    if (path == '/ws' && WebSocketTransformer.isUpgradeRequest(request)) {
      final socket = await WebSocketTransformer.upgrade(request);
      unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
      host.accept(
        socket.where((e) => e is String).cast<String>(),
        socket.add,
        () => socket.close(),
      );
      return;
    }
    final name = path == '/' ? 'index.html' : path.substring(1);
    final type = _files[name];
    final response = request.response;
    if (type == null) {
      response.statusCode = HttpStatus.notFound;
      await response.close();
      return;
    }
    final body = await _loadAsset(name);
    response.headers
      ..contentType = ContentType.parse(type)
      ..set('Cache-Control', 'no-store');
    response.write(body);
    await response.close();
  }
}
