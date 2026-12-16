import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/strings.dart';
import '../../core/utils/id.dart';
import '../../core/utils/text_normalize.dart';
import '../../data/models/answered_question.dart';
import '../../data/models/match_record.dart';
import '../../data/models/question.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';
import '../../domain/match/match_config.dart';
import '../../domain/match/match_state.dart';
import '../../domain/match/scoring.dart';
import '../../domain/net_match/net_draw.dart';
import '../../domain/pool/question_pool.dart';
import 'transport/discovery.dart';
import 'transport/lan_transport.dart';
import 'transport/net_message.dart';
import 'transport/web_host.dart';

/// Game modes that run over the network (plan section 7).
enum NetMode {
  duel,
  party;

  String get label => this == duel ? S.modeDuel : S.modeParty;
  int get minPlayers => this == duel ? 2 : 3;
  int get maxPlayers => this == duel ? 2 : 8;

  static NetMode parse(String? raw) => NetMode.values.firstWhere(
    (m) => m.name == raw,
    orElse: () => NetMode.duel,
  );
}

/// What the screen shows. The host and every client share these phases.
enum NetPhase {
  idle,
  connecting,
  lobby,
  chooseCategory,
  waitCategory,
  loading,
  joker,
  waitJoker,
  playing,
  waitResults,
  finished,
  aborted,
}

class NetPlayer {
  const NetPlayer(this.id, this.name);

  final String id;
  final String name;
}

class NetCategoryOption {
  const NetCategoryOption({
    required this.id,
    required this.name,
    required this.icon,
    required this.count,
  });

  final String id;
  final String name;
  final String icon;
  final int count;
}

/// A question as a client sees it during the match. The correct answer is
/// not part of it; the host tells the client after each answer.
class NetQuestion {
  const NetQuestion({
    required this.key,
    required this.text,
    required this.category,
    required this.answers,
    required this.joker,
  });

  final String key;
  final String text;
  final String category;
  final List<String> answers;
  final bool joker;
}

/// A question offered for the Gegnerfrage (text only).
class NetOption {
  const NetOption({required this.key, required this.text});

  final String key;
  final String text;
}

/// Immutable view state of a networked match.
class NetState {
  const NetState({
    this.phase = NetPhase.idle,
    this.isHost = false,
    this.selfId = '',
    this.mode = NetMode.duel,
    this.players = const [],
    this.addresses = const [],
    this.port = lanDefaultPort,
    this.webUrl = '',
    this.reconnecting = false,
    this.categoryOptions = const [],
    this.chooserName = '',
    this.categoryName = '',
    this.targetName = '',
    this.jokerOptions = const [],
    this.questions = const [],
    this.questionIndex = 0,
    this.answered = false,
    this.chosen,
    this.correctIndex,
    this.progress = const [],
    this.scores = const [],
    this.ranking = const [],
    this.winner,
    this.answers = const [],
    this.error = '',
  });

  final NetPhase phase;
  final bool isHost;
  final String selfId;
  final NetMode mode;
  final List<NetPlayer> players;

  /// Addresses at which other devices can reach the host.
  final List<String> addresses;
  final int port;

  /// Address of the browser player page (for the QR code), empty if the web
  /// server could not start.
  final String webUrl;

  /// The connection to the host is down and the app is trying to reconnect.
  final bool reconnecting;

  final List<NetCategoryOption> categoryOptions;
  final String chooserName;
  final String categoryName;

  /// Player who receives the Gegnerfrage picked now.
  final String targetName;
  final List<NetOption> jokerOptions;
  final List<NetQuestion> questions;
  final int questionIndex;

  /// The player has answered the current question (waiting for the verdict
  /// or showing it).
  final bool answered;

  /// Chosen answer index, `null` for no answer (time up).
  final int? chosen;
  final int? correctIndex;

  /// Answered questions per seat.
  final List<int> progress;
  final List<PlayerScore> scores;

  /// Seat indices from first to last place.
  final List<int> ranking;

  /// Seat of the winner, `null` for a draw.
  final int? winner;

  /// All answered questions per seat, for the review.
  final List<List<AnsweredQuestion>> answers;
  final String error;

