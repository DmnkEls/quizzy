import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../core/utils/id.dart';
import 'net_message.dart';

/// Default TCP port of the host (plan section 7).
const int lanDefaultPort = 47474;

/// Port of the host's web server for browser players, e.g. iPhones (plan 13).
const int lanWebPort = 47480;

/// UDP port on which the host announces its game in the network.
const int lanDiscoveryPort = 47475;

/// Both sides send a ping this often (plan 7.1).
const Duration lanPingEvery = Duration(seconds: 3);

/// A connection without any line for this long counts as lost.
const Duration lanSilentAfter = Duration(seconds: 10);

/// Events of a LAN connection. Host events carry the id of the peer; the
/// client has exactly one connection, so its events use an empty id.
sealed class LanEvent {
  const LanEvent(this.peerId);

  final String peerId;
}

/// A peer connected to the host (it has not said who it is yet).
class LanJoined extends LanEvent {
  const LanJoined(super.peerId);
}

/// A peer or the client's own connection was closed.
class LanLeft extends LanEvent {
  const LanLeft(super.peerId);
}

/// A message arrived.
class LanMessage extends LanEvent {
  const LanMessage(super.peerId, this.message);

  final NetMessage message;
}

/// One open connection, whatever carries it (TCP socket or WebSocket).
/// Lines are JSON without the terminating newline.
class _Link {
  _Link(this.id, this._write, this._destroy);

  /// The id of the peer. A reconnecting player gets its old id back.
  String id;
  final void Function(String line) _write;
  final void Function() _destroy;
  StreamSubscription<String>? sub;
  DateTime lastSeen = DateTime.now();
  bool closed = false;

  /// May throw when the connection is already gone.
  void write(String line) => _write(line);

  void destroy() => _destroy();
}

final String _pingLine = jsonEncode(const NetMessage(NetType.ping).toJson());

/// Reads lines from [lines] for [link]. Any line counts as a sign of life.
void _listen(
  _Link link,
  Stream<String> lines,
  void Function(_Link link, String line) onLine,
  void Function(_Link link) onGone,
) {
  link.sub = lines.listen(
    (line) {
      link.lastSeen = DateTime.now();
      onLine(link, line);
    },
    onDone: () => onGone(link),
    onError: (Object _) => onGone(link),
    cancelOnError: true,
  );
}

/// A reset connection also fails the socket's `done` future. The read side
/// reports the loss already, so that error must not end up unhandled (it
/// would surface as an app error after every dropped connection).
void _ignoreDoneError(Socket socket) {
  unawaited(socket.done.then<void>((_) {}, onError: (Object _) {}));
}

/// Decodes a line. Pings only keep the connection alive and are not passed on.
NetMessage? _decodeForApp(String line) {
  final message = NetMessage.decodeLine(line);
  if (message == null || message.type == NetType.ping) return null;
  return message;
}

/// Hosts a match in the local network (WLAN or the Hotspot of a phone).
/// Every connection gets a random id, which is used as player id. Browser
/// connections come in through [accept] as well (see `WebHost`).
class LanHost {
  LanHost({this.port = lanDefaultPort});

  final int port;
  ServerSocket? _server;
  Timer? _heartbeat;
  final Map<String, _Link> _links = {};
  final StreamController<LanEvent> _events =
      StreamController<LanEvent>.broadcast();

  Stream<LanEvent> get events => _events.stream;

  bool get isRunning => _server != null;

