import '../../data/models/answered_question.dart';
import 'match_config.dart';
import 'match_state.dart';

/// Score of one player.
class PlayerScore {
  const PlayerScore({
    required this.points,
    required this.correct,
    required this.wrong,
    required this.totalTimeMs,
    required this.jokerCorrect,
  });

  final int points;
  final int correct;
  final int wrong;
  final int totalTimeMs;

  /// `null` if the player had no Gegnerfrage.
  final bool? jokerCorrect;

  int get answered => correct + wrong;
  double get averageTimeMs => answered == 0 ? 0 : totalTimeMs / answered;
}

/// Final result. [winner] is `null` for a draw.
class MatchResult {
  const MatchResult({required this.scores, required this.winner});

  final List<PlayerScore> scores;
  final int? winner;
}

/// Points: 1 per correct answer, 2 for a correct Gegnerfrage. A timeout
/// counts as wrong. On equal points the faster player wins; equal time is a
/// draw (plan section 5).
abstract final class Scoring {
  static PlayerScore score(List<AnsweredQuestion> answers, MatchConfig config) {
    var points = 0;
    var correct = 0;
    var time = 0;
    bool? jokerCorrect;
    for (final a in answers) {
      time += a.timeMs;
      if (a.isJoker) jokerCorrect = a.isCorrect;
      if (config.betting) {
        // Wetteinsatz: the bet is won or lost. The Gegnerfrage counts double.
        if (a.isCorrect) {
          correct++;
          points +=
              (a.isJoker ? config.pointsPerJoker : config.pointsPerCorrect) *
              a.bet;
        } else {
          points -= a.bet;
        }
        continue;
      }
      if (!a.isCorrect) continue;
      correct++;
      points += a.isJoker ? config.pointsPerJoker : config.pointsPerCorrect;
    }
    return PlayerScore(
      points: points,
      correct: correct,
      wrong: answers.length - correct,
      totalTimeMs: time,
      jokerCorrect: jokerCorrect,
    );
  }

  static MatchResult result(MatchState state) {
    final scores = [
      for (var p = 0; p < state.players.length; p++)
        score(state.answersOf(p), state.config),
    ];
    return MatchResult(scores: scores, winner: winnerOf(scores));
  }

  static int? winnerOf(List<PlayerScore> scores) {
    if (scores.length != 2) return null;
    final a = scores[0];
    final b = scores[1];
    if (a.points != b.points) return a.points > b.points ? 0 : 1;
    if (a.totalTimeMs != b.totalTimeMs) {
      return a.totalTimeMs < b.totalTimeMs ? 0 : 1;
    }
    return null;
  }
}
