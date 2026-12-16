import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'lan_transport.dart';

/// A game that a host announces in the local network.
class DiscoveredHost {
  const DiscoveredHost({
    required this.address,
    required this.port,
    required this.name,
    required this.mode,
    required this.players,
    required this.maxPlayers,
    this.room = '',
  });

  final String address;
  final int port;
  final String name;
  final String mode;
  final int players;
  final int maxPlayers;

  /// Id of the room, so a reconnecting player finds its host again.
  final String room;

  @override
  bool operator ==(Object other) =>
      other is DiscoveredHost &&
      other.room == room &&
      other.address == address &&
      other.port == port &&
      other.name == name &&
      other.mode == mode &&
      other.players == players &&
      other.maxPlayers == maxPlayers;

  @override
  int get hashCode =>
      Object.hash(address, port, name, mode, players, maxPlayers, room);
}

/// Encodes and decodes the UDP announcement of a host.
abstract final class Announcement {
  static const String app = 'quizzy';

  static String encode({
    required String name,
    required String mode,
    required int players,
    required int maxPlayers,
    int port = lanDefaultPort,
    String room = '',
  }) => jsonEncode({
    'app': app,
    'v': 1,
    'name': name,
    'mode': mode,
    'players': players,
    'max': maxPlayers,
    'port': port,
    'room': room,
  });

  /// Returns `null` for anything that is not a Quizzy announcement.
  static DiscoveredHost? decode(List<int> data, String address) {
    try {
      final json = jsonDecode(utf8.decode(data));
      if (json is! Map || json['app'] != app) return null;
      final port = json['port'];
      final players = json['players'];
      final max = json['max'];
      if (port is! int || players is! int || max is! int) return null;
      if (port <= 0 || port > 65535) return null;
      return DiscoveredHost(
        address: address,
        port: port,
        name: '${json['name'] ?? ''}',
        mode: '${json['mode'] ?? ''}',
        players: players,
        maxPlayers: max,
        room: '${json['room'] ?? ''}',
      );
    } on Object {
      return null;
    }
  }
}

/// Sends the announcement of a hosted game every two seconds to the limited
/// broadcast address and to the broadcast address of each local /24 network.
class HostAnnouncer {
  RawDatagramSocket? _socket;
  Timer? _timer;
  List<InternetAddress> _targets = const [];
  String _payload = '';

  Future<void> start(String payload) async {
    _payload = payload;
    final socket = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    socket.broadcastEnabled = true;
    _socket = socket;
    final addresses = await LanHost.localAddresses();
    _targets = [
      InternetAddress('255.255.255.255'),
      for (final address in addresses)
        if (address.split('.').length == 4)
          InternetAddress('${address.split('.').take(3).join('.')}.255'),
    ];
    _send();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) => _send());
  }

  /// Replaces the announced data, e.g. when a player joins.
  void update(String payload) {
    _payload = payload;
    _send();
  }

  void _send() {
    final socket = _socket;
    if (socket == null) return;
    final bytes = utf8.encode(_payload);
    for (final target in _targets) {
      try {
        socket.send(bytes, target, lanDiscoveryPort);
      } on Object {
        // A network without broadcast is fine: manual join still works.
      }
    }
  }

  void close() {
    _timer?.cancel();
    _timer = null;
    _socket?.close();
    _socket = null;
  }
}

/// Listens for host announcements and keeps the list of games that are
/// currently announced.
class HostScanner {
  RawDatagramSocket? _socket;
  Timer? _prune;
  final Map<String, (DiscoveredHost, DateTime)> _found = {};
  final StreamController<List<DiscoveredHost>> _hosts =
      StreamController<List<DiscoveredHost>>.broadcast();

  Stream<List<DiscoveredHost>> get hosts => _hosts.stream;

  /// Returns quietly when the port is not available: manual joining still
  /// works then.
  Future<void> start() async {
    try {
      final socket = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        lanDiscoveryPort,
        reuseAddress: true,
      );
      _socket = socket;
      socket.listen((event) {
        if (event != RawSocketEvent.read) return;
        final datagram = socket.receive();
        if (datagram == null) return;
        final address = datagram.address.address;
        final host = Announcement.decode(datagram.data, address);
        if (host == null) return;
        _found['$address:${host.port}'] = (host, DateTime.now());
        _emit();
      });
      _prune = Timer.periodic(const Duration(seconds: 2), (_) => _emit());
    } on Object {
      // Port in use or no network: the list stays empty.
    }
  }

  void _emit() {
    final now = DateTime.now();
    _found.removeWhere(
      (_, value) => now.difference(value.$2) > const Duration(seconds: 6),
    );
    final list = [for (final entry in _found.values) entry.$1]
      ..sort((a, b) => a.name.compareTo(b.name));
    if (!_hosts.isClosed) _hosts.add(list);
  }

  void close() {
    _prune?.cancel();
    _prune = null;
    _socket?.close();
    _socket = null;
    _hosts.close();
  }
}