  Future<void> start() async {
    final server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    _server = server;
    server.listen((socket) {
      _ignoreDoneError(socket);
      socket.setOption(SocketOption.tcpNoDelay, true);
      accept(
        socket
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter()),
        (line) => socket.write('$line\n'),
        socket.destroy,
      );
    }, onError: (Object _) {});
    _heartbeat = Timer.periodic(lanPingEvery, (_) => _beat());
  }

  /// Takes over one connection. [lines] carries the incoming lines, [write]
  /// sends one line (without newline) and [destroy] closes the connection.
  /// Returns the connection id.
  String accept(
    Stream<String> lines,
    void Function(String line) write,
    void Function() destroy,
  ) {
    final link = _Link(newId(), write, destroy);
    _links[link.id] = link;
    _events.add(LanJoined(link.id));
    _listen(link, lines, _onLine, _drop);
    return link.id;
  }

  /// Moves connection [connection] to the id [id] of a player who reconnects.
  /// A former connection of that player is closed without an event.
  void adopt(String connection, String id) {
    final link = _links[connection];
    if (link == null || connection == id) return;
    final old = _links.remove(id);
    if (old != null) {
      old.closed = true;
      old.sub?.cancel();
      old.destroy();
    }
    _links.remove(connection);
    link.id = id;
    _links[id] = link;
  }

  /// Sends one message to a peer. Unknown or closed peers are ignored.
  void send(String peerId, NetMessage message) {
    final link = _links[peerId];
    if (link == null) return;
    try {
      link.write(jsonEncode(message.toJson()));
    } on Object {
      _drop(link);
    }
  }

  void broadcast(NetMessage message) {
    for (final id in _links.keys.toList()) {
      send(id, message);
    }
  }

  /// Closes a single peer connection, e.g. after a refused join.
  void disconnect(String peerId) {
    final link = _links[peerId];
    if (link != null) _drop(link);
  }

  Future<void> close() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    for (final link in _links.values.toList()) {
      _drop(link);
    }
    await _server?.close();
    _server = null;
  }

  void _onLine(_Link link, String line) {
    final message = _decodeForApp(line);
    if (message != null) _events.add(LanMessage(link.id, message));
  }

  void _drop(_Link link) {
    if (link.closed) return;
    link.closed = true;
    link.sub?.cancel();
    if (_links[link.id] == link) {
      _links.remove(link.id);
      _events.add(LanLeft(link.id));
    }
    link.destroy();
  }

  /// Pings every peer and drops those that have been silent for too long.
  void _beat() {
    final now = DateTime.now();
    for (final link in _links.values.toList()) {
      if (now.difference(link.lastSeen) > lanSilentAfter) {
        _drop(link);
        continue;
      }
      try {
        link.write(_pingLine);
      } on Object {
        _drop(link);
      }
    }
  }

  /// Addresses at which other devices can reach this host, e.g. the WLAN
  /// address or the Hotspot address of the phone.
  static Future<List<String>> localAddresses() async {
    final interfaces = await NetworkInterface.list(
      type: InternetAddressType.IPv4,
      includeLoopback: false,
    );
    return [
      for (final interface in interfaces)
        for (final address in interface.addresses) address.address,
    ];
  }
}

/// Connects to a host and exchanges messages with it.
class LanClient {
  _Link? _link;
  Timer? _heartbeat;
  final StreamController<LanEvent> _events =
      StreamController<LanEvent>.broadcast();

  Stream<LanEvent> get events => _events.stream;

  bool get isConnected => _link != null;

  Future<void> connect(
    String address,
    int port, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final socket = await Socket.connect(address, port, timeout: timeout);
    _ignoreDoneError(socket);
    socket.setOption(SocketOption.tcpNoDelay, true);
    final link = _Link('', (line) => socket.write('$line\n'), socket.destroy);
    _link = link;
    _listen(
      link,
      socket
          .cast<List<int>>()
          .transform(utf8.decoder)
          .transform(const LineSplitter()),
      (_, line) {
        final message = _decodeForApp(line);
        if (message != null) _events.add(LanMessage('', message));
      },
      (gone) {
        if (identical(_link, gone)) _onClosed();
      },
    );
    _heartbeat = Timer.periodic(lanPingEvery, (_) => _beat());
  }

  /// Checks the connection right away, e.g. when the app comes back to the
  /// foreground: a long silence closes it, otherwise a ping goes out.
  void checkNow() => _beat();

  /// Sends a message. Returns `false` when the connection is down.
  bool send(NetMessage message) {
    final link = _link;
    if (link == null) return false;
    try {
      link.write(jsonEncode(message.toJson()));
      return true;
    } on Object {
      _onClosed();
      return false;
    }
  }

  Future<void> close() async {
    _heartbeat?.cancel();
    _heartbeat = null;
    final link = _link;
    _link = null;
    if (link == null) return;
    link.closed = true;
    await link.sub?.cancel();
    link.destroy();
  }

  void _beat() {
    final link = _link;
    if (link == null) return;
    if (DateTime.now().difference(link.lastSeen) > lanSilentAfter) {
      _onClosed();
      return;
    }
    try {
      link.write(_pingLine);
    } on Object {
      _onClosed();
    }
  }

  void _onClosed() {
    final link = _link;
    if (link == null) return;
    _link = null;
    _heartbeat?.cancel();
    _heartbeat = null;
    link.closed = true;
    link.sub?.cancel();
    link.destroy();
    _events.add(const LanLeft(''));
  }
}
