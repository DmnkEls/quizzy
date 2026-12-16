import '../../core/utils/equality.dart';

/// Result of one player in a finished match.
class PlayerResult {
  const PlayerResult({
    required this.name,
    required this.correct,
    required this.wrong,
    required this.points,
    required this.totalTimeMs,
  });

  factory PlayerResult.fromJson(Map<String, dynamic> json) => PlayerResult(
    name: json['name'] as String,
    correct: (json['correct'] as num).toInt(),
    wrong: (json['wrong'] as num).toInt(),
    points: (json['points'] as num?)?.toInt() ?? 0,
    totalTimeMs: (json['totalTimeMs'] as num).toInt(),
  );

  final String name;
  final int correct;
  final int wrong;
  final int points;
  final int totalTimeMs;

  Map<String, dynamic> toJson() => {
    'name': name,
    'correct': correct,
    'wrong': wrong,
    'points': points,
    'totalTimeMs': totalTimeMs,
  };

  @override
  bool operator ==(Object other) =>
      other is PlayerResult &&
      other.name == name &&
      other.correct == correct &&
      other.wrong == wrong &&
      other.points == points &&
      other.totalTimeMs == totalTimeMs;

  @override
  int get hashCode => Object.hash(name, correct, wrong, points, totalTimeMs);
}

/// A finished match as stored in the history. Contains no questions.
class MatchRecord {
  const MatchRecord({
    required this.id,
    required this.playedAt,
    required this.mode,
    required this.results,
    this.rule = ruleClassic,
    this.categoryName,
    this.winnerName,
  });

  factory MatchRecord.fromJson(Map<String, dynamic> json) => MatchRecord(
    id: json['id'] as String,
    playedAt: DateTime.parse(json['playedAt'] as String),
    mode: json['mode'] as String,
    rule: json['rule'] as String? ?? ruleClassic,
    categoryName: json['categoryName'] as String?,
    winnerName: json['winnerName'] as String?,
    results: (json['results'] as List)
        .map((r) => PlayerResult.fromJson(r as Map<String, dynamic>))
        .toList(),
  );

  static const String modeLocal = 'local';
  static const String modeDuel = 'duel';
  static const String modeParty = 'party';
  static const String modeSolo = 'solo';

  /// Rule names stored in [rule]; old records without it count as classic.
  static const String ruleClassic = 'classic';

  final String id;
  final DateTime playedAt;
  final String mode;

  /// `classic`, `blitz` or `survival`.
  final String rule;
  final String? categoryName;

  /// `null` means a draw.
  final String? winnerName;
  final List<PlayerResult> results;

  Map<String, dynamic> toJson() => {
    'id': id,
    'playedAt': playedAt.toUtc().toIso8601String(),
    'mode': mode,
    'rule': rule,
    if (categoryName != null) 'categoryName': categoryName,
    'winnerName': winnerName,
    'results': results.map((r) => r.toJson()).toList(),
  };

  @override
  bool operator ==(Object other) =>
      other is MatchRecord &&
      other.id == id &&
      other.playedAt.isAtSameMomentAs(playedAt) &&
      other.mode == mode &&
      other.rule == rule &&
      other.categoryName == categoryName &&
      other.winnerName == winnerName &&
      listEquals(other.results, results);

  @override
  int get hashCode => Object.hash(
    id,
    playedAt.millisecondsSinceEpoch,
    mode,
    rule,
    categoryName,
    winnerName,
    Object.hashAll(results),
  );
}
