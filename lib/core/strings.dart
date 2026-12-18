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
  static const String modeLocal = 'Lokal';
  static const String modeDuel = 'Duell';
  static const String modeParty = 'Party';
  static const String modeBlitz = 'Blitzrunde';
  static const String modeSurvival = 'Survival';

  // Spielerzahl und Regel (zweistufige Auswahl)
  static const String playersTitle = 'Spielerzahl wählen';
  static const String playersSolo = 'Solo';
  static const String playersSoloSub = 'Alleine spielen';
  static const String playersLocal = 'Lokal';
  static const String playersLocalSub = 'Zu zweit an einem Gerät';
  static const String playersDuel = 'Duell';
  static const String playersDuelSub = 'Zu zweit über das Netzwerk';
  static const String playersParty = 'Party';
  static const String playersPartySub = 'Mehrere Spieler über das Netzwerk';
  static const String ruleTitle = 'Regel wählen';
  static const String ruleClassic = 'Klassisch';
  static const String ruleClassicSub =
      'Die Standardregeln mit Kategorie und Gegnerfrage';
  static const String ruleBlitzSub = '60 Sekunden, so viele Fragen wie möglich';
  static const String ruleSurvivalSub = 'Bis zur ersten falschen Antwort';
  static const String modeSoloShort = 'Solo';

  // Solo- und Lokal-Regeln (Plan 4.9, Abschnitt 10)
  static const String soloYou = 'Du';
  static const String soloSingleIntro =
      'Zehn Fragen aus einer Kategorie. Wähle deine Kategorie.';
  static const String soloBlitzIntro =
      '60 Sekunden: So viele Fragen wie möglich. Jede falsche Antwort kostet einen Punkt.';
  static const String soloSurvivalIntro =
      'Beantworte Fragen, bis die erste falsch ist. Wie viele schaffst du?';
  static const String soloHotSeatIntro =
      'Ihr spielt nacheinander am selben Gerät. Beide bekommen dieselben Fragen.';
  static const String soloHandoverText =
      'Gib das Gerät weiter. Dann startet die Runde.';
  static String soloHandoverTitle(String name) => 'Übergabe an $name';
  static String soloDefaultName(int number) => 'Spieler $number';
  static const String soloStart = 'Los geht’s';
  static const String soloNoCategory =
      'Keine Kategorie mit genug Fragen (mindestens 5). Aktiviere ein Set mit mehr Fragen.';
  static const String soloNoQuestions =
      'Keine aktiven Fragen. Aktiviere mindestens ein Set.';
  static const String soloBestNone = 'Noch kein Ergebnis';
  static const String soloPoints = 'Punkte';
  static const String soloPlayAgain = 'Nochmal spielen';
  static const String soloReviewTitle = 'Fragen ansehen';
  static const String soloNoAnswer = 'Keine Antwort';
  static String soloBest(int points) => 'Bestwert: $points';
  static String soloCategoryCount(int count) => '$count Fragen';
  static String soloCorrectWrong(int correct, int wrong) =>
      '$correct richtig · $wrong falsch';
  static String soloStreak(int count) => 'Serie: $count';
  static String soloCorrectCount(int count) => 'Richtig: $count';
  static String soloBlitzPoints(int points) => 'Punkte: $points';
  static String soloYourAnswer(String text) => 'Deine Antwort: $text';
  static String soloRightAnswer(String text) => 'Richtig: $text';
  static String soloSingleResult(int correct) => '$correct von 10 richtig';
  static String soloSurvivalResult(int correct) => correct == 1
      ? '1 Frage in Folge richtig'
      : '$correct Fragen in Folge richtig';

  // Platzhalter-Screens
  static const String placeholderText =
      'Dieser Bereich wird in einem späteren Schritt gebaut.';
  static const String notFound = 'Seite nicht gefunden';
  static const String backToHome = 'Zurück zur Startseite';
  static const String setsBack = 'Zurück';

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

  // Mehrspieler (Duell und Party über das lokale Netzwerk)
  static const String netNameLabel = 'Dein Name';
  static const String netDefaultName = 'Spieler';
  static const String netCreateTitle = 'Spiel erstellen';
  static const String netJoinTitle = 'Beitreten';
  static const String netCreate = 'Raum öffnen';
  static const String netJoin = 'Beitreten';
  static const String netAddressLabel = 'Adresse des Hosts';
  static const String netAddressExample = 'z. B. 192.168.43.1';
  static const String netAddressMissing =
      'Bitte die Adresse des Hosts eingeben.';
  static const String netNetworkHint =
      'Alle Geräte müssen im selben WLAN oder im Hotspot eines Handys sein. '
      'Kein Internet nötig.';
  static String netCreateText(int min, int max) => min == max
      ? 'Du öffnest den Raum. Es spielen genau $min Spieler.'
      : 'Du öffnest den Raum. Es spielen $min bis $max Spieler.';
  static const String netTitleLobby = 'Lobby';
  static const String netPlayers = 'Spieler';
  static const String netHostBadge = 'Host';
  static const String netYou = '(du)';
  static const String netAddressesTitle = 'Die anderen verbinden sich mit';
  static const String netAddressHint =
      'Gib eine dieser Adressen auf den anderen Geräten ein.';
  static const String netShowIp = 'IP-Adresse anzeigen';
  static const String netHideIp = 'IP-Adresse ausblenden';
  static const String netStart = 'Spiel starten';
  static const String netWaitHost = 'Warte, bis der Host das Spiel startet …';
  static const String netNeedDuel = 'Das Duell braucht genau 2 Spieler.';
  static const String netNeedParty = 'Die Party braucht 3 bis 8 Spieler.';
  static const String netNotReady = 'Noch nicht alle Spieler sind bereit.';
  static const String netConnecting = 'Verbinde mit dem Host …';
  static const String netLoading = 'Fragen werden vorbereitet …';
  static const String netChooseCategory = 'Wähle eine Kategorie';
  static String netWaitCategory(String name) => '$name wählt die Kategorie …';
  static String netQuestionCount(int count) => '$count Fragen';
  static String netJokerFor(String name) => 'Wähle eine Gegnerfrage für $name';
  static String netJokerHint(int points) =>
      'Richtig beantwortet bringt sie $points Punkte.';
  static const String netWaitJoker =
      'Warte, bis alle ihre Gegnerfrage gewählt haben …';
  static const String netWaitOthers = 'Warte auf die anderen Spieler …';
  static String netProgress(String counts) => 'Beantwortet: $counts';
  static const String netTimeHint = 'Tippe die Antwort an. Die Zeit läuft.';
  static String netQuestionProgress(int current, int total) =>
      'Frage $current von $total';
  static const String netNext = 'Weiter';
  static const String netDraw = 'Unentschieden';
  static String netWinner(String name) => '$name gewinnt';
  static const String netShowQuestions = 'Fragen ansehen';
  static const String netBackToHome = 'Zur Startseite';
  static const String netNoAnswer = 'Keine Antwort (Zeit abgelaufen)';
  static String netYourAnswer(String answer) => 'Gewählt: $answer';
  static String netRightAnswer(String answer) => 'Richtig: $answer';
  static String netScoreDetail(int correct, int wrong) =>
      '$correct richtig · $wrong falsch';
  static String netPoints(int points) => '$points Punkte';
  static const String netLeave = 'Verlassen';
  static const String netLeaveText =
      'Das Spiel wird für alle Mitspieler beendet.';
  static const String netErrorStart =
      'Der Raum konnte nicht geöffnet werden. Prüfe das WLAN oder den Hotspot.';
  static const String netErrorConnect =
      'Keine Verbindung. Prüfe Adresse, WLAN und Hotspot.';
  static const String netErrorLost = 'Die Verbindung wurde unterbrochen.';
  static const String genericError =
      'Hier ist etwas schiefgegangen. Bitte geh zurück und versuch es erneut.';
  static const String netRejoining = 'Verbindung unterbrochen. Verbinde neu …';
  static const String netWebTitle = 'Browser-Beitritt (z. B. iPhone)';
  static const String netWebHint =
      'Die anderen scannen den Code mit der Kamera-App und öffnen den Link in Safari. Dafür brauchen sie keine App.';
  static const String netFoundTitle = 'Spiele in deinem Netz';
  static const String netScanTitle = 'Code scannen';
  static const String netErrorHostLeft = 'Der Host hat das Spiel beendet.';
  static const String netErrorResume =
      'Das gespeicherte Spiel konnte nicht geladen werden.';
  static String netOverdueTitle(String name) => 'Keine Verbindung zu $name';
  static const String netOverdueText =
      'Seit 2 Minuten keine Verbindung. Du kannst weiter warten oder ohne diesen Spieler weitermachen.';
  static const String netOverdueNoContinue =
      'Ohne diesen Spieler sind es zu wenige. Warte weiter oder beende das Spiel.';
  static const String netWaitLonger = 'Weiter warten';
  static String netContinueWithout(String name) => 'Ohne $name weiter';
  static const String netResumeTitle = 'Laufendes Spiel';
  static String netResumeText(String mode, String players) =>
      '$mode mit $players wurde unterbrochen. Die anderen verbinden sich automatisch wieder.';
  static const String netResume = 'Spiel fortsetzen';
  static const String netResumeDiscard = 'Verwerfen';
  static const String netScanHint =
      'Richte die Kamera auf den QR-Code des Hosts. Der Beitritt startet danach automatisch.';
  static const String netScanButton = 'QR-Code scannen';
  static const String netScanInvalid = 'Das ist kein Quizzy-Code.';
  static const String netFoundEmpty =
      'Noch keine Spiele gefunden. Warte kurz oder gib die Adresse unten ein.';
  static String netFoundPlayers(int count, int max) =>
      '$count von $max Spielern';
  static const String netErrorRunning = 'Das Spiel läuft schon.';
  static const String netErrorFull = 'Der Raum ist voll.';
  static const String netErrorNoCategory =
      'Es gibt keine Kategorie mit genug Fragen. Aktiviere ein weiteres Set.';
  static String netErrorLeft(String name) =>
      '$name hat die Verbindung verloren. Das Spiel ist beendet.';

  // Wetteinsatz (Plan Abschnitt 10)
  static const String ruleBet = 'Wetteinsatz';
  static const String ruleBetSub =
      'Vor jeder Frage 1 bis 3 Punkte setzen. Richtig gewinnst du ihn, falsch verlierst du ihn.';
  static const String titleLocalBet = 'Einsatz';
  static const String betTitle = 'Wie viel setzt du?';
  static const String betText =
      'Richtig bringt dir der Einsatz Punkte, falsch zieht er sie ab. Bei der Gegnerfrage zählt er doppelt.';
  static String betOption(int bet) => bet == 1 ? '1 Punkt' : '$bet Punkte';

  // Turnier und Team-Modus (Party, plan section 10).
  static const String ruleTournament = 'Turnier';
  static const String ruleTournamentSub =
      '3 Runden mit wechselnden Kategorien, Gesamtwertung am Ende';
  static const String ruleTeam = 'Team-Modus';
  static const String ruleTeamSub =
      '2 Teams, je ein Gerät. Die Teams beraten sich und haben doppelt so viel Zeit';
  static const String netNeedTeam = 'Der Team-Modus braucht genau 2 Geräte.';
  static const String netTournamentLabel = 'Turnier';
  static const String netTeamLabel = 'Team-Modus';
  static String netRoundOf(int round, int rounds) => 'Runde $round von $rounds';
  static const String netRoundEnded = 'Runde beendet';
  static String netRoundDone(int round, int rounds) =>
      'Runde $round von $rounds ist vorbei';
  static const String netNextRound = 'Nächste Runde';
  static const String netWaitHostNext =
      'Warte, bis der Host die nächste Runde startet …';

  // Schätzfragen im Set-Format (version 2).
  static String importEstimateNeedsVersion(String question) =>
      'Schätzfrage „$question“ braucht "version": 2 und wurde übersprungen.';
  static String importQuestionType(String question) =>
      'Unbekannter Fragetyp bei „$question“. Erlaubt sind "quiz" und "estimate".';
  static String importEstimateAnswer(String question) =>
      'Schätzfrage „$question“: "answer" muss eine Zahl sein.';
  static String importEstimateUnit(String question) =>
      'Schätzfrage „$question“: "unit" fehlt oder ist zu lang (max. 20 Zeichen).';
  static String promptEstimates(int n) => n == 0
      ? 'Schätzfragen pro Kategorie: keine'
      : 'Schätzfragen pro Kategorie: $n';
  static const String promptEstimatesHint =
      'Zahlenfragen mit Einheit, z. B. „Wie hoch ist der Eiffelturm in Metern?“. Man tippt eine Zahl statt eine Antwort zu wählen.';
  static const String estimateBadge = 'Schätzfrage';
  static const String quizBadge = 'Quizfrage';
  static String setsKindCounts(int quiz, int estimates) =>
      '$quiz Quizfragen · $estimates Schätzfragen';
  static String estimateAnswerLabel(String answer, String unit) =>
      '$answer $unit';
  // Schätzfrage im Spiel.
  static const String netEstimateHint = 'Deine Schätzung';
  static const String netEstimateSubmit = 'Schätzung senden';
  static const String netEstimateRule =
      'Wer am nächsten dran ist, bekommt den Punkt. Bei Gleichstand gewinnt, wer schneller war.';
  static const String netEstimateNoAnswer = 'Keine Antwort';
  static String netEstimateYours(String value, String unit) =>
      'Deine Schätzung: $value $unit';
  static String netEstimateCorrect(String value, String unit) =>
      'Richtig: $value $unit';
  static const String netEstimateWaiting =
      'Auswertung, sobald alle geantwortet haben …';
  static const String netEstimateWon = 'Am nächsten dran: +1 Punkt';
  static const String netEstimateLost = 'Nicht am nächsten';
  static String netEstimateOther(String name, String guess) => '$name: $guess';
  static const String estimateLocalWaiting =
      'Auswertung, sobald der zweite Spieler geantwortet hat.';
  static const String netRematch = 'Revanche';
  static const String netWaitHostRematch =
      'Der Host startet die Revanche in der Lobby.';
  static const String netNameMissing = 'Bitte gib deinen Namen ein.';
}