  NetState copyWith({
    NetPhase? phase,
    bool? isHost,
    String? selfId,
    NetMode? mode,
    List<NetPlayer>? players,
    List<String>? addresses,
    int? port,
    String? webUrl,
    bool? reconnecting,
    List<NetCategoryOption>? categoryOptions,
    String? chooserName,
    String? categoryName,
    String? targetName,
    List<NetOption>? jokerOptions,
    List<NetQuestion>? questions,
    int? questionIndex,
    bool? answered,
    int? Function()? chosen,
    int? Function()? correctIndex,
    List<int>? progress,
    List<PlayerScore>? scores,
    List<int>? ranking,
    int? Function()? winner,
    List<List<AnsweredQuestion>>? answers,
    String? error,
  }) => NetState(
    phase: phase ?? this.phase,
    isHost: isHost ?? this.isHost,
    selfId: selfId ?? this.selfId,
    mode: mode ?? this.mode,
    players: players ?? this.players,
    addresses: addresses ?? this.addresses,
    port: port ?? this.port,
    webUrl: webUrl ?? this.webUrl,
    reconnecting: reconnecting ?? this.reconnecting,
    categoryOptions: categoryOptions ?? this.categoryOptions,
    chooserName: chooserName ?? this.chooserName,
    categoryName: categoryName ?? this.categoryName,
    targetName: targetName ?? this.targetName,
    jokerOptions: jokerOptions ?? this.jokerOptions,
    questions: questions ?? this.questions,
    questionIndex: questionIndex ?? this.questionIndex,
    answered: answered ?? this.answered,
    chosen: chosen == null ? this.chosen : chosen(),
    correctIndex: correctIndex == null ? this.correctIndex : correctIndex(),
    progress: progress ?? this.progress,
    scores: scores ?? this.scores,
    ranking: ranking ?? this.ranking,
    winner: winner == null ? this.winner : winner(),
    answers: answers ?? this.answers,
    error: error ?? this.error,
  );
}

/// The running networked match, `null` state means no connection.
final netControllerProvider = NotifierProvider<NetController, NetState>(
  NetController.new,
);

/// Phases of the host's own bookkeeping (the clients only see [NetPhase]).
enum _RoomPhase { lobby, choosing, drawing, joker, playing, finished }

/// Everything only the host knows about the room.
class _Room {
  _Room({required this.mode, required this.hostId});

  final NetMode mode;
  final String hostId;
  final List<NetPlayer> seats = [];

  /// Category summaries per player (names, fingerprints, no texts).
  final Map<String, List<Map<String, dynamic>>> summaries = {};

  /// Question texts known to the host, keyed by `owner|index`.
  final Map<String, Question> texts = {};
  final Set<String> missing = {};
  List<PoolCategory> options = const [];
  NetDraft? draft;
  String categoryName = '';
  final Map<String, Question> picks = {};
  final Map<String, List<PlayerQuestion>> questions = {};
  final Map<String, List<AnsweredQuestion>> answered = {};
  _RoomPhase phase = _RoomPhase.lobby;

  /// Secret that lets a player get its seat back after a reconnect.
  final Map<String, String> tokenToSeat = {};
  final Map<String, String> seatToToken = {};

  /// Players whose connection is down during the match, with the timer that
  /// gives up on them.
  final Set<String> offline = {};
  final Map<String, Timer> graceTimers = {};
}

/// Questions of the local sets, indexed the way they are sent to the host.
class _LocalSets {
  const _LocalSets(this.summary, this.byIndex);

  final List<Map<String, dynamic>> summary;
  final Map<int, Question> byIndex;
}

/// Runs a networked Duell or Party match. The host decides everything (draw,
/// Gegnerfragen, scoring); clients send only their picks and answers.
///
/// The host also takes part as a player: its own messages are handled
/// directly, without the socket.
/// How long a match waits for a player whose connection is down, and how long
/// a player keeps trying to come back (plan 4.7: two minutes).
const Duration lanReconnectGrace = Duration(minutes: 2);

class NetController extends Notifier<NetState> {
  static const MatchConfig _config = MatchConfig();

  LanHost? _host;
  LanClient? _client;
  StreamSubscription<LanEvent>? _subscription;
  WebHost? _web;
  HostAnnouncer? _announcer;
  _Room? _room;

  /// Client only: where to reconnect, and the seat secret from the welcome.
  String _address = '';
  int _port = lanDefaultPort;
  String _name = '';
  String _token = '';
  DateTime? _lostAt;
  Timer? _reconnectTimer;

  /// Client only: answers and picks made while the connection is down.
  final List<NetMessage> _outbox = [];
  final Random _random = Random();
  String _selfId = '';
  Map<int, Question> _localByIndex = {};
  List<Map<String, dynamic>> _localSummary = [];
  bool _saved = false;

  @override
  NetState build() {
    ref.onDispose(_closeNetwork);
    return const NetState();
  }

  bool get _isHost => _host != null;

  // ---------------------------------------------------------------- public

  /// Opens a room on this device. The host is the first player.
  Future<void> createRoom({
    required String name,
    required NetMode mode,
    int port = lanDefaultPort,
  }) async {
    _closeNetwork();
    final host = LanHost(port: port);
    try {
      await host.start();
    } on Object {
      state = const NetState(phase: NetPhase.aborted, error: S.netErrorStart);
      return;
    }
    final addresses = await LanHost.localAddresses();
    final hostId = newId();
    _host = host;
    _selfId = hostId;
    _saved = false;
    _room = _Room(mode: mode, hostId: hostId)
      ..seats.add(NetPlayer(hostId, _cleanName(name)));
    _subscription = host.events.listen(_onLanEvent);
    // Browser players: a failed web server only costs the QR code.
    final web = WebHost(host: host);
    try {
      await web.start();
      _web = web;
    } on Object {
      _web = null;
    }
    final webUrl = _web != null && addresses.isNotEmpty
        ? 'http://${addresses.first}:$lanWebPort/'
        : '';
    state = NetState(
      phase: NetPhase.lobby,
      isHost: true,
      selfId: hostId,
      mode: mode,
      addresses: addresses,
      port: port,
      webUrl: webUrl,
    );
    _announcer = HostAnnouncer();
    unawaited(_announcer!.start(_announcement()));
    _broadcastLobby();
  }

