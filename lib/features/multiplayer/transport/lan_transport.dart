import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../../../core/utils/id.dart';
import 'net_message.dart';

/// Default TCP port of the host (plan section 7).
const int lanDefaultPort = 47474;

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

/// Hosts a match over TCP in the local network (WLAN or the Hotspot of a
/// phone). Every connection gets a random id, which is used as player id.
class LanHost {
  LanHost({this.port = lanDefaultPort});

  final int port;
  ServerSocket? _server;
  final Map<String, Socket> _peers = {};
  final StreamController<LanEvent> _events =
      StreamController<LanEvent>.broadcast();

  Stream<LanEvent> get events => _events.stream;

  bool get isRunning => _server != null;

  Future<void> start() async {
    final server = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    _server = server;
    server.listen(_accept, onError: (Object _) {});
  }

  /// Sends one message to a peer. Unknown or closed peers are ignored.
  void send(String peerId, NetMessage message) {
    final socket = _peers[peerId];
    if (socket == null) return;
    try {
      socket.write(message.encodeLine());
    } on Object {
      _drop(peerId);
    }
  }

  void broadcast(NetMessage message) {
    for (final id in _peers.keys.toList()) {
      send(id, message);
    }
  }

  /// Closes a single peer connection, e.g. after a refused join.
  void disconnect(String peerId) => _drop(peerId);

  Future<void> close() async {
    for (final id in _peers.keys.toList()) {
      _drop(id);
    }
    await _server?.close();
    _server = null;
  }

  void _accept(Socket socket) {
    final id = newId();
    _peers[id] = socket;
    socket.setOption(SocketOption.tcpNoDelay, true);
    _events.add(LanJoined(id));
    socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final message = NetMessage.decodeLine(line);
            if (message != null) _events.add(LanMessage(id, message));
          },
          onDone: () => _drop(id),
          onError: (Object _) => _drop(id),
          cancelOnError: true,
        );
  }

  void _drop(String peerId) {
    final socket = _peers.remove(peerId);
    if (socket == null) return;
    socket.destroy();
    _events.add(LanLeft(peerId));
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
  Socket? _socket;
  StreamSubscription<String>? _subscription;
  final StreamController<LanEvent> _events =
      StreamController<LanEvent>.broadcast();

  Stream<LanEvent> get events => _events.stream;

  bool get isConnected => _socket != null;

  Future<void> connect(
    String address,
    int port, {
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final socket = await Socket.connect(address, port, timeout: timeout);
    socket.setOption(SocketOption.tcpNoDelay, true);
    _socket = socket;
    _subscription = socket
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter())
        .listen(
          (line) {
            final message = NetMessage.decodeLine(line);
            if (message != null) _events.add(LanMessage('', message));
          },
          onDone: _onClosed,
          onError: (Object _) => _onClosed(),
          cancelOnError: true,
        );
  }

  void send(NetMessage message) {
    final socket = _socket;
    if (socket == null) return;
    try {
      socket.write(message.encodeLine());
    } on Object {
      _onClosed();
    }
  }

  Future<void> close() async {
    await _subscription?.cancel();
    _subscription = null;
    _socket?.destroy();
    _socket = null;
  }

  void _onClosed() {
    if (_socket == null) return;
    _socket?.destroy();
    _socket = null;
    _subscription?.cancel();
    _subscription = null;
    _events.add(const LanLeft(''));
  }
}
