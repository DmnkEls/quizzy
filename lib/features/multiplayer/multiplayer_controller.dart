import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/diagnostics/crash_log.dart';
import '../../core/strings.dart';
import '../../core/utils/id.dart';
import '../../core/utils/text_normalize.dart';
import '../../data/models/answered_question.dart';
import '../../data/models/match_record.dart';
import '../../data/models/question.dart';
import '../../data/models/question_set.dart';
import '../../data/providers.dart';
import '../../domain/match/estimate_judge.dart';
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

/// Rules of a networked match (plan section 10). `classic` is one round;
/// `tournament` plays [NetRule.tournamentRounds] rounds with a new category
/// each and a total ranking; `team` is a classic match between two teams,
/// each team on one device, with a longer time to talk it over.
enum NetRule {
  classic,
  tournament,
  team,
  blitz,
  survival,
  bet;

  static const int tournamentRounds = 3;

  /// Blitzrunde: one match clock for everyone; each player answers as many
  /// questions as fit into it. Tests shorten the clock.
  static Duration blitzDuration = const Duration(seconds: 60);

  /// Questions per player in the rules where a match is long (Blitzrunde,
  /// Survival): enough that nobody runs out.
  static const int longQuestions = 30;

  /// Seconds per question. Teams get twice the time to discuss.
  static const int teamTimeFactor = 2;

  String get label => switch (this) {
    classic => S.ruleClassic,
    tournament => S.ruleTournament,
    team => S.ruleTeam,
    blitz => S.modeBlitz,
    survival => S.modeSurvival,
    bet => S.ruleBet,
  };

  /// Players (seats) the rule needs, given the player count of the mode.
  int minSeats(NetMode mode) => switch (this) {
    team => 2,
    _ => mode.minPlayers,
  };

  int maxSeats(NetMode mode) => switch (this) {
    team => 2,
    _ => mode.maxPlayers,
  };

  /// Rounds per match.
  int get rounds => this == tournament ? tournamentRounds : 1;

  static NetRule parse(String? raw) => NetRule.values.firstWhere(
    (r) => r.name == raw,
    orElse: () => NetRule.classic,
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
  roundEnd,
  finished,
  aborted,
}

/// Total points of one seat after a tournament round.
class NetStanding {
  const NetStanding({required this.name, required this.points});

  final String name;
  final int points;
}

class NetPlayer {
  const NetPlayer(this.id, this.name);

  final String id;
  final String name;
}

/// A player whose connection has been down for longer than the grace time.
/// The host decides whether to wait or to go on without the player.
class NetOverdue {
  const NetOverdue({
    required this.id,
    required this.name,
    required this.canContinue,
  });

  final String id;
  final String name;

  /// Going on without the player is possible (enough players are left).
  final bool canContinue;
}

/// A match the host saved and can resume after a restart of the app.
class SavedMatchInfo {
  const SavedMatchInfo({
    required this.mode,
    required this.players,
    required this.savedAt,
  });

  final NetMode mode;
  final List<String> players;
  final DateTime savedAt;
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
    this.unit,
  });

  final String key;
  final String text;
  final String category;
  final List<String> answers;
  final bool joker;

  /// Unit of a Schätzfrage; `null` for a quiz question.
  final String? unit;

  bool get estimate => unit != null;
}

/// Outcome of a Schätzfrage once every player has answered it. Lists are in
/// seat order; [won] marks the closest guess.
class NetEstimateResult {
  const NetEstimateResult({
    required this.correct,
    required this.guesses,
    required this.won,
  });

  final double correct;
  final List<double?> guesses;
  final List<bool> won;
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
    this.rule = NetRule.classic,
    this.round = 1,
    this.rounds = 1,
    this.roundStandings = const [],
    this.limitSeconds = 20,
    this.guess,
    this.correctValue,
    this.estimateResult,
    this.players = const [],
    this.addresses = const [],
    this.port = lanDefaultPort,
    this.webUrl = '',
    this.reconnecting = false,
    this.overdue = const [],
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
  final NetRule rule;

  /// Current round (1-based) and the rounds of the match.
  final int round;
  final int rounds;

  /// Total points after the last round (tournament only).
  final List<NetStanding> roundStandings;

  /// Seconds per question for this match.
  final int limitSeconds;

  /// Schätzfrage: the own guess, the correct value and, once all players
  /// answered, the outcome of the current question.
  final double? guess;
  final double? correctValue;
  final NetEstimateResult? estimateResult;
  final List<NetPlayer> players;

  /// Addresses at which other devices can reach the host.
  final List<String> addresses;
  final int port;

  /// Address of the browser player page (for the QR code), empty if the web
  /// server could not start.
  final String webUrl;

  /// The connection to the host is down and the app is trying to reconnect.
  final bool reconnecting;

  /// Host only: players the match is waiting for, after the grace time.
  final List<NetOverdue> overdue;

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
    NetRule? rule,
    int? round,
    int? rounds,
    List<NetStanding>? roundStandings,
    int? limitSeconds,
    double? Function()? guess,
    double? Function()? correctValue,
    NetEstimateResult? Function()? estimateResult,
    List<NetPlayer>? players,
    List<String>? addresses,
    int? port,
    String? webUrl,
    bool? reconnecting,
    List<NetOverdue>? overdue,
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
    rule: rule ?? this.rule,
    round: round ?? this.round,
    rounds: rounds ?? this.rounds,
    roundStandings: roundStandings ?? this.roundStandings,
    limitSeconds: limitSeconds ?? this.limitSeconds,
    guess: guess == null ? this.guess : guess(),
    correctValue: correctValue == null ? this.correctValue : correctValue(),
    estimateResult: estimateResult == null
        ? this.estimateResult
        : estimateResult(),
    players: players ?? this.players,
    addresses: addresses ?? this.addresses,
    port: port ?? this.port,
    webUrl: webUrl ?? this.webUrl,
    reconnecting: reconnecting ?? this.reconnecting,
    overdue: overdue ?? this.overdue,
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
enum _RoomPhase { lobby, choosing, drawing, joker, playing, between, finished }

/// Everything only the host knows about the room.
class _Room {
  _Room({
    required this.mode,
    required this.hostId,
    this.rule = NetRule.classic,
  });