  /// Joins a room at [address]. The player name and the sets are sent once
  /// the host has accepted the join.
  Future<void> joinRoom({
    required String name,
    required String address,
    int port = lanDefaultPort,
  }) async {
    _closeNetwork();
    state = NetState(phase: NetPhase.connecting, port: port);
    final local = await _readLocalSets();
    _localByIndex = local.byIndex;
    _localSummary = local.summary;
    _address = address.trim();
    _port = port;
    _name = _cleanName(name);
    _token = '';
    _lostAt = null;
    final client = LanClient();
    try {
      await client.connect(_address, port);
    } on Object {
      state = const NetState(phase: NetPhase.aborted, error: S.netErrorConnect);
      return;
    }
    _client = client;
    _saved = false;
    _subscription = client.events.listen(_onLanEvent);
    client.send(NetMessage(NetType.join, {'name': _name}));
  }

  /// Host only: starts the match once every player has sent its sets.
  Future<void> startMatch() async {
    final room = _room;
    if (!_isHost || room == null || room.phase != _RoomPhase.lobby) return;
    final count = room.seats.length;
    if (count < room.mode.minPlayers || count > room.mode.maxPlayers) {
      state = state.copyWith(
        error: room.mode == NetMode.duel ? S.netNeedDuel : S.netNeedParty,
      );
      return;
    }
    final local = await _readLocalSets();
    room.summaries[_selfId] = local.summary;
    for (final entry in local.byIndex.entries) {
      final key = '$_selfId|${entry.key}';
      room.texts[key] = entry.value.copyWith(id: key);
    }
    final ready = room.seats.every((s) => room.summaries.containsKey(s.id));
    if (!ready) {
      state = state.copyWith(error: S.netNotReady);
      return;
    }
    state = state.copyWith(error: '');
    final playable = _buildPool(room)
        .where((c) => c.questions.length >= _config.minQuestionsPerCategory)
        .toList();
    if (playable.isEmpty) {
      _abortRoom(S.netErrorNoCategory);
      return;
    }
    _saved = false;
    room.options = NetDraw.pickOptions(
      playable,
      _config.categoryOptions,
      _random,
    );
    room.phase = _RoomPhase.choosing;
    for (final seat in room.seats) {
      _sendChoice(room, seat);
    }
  }

  /// What a player sees while the category is chosen.
  void _sendChoice(_Room room, NetPlayer seat) {
    final chooser = room.seats.first;
    if (seat.id == chooser.id) {
      _sendTo(
        seat.id,
        NetMessage(NetType.chooseCategory, {
          'options': [
            for (final c in room.options)
              {
                'id': c.id,
                'name': c.name,
                'icon': c.icon,
                'count': c.questions.length,
              },
          ],
        }),
      );
    } else {
      _sendTo(
        seat.id,
        NetMessage(NetType.waitCategory, {'chooser': chooser.name}),
      );
    }
  }

  /// The player who chooses the category.
  void pickCategory(String id) {
    if (_isHost) {
      _onClient(_selfId, NetMessage(NetType.pickCategory, {'id': id}));
    } else {
      state = state.copyWith(phase: NetPhase.loading);
      _client?.send(NetMessage(NetType.pickCategory, {'id': id}));
    }
  }

  /// Picks the Gegnerfrage for the next player.
  void pickJoker(String key) {
    // The state goes first: the host may answer synchronously and set the
    // next phase.
    state = state.copyWith(phase: NetPhase.waitJoker);
    _toHost(NetMessage(NetType.jokerPick, {'key': key}));
  }

  void answer({required int? chosen, required int timeMs}) {
    final s = state;
    if (s.phase != NetPhase.playing || s.answered) return;
    // Set first: the host answers synchronously and sends the verdict.
    state = s.copyWith(answered: true, chosen: () => chosen);
    _toHost(
      NetMessage(NetType.answer, {
        'qi': s.questionIndex,
        'chosen': chosen,
        't': timeMs,
      }),
    );
  }

  /// Moves on after the verdict of the current question.
  void nextQuestion() {
    final s = state;
    if (s.phase != NetPhase.playing || !s.answered || s.correctIndex == null) {
      return;
    }
    if (s.questionIndex + 1 < s.questions.length) {
      state = s.copyWith(
        questionIndex: s.questionIndex + 1,
        answered: false,
        chosen: () => null,
        correctIndex: () => null,
      );
    } else {
      state = s.copyWith(phase: NetPhase.waitResults);
    }
  }

  /// Leaves the room and closes all connections.
  void leave() {
    _closeNetwork();
    state = const NetState();
  }

  // ------------------------------------------------------------ transport

