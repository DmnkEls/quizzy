/// Decides who wins the point of a Schätzfrage (plan section 10): the guess
/// closest to the correct value wins. Equal distance: the faster player
/// wins. A player without a guess never wins.
abstract final class EstimateJudge {
  /// Single player (Solo): a guess counts as right when it is at most 10 %
  /// off the correct value. For 0 only the exact value counts.
  static const double soloTolerance = 0.1;

  static bool withinTolerance(double guess, double correct) =>
      (guess - correct).abs() <= correct.abs() * soloTolerance + 1e-9;

  /// One flag per seat: `true` for the single winner, all `false` if nobody
  /// guessed.
  static List<bool> winners({
    required double correct,
    required List<double?> guesses,
    required List<int> timesMs,
  }) {
    assert(guesses.length == timesMs.length);
    final distances = [
      for (final g in guesses) g == null ? null : (g - correct).abs(),
    ];
    final known = [for (final d in distances) ?d];
    if (known.isEmpty) return List.filled(guesses.length, false);
    final best = known.reduce((a, b) => a < b ? a : b);
    var winner = -1;
    for (var i = 0; i < guesses.length; i++) {
      final d = distances[i];
      if (d == null || (d - best).abs() > 1e-9) continue;
      if (winner < 0 || timesMs[i] < timesMs[winner]) winner = i;
    }
    return [for (var i = 0; i < guesses.length; i++) i == winner];
  }
}