  final NetMode mode;
  final NetRule rule;
  final String hostId;
  final List<NetPlayer> seats = [];

  /// Blitzrunde: when the match clock runs out, and the timer that ends it.
  DateTime? blitzEnd;
  Timer? blitzTimer;

  /// Current round, counted from 0, and the number of the match in this room
  /// (each Revanche counts up).
  int round = 0;
  int matchNo = 0;

  /// Category options of every round, and the answers of finished rounds.
  List<List<PoolCategory>> roundOptions = const [];
  final Map<String, List<AnsweredQuestion>> totals = {};

  /// The seat that chooses the category of the current round. The choice
  /// alternates between the players, also from match to match.
  int get chooser => seats.isEmpty ? 0 : (round + matchNo) % seats.length;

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

  /// Offline players the host has been asked about.
  final Set<String> overdue = {};

  /// The port the room was opened on, kept for a restart.
  int port = lanDefaultPort;

  Map<String, dynamic> toJson() => {
    'v': 1,
    'mode': mode.name,
    'rule': rule.name,
    'round': round,
    'matchNo': matchNo,
    'roundOptions': [
      for (final r in roundOptions) [for (final c in r) _categoryToJson(c)],
    ],
    'totals': {
      for (final e in totals.entries)
        e.key: [for (final a in e.value) a.toJson()],
    },
    'hostId': hostId,
    'port': port,
    'seats': [
      for (final s in seats) {'id': s.id, 'name': s.name},
    ],
    'summaries': summaries,
    'texts': {for (final e in texts.entries) e.key: e.value.toJson()},
    'missing': missing.toList(),
    'options': [for (final c in options) _categoryToJson(c)],
    if (draft != null)
      'draft': {
        'category': _categoryToJson(draft!.category),
        'shared': [for (final q in draft!.shared) q.toJson()],
        'options': {
          for (final e in draft!.options.entries)
            e.key: [for (final q in e.value) q.toJson()],
        },
      },
    'categoryName': categoryName,
    'picks': {for (final e in picks.entries) e.key: e.value.toJson()},
    'questions': {
      for (final e in questions.entries)
        e.key: [
          for (final pq in e.value)
            {
              'q': pq.question.toJson(),
              'category': pq.categoryName,
              'answers': pq.shownAnswers,
              'correct': pq.correctIndex,
              'joker': pq.isJoker,
            },
        ],
    },
    'answered': {
      for (final e in answered.entries)
        e.key: [for (final a in e.value) a.toJson()],
    },
    'phase': phase.name,
    'tokens': seatToToken,
  };

  /// Restores a saved room. Throws on broken data.
  static _Room fromJson(Map<String, dynamic> json) {
    Question question(Object? raw) =>
        Question.fromJson(Map<String, dynamic>.from(raw! as Map));
    List<Question> questionList(Object? raw) => [
      for (final q in raw! as List) question(q),
    ];
    Map<String, dynamic> map(Object? raw) =>
        Map<String, dynamic>.from(raw! as Map);
    final room = _Room(
      mode: NetMode.parse(json['mode'] as String?),
      rule: NetRule.parse(json['rule'] as String?),
      hostId: json['hostId'] as String,
    )..port = (json['port'] as num?)?.toInt() ?? lanDefaultPort;
    room.round = (json['round'] as num?)?.toInt() ?? 0;
    room.matchNo = (json['matchNo'] as num?)?.toInt() ?? 0;
    room.roundOptions = [
      for (final r in (json['roundOptions'] as List?) ?? const [])
        [for (final c in r as List) _categoryFromJson(map(c))],
    ];
    for (final e in map(json['totals'] ?? const {}).entries) {
      room.totals[e.key] = [
        for (final a in e.value as List) AnsweredQuestion.fromJson(map(a)),
      ];
    }
    for (final s in json['seats'] as List) {
      final seat = map(s);
      room.seats.add(NetPlayer(seat['id'] as String, seat['name'] as String));
    }
    for (final e in map(json['summaries']).entries) {
      room.summaries[e.key] = [
        for (final c in e.value as List) Map<String, dynamic>.from(c as Map),
      ];
    }
    for (final e in map(json['texts']).entries) {
      room.texts[e.key] = question(e.value);
    }
    room.missing.addAll([for (final k in json['missing'] as List) '$k']);
    room.options = [
      for (final c in json['options'] as List) _categoryFromJson(map(c)),
    ];
    final draft = json['draft'];
    if (draft is Map) {
      final d = Map<String, dynamic>.from(draft);
      room.draft = NetDraft(
        category: _categoryFromJson(map(d['category'])),
        shared: questionList(d['shared']),
        options: {
          for (final e in map(d['options']).entries)
            e.key: questionList(e.value),
        },
      );
    }
    room.categoryName = json['categoryName'] as String? ?? '';
    for (final e in map(json['picks']).entries) {
      room.picks[e.key] = question(e.value);
    }
    for (final e in map(json['questions']).entries) {
      room.questions[e.key] = [
        for (final raw in e.value as List)
          () {
            final pq = map(raw);
            return PlayerQuestion(
              question: question(pq['q']),
              categoryName: pq['category'] as String,
              shownAnswers: List<String>.from(pq['answers'] as List),
              correctIndex: (pq['correct'] as num).toInt(),
              isJoker: pq['joker'] == true,
            );
          }(),
      ];
    }
    for (final e in map(json['answered']).entries) {
      room.answered[e.key] = [
        for (final a in e.value as List) AnsweredQuestion.fromJson(map(a)),
      ];
    }
    room.phase = _RoomPhase.values.byName(json['phase'] as String);
    for (final e in map(json['tokens']).entries) {
      final token = '${e.value}';
      room.seatToToken[e.key] = token;
      room.tokenToSeat[token] = e.key;
    }
    return room;
  }