  void _onLanEvent(LanEvent event) {
    switch (event) {
      case LanJoined():
        break;
      case LanMessage(peerId: final id, message: final message):
        if (_isHost) {
          _onClient(id, message);
        } else {
          _onServer(message);
        }
      case LanLeft(peerId: final id):
        if (_isHost) {
          _onPeerLeft(id);
        } else {
          _onConnectionLost();
        }
    }
  }

  /// Sends from the host to one player. The host's own player gets the
  /// message directly.
  void _sendTo(String peerId, NetMessage message) {
    if (_isHost && peerId == _selfId) {
      _onServer(message);
    } else {
      _host?.send(peerId, message);
    }
  }

  void _broadcastAll(NetMessage message) {
    final room = _room;
    if (room == null) return;
    for (final seat in room.seats) {
      _sendTo(seat.id, message);
    }
  }

  /// Client → host, or the host's own player.
  void _toHost(NetMessage message) {
    if (_isHost) {
      _onClient(_selfId, message);
      return;
    }
    final client = _client;
    if (client == null || !client.send(message)) {
      _outbox.add(message);
    }
  }

  void _closeNetwork() {
    _subscription?.cancel();
    _subscription = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    final host = _host;
    final client = _client;
    final room = _room;
    if (room != null) {
      for (final timer in room.graceTimers.values) {
        timer.cancel();
      }
    }
    _host = null;
    _client = null;
    _room = null;
    _selfId = '';
    _token = '';
    _lostAt = null;
    _outbox.clear();
    final web = _web;
    final announcer = _announcer;
    _web = null;
    _announcer = null;
    announcer?.close();
    if (web != null) unawaited(web.close());
    if (host != null) unawaited(host.close());
    if (client != null) unawaited(client.close());
  }

  /// Ends the match for everyone with a message.
  void _abortRoom(String message) {
    _broadcastAll(NetMessage(NetType.error, {'message': message}));
    _closeNetwork();
  }

  // ------------------------------------------------------------ host side

  void _onClient(String id, NetMessage m) {
    final room = _room;
    if (room == null) return;
    final d = m.data;
    switch (m.type) {
      case NetType.join:
        _onJoin(id, _str(d['name']), _str(d['token']));
      case NetType.sets:
        if (room.phase == _RoomPhase.lobby &&
            room.seats.any((s) => s.id == id)) {
          room.summaries[id] = _summaryList(d['categories']);
        }
      case NetType.supply:
        _onSupply(d['questions']);
      case NetType.pickCategory:
        _onPickCategory(id, _str(d['id']));
      case NetType.jokerPick:
        _onJokerPick(id, _str(d['key']));
      case NetType.answer:
        _onAnswer(id, d);
    }
  }

  void _onJoin(String connection, String name, String token) {
    final room = _room;
    final host = _host;
    if (room == null || host == null) return;
    final seatId = token.isEmpty ? null : room.tokenToSeat[token];
    if (seatId != null) {
      _reattach(room, host, connection, seatId);
      return;
    }
    final id = connection;
    if (room.phase != _RoomPhase.lobby) {
      host.send(
        id,
        const NetMessage(NetType.error, {'message': S.netErrorRunning}),
      );
      host.disconnect(id);
      return;
    }
    if (room.seats.length >= room.mode.maxPlayers) {
      host.send(
        id,
        const NetMessage(NetType.error, {'message': S.netErrorFull}),
      );
      host.disconnect(id);
      return;
    }
    room.seats.add(NetPlayer(id, name.isEmpty ? S.netDefaultName : name));
    _addToken(room, id);
    _sendTo(id, _welcome(room, id));
    _broadcastLobby();
  }

  void _addToken(_Room room, String seatId) {
    final token = newId();
    room.tokenToSeat[token] = seatId;
    room.seatToToken[seatId] = token;
  }

  NetMessage _welcome(_Room room, String id) => NetMessage(NetType.welcome, {
    'id': id,
    'mode': room.mode.name,
    'token': room.seatToToken[id] ?? '',
  });

  /// A player comes back on a new connection: it takes its seat again and
  /// receives the state of the current step.
  void _reattach(_Room room, LanHost host, String connection, String seatId) {
    host.adopt(connection, seatId);
    room.offline.remove(seatId);
    room.graceTimers.remove(seatId)?.cancel();
    NetPlayer? seat;
    for (final s in room.seats) {
      if (s.id == seatId) seat = s;
    }
    if (seat == null) return;
    _sendTo(seatId, _welcome(room, seatId));
    _resume(room, seat);
    _sendTo(seatId, const NetMessage(NetType.synced));
  }

  void _onPeerLeft(String id) {
    final room = _room;
    if (room == null) return;
    final index = room.seats.indexWhere((s) => s.id == id);
    if (index < 0) return;
    final name = room.seats[index].name;
    if (room.phase == _RoomPhase.lobby) {
      room.seats.removeAt(index);
      room.summaries.remove(id);
      final token = room.seatToToken.remove(id);
      if (token != null) room.tokenToSeat.remove(token);
      _broadcastLobby();
    } else if (room.phase != _RoomPhase.finished) {
      // The player may come back: the match waits for it for a while.
      room.offline.add(id);
      room.graceTimers[id]?.cancel();
      room.graceTimers[id] = Timer(lanReconnectGrace, () {
        room.graceTimers.remove(id);
        if (identical(_room, room) && room.offline.contains(id)) {
          _abortRoom(S.netErrorLeft(name));
        }
      });
    }
  }

