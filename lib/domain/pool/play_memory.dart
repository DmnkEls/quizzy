/// Remembers which categories were offered and which questions were shown,
/// so the next matches prefer fresh ones. Each entry stores the number of
/// the match it was last used in; a higher number means more recent.
class PlayMemory {
  PlayMemory({
    this._match = 0,
    Map<String, int>? categories,
    Map<String, int>? played,
    Map<String, int>? questions,
  }) : _categories = categories ?? {},
       _played = played ?? {},
       _questions = questions ?? {};

  factory PlayMemory.fromJson(Map<String, dynamic> json) => PlayMemory(
    match: json['match'] as int? ?? 0,
    categories: _intMap(json['categories']),
    played: _intMap(json['played']),
    questions: _intMap(json['questions']),
  );

  /// Upper limit of remembered questions; the oldest are forgotten first.
  static const int maxQuestions = 5000;

  int _match;
  final Map<String, int> _categories;
  final Map<String, int> _played;
  final Map<String, int> _questions;

  /// Match number of the last time [categoryId] was offered, -1 if never.
  int categoryLastUsed(String categoryId) => _categories[categoryId] ?? -1;

  /// Match number of the last time [categoryId] was chosen, -1 if never.
  int categoryLastPlayed(String categoryId) => _played[categoryId] ?? -1;

  /// Match number of the last time a question was shown, -1 if never.
  int questionLastUsed(String fingerprint) => _questions[fingerprint] ?? -1;

  /// Starts a new match and marks its offered categories.
  void markCategoriesOffered(Iterable<String> categoryIds) {
    _match++;
    for (final id in categoryIds) {
      _categories[id] = _match;
    }
  }

  /// Marks the category chosen in the current match.
  void markCategoryPlayed(String categoryId) => _played[categoryId] = _match;

  /// Marks questions a player saw in the current match.
  void markQuestionsShown(Iterable<String> fingerprints) {
    for (final fp in fingerprints) {
      _questions[fp] = _match;
    }
    if (_questions.length > maxQuestions) {
      final oldest = _questions.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      for (final e in oldest.take(_questions.length - maxQuestions)) {
        _questions.remove(e.key);
      }
    }
  }

  Map<String, dynamic> toJson() => {
    'match': _match,
    'categories': _categories,
    'played': _played,
    'questions': _questions,
  };

  static Map<String, int> _intMap(Object? raw) => {
    if (raw is Map)
      for (final e in raw.entries)
        if (e.value is int) '${e.key}': e.value as int,
  };
}