  static Map<String, dynamic> _categoryToJson(PoolCategory c) => {
    'id': c.id,
    'name': c.name,
    'icon': c.icon,
    'questions': [for (final q in c.questions) q.toJson()],
  };

  static PoolCategory _categoryFromJson(Map<String, dynamic> json) =>
      PoolCategory(
        id: json['id'] as String,
        name: json['name'] as String,
        icon: json['icon'] as String? ?? '',
        questions: [
          for (final q in json['questions'] as List)
            Question.fromJson(Map<String, dynamic>.from(q as Map)),
        ],
      );
}

/// Questions of the local sets, indexed the way they are sent to the host.
class _LocalSets {
  const _LocalSets(this.summary, this.byIndex);

  final List<Map<String, dynamic>> summary;
  final Map<int, Question> byIndex;
}

/// How long a client keeps trying to reach the host before it asks the
/// player. The host decides about waiting (see [NetController.reconnectGrace]).
const Duration lanClientRetryWindow = Duration(minutes: 10);

/// A saved match older than this is not offered for resuming.
const Duration savedMatchMaxAge = Duration(minutes: 30);

/// Where the host keeps the running match, so it survives a restart.
const String savedMatchFile = 'net/running_match.json';

/// Runs a networked Duell or Party match. The host decides everything (draw,
/// Gegnerfragen, scoring); clients send only their picks and answers.
///
/// The host also takes part as a player: its own messages are handled
/// directly, without the socket.
class NetController extends Notifier<NetState> {
  static const MatchConfig _config = MatchConfig();

  /// The match config of a rule: the Blitzrunde plays more shared questions.
  static MatchConfig _configFor(NetRule rule) => switch (rule) {
    NetRule.blitz || NetRule.survival => _config.copyWith(
      randomQuestions: NetRule.longQuestions,
    ),
    NetRule.bet => _config.copyWith(betting: true),
    _ => _config,
  };

  /// Survival: a player is out after the first wrong answer (a timeout
  /// counts as wrong). An out player waits for the others.
  static bool _isOut(_Room room, String id) =>
      room.rule == NetRule.survival &&
      (room.answered[id] ?? const <AnsweredQuestion>[]).any(
        (a) => !a.isCorrect && !a.isEstimate,
      );

  /// Whether a seat has nothing left to play in this match.
  bool _isDone(_Room room, String id, int total) =>
      (room.answered[id]?.length ?? 0) >= total || _isOut(room, id);

  /// How long the host waits for a player whose connection is down before it
  /// asks "Warten" or „Ohne Name weiterspielen“ (plan 4.7: two minutes).
  /// Tests shorten it.
  static Duration reconnectGrace = const Duration(minutes: 2);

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

  /// Client only: the room id from the welcome, used to find the host again
  /// at a new address after a restart or a network change.
  String _roomId = '';
  HostScanner? _scanner;
  StreamSubscription<List<DiscoveredHost>>? _scanSubscription;
  bool _connecting = false;

  /// Host only: saving runs one write at a time.
  Future<void> _saving = Future<void>.value();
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
    NetRule rule = NetRule.classic,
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
    _room = _Room(mode: mode, hostId: hostId, rule: rule)
      ..port = port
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
      rule: rule,
      addresses: addresses,
      port: port,
      webUrl: webUrl,
    );
    _announcer = HostAnnouncer();
    unawaited(_startAnnouncer());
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
    if (count < room.rule.minSeats(room.mode) ||
        count > room.rule.maxSeats(room.mode)) {
      state = state.copyWith(error: _needMessage(room));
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
        // Quiz questions decide: the Gegnerfrage needs one of them left after
        // the shared questions, Schätzfragen do not replace it.
        .where(
          (c) =>
              c.questions.where((q) => !q.isEstimate).length >=
              _configFor(room.rule).minQuestionsPerCategory,
        )
        .toList();
    if (playable.isEmpty) {
      _abortRoom(S.netErrorNoCategory);
      return;
    }
    _saved = false;
    room
      ..round = 0
      ..roundOptions = NetDraw.roundOptions(
        playable: playable,
        rounds: room.rule.rounds,
        count: _config.categoryOptions,
        random: _random,
      )
      ..options = room.roundOptions.first
      ..phase = _RoomPhase.choosing;
    for (final seat in room.seats) {
      _sendChoice(room, seat);
    }
    _persist();
  }