  void _onPickCategory(String id, String categoryId) {
    final room = _room;
    if (room == null || room.phase != _RoomPhase.choosing) return;
    if (id != room.seats.first.id) return;
    PoolCategory? category;
    for (final c in room.options) {
      if (c.id == categoryId) category = c;
    }
    if (category == null) return;
    final draft = NetDraw.draw(
      category: category,
      playerIds: [for (final s in room.seats) s.id],
      config: _config,
      random: _random,
    );
    room
      ..draft = draft
      ..categoryName = category.name
      ..phase = _RoomPhase.drawing;
    final keys = <String>{
      for (final q in draft.shared) q.id,
      for (final options in draft.options.values)
        for (final q in options) q.id,
    };
    room.missing
      ..clear()
      ..addAll(keys.where((k) => !room.texts.containsKey(k)));
    if (room.missing.isEmpty) {
      _deliverRound();
      return;
    }
    final byOwner = <String, List<String>>{};
    for (final key in room.missing) {
      byOwner.putIfAbsent(_ownerOf(key), () => []).add(key);
    }
    for (final entry in byOwner.entries) {
      _sendTo(entry.key, NetMessage(NetType.need, {'keys': entry.value}));
    }
  }

  void _onSupply(Object? raw) {
    final room = _room;
    if (room == null || room.phase != _RoomPhase.drawing || raw is! List) {
      return;
    }
    for (final item in raw) {
      if (item is! Map) continue;
      final key = _str(item['id']);
      if (!room.missing.contains(key)) continue;
      try {
        final question = Question.fromJson(Map<String, dynamic>.from(item));
        room.texts[key] = question.copyWith(id: key);
        room.missing.remove(key);
      } on Object {
        // Broken question: the round waits for it and the room stays open.
        continue;
      }
    }
    if (room.missing.isEmpty) _deliverRound();
  }

  /// Sends each player the category and its own joker options.
  void _deliverRound() {
    final room = _room;
    if (room == null || room.draft == null) return;
    room.phase = _RoomPhase.joker;
    for (final seat in room.seats) {
      _sendRound(room, seat);
    }
  }

  void _sendRound(_Room room, NetPlayer seat) {
    final draft = room.draft;
    if (draft == null) return;
    final seats = room.seats;
    final s = seats.indexWhere((p) => p.id == seat.id);
    if (s < 0) return;
    final target = seats[(s + 1) % seats.length];
    _sendTo(
      seat.id,
      NetMessage(NetType.round, {
        'category': draft.category.name,
        'target': target.name,
        'options': [
          for (final q in draft.options[seat.id] ?? const <Question>[])
            {'k': q.id, 'text': room.texts[q.id]?.text ?? ''},
        ],
      }),
    );
  }

  /// Brings a player who came back to the state of the current step.
  void _resume(_Room room, NetPlayer seat) {
    switch (room.phase) {
      case _RoomPhase.lobby:
        _broadcastLobby();
      case _RoomPhase.choosing:
        _sendChoice(room, seat);
      case _RoomPhase.drawing:
        _sendTo(seat.id, const NetMessage(NetType.loading));
      case _RoomPhase.joker:
        if (room.picks.containsKey(seat.id)) {
          _sendTo(seat.id, const NetMessage(NetType.waitJoker));
        } else {
          _sendRound(room, seat);
        }
      case _RoomPhase.playing:
        _sendMatch(room, seat);
      case _RoomPhase.finished:
        _sendTo(seat.id, _resultMessage(room));
    }
  }

  void _onJokerPick(String id, String key) {
    final room = _room;
    final draft = room?.draft;
    if (room == null || draft == null || room.phase != _RoomPhase.joker) {
      return;
    }
    if (room.picks.containsKey(id)) return;
    final offered = draft.options[id] ?? const <Question>[];
    if (!offered.any((q) => q.id == key)) return;
    final text = room.texts[key];
    if (text == null) return;
    room.picks[id] = text;
    if (room.picks.length == room.seats.length) _startPlaying();
  }

  void _startPlaying() {
    final room = _room;
    final draft = room?.draft;
    if (room == null || draft == null) return;
    room.phase = _RoomPhase.playing;
    final ids = [for (final s in room.seats) s.id];
    final jokers = NetDraw.assignJokers(ids, room.picks);
    final shared = [for (final q in draft.shared) room.texts[q.id]!];
    for (final seat in room.seats) {
      final questions = NetDraw.questionsFor(
        shared: shared,
        joker: jokers[seat.id]!,
        categoryName: draft.category.name,
        random: _random,
      );
      room
        ..questions[seat.id] = questions
        ..answered[seat.id] = [];
    }
    for (final seat in room.seats) {
      _sendMatch(room, seat);
    }
    _broadcastProgress();
  }

