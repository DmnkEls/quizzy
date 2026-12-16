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
  static String importErrorJsonAt(int line, int column, String snippet) =>
      'Das JSON ist ungültig: Zeile $line, Spalte $column, in der Nähe von '
      '„$snippet“. Bitte den Text erneut kopieren oder die Stelle korrigieren.';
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

  // Allgemein
  static const String appVersion = '0.1.0';
  static const String cancel = 'Abbrechen';
  static const String next = 'Weiter';

  // Lokales Spiel: Setup
  static const String setupPlayer1 = 'Spieler 1';
  static const String setupPlayer2 = 'Spieler 2';
  static const String setupNameHint = 'Name';
  static const String setupSets = 'Fragen-Sets';
  static const String setupDuplicatesHint =
      'Doppelte Fragen aus mehreren Sets kommen nur einmal vor.';
  static const String setupStart = 'Spiel starten';
  static const String setupNoSets = 'Wähle mindestens ein Set.';
  static const String setupNoCategories =
      'Die gewählten Sets haben keine spielbare Kategorie (mindestens 5 Fragen).';
  static String setupFewCategories(int count) =>
      'Nur $count spielbare Kategorien. Mehr Sets sorgen für mehr Abwechslung.';
  static String setupQuestionCount(int count) => '$count Fragen aktiv';
  static const String setupSameNames =
      'Bitte zwei verschiedene Namen eingeben.';

  // Lokales Spiel: Ablauf
  static String turnOf(String name) => '$name ist dran';
  static const String categoryTitle = 'Wähle eine Kategorie';
  static const String categorySubtitle = 'Sie gilt für euch beide.';
  static String categoryCount(int count) => '$count Fragen';
  static String jokerTitle(String opponent) =>
      'Welche Frage bekommt $opponent?';
  static String jokerSubtitle(String opponent) =>
      'Richtig beantwortet zählt sie doppelt. $opponent sieht sie als letzte Frage.';
  static const String jokerConfirm = 'Gegnerfrage festlegen';
  static String handoverTitle(String name) => 'Gib das Handy an $name';
  static String handoverDone(String name) => '$name ist fertig.';
  static String handoverHint(String previous) =>
      '$previous, bitte nicht hinschauen. Es geht erst weiter, wenn getippt wird.';
  static String handoverConfirm(String name) => 'Ich bin $name, los geht’s';
  static String questionProgress(int index, int total) => '$index / $total';
  static String timerLabel(int seconds) => 'Noch $seconds Sekunden';
  static const String timeUp = 'Zeit abgelaufen';
  static const String toResult = 'Zur Auswertung';
  static const String abortTitle = 'Spiel abbrechen?';
  static const String abortText = 'Der Spielstand geht verloren.';
  static const String abortConfirm = 'Spiel abbrechen';

  // Auswertung
  static String winnerTitle(String name) => '$name gewinnt!';
  static const String drawTitle = 'Unentschieden!';
  static const String resultPoints = 'Punkte';
  static const String resultCorrect = 'Richtig';
  static const String resultJoker = 'Gegnerfrage';
  static const String resultAvgTime = 'Ø Zeit';
  static const String resultJokerRight = 'richtig, +2';
  static const String resultJokerWrong = 'falsch';
  static const String resultReview = 'Fragen ansehen';
  static const String resultRematch = 'Revanche';
  static const String resultMenu = 'Zum Menü';
  static String resultFraction(int correct, int total) => '$correct / $total';
  static String seconds(double value) =>
      '${value.toStringAsFixed(1).replaceAll('.', ',')} s';
  static String pointsShort(int points) => '$points Pkt.';
  static const String reviewYourAnswer = 'Antwort';
  static const String reviewExplanation = 'Erklärung';

  // Verlauf
  static const String historyEmpty =
      'Noch keine Spiele. Nach eurem ersten Match steht es hier.';
  static const String historyGames = 'Spiele';
  static const String historyHitRate = 'richtig';
  static String historyWinsOf(String name) => 'Siege $name';
  static const String historyClear = 'Verlauf löschen';
  static const String historyClearTitle = 'Verlauf löschen?';
  static const String historyClearText =
      'Alle gespeicherten Spiele werden entfernt.';
  static const String historyDraw = 'Unentschieden';
  static String historyWin(String name) => 'Sieg $name';
  static String historyRight(int right, int wrong) =>
      '$right richtig · $wrong falsch';
  static const String modeLocalShort = 'Lokal';

  // Einstellungen
  static const String settingsGame = 'Spiel';
  static const String settingsTime = 'Zeit pro Frage';
  static const String settingsNoLimit = 'Aus';
  static String settingsSeconds(int s) => '$s s';
  static const String settingsFeedback = 'Feedback';
  static const String settingsSound = 'Ton';
  static const String settingsSoundHint =
      'Töne folgen in einem späteren Update.';
  static const String settingsHaptics = 'Vibration';
  static const String settingsHapticsHint = 'Kurzes Feedback bei jeder Antwort';
  static const String settingsInfo = 'Info';
  static const String settingsVersion = 'Version';
  static const String settingsOffline = 'Internet nötig';
  static const String settingsOfflineValue = 'Nein';

  // Sets
  static const String setsNew = 'Neues Set';
  static const String setsCreateWithAi = 'Mit KI erstellen';
  static const String setsLocked = 'Standard-Set, nicht änderbar';
  static const String setsKeepOne = 'Mindestens ein Set muss aktiv bleiben.';
  static String setsQuestionsCategories(int questions, int categories) =>
      '$questions Fragen in $categories Kategorien';
  static String setsDeleteTitle(String name) => 'Set „$name“ löschen?';
  static const String setsDeleteText =
      'Das Set und seine Fragen werden entfernt. Gespielte Matches im Verlauf bleiben.';
  static const String setsDelete = 'Löschen';
  static const String setsDeleted = 'Set gelöscht';
  static const String setsRename = 'Umbenennen';
  static const String setsRenameHint = 'Neuer Name';
  static String setsSaved(String name) => '„$name“ gespeichert';
  static const String setsCopyJson = 'Als JSON kopieren';
  static const String setsCopied = 'In die Zwischenablage kopiert';
  static const String setsViewQuestions = 'Fragen ansehen';
  static const String setsEmptyCategory = 'Keine Fragen';
  static const String setsSave = 'Speichern';

  // KI-Prompt
  static const String promptIntro =
      'Fülle das Formular aus und kopiere den Text. Ein KI-Chat erstellt daraus dein Set.';
  static const String promptTopic = 'Thema';
  static const String promptTopicHint = 'z. B. Filme der 90er';
  static const String promptTopicMissing = 'Bitte ein Thema eingeben.';
  static const String promptCategoriesPick = 'Kategorien';
  static const String promptNewCategory = 'Neue Kategorie';
  static const String promptNewCategoryHint = 'z. B. Kino-Klassiker';
  static const String promptAddCategory = 'Kategorie hinzufügen';
  static const String promptCategoriesHint =
      'Wähle bestehende Kategorien oder tippe neue. Ohne Auswahl sucht die KI passende aus.';
  static String promptQuestions(int n) => 'Fragen pro Kategorie: $n';
  static const String promptDifficulty = 'Schwierigkeit';
  static const String promptEasy = 'leicht';
  static const String promptMixed = 'gemischt';
  static const String promptHard = 'schwer';
  static const String promptCopy = 'Prompt kopieren';
  static const String promptCopied = 'Prompt kopiert';
  static const String promptSteps =
      '1. Prompt kopieren\n2. In ChatGPT, Claude oder Gemini einfügen\n3. Die Antwort kopieren und unter „Set importieren“ einfügen';

  // Import
  static const String importPasteHint = 'JSON hier einfügen';
  static const String importFromClipboard = 'Aus Zwischenablage einfügen';
  static const String importFromFile = 'Datei wählen';
  static const String importCheck = 'Prüfen';
  static const String importEmptyInput = 'Bitte zuerst einen Text einfügen.';
  static const String importClipboardEmpty = 'Die Zwischenablage ist leer.';
  static const String importFileFailed =
      'Die Datei konnte nicht gelesen werden.';
  static const String importNameLabel = 'Name des Sets';
  static const String importWarnings = 'Hinweise';
  static const String importErrors = 'Das konnte nicht übernommen werden';
  static String importPreview(int questions, int categories) =>
      '$questions Fragen in $categories Kategorien';
  static const String importSave = 'Set speichern';

  static const String difficultyEasy = 'leicht';
  static const String difficultyMedium = 'mittel';
  static const String difficultyHard = 'schwer';
  static String difficultyLabel(int level) => switch (level) {
    1 => difficultyEasy,
    3 => difficultyHard,
    _ => difficultyMedium,
  };
}