  /// What a player sees while the category is chosen.
  void _sendChoice(_Room room, NetPlayer seat) {
    final chooser = room.seats[room.chooser];
    final round = {'round': room.round + 1, 'rounds': room.rule.rounds};
    if (seat.id == chooser.id) {
      _sendTo(
        seat.id,
        NetMessage(NetType.chooseCategory, {
          ...round,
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
        NetMessage(NetType.waitCategory, {'chooser': chooser.name, ...round}),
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

  void answer({
    required int? chosen,
    required int timeMs,
    double? value,
    int? bet,
  }) {
    final s = state;
    if (s.phase != NetPhase.playing || s.answered) return;
    // Set first: the host answers synchronously and sends the verdict.
    state = s.copyWith(answered: true, chosen: () => chosen);
    _toHost(
      NetMessage(NetType.answer, {
        'qi': s.questionIndex,
        'chosen': chosen,
        't': timeMs,
        'value': ?value,
        'bet': ?bet,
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
        guess: () => null,
        correctValue: () => null,
        estimateResult: () => null,
      );
    } else {
      state = s.copyWith(phase: NetPhase.waitResults);
    }
  }

  /// Leaves the room and closes all connections.
  void leave() {
    final room = _room;
    if (_isHost) {
      unawaited(_clearSaved());
      if (room != null && room.phase != _RoomPhase.finished) {
        // Tell everyone, so their apps stop trying to reconnect.
        _abortRoom(S.netErrorHostLeft);
        state = const NetState();
        return;
      }
    } else {
      _client?.send(const NetMessage(NetType.bye));
    }
    _closeNetwork(graceful: true);
    state = const NetState();
  }

  /// Host only: keep waiting for an offline player for another grace time.
  void waitLonger(String id) {
    final room = _room;
    if (room == null || !room.overdue.remove(id)) return;
    if (room.offline.contains(id)) _startGrace(room, id);
    _publishOverdue(room);
  }

  /// Host only: the match goes on without an offline player. During the
  /// questions their open questions count as not answered; before that the
  /// player leaves the match and the round is set up again.
  Future<void> continueWithout(String id) async {
    final room = _room;
    if (room == null || !_canContinueWithout(room, id)) return;
    room.overdue.remove(id);
    room.offline.remove(id);
    room.graceTimers.remove(id)?.cancel();
    if (room.phase == _RoomPhase.playing) {
      final questions = room.questions[id] ?? const <PlayerQuestion>[];
      final list = room.answered[id] ??= [];
      for (var qi = list.length; qi < questions.length; qi++) {
        final pq = questions[qi];
        list.add(
          AnsweredQuestion(
            questionId: pq.question.id,
            categoryName: pq.categoryName,
            questionText: pq.question.text,
            shownAnswers: pq.shownAnswers,
            correctIndex: pq.correctIndex,
            chosenIndex: null,
            isJoker: pq.isJoker,
            timeMs: 0,
          ),
        );
      }
      _publishOverdue(room);
      _broadcastProgress();
      final everyoneDone = room.seats.every(
        (s) => _isDone(room, s.id, room.questions[s.id]?.length ?? 0),
      );
      if (everyoneDone) {
        _finish();
      } else {
        _persist();
      }
      return;
    }
    // Before the questions: remove the seat and set the round up again.
    room.seats.removeWhere((s) => s.id == id);
    room.summaries.remove(id);
    final token = room.seatToToken.remove(id);
    if (token != null) room.tokenToSeat.remove(token);
    _host?.disconnect(id);
    room
      ..draft = null
      ..picks.clear()
      ..missing.clear()
      ..phase = _RoomPhase.lobby;
    _publishOverdue(room);
    state = state.copyWith(players: [for (final s in room.seats) s]);
    await startMatch();
  }

  bool _canContinueWithout(_Room room, String id) {
    if (!room.seats.any((s) => s.id == id) || id == room.hostId) return false;
    return switch (room.phase) {
      _RoomPhase.playing => true,
      _RoomPhase.choosing || _RoomPhase.drawing || _RoomPhase.joker =>
        room.seats.length - 1 >= room.rule.minSeats(room.mode),
      _ => false,
    };
  }

  void _publishOverdue(_Room room) {
    if (!identical(_room, room)) return;
    state = state.copyWith(
      overdue: [
        for (final s in room.seats)
          if (room.overdue.contains(s.id))
            NetOverdue(
              id: s.id,
              name: s.name,
              canContinue: _canContinueWithout(room, s.id),
            ),
      ],
    );
  }

  void _startGrace(_Room room, String id) {
    room.graceTimers[id]?.cancel();
    room.graceTimers[id] = Timer(reconnectGrace, () {
      room.graceTimers.remove(id);
      if (identical(_room, room) && room.offline.contains(id)) {
        room.overdue.add(id);
        _publishOverdue(room);
      }
    });
  }

  /// Called when the app comes back to the foreground: a client checks its
  /// connection at once and reconnects without waiting for the timer.
  void onAppResumed() {
    if (_isHost) return;
    if (state.reconnecting) {
      _reconnectTimer?.cancel();
      _reconnectTimer = null;
      unawaited(_reconnect());
    } else {
      _client?.checkNow();
    }
  }

  // ------------------------------------------------------------- restart

  /// Host only: the match saved before the app was closed, if any.
  Future<SavedMatchInfo?> savedMatch() async {
    // Let pending writes and deletes finish first.
    await _saving;
    try {
      final store = await ref.read(jsonFileStoreProvider.future);
      final raw = await store.read(savedMatchFile);
      if (raw is! Map) return null;
      final savedAt = DateTime.tryParse('${raw['savedAt']}');
      if (savedAt == null ||
          DateTime.now().difference(savedAt) > savedMatchMaxAge) {
        return null;
      }
      final room = _Room.fromJson(
        Map<String, dynamic>.from(raw['room'] as Map),
      );
      return SavedMatchInfo(
        mode: room.mode,
        players: [for (final s in room.seats) s.name],
        savedAt: savedAt,
      );
    } on Object {
      return null;
    }
  }

  /// Host only: drops the saved match.
  Future<void> discardSavedMatch() => _clearSaved();

  /// Host only: opens the saved match again. The other players come back
  /// with their seat tokens; the app shows the step where the match stopped.
  Future<bool> resumeSavedMatch() async {
    _Room room;
    try {
      final store = await ref.read(jsonFileStoreProvider.future);
      final raw = await store.read(savedMatchFile);
      if (raw is! Map) return false;
      room = _Room.fromJson(Map<String, dynamic>.from(raw['room'] as Map));
    } on Object {
      state = const NetState(phase: NetPhase.aborted, error: S.netErrorResume);
      return false;
    }
    _closeNetwork();
    final host = LanHost(port: room.port);
    try {
      await host.start();
    } on Object {
      state = const NetState(phase: NetPhase.aborted, error: S.netErrorStart);
      return false;
    }
    final addresses = await LanHost.localAddresses();
    _host = host;
    _selfId = room.hostId;
    _saved = false;
    _room = room;
    _subscription = host.events.listen(_onLanEvent);
    final web = WebHost(host: host);
    try {
      await web.start();
      _web = web;
    } on Object {
      _web = null;
    }
    state = NetState(
      phase: NetPhase.loading,
      isHost: true,
      selfId: room.hostId,
      mode: room.mode,
      players: [for (final s in room.seats) s],
      addresses: addresses,
      port: room.port,
      webUrl: _web != null && addresses.isNotEmpty
          ? 'http://${addresses.first}:$lanWebPort/'
          : '',
    );
    _announcer = HostAnnouncer();
    unawaited(_startAnnouncer());
    // Everyone else is offline until they reconnect.
    for (final seat in room.seats) {
      if (seat.id == room.hostId) continue;
      room.offline.add(seat.id);
      _startGrace(room, seat.id);
    }
    for (final seat in room.seats) {
      if (seat.id == room.hostId) _resume(room, seat);
    }
    return true;
  }

  /// Saves the running match (host only, best effort).
  void _persist() {
    final room = _room;
    if (!_isHost || room == null || room.phase == _RoomPhase.lobby) return;
    if (room.phase == _RoomPhase.finished) {
      unawaited(_clearSaved());
      return;
    }
    final data = {
      'savedAt': DateTime.now().toIso8601String(),
      'room': room.toJson(),
    };
    _saving = _saving.then((_) async {
      try {
        final store = await ref.read(jsonFileStoreProvider.future);
        await store.write(savedMatchFile, data);
      } on Object {
        // No storage (e.g. in tests): the match just cannot be resumed.
      }
    });
  }

  Future<void> _clearSaved() {
    _saving = _saving.then((_) async {
      try {
        final store = await ref.read(jsonFileStoreProvider.future);
        await store.delete(savedMatchFile);
      } on Object {
        // Nothing saved.
      }
    });
    return _saving;
  }

  // ------------------------------------------------------------ transport

  void _onLanEvent(LanEvent event) {
    // One malformed or unexpected message must not break the whole match.
    try {
      _handleLanEvent(event);
    } on Object catch (error, stack) {
      unawaited(CrashLog.record(error, stack));
    }
  }

  void _handleLanEvent(LanEvent event) {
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

  /// Closes all connections. [graceful] gives the last messages (e.g. the
  /// end of the match) a moment to leave the device first.
  void _closeNetwork({bool graceful = false}) {
    _stopScanner();
    _connecting = false;
    _roomId = '';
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
    final delay = graceful ? const Duration(milliseconds: 400) : Duration.zero;
    unawaited(
      Future<void>.delayed(delay, () async {
        await web?.close();
        await host?.close();
        await client?.close();
      }),
    );
  }

  /// Ends the match for everyone with a message.
  void _abortRoom(String message) {
    _broadcastAll(NetMessage(NetType.error, {'message': message}));
    if (_isHost) unawaited(_clearSaved());
    _closeNetwork(graceful: true);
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
      case NetType.bye:
        _onPeerLeft(id, left: true);
        _host?.disconnect(id);
    }
    _persist();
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
    if (room.seats.length >= room.rule.maxSeats(room.mode)) {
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
    'rule': room.rule.name,
    'token': room.seatToToken[id] ?? '',
    'room': room.hostId,
  });

  /// A player comes back on a new connection: it takes its seat again and
  /// receives the state of the current step.
  void _reattach(_Room room, LanHost host, String connection, String seatId) {
    host.adopt(connection, seatId);
    room.offline.remove(seatId);
    room.graceTimers.remove(seatId)?.cancel();
    if (room.overdue.remove(seatId)) _publishOverdue(room);
    NetPlayer? seat;
    for (final s in room.seats) {
      if (s.id == seatId) seat = s;
    }
    if (seat == null) return;
    _sendTo(seatId, _welcome(room, seatId));
    _resume(room, seat);
    _sendTo(seatId, const NetMessage(NetType.synced));
  }

  /// [left] means the player closed the match on purpose: the host is asked
  /// at once instead of after the grace time.
  void _onPeerLeft(String id, {bool left = false}) {
    final room = _room;
    if (room == null) return;
    final index = room.seats.indexWhere((s) => s.id == id);
    if (index < 0) return;
    if (room.phase == _RoomPhase.lobby) {
      room.seats.removeAt(index);
      room.summaries.remove(id);
      final token = room.seatToToken.remove(id);
      if (token != null) room.tokenToSeat.remove(token);
      _broadcastLobby();
    } else if (room.phase != _RoomPhase.finished) {
      // The player may come back: the match waits for it, and after the
      // grace time the host decides.
      room.offline.add(id);
      if (left) {
        room.graceTimers.remove(id)?.cancel();
        room.overdue.add(id);
        _publishOverdue(room);
      } else {
        _startGrace(room, id);
      }
    }
  }

  void _onPickCategory(String id, String categoryId) {
    final room = _room;
    if (room == null || room.phase != _RoomPhase.choosing) return;
    if (id != room.seats[room.chooser].id) return;
    PoolCategory? category;
    for (final c in room.options) {
      if (c.id == categoryId) category = c;
    }
    if (category == null) return;
    final draft = NetDraw.draw(
      category: category,
      playerIds: [for (final s in room.seats) s.id],
      config: _configFor(room.rule),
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
        // Requests for question texts may have been lost with the connection.
        final keys = [
          for (final key in room.missing)
            if (_ownerOf(key) == seat.id) key,
        ];
        if (keys.isNotEmpty) {
          _sendTo(seat.id, NetMessage(NetType.need, {'keys': keys}));
        }
      case _RoomPhase.joker:
        if (room.picks.containsKey(seat.id)) {
          _sendTo(seat.id, const NetMessage(NetType.waitJoker));
        } else {
          _sendRound(room, seat);
        }
      case _RoomPhase.playing:
        _ensureBlitzClock(room);
        _sendMatch(room, seat);
      case _RoomPhase.between:
        _sendTo(seat.id, _roundEndMessage(room));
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
    _ensureBlitzClock(room);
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
    if (answered >= questions.length || _isOut(room, seat.id)) {
      _sendTo(seat.id, const NetMessage(NetType.waitResults));
      return;
    }
    _sendTo(
      seat.id,
      NetMessage(NetType.matchStart, {
        'qi': answered,
        'round': room.round + 1,
        'rounds': room.rule.rounds,
        'seconds': _limitFor(room),
        'questions': [
          for (final pq in questions)
            {
              'k': pq.question.id,
              'text': pq.question.text,
              'category': pq.categoryName,
              'answers': pq.shownAnswers,
              'joker': pq.isJoker,
              if (pq.question.isEstimate) ...{
                'estimate': true,
                'unit': pq.question.unit,
              },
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
    final rawTime = _int(d['t']) ?? 0;
    final timeMs = rawTime < 0 ? 0 : (rawTime > 600000 ? 600000 : rawTime);
    final estimate = question.question.isEstimate;
    final raw = _int(d['chosen']);
    final chosen =
        !estimate &&
            raw != null &&
            raw >= 0 &&
            raw < question.shownAnswers.length
        ? raw
        : null;
    final guess = estimate ? _estimateGuess(d['value']) : null;
    // Wetteinsatz: the bet the player set before the question (1 to 3).
    final bet = room.rule == NetRule.bet
        ? (_int(d['bet']) ?? 1).clamp(1, MatchConfig.maxBet)
        : 0;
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
        unit: question.question.unit,
        guess: guess,
        bet: bet,
      ),
    );
    _sendTo(
      id,
      NetMessage(NetType.verdict, {
        'qi': qi,
        'correct': question.correctIndex,
        'chosen': chosen,
        if (estimate) ...{
          'estimate': true,
          'value': guess,
          'correctValue': question.question.estimateValue,
        },
      }),
    );
    if (estimate) _resolveEstimate(room, qi);
    _broadcastProgress();
    final everyoneDone = room.seats.every(
      (s) => _isDone(room, s.id, room.questions[s.id]?.length ?? 0),
    );
    if (everyoneDone) _finish();
  }

  /// A typed Schätzung: a finite number, comma or dot as decimal mark.
  static double? _estimateGuess(Object? raw) {
    final value = switch (raw) {
      num() => raw.toDouble(),
      String() => double.tryParse(raw.trim().replaceAll(',', '.')),
      _ => null,
    };
    if (value == null || !value.isFinite || value.abs() > 1e12) return null;
    return value;
  }

  /// Once every player has answered a Schätzfrage, the closest guess wins
  /// the point. Equal distance: the faster player wins. The result goes to
  /// everyone.
  void _resolveEstimate(_Room room, int qi) {
    final seats = room.seats;
    for (final seat in seats) {
      if ((room.answered[seat.id]?.length ?? 0) <= qi) return;
    }
    final pq = room.questions[seats.first.id]?[qi];
    final correct = pq?.question.estimateValue;
    if (pq == null || correct == null || !pq.question.isEstimate) return;
    final guesses = [
      for (final seat in seats) room.answered[seat.id]![qi].guess,
    ];
    final won = EstimateJudge.winners(
      correct: correct,
      guesses: guesses,
      timesMs: [for (final seat in seats) room.answered[seat.id]![qi].timeMs],
    );
    for (var i = 0; i < seats.length; i++) {
      final list = room.answered[seats[i].id]!;
      list[qi] = list[qi].copyWith(estimateWon: won[i]);
    }
    _broadcastAll(
      NetMessage(NetType.estimateResult, {
        'qi': qi,
        'correct': correct,
        'guesses': guesses,
        'won': won,
      }),
    );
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
    room.blitzTimer?.cancel();
    room.blitzTimer = null;
    if (room.rule == NetRule.tournament && room.round + 1 < room.rule.rounds) {
      _endRound(room);
      return;
    }
    if (room.rule == NetRule.tournament) _accumulate(room);
    room.phase = _RoomPhase.finished;
    room.overdue.clear();
    _publishOverdue(room);
    _broadcastAll(_resultMessage(room));
    unawaited(_clearSaved());
  }

  /// Every answer of a seat in the match: finished rounds first.
  List<AnsweredQuestion> _allAnswers(_Room room, String id) => [
    ...room.totals[id] ?? const <AnsweredQuestion>[],
    ...room.answered[id] ?? const <AnsweredQuestion>[],
  ];

  /// Time per question: teams talk it over and get twice as long.
  int _limitFor(_Room room) {
    if (room.rule == NetRule.blitz) {
      final end = room.blitzEnd;
      if (end == null) return NetRule.blitzDuration.inSeconds;
      final left = end.difference(DateTime.now()).inMilliseconds;
      return max(1, (left / 1000).ceil());
    }
    final base = _config.timeLimitSeconds ?? 20;
    return room.rule == NetRule.team ? base * NetRule.teamTimeFactor : base;
  }

  /// The Blitzrunde ends when its clock runs out, whatever the players have
  /// answered. Started once per match; a resumed match keeps its end time.
  void _ensureBlitzClock(_Room room) {
    if (room.rule != NetRule.blitz || room.blitzTimer != null) return;
    room.blitzEnd ??= DateTime.now().add(NetRule.blitzDuration);
    final left = room.blitzEnd!.difference(DateTime.now());
    room.blitzTimer = Timer(left.isNegative ? Duration.zero : left, () {
      room.blitzTimer = null;
      if (identical(_room, room) && room.phase == _RoomPhase.playing) {
        _finish();
      }
    });
  }

  String _needMessage(_Room room) => switch (room.rule) {
    NetRule.team => S.netNeedTeam,
    _ => room.mode == NetMode.duel ? S.netNeedDuel : S.netNeedParty,
  };

  /// Moves the answers of the current round into the totals.
  void _accumulate(_Room room) {
    for (final seat in room.seats) {
      room.totals[seat.id] = _allAnswers(room, seat.id);
      room.answered[seat.id] = [];
    }
  }

  /// Ends a tournament round with the standings. The host starts the next
  /// one with [continueTournament].
  void _endRound(_Room room) {
    _accumulate(room);
    room
      ..draft = null
      ..picks.clear()
      ..missing.clear()
      ..overdue.clear()
      ..phase = _RoomPhase.between;
    _publishOverdue(room);
    _broadcastAll(_roundEndMessage(room));
    _persist();
  }

  NetMessage _roundEndMessage(_Room room) {
    final scores = [
      for (final s in room.seats)
        Scoring.score(_allAnswers(room, s.id), _configFor(room.rule)),
    ];
    return NetMessage(NetType.roundEnd, {
      'round': room.round + 1,
      'rounds': room.rule.rounds,
      'names': [for (final s in room.seats) s.name],
      'points': [for (final score in scores) score.points],
    });
  }

  /// Host only: Revanche. The room goes back to the lobby with the same
  /// players and their sets; the host starts the next match there.
  void rematch() {
    final room = _room;
    if (!_isHost || room == null || room.phase != _RoomPhase.finished) return;
    room
      ..phase = _RoomPhase.lobby
      ..matchNo += 1
      ..round = 0
      ..roundOptions = []
      ..options = []
      ..draft = null
      ..categoryName = ''
      ..picks.clear()
      ..missing.clear()
      ..questions.clear()
      ..answered.clear()
      ..totals.clear()
      ..overdue.clear();
    state = state.copyWith(
      phase: NetPhase.lobby,
      answers: const [],
      scores: const [],
      ranking: const [],
      winner: () => null,
      progress: const [],
      roundStandings: const [],
    );
    _broadcastLobby();
    _persist();
  }

  /// Host only: starts the next tournament round after the standings.
  void continueTournament() {
    final room = _room;
    if (!_isHost || room == null || room.phase != _RoomPhase.between) return;
    room
      ..round += 1
      ..options = room.roundOptions[room.round]
      ..phase = _RoomPhase.choosing;
    state = state.copyWith(roundStandings: const []);
    for (final seat in room.seats) {
      _sendChoice(room, seat);
    }
    _persist();
  }

  NetMessage _resultMessage(_Room room) {
    final scores = [
      for (final s in room.seats)
        Scoring.score(_allAnswers(room, s.id), _configFor(room.rule)),
    ];
    return NetMessage(NetType.result, {
      'names': [for (final s in room.seats) s.name],
      'mode': room.mode.name,
      'category': room.rule == NetRule.tournament
          ? S.netTournamentLabel
          : room.rule == NetRule.team
          ? S.netTeamLabel
          : room.categoryName,
      'answers': [
        for (final s in room.seats)
          [for (final a in _allAnswers(room, s.id)) a.toJson()],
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
        'rule': room.rule.name,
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
      maxPlayers: room == null
          ? NetMode.duel.maxPlayers
          : room.rule.maxSeats(room.mode),
      port: room?.port ?? lanDefaultPort,
      room: room?.hostId ?? '',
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
          questions[id]!.add(
            Question(
              id: key,
              text: '',
              answers: const [''],
              // Only the flag: the real unit comes with the question text.
              unit: raw['e'] == true ? '' : null,
            ),
          );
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
        _roomId = _str(d['room']);
        _lostAt = null;
        _stopScanner();
        state = state.copyWith(
          selfId: _selfId,
          mode: NetMode.parse(_str(d['mode'])),
          rule: NetRule.parse(_str(d['rule'])),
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
          rule: NetRule.parse(_str(d['rule'])),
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
          round: _int(d['round']) ?? 1,
          rounds: _int(d['rounds']) ?? 1,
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
          round: _int(d['round']) ?? 1,
          rounds: _int(d['rounds']) ?? 1,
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
          round: _int(d['round']) ?? state.round,
          rounds: _int(d['rounds']) ?? state.rounds,
          limitSeconds: _int(d['seconds']) ?? state.limitSeconds,
          questionIndex: _int(d['qi']) ?? 0,
          questions: [
            for (final q in _mapList(d['questions']))
              NetQuestion(
                key: _str(q['k']),
                text: _str(q['text']),
                category: _str(q['category']),
                answers: _strList(q['answers']),
                joker: q['joker'] == true,
                unit: q['estimate'] == true ? _str(q['unit']) : null,
              ),
          ],
          answered: false,
          chosen: () => null,
          correctIndex: () => null,
          guess: () => null,
          correctValue: () => null,
          estimateResult: () => null,
        );
      case NetType.verdict:
        state = state.copyWith(
          answered: true,
          chosen: () => _int(d['chosen']),
          correctIndex: () => _int(d['correct']),
          guess: () => _double(d['value']),
          correctValue: () => _double(d['correctValue']),
        );
      case NetType.estimateResult:
        if (_int(d['qi']) != state.questionIndex) return;
        final correct = _double(d['correct']);
        if (correct == null) return;
        state = state.copyWith(
          estimateResult: () => NetEstimateResult(
            correct: correct,
            guesses: [
              for (final g in d['guesses'] as List? ?? const []) _double(g),
            ],
            won: [for (final w in d['won'] as List? ?? const []) w == true],
          ),
        );
      case NetType.progress:
        state = state.copyWith(
          progress: [for (final c in _intList(d['counts'])) c],
        );
      case NetType.roundEnd:
        final names = _strList(d['names']);
        final points = _intList(d['points']);
        state = state.copyWith(
          phase: NetPhase.roundEnd,
          round: _int(d['round']) ?? state.round,
          rounds: _int(d['rounds']) ?? state.rounds,
          roundStandings: [
            for (var i = 0; i < names.length; i++)
              NetStanding(
                name: names[i],
                points: i < points.length ? points[i] : 0,
              ),
          ],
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
    _startScanner();
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(const Duration(milliseconds: 500), _reconnect);
  }

  /// While reconnecting, the client listens for the host's announcement: if
  /// the host comes back at another address (new IP after a restart or a
  /// network change), the next attempt goes there.
  void _startScanner() {
    if (_scanner != null || _roomId.isEmpty) return;
    final scanner = HostScanner();
    _scanner = scanner;
    _scanSubscription = scanner.hosts.listen((hosts) {
      for (final host in hosts) {
        if (host.room != _roomId) continue;
        final moved = host.address != _address || host.port != _port;
        _address = host.address;
        _port = host.port;
        if (moved && state.reconnecting && !_connecting) {
          _reconnectTimer?.cancel();
          _reconnectTimer = null;
          unawaited(_reconnect());
        }
      }
    });
    unawaited(
      scanner.start().catchError((Object _) {
        // No network for the scan: the saved address is still tried.
        _stopScanner();
      }),
    );
  }

  /// Announces the hosted game. Without a usable network the game still
  /// runs, only the automatic discovery is missing.
  Future<void> _startAnnouncer() async {
    final announcer = _announcer;
    if (announcer == null) return;
    try {
      await announcer.start(_announcement());
    } on Object {
      announcer.close();
      if (identical(_announcer, announcer)) _announcer = null;
    }
  }

  void _stopScanner() {
    _scanSubscription?.cancel();
    _scanSubscription = null;
    _scanner?.close();
    _scanner = null;
  }

  Future<void> _reconnect() async {
    _reconnectTimer = null;
    if (!state.reconnecting || _isHost || _connecting) return;
    final lostAt = _lostAt;
    if (lostAt == null ||
        DateTime.now().difference(lostAt) > lanClientRetryWindow) {
      _closeNetwork();
      state = state.copyWith(
        phase: NetPhase.aborted,
        error: S.netErrorLost,
        reconnecting: false,
      );
      return;
    }
    final client = LanClient();
    _connecting = true;
    try {
      await client.connect(
        _address,
        _port,
        timeout: const Duration(seconds: 4),
      );
    } on Object {
      _connecting = false;
      if (state.reconnecting) {
        _reconnectTimer?.cancel();
        _reconnectTimer = Timer(const Duration(seconds: 2), _reconnect);
      }
      return;
    }
    _connecting = false;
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
    final scores = [
      for (final list in answers) Scoring.score(list, _configFor(state.rule)),
    ];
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
          questions.add({
            'k': index,
            'fp': question.fingerprint,
            if (question.isEstimate) 'e': true,
          });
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

  static double? _double(Object? value) => switch (value) {
    num() => value.toDouble(),
    String() => double.tryParse(value.replaceAll(',', '.')),
    _ => null,
  };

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
              {
                'k': _int(q['k']),
                'fp': _str(q['fp']),
                if (q['e'] == true) 'e': true,
              },
          ],
        },
    ];
  }
}