  /// The questions of a player and the index of the next unanswered one.
  void _sendMatch(_Room room, NetPlayer seat) {
    final questions = room.questions[seat.id] ?? const <PlayerQuestion>[];
    final answered = room.answered[seat.id]?.length ?? 0;
    if (answered >= questions.length) {
      _sendTo(seat.id, const NetMessage(NetType.waitResults));
      return;
    }
    _sendTo(
      seat.id,
      NetMessage(NetType.matchStart, {
        'qi': answered,
        'questions': [
          for (final pq in questions)
            {
              'k': pq.question.id,
              'text': pq.question.text,
              'category': pq.categoryName,
              'answers': pq.shownAnswers,
              'joker': pq.isJoker,
            },
        ],
      }),
    );
  }

  void _onAnswer(String id, Map<String, dynamic> d) {
    final room = _room;
    if (room == null || room.phase != _RoomPhase.playing) return;
    final questions = room.questions[id];
    final list = room.answered[id];
    if (questions == null || list == null) return;
    final qi = _int(d['qi']);
    if (qi == null || qi != list.length || qi >= questions.length) return;
    final question = questions[qi];
    final raw = _int(d['chosen']);
    final chosen = raw != null && raw >= 0 && raw < question.shownAnswers.length
        ? raw
        : null;
    final rawTime = _int(d['t']) ?? 0;
    final timeMs = rawTime < 0 ? 0 : (rawTime > 600000 ? 600000 : rawTime);
    list.add(
      AnsweredQuestion(
        questionId: question.question.id,
        categoryName: question.categoryName,
        questionText: question.question.text,
        shownAnswers: question.shownAnswers,
        correctIndex: question.correctIndex,
        chosenIndex: chosen,
        isJoker: question.isJoker,
        timeMs: timeMs,
      ),
    );
    _sendTo(
      id,
      NetMessage(NetType.verdict, {
        'qi': qi,
        'correct': question.correctIndex,
        'chosen': chosen,
      }),
    );
    _broadcastProgress();
    final everyoneDone = room.seats.every(
      (s) => (room.answered[s.id]?.length ?? 0) >= questions.length,
    );
    if (everyoneDone) _finish();
  }

  void _broadcastProgress() {
    final room = _room;
    if (room == null) return;
    _broadcastAll(
      NetMessage(NetType.progress, {
        'counts': [
          for (final s in room.seats) room.answered[s.id]?.length ?? 0,
        ],
      }),
    );
  }

  void _finish() {
    final room = _room;
    if (room == null) return;
    room.phase = _RoomPhase.finished;
    _broadcastAll(_resultMessage(room));
  }

  NetMessage _resultMessage(_Room room) {
    final scores = [
      for (final s in room.seats)
        Scoring.score(room.answered[s.id] ?? const [], _config),
    ];
    return NetMessage(NetType.result, {
      'names': [for (final s in room.seats) s.name],
      'mode': room.mode.name,
      'category': room.categoryName,
      'answers': [
        for (final s in room.seats)
          [
            for (final a in room.answered[s.id] ?? const <AnsweredQuestion>[])
              a.toJson(),
          ],
      ],
      'scores': [
        for (final score in scores)
          {
            'points': score.points,
            'correct': score.correct,
            'wrong': score.wrong,
            'time': score.totalTimeMs,
          },
      ],
    });
  }

  void _broadcastLobby() {
    final room = _room;
    if (room == null) return;
    _broadcastAll(
      NetMessage(NetType.lobby, {
        'players': [
          for (final s in room.seats) {'id': s.id, 'name': s.name},
        ],
        'mode': room.mode.name,
      }),
    );
    _announcer?.update(_announcement());
  }

  /// What the network announcement says about the open room.
  String _announcement() {
    final room = _room;
    return Announcement.encode(
      name: room?.seats.isEmpty ?? true ? '' : room!.seats.first.name,
      mode: room?.mode.name ?? NetMode.duel.name,
      players: room?.seats.length ?? 1,
      maxPlayers: room?.mode.maxPlayers ?? NetMode.duel.maxPlayers,
    );
  }

  /// Combines the summaries of all players. Categories with the same key
  /// are merged; a question with a known fingerprint is taken only once.
  List<PoolCategory> _buildPool(_Room room) {
    final seen = <String>{};
    final names = <String, String>{};
    final icons = <String, String>{};
    final questions = <String, List<Question>>{};
    final order = <String>[];
    for (final seat in room.seats) {
      for (final cat in room.summaries[seat.id] ?? const []) {
        final name = _str(cat['name']);
        if (name.isEmpty) continue;
        final id = categoryKey(name);
        if (!names.containsKey(id)) {
          names[id] = name;
          icons[id] = _str(cat['icon']);
          questions[id] = [];
          order.add(id);
        }
        for (final raw in _mapList(cat['q'])) {
          final index = _int(raw['k']);
          final fingerprint = _str(raw['fp']);
          if (index == null || fingerprint.isEmpty) continue;
          if (!seen.add(fingerprint)) continue;
          final key = '${seat.id}|$index';
          questions[id]!.add(Question(id: key, text: '', answers: const ['']));
        }
      }
    }
    return [
      for (final id in order)
        PoolCategory(
          id: id,
          name: names[id]!,
          icon: icons[id]!,
          questions: questions[id]!,
        ),
    ];
  }

