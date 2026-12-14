/// Alle sichtbaren Texte der App (Deutsch). Keine Texte in Widgets.
abstract final class S {
  static const String appName = 'Quizzy';
  static const String appTagline = 'Das Quiz für zwei und mehr';

  // Gegnerfrage (Name entschieden, Plan Abschnitt 12)
  static const String jokerName = 'Gegnerfrage';
  static const String jokerDoublePoints = 'zählt doppelt';

  // Antwort-Zustände (Screenreader)
  static const String answerCorrect = 'Richtig';
  static const String answerWrong = 'Falsch';
  static const String answerRightOne = 'Richtige Antwort';

  // Home
  static const String homePlay = 'Spielen';
  static const String homeSets = 'Fragen-Sets';
  static const String homeHistory = 'Verlauf';
  static const String homeSettingsTooltip = 'Einstellungen';

  // Modi
  static const String modeTitle = 'Modus wählen';
  static const String modeSingle = 'Einzelspieler';
  static const String modeLocal = 'Lokal';
  static const String modeDuel = 'Duell';
  static const String modeParty = 'Party';
  static const String comingSoon = 'Bald verfügbar';

  // Platzhalter-Screens
  static const String placeholderText =
      'Dieser Bereich wird in einem späteren Schritt gebaut.';
  static const String notFound = 'Seite nicht gefunden';
  static const String backToHome = 'Zurück zur Startseite';

  // Titel der Platzhalter-Screens
  static const String titleLocalSetup = 'Lokales Spiel';
  static const String titleLocalCategory = 'Kategorie wählen';
  static const String titleLocalJoker = 'Gegnerfrage';
  static const String titleLocalHandover = 'Übergabe';
  static const String titleLocalQuestion = 'Frage';
  static const String titleResult = 'Auswertung';
  static const String titleReview = 'Fragen ansehen';
  static const String titleHistory = 'Verlauf';
  static const String titleSets = 'Fragen-Sets';
  static const String titleSetDetail = 'Set';
  static const String titleSetImport = 'Set importieren';
  static const String titleSettings = 'Einstellungen';

  // Set-Import: Fehler (Plan Abschnitt 4.3)
  static const String importErrorJson =
      'Das ist kein gültiges JSON. Bitte den kompletten Text kopieren.';
  static const String importErrorFormat =
      'Unbekanntes Format. Bitte den Prompt aus der App verwenden.';
  static const String importErrorName =
      'Das Set braucht einen Namen (max. 40 Zeichen).';
  static const String importErrorNoCategories =
      'Das Set enthält keine Kategorien.';
  static const String importErrorNoPlayableCategory =
      'Keine Kategorie hat genug gültige Fragen (mindestens 5).';

  static String importErrorCategoryName(int index) =>
      'Kategorie $index braucht einen Namen (max. 30 Zeichen).';
  static String importCategoryTooSmall(String name, int count) =>
      'Kategorie „$name“ hat nur $count Fragen, mindestens 5 nötig.';
  static String importQuestionInvalidText(String category, int index) =>
      'Kategorie „$category“, Frage $index: Fragetext fehlt oder ist zu lang (max. 200 Zeichen). Übersprungen.';
  static String importQuestionAnswers(String question) =>
      'Frage „$question“: Antworten doppelt oder unvollständig. Übersprungen.';
  static String importUnknownIcon(String category, String icon) =>
      'Kategorie „$category“: Symbol „$icon“ ist unbekannt, Standardsymbol wird genutzt.';
  static String importDifficultyFallback(String question) =>
      'Frage „$question“: Schwierigkeit fehlt oder ist ungültig, mittel wird genutzt.';
  static String importLongAnswer(String question) =>
      'Frage „$question“: Eine Antwort ist länger als 60 Zeichen.';
  static String importDuplicatesRemoved(int count) =>
      '$count doppelte Fragen wurden entfernt.';
}