  // ----------------------------------------------------------- client side

  void _onServer(NetMessage m) {
    final d = m.data;
    switch (m.type) {
      case NetType.welcome:
        _selfId = _str(d['id']);
        if (_isHost) return;
        _token = _str(d['token']);
        _lostAt = null;
        state = state.copyWith(
          selfId: _selfId,
          mode: NetMode.parse(_str(d['mode'])),
          reconnecting: false,
        );
        _client?.send(NetMessage(NetType.sets, {'categories': _localSummary}));
      case NetType.synced:
        _flushOutbox();
      case NetType.loading:
        state = state.copyWith(phase: NetPhase.loading);
      case NetType.waitJoker:
        state = state.copyWith(phase: NetPhase.waitJoker);
      case NetType.waitResults:
        state = state.copyWith(phase: NetPhase.waitResults);
      case NetType.lobby:
        state = state.copyWith(
          phase: NetPhase.lobby,
          mode: NetMode.parse(_str(d['mode'])),
          players: [
            for (final p in _mapList(d['players']))
              NetPlayer(_str(p['id']), _str(p['name'])),
          ],
        );
      case NetType.need:
        _onNeed(d);
      case NetType.chooseCategory:
        state = state.copyWith(
          phase: NetPhase.chooseCategory,
          categoryOptions: [
            for (final c in _mapList(d['options']))
              NetCategoryOption(
                id: _str(c['id']),
                name: _str(c['name']),
                icon: _str(c['icon']),
                count: _int(c['count']) ?? 0,
              ),
          ],
        );
      case NetType.waitCategory:
        state = state.copyWith(
          phase: NetPhase.waitCategory,
          chooserName: _str(d['chooser']),
        );
      case NetType.round:
        state = state.copyWith(
          phase: NetPhase.joker,
          categoryName: _str(d['category']),
          targetName: _str(d['target']),
          jokerOptions: [
            for (final o in _mapList(d['options']))
              NetOption(key: _str(o['k']), text: _str(o['text'])),
          ],
        );
      case NetType.matchStart:
        state = state.copyWith(
          phase: NetPhase.playing,
          questionIndex: _int(d['qi']) ?? 0,
          questions: [
            for (final q in _mapList(d['questions']))
              NetQuestion(
                key: _str(q['k']),
                text: _str(q['text']),
                category: _str(q['category']),
                answers: _strList(q['answers']),
                joker: q['joker'] == true,
              ),
          ],
          answered: false,
          chosen: () => null,
          correctIndex: () => null,
        );
      case NetType.verdict:
        state = state.copyWith(
          answered: true,
          chosen: () => _int(d['chosen']),
          correctIndex: () => _int(d['correct']),
        );
      case NetType.progress:
        state = state.copyWith(
          progress: [for (final c in _intList(d['counts'])) c],
        );
      case NetType.result:
        _onResult(d);
      case NetType.error:
        state = state.copyWith(
          phase: NetPhase.aborted,
          error: _str(d['message']),
        );
    }
  }

  /// The connection to the host broke off. The app keeps trying for a while
  /// and takes the seat back with the secret token.
  void _onConnectionLost() {
    final phase = state.phase;
    if (phase == NetPhase.finished ||
        phase == NetPhase.aborted ||
        phase == NetPhase.idle) {
      return;
    }
    _client = null;
    _subscription?.cancel();
    _subscription = null;
    _lostAt ??= DateTime.now();
    state = state.copyWith(reconnecting: true);
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(milliseconds: 500), _reconnect);
  }

  Future<void> _reconnect() async {
    _reconnectTimer = null;
    if (!state.reconnecting || _isHost) return;
    final lostAt = _lostAt;
    if (lostAt == null ||
        DateTime.now().difference(lostAt) > lanReconnectGrace) {
      _closeNetwork();
      state = state.copyWith(
        phase: NetPhase.aborted,
        error: S.netErrorLost,
        reconnecting: false,
      );
      return;
    }
    final client = LanClient();
    try {
      await client.connect(
        _address,
        _port,
        timeout: const Duration(seconds: 4),
      );
    } on Object {
      _reconnectTimer = Timer(const Duration(seconds: 2), _reconnect);
      return;
    }
    if (!state.reconnecting) {
      unawaited(client.close());
      return;
    }
    _client = client;
    _subscription = client.events.listen(_onLanEvent);
    client.send(
      NetMessage(NetType.join, {
        'name': _name,
        if (_token.isNotEmpty) 'token': _token,
      }),
    );
  }

  /// Sends the answers that were given while the connection was down.
  void _flushOutbox() {
    final client = _client;
    if (client == null || _outbox.isEmpty) return;
    final queued = List<NetMessage>.of(_outbox);
    _outbox.clear();
    for (final message in queued) {
      if (!client.send(message)) {
        _outbox.add(message);
        return;
      }
    }
  }

  void _onNeed(Map<String, dynamic> d) {
    final out = <Map<String, dynamic>>[];
    for (final key in _strList(d['keys'])) {
      final index = int.tryParse(key.split('|').last);
      final question = index == null ? null : _localByIndex[index];
      if (question != null) out.add(question.copyWith(id: key).toJson());
    }
    _client?.send(NetMessage(NetType.supply, {'questions': out}));
  }

  void _onResult(Map<String, dynamic> d) {
    final rawAnswers = d['answers'];
    final answers = <List<AnsweredQuestion>>[
      if (rawAnswers is List)
        for (final list in rawAnswers)
          if (list is List)
            [
              for (final a in list)
                if (a is Map)
                  AnsweredQuestion.fromJson(Map<String, dynamic>.from(a)),
            ],
    ];
    final names = _strList(d['names']);
    final scores = [for (final list in answers) Scoring.score(list, _config)];
    final order = NetDraw.ranking(scores, [
      for (var i = 0; i < scores.length; i++) i,
    ]);
    final winner = scores.length == 2
        ? Scoring.winnerOf(scores)
        : _uniqueFirst(scores, order);
    state = state.copyWith(
      phase: NetPhase.finished,
      answers: answers,
      scores: scores,
      ranking: order,
      winner: () => winner,
      progress: const [],
    );
    _saveHistory(
      names: names,
      scores: scores,
      winner: winner,
      category: _str(d['category']),
      mode: NetMode.parse(_str(d['mode'])),
    );
  }

  int? _uniqueFirst(List<PlayerScore> scores, List<int> order) {
    if (order.length < 2) return order.isEmpty ? null : order.first;
    final a = scores[order[0]];
    final b = scores[order[1]];
    final differs = a.points != b.points || a.totalTimeMs != b.totalTimeMs;
    return differs ? order.first : null;
  }

  Future<void> _saveHistory({
    required List<String> names,
    required List<PlayerScore> scores,
    required int? winner,
    required String category,
    required NetMode mode,
  }) async {
    if (_saved || names.length != scores.length) return;
    _saved = true;
    final record = MatchRecord(
      id: newId(),
      playedAt: DateTime.now(),
      mode: mode == NetMode.duel ? MatchRecord.modeDuel : MatchRecord.modeParty,
      categoryName: category.isEmpty ? null : category,
      winnerName: winner == null ? null : names[winner],
      results: [
        for (var i = 0; i < names.length; i++)
          PlayerResult(
            name: names[i],
            correct: scores[i].correct,
            wrong: scores[i].wrong,
            points: scores[i].points,
            totalTimeMs: scores[i].totalTimeMs,
          ),
      ],
    );
    await ref.read(historyProvider.notifier).add(record);
  }

  Future<_LocalSets> _readLocalSets() async {
    final sets = await ref.read(setsProvider.future);
    final summary = <Map<String, dynamic>>[];
    final byIndex = <int, Question>{};
    var index = 0;
    for (final QuestionSet set in sets.where((s) => s.enabled)) {
      for (final category in set.categories) {
        final questions = <Map<String, dynamic>>[];
        for (final question in category.questions) {
          byIndex[index] = question;
          questions.add({'k': index, 'fp': question.fingerprint});
          index++;
        }
        summary.add({
          'name': category.name,
          'icon': category.icon,
          'q': questions,
        });
      }
    }
    return _LocalSets(summary, byIndex);
  }

  // ----------------------------------------------------------- parsing

  static String _ownerOf(String key) => key.substring(0, key.lastIndexOf('|'));

  static String _cleanName(String raw) {
    final trimmed = raw.trim();
    return trimmed.length > 20 ? trimmed.substring(0, 20) : trimmed;
  }

  static String _str(Object? value) => value is String ? value : '';

  static int? _int(Object? value) => value is num ? value.toInt() : null;

  static List<String> _strList(Object? value) => value is List
      ? [
          for (final v in value)
            if (v is String) v,
        ]
      : const [];

  static List<int> _intList(Object? value) => value is List
      ? [
          for (final v in value)
            if (v is num) v.toInt(),
        ]
      : const [];

  static List<Map<String, dynamic>> _mapList(
    Object? value, [
    Object? alternative,
  ]) {
    final source = value ?? alternative;
    if (source is! List) return const [];
    return [
      for (final item in source)
        if (item is Map) Map<String, dynamic>.from(item),
    ];
  }

  static List<Map<String, dynamic>> _summaryList(Object? value) {
    return [
      for (final cat in _mapList(value))
        {
          'name': _str(cat['name']),
          'icon': _str(cat['icon']),
          'q': [
            for (final q in _mapList(cat['q']))
              {'k': _int(q['k']), 'fp': _str(q['fp'])},
          ],
        },
    ];
  }
}
