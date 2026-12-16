# Quizzy – Umsetzungsplan

Stand: 11.12.2026 · Ziel: spielbarer Prototyp für iOS + Android (noch kein Store-Release)

**Status (14.12.2026):**
- Schritt 1 (Grundgerüst), Schritt 2 (Lokaler Modus), Schritt 3 (Eigene Sets): umgesetzt in [PR #1](https://github.com/DmnkEls/quizzy/pull/1), noch offen und nicht gemerged.
- Schritt 4 (Duell & Party offline): offen. Umsetzung über Browser-Beitritt bzw. lokales Netzwerk, siehe Abschnitt 13.
- Die Planungsaufgabe ist damit abgeschlossen. Dieses Dokument bleibt die Referenz für die Umsetzung.

Dieses Dokument ist die **einzige Quelle der Wahrheit** für die Umsetzung. Jede Aufgabe (Task) in Abschnitt 9 ist so geschnitten, dass sie isoliert umgesetzt werden kann: Wer einen Task bearbeitet, liest Abschnitte 1–8 als Kontext und dann nur den eigenen Task.

---

## 0. Regeln für alle Tasks (für das umsetzende Modell)

1. **Sprache:** Alle sichtbaren Texte in der App auf Deutsch. Code, Bezeichner, Kommentare auf Englisch.
2. **Alle UI-Texte** stehen zentral in `lib/core/strings.dart` (Klasse `S` mit `static const`-Feldern). Keine String-Literale in Widgets.
3. **Keine neuen Pakete** außer den in Abschnitt 3 genannten. Wenn eins fehlt: Task abbrechen und melden.
4. **Ordnerstruktur** aus Abschnitt 2 einhalten. Eine Datei = ein Hauptthema.
5. **Logik ist UI-frei** (reine Dart-Klassen in `domain/` bzw. `data/`) und bekommt Unit-Tests in `test/` mit gleicher Pfadstruktur.
6. Vor jedem Commit: `dart format .`, `flutter analyze` (0 Fehler, 0 Warnungen), `flutter test` (grün).
7. Ein Task = ein Branch `task/<id>` = ein PR mit Titel `[<id>] <Kurztitel>`. Akzeptanzkriterien im PR abhaken.
8. Farben, Abstände, Radien, Schriften nur über `lib/core/theme/` (keine Hex-Werte in Widgets).
9. Keine Netzwerk-/Internet-Abhängigkeit in Schritt 1–3. Die App muss im Flugmodus voll funktionieren.

---

## 1. Architektur

**Stack:** Flutter (stable, aktuelle Version), Dart 3, eine Codebasis für iOS + Android.

**Schichten (feature-first):**

```
UI (Screens/Widgets)  →  Controller (Riverpod Notifier)  →  Domain (reine Logik)  →  Data (Repositories, Speicher)
```

- **Domain** kennt weder Flutter noch Speicher. Beispiel: `MatchEngine` erzeugt Runden, wertet Antworten aus.
- **Data** liest/schreibt JSON-Dateien und Assets.
- **Controller** (Riverpod `Notifier`/`AsyncNotifier`) verbinden Domain + Data und halten den UI-Zustand.
- **Netzwerk (Schritt 4)** ist eine austauschbare `Transport`-Schnittstelle. Die Spiellogik weiß nicht, ob lokal, per WLAN oder per Nearby gespielt wird.

**Spielablauf als Zustandsautomat** (gleich für Lokal, Duell, Party):

```
setup → categoryPick → jokerPick → answering(Spieler A) → handover → answering(Spieler B) → result
```

Im Lokalmodus gibt es zwischen Spielern einen **Übergabe-Bildschirm** („Gib das Handy an Lena“), damit niemand die Antworten des anderen sieht.

---

## 2. Ordnerstruktur

```
lib/
  main.dart
  app.dart                      # MaterialApp.router, Theme, ProviderScope
  core/
    strings.dart                # alle deutschen UI-Texte
    router.dart                 # go_router-Konfiguration
    theme/ colors.dart, typography.dart, spacing.dart, app_theme.dart
    widgets/                    # wiederverwendbare Bausteine (PrimaryButton, AnswerTile, ...)
    utils/ id.dart, text_normalize.dart
  data/
    models/ question.dart, category.dart, question_set.dart, match_record.dart, player.dart
    repositories/ set_repository.dart, history_repository.dart, settings_repository.dart
    storage/ json_file_store.dart
    import/ set_importer.dart, set_validator.dart
  domain/
    match/ match_config.dart, match_engine.dart, match_state.dart, scoring.dart
    pool/ question_pool.dart     # Sets kombinieren + Duplikate entfernen
  features/
    home/ home_screen.dart
    mode_select/ mode_select_screen.dart
    local_match/ ...screens + controller
    result/ result_screen.dart, review_screen.dart
    history/ history_screen.dart
    sets/ sets_screen.dart, set_detail_screen.dart, import_screen.dart, prompt_screen.dart
    multiplayer/ (Schritt 4) lobby_screen.dart, transport/...
    settings/ settings_screen.dart
assets/
  sets/default_de.json
  branding/ logo.svg, icon_1024.png, icon_foreground.png
  fonts/
test/  (spiegelt lib/)
docs/ PLAN.md, DESIGN.md (ab Task 1.7)
```

---

## 3. Pakete (festgelegt)

| Zweck | Paket | Begründung |
|---|---|---|
| State-Management | `flutter_riverpod` (ohne Codegen) | Testbar, Standard, kein build_runner nötig → einfacher für Umsetzung in kleinen Tasks |
| Navigation | `go_router` | Deklarative Routen, Standard |
| Speicher | `path_provider` + eigene JSON-Dateien | Datenmenge klein (Sets, Verlauf). Kein DB-Schema, leicht zu debuggen, Import/Export trivial |
| Einfache Einstellungen | `shared_preferences` | Spielernamen, letzte Auswahl |
| IDs | `uuid` | Eindeutige IDs für Sets, Matches |
| Hash für Duplikate | `crypto` | SHA-1 über normalisierten Fragetext |
| Datei-Import | `file_picker` | JSON-Datei aus Dateien-App / Downloads wählen |
| Zwischenablage | `flutter/services` (eingebaut) | Prompt kopieren, JSON einfügen |
| Vektorlogo | `flutter_svg` | Logo im UI |
| Material-Widgets | `material_ui` | Ersetzt `package:flutter/material.dart` im aktuellen Flutter-SDK (Deprecation-Hinweis). Vom Flutter-Template gesetzt, in Task 1.1 übernommen |
| App-Icon | `flutter_launcher_icons` (dev) | Icons für iOS/Android aus einer PNG |
| Splash | `flutter_native_splash` (dev) | Einheitlicher Startbildschirm |
| Tests | `flutter_test`, `mocktail` (dev) | Standard |
| Lints | `flutter_lints` (dev) | Standard |
| **Schritt 4** | `nearby_cross` (Kandidat), `network_info_plus`, `qr_flutter`, `mobile_scanner`, `permission_handler` | siehe Abschnitt 7 |

**Schriften:** werden als Asset gebündelt (kein Download zur Laufzeit, Flugmodus!). *Inter* für Text, *Sora* für Überschriften und Logo (beide frei lizenziert, OFL). Entschieden 14.12.2026.

**Bewusst nicht:** Godot/Unity (Quiz ist UI-lastig, keine Spielphysik; Flutter liefert edlere native UI), Firebase (kein Internet nötig), Codegen (freezed/json_serializable) – Modelle schreiben wir von Hand, damit jeder Task ohne build_runner auskommt.

---

## 4. Datenmodelle

### 4.1 Dart-Modelle (unveränderlich, mit `fromJson`/`toJson`, `==` und `hashCode`)

```dart
class Question {
  final String id;          // stabil, z. B. "geo-001" oder uuid
  final String text;        // Fragetext
  final List<String> answers; // genau 4, Index 0 = richtig (im Speicher!)
  final String? explanation; // optional, wird in der Auswertung gezeigt
  final int difficulty;      // 1–3, Standard 2
}
```
> **Wichtig:** Im gespeicherten Format ist `answers[0]` immer richtig. Beim Anzeigen werden die Antworten **gemischt**; die gemischte Reihenfolge wird pro Match gespeichert (`shuffledOrder`), damit die Auswertung exakt zeigt, was der Spieler gesehen hat.

```dart
class Category {
  final String id;          // slug, z. B. "geografie"
  final String name;        // "Geografie"
  final String icon;        // Material-Icon-Name aus fester Liste (siehe 4.3)
  final List<Question> questions;
}

class QuestionSet {
  final String id;          // "default" für das Standardset, sonst uuid
  final String name;
  final String? description;
  final bool isDefault;     // true nur für das mitgelieferte Set → nicht löschbar
  final bool enabled;       // deaktivierbar (auch Default)
  final DateTime createdAt;
  final List<Category> categories;
}

class Player { final String id; final String name; }

class AnsweredQuestion {
  final String questionId;
  final String categoryName;
  final String questionText;
  final List<String> shownAnswers;   // in der angezeigten Reihenfolge
  final int correctIndex;            // Index in shownAnswers
  final int? chosenIndex;            // null = Zeit abgelaufen
  final bool isJoker;                // true = vom Gegner gewählte Frage
  final int timeMs;                  // benötigte Zeit
}

class MatchRecord {                  // für den Verlauf (gespeichert)
  final String id;
  final DateTime playedAt;
  final String mode;                 // "local" | "duel" | "party" | "solo"
  final List<PlayerResult> results;  // je Spieler: name, correct, wrong, totalTimeMs
}
```

Konkrete Fragen werden **nicht** im Verlauf gespeichert (Wunsch des Nutzers). Die detaillierte Auswertung (`AnsweredQuestion`) lebt nur im laufenden Match bzw. bis der Ergebnis-Bildschirm verlassen wird.

### 4.2 JSON-Format für Sets (Import + Default-Set)

```json
{
  "format": "quizzy-set",
  "version": 1,
  "name": "Filme der 90er",
  "description": "Klassiker aus Hollywood",
  "language": "de",
  "categories": [
    {
      "name": "Actionfilme",
      "icon": "movie",
      "questions": [
        {
          "question": "Wer spielte den T-800 in Terminator 2?",
          "correct": "Arnold Schwarzenegger",
          "wrong": ["Sylvester Stallone", "Bruce Willis", "Jean-Claude Van Damme"],
          "explanation": "Terminator 2 kam 1991 in die Kinos.",
          "difficulty": 1
        }
      ]
    }
  ]
}
```

**Warum `correct` + `wrong` statt Index?** KI-Modelle machen bei Indizes häufig Fehler; getrennte Felder sind robuster. Beim Import wird daraus `answers = [correct, ...wrong]`.

### 4.3 Validierungsregeln (`SetValidator`)

| Regel | Fehlermeldung (Deutsch) |
|---|---|
| Gültiges JSON | „Das ist kein gültiges JSON. Bitte den kompletten Text kopieren.“ |
| `format == "quizzy-set"`, `version == 1` | „Unbekanntes Format. Bitte den Prompt aus der App verwenden.“ |
| `name` nicht leer, ≤ 40 Zeichen | „Das Set braucht einen Namen (max. 40 Zeichen).“ |
| ≥ 1 Kategorie; Kategorie-`name` nicht leer, ≤ 30 Zeichen | … |
| Jede Kategorie ≥ 5 Fragen (sonst nicht spielbar: 4 + 1 Joker) | „Kategorie „X“ hat nur N Fragen, mindestens 5 nötig.“ |
| `question` nicht leer, ≤ 200 Zeichen | … |
| `correct` nicht leer; `wrong` genau 3 nicht-leere Einträge; alle 4 Antworten verschieden (normalisiert) | „Frage „…“: Antworten doppelt oder unvollständig.“ |
| `icon` aus Erlaubt-Liste, sonst Fallback `"quiz"` (Warnung, kein Fehler) | |
| `difficulty` 1–3, sonst 2 (Warnung) | |

Ergebnis: `ValidationResult { List<String> errors; List<String> warnings; QuestionSet? set; }`. Fragen mit Fehlern werden **einzeln verworfen** (Warnung), nur strukturelle Fehler brechen den ganzen Import ab. Antwortlängen > 60 Zeichen → Warnung (Layout).

**Erlaubte Icons:** `quiz, public, history_edu, science, sports_soccer, movie, music_note, menu_book, palette, pets, restaurant, computer, flag, calculate, theater_comedy, star`.

### 4.4 Duplikate

`normalize(text)`: Kleinbuchstaben, Umlaute → ae/oe/ue/ss, Satzzeichen und Mehrfach-Leerzeichen entfernen, trimmen.
Fingerprint einer Frage = `sha1(normalize(question) + "|" + normalize(correct))`.
- Beim **Import**: Duplikate innerhalb des Sets entfernen (Warnung mit Anzahl).
- Beim **Spielen**: `QuestionPool` kombiniert alle aktiven Sets aller Spieler, Kategorien mit gleichem normalisiertem Namen werden zusammengeführt, Fragen per Fingerprint dedupliziert.

### 4.5 Speicherorte

- Default-Set: `assets/sets/default_de.json` (nur lesend). Sein `enabled`-Status in `shared_preferences` (`set_enabled_default`).
- Eigene Sets: `<appDocuments>/sets/<id>.json` (internes Format, siehe 4.1 `toJson`).
- Verlauf: `<appDocuments>/history.json` (Liste von `MatchRecord`, neueste zuerst, max. 200 Einträge).
- Einstellungen: `shared_preferences` (zuletzt genutzte Spielernamen, Zeitlimit, Ton an/aus).

---

## 5. Spielregeln (Basismodus „Klassisch“)

1. **Kategorie wählen:** Spieler A sieht 4 zufällige Kategorien aus dem Pool (nur Kategorien mit ≥ 5 Fragen) und wählt eine. Diese gilt für beide.
2. **Gegnerfrage wählen:** Jeder Spieler wählt für den **Gegner** eine Frage aus 4 zufälligen Fragen der Kategorie (Fragetext sichtbar, Antworten nicht). Name im UI: **„Gegnerfrage“** mit eigenem Symbol (z. B. ⚡ / Material `bolt`) und goldener Kennzeichnung. *(Name ist Arbeitstitel, Alternativen: „Fallenfrage“, „Gegnerfrage“.)*
3. **Fragen:** Jeder Spieler erhält 4 zufällige Fragen der Kategorie + die vom Gegner gewählte Gegnerfrage = 5 Fragen. Die 4 Zufallsfragen eines Spielers enthalten nie die Gegnerfrage, die er selbst bekommt. Beide Spieler bekommen **dieselben 4 Zufallsfragen** (fairer Vergleich); nur die Gegnerfrage unterscheidet sich. Reihenfolge: 4 Zufallsfragen, Gegnerfrage zuletzt (Spannung).
4. **Antworten:** 4 Antworten gemischt, Zeitlimit 20 s pro Frage (einstellbar 10/20/30/aus). Nach Antwort kurzes Feedback (grün/rot, richtige Antwort markiert), Weiter-Button.
5. **Punkte:** 1 Punkt pro richtiger Antwort; Gegnerfrage richtig = 2 Punkte (Anreiz, schwere Joker zu wählen). Gleichstand → wer weniger Gesamtzeit brauchte, gewinnt; sonst Unentschieden.
6. **Auswertung:** Gewinner, Punkte, richtig/falsch je Spieler, Durchschnittszeit, Joker-Erfolg. Button „Fragen ansehen“ → Liste aller Fragen beider Spieler mit gezeigter Antwortreihenfolge, richtiger Antwort, gewählter Antwort, Erklärung.
7. **Verlauf:** Datum, Modus, Gegner, richtig/falsch je Spieler, Sieger.

Alle Zahlen (5 Fragen, 4 Kategorien, 4 Joker-Optionen, Punkte) stehen in `MatchConfig` mit Standardwerten, damit spätere Modi sie ändern können.

---

## 6. Screens & Navigation

```
/                      Home (Logo, „Spielen“, „Fragen-Sets“, „Verlauf“, Zahnrad → Einstellungen)
/play                  Modus wählen: Einzelspieler · Lokal · Duell · Party (nicht fertige Modi: „Bald verfügbar“)
/play/local/setup      Spielernamen (2), Set-Auswahl (Chips), Start
/play/local/category   Kategorie-Auswahl (4 Karten)
/play/local/joker      Gegnerfrage wählen (Übergabe-Hinweis davor)
/play/local/handover   „Gib das Handy an <Name>“ (verdeckt, Tippen zum Fortfahren)
/play/local/question   Frage + 4 Antworten + Timer + Fortschritt (1/5)
/play/result           Auswertung
/play/result/review    Fragen ansehen (Tabs je Spieler)
/history               Verlauf (Liste) + Kopf mit Statistik (Spiele, Siege, Quote)
/sets                  Liste aller Sets (Default oben, Schalter aktiv/inaktiv, Wischen zum Löschen außer Default)
/sets/:id              Set-Details: Kategorien, Anzahl Fragen, Umbenennen, Löschen
/sets/import           Import: „Prompt kopieren“ → Anleitung → JSON einfügen oder Datei wählen → Vorschau → Speichern
/settings              Zeitlimit, Ton, Haptik, Info/Version
(Schritt 4) /play/duel/lobby, /play/party/lobby
```

**Design-Leitlinien („edel & simpel“):**
- Dunkles Grundthema (tiefes Nachtblau `#0E1424`), Akzent Gold `#E3B65B` (Joker, Highlights), Sekundär Türkis `#3CC8B4` (richtig), gedämpftes Korallrot `#E5636B` (falsch). Helles Thema optional später.
- Großzügige Abstände (8er-Raster), Karten mit 20 px Radius, sanfte Schatten, eine Primäraktion pro Screen, große Tippflächen (≥ 56 px).
- Dezente Animationen (200–300 ms): Antwort-Feedback, Kartenauswahl, Punktezähler.
- Haptisches Feedback bei Antwort (richtig: leicht, falsch: mittel).

**Logo/Icon-Konzept (entschieden 14.12.2026, Variante A „Blitz-Monogramm“):** Kräftiges, geometrisches „Q“ aus einem dicken Ring, der Q-Strich ist ein Blitz (Verweis auf die Gegnerfrage). App-Icon: nachtblaues Q auf goldener Fläche (leichter Verlauf). Wortmarke „Quizzy“ in *Sora* (ExtraBold). Vorlage: Mockup-Canvas „Quizzy Mockups“, Board „Logo A“. Wird in Task 1.7 als SVG umgesetzt.

---

## 7. Mehrspieler ohne Internet (Schritt 4) – Recherche & Entscheidung

**Kernproblem:** iOS und Android haben keine gemeinsame, offene Direktfunk-Technik. Apple nutzt *Multipeer Connectivity*, Android *Wi-Fi Direct / Nearby*. Stand der Flutter-Plugins (Dez. 2026):

| Plugin | Technik | iOS ↔ Android? | Bewertung |
|---|---|---|---|
| `nearby_service` | Android Wi-Fi Direct, iOS Multipeer | **Nein** (laut Doku nur Android↔Android, iOS↔iOS) | Nur als Fallback für gleiche Plattform |
| `flutter_nearby_connections(_plus)` | Android Nearby, iOS Multipeer | Nein | wie oben, teils veraltet |
| `nearby_cross` 1.0.2 (Aug. 2024) | Google Nearby Connections auf beiden Plattformen | **Ja, laut Beschreibung** | Einziger echter Cross-Plattform-Kandidat; iOS-Setup aufwendig (Swift Package in Xcode), wenig verbreitet → **Risiko, muss im Spike getestet werden** |
| Lokales Netzwerk (eigene TCP-Sockets, `dart:io`) | WLAN oder **Hotspot** eines Handys | **Ja** | Kein Plugin-Risiko, beliebig viele Spieler, funktioniert ohne Internet. Einschränkung: Alle müssen im selben WLAN/Hotspot sein |

**Entscheidung (zweistufig):**
1. **Transport A – „Lokales Netzwerk“ (zuerst, zuverlässig):** Ein Gerät ist *Host* (TCP-Server auf Port 47474), die anderen verbinden sich. Entdeckung per UDP-Broadcast im Netz; zusätzlich **QR-Code** mit `ip:port` als Rückfall. Funktioniert im gleichen WLAN, im Hotspot eines Handys (auch ohne mobile Daten) und unterwegs. Unterstützt 2–8 Spieler (Party).
   - *Einschränkung Flugzeug:* Android kann einen lokalen Hotspot auch im Flugmodus öffnen (WLAN wieder einschalten). iPhones können im Flugmodus i. d. R. **keinen** Hotspot öffnen → im Flugzeug sollte ein Android-Gerät Hotspot sein, oder Bord-WLAN wird genutzt (dort funktioniert es ohne gebuchtes Internet oft, aber nicht garantiert, da Geräte im Bord-WLAN teils isoliert sind).
   - iOS braucht die Berechtigung „Lokales Netzwerk“ (`NSLocalNetworkUsageDescription`, `NSBonjourServices`).
2. **Transport B – „Direkt (Nearby)“ (Spike, danach entscheiden):** `nearby_cross` testen. Wenn iOS↔Android auf den Testgeräten ohne WLAN stabil läuft → als bevorzugte Option „Direkt verbinden“ anbieten (kein Hotspot nötig). Wenn nicht → nur Transport A ausliefern.

**Protokoll (transportunabhängig):** JSON-Nachrichten, eine pro Zeile, mit `type`, `matchId`, `seq`, `payload`.
`hello`, `welcome` (mit Sitzungs-Token), `lobby_state`, `sets_summary` (nur Kategorien, Anzahl und kurze Fingerprints, keine Fragetexte), `questions_request` / `questions_supply` (Host holt nur die ausgewählten Fragen), `match_package` (alle Fragen eines Matches auf einmal), `start_match`, `category_chosen`, `joker_chosen`, `answer` (Frage-ID, Antwort-Index, Zeit), `match_result`, `resume` / `state_snapshot` (Wiederverbinden), `ping/pong`, `bye`. Details in Abschnitt 7.1.
**Host ist autoritativ:** Er kombiniert die Sets aller Spieler (Dedupe per Fingerprint, Abschnitt 4.4), würfelt Kategorien/Fragen und verteilt den fertigen Fragenkatalog. Clients senden nur ihre Antworten. Antworten werden erst nach Abschluss aller Spieler aufgedeckt (kein Schummeln durch Abwarten).

### 7.1 Wenig Datenverkehr und robuste Verbindung (Stand 14.12.2026, Vorgabe des Nutzers)

**Grundsatz:** Der Host teilt nur, was gerade nötig ist. Ganze Sets werden nie übertragen. Zu Beginn eines Matches lädt jeder Client einmal alle Fragen dieses Matches. Danach laufen nur noch kleine Nachrichten (IDs, Antwort-Indizes, Zeiten), damit das Spiel flüssig bleibt, auch bei schwacher Verbindung.

**Ablauf der Daten:**
1. **Lobby:** Jeder Client schickt `sets_summary`: Kategorien mit Fragenanzahl und kurze Fingerprints (8 Byte je Frage). Bei 1.000 Fragen sind das etwa 10 KB, keine Fragetexte.
2. **Auswahl:** Der Host kombiniert die Zusammenfassungen, entfernt Duplikate über die Fingerprints und würfelt Kategorien und Fragen aus. Fehlen ihm Fragetexte aus den Sets eines Clients, fordert er nur genau diese Fragen an (`questions_request` → `questions_supply`).
3. **Vorladen:** Vor der ersten Frage bekommt jeder Client ein `match_package` mit allen Fragen, die er in diesem Match sehen kann: die gemeinsamen Zufallsfragen, die Gegnerfrage-Kandidaten und Erklärungen. Das sind wenige KB. Das Spiel startet erst, wenn alle Clients das Paket bestätigt haben („Lädt …“).
4. **Spielen:** Ab jetzt nur IDs: `category_chosen`, `joker_chosen` (Frage-ID), `answer` (Frage-ID, Antwort-Index, Zeit). Jeder Client wertet seine Antworten lokal aus und kann auch ohne Verbindung weiterspielen.
5. **Ergebnis:** Der Host prüft die Antworten gegen das Paket und schickt `match_result` (Punkte, Zeiten). Die Fragen-Übersicht baut jeder Client aus seinem Paket, nichts wird erneut übertragen.

**Wiederverbinden (robust):**
- Beim Beitritt bekommt jeder Spieler ein Sitzungs-Token (`welcome`). Clients merken es sich (App: Speicher, Browser: `localStorage`).
- Bricht die Verbindung ab (WLAN-Wechsel, Bildschirm gesperrt, App im Hintergrund), versucht der Client automatisch neu zu verbinden: sofort, dann mit wachsendem Abstand bis 5 s, insgesamt bis zu 2 Minuten. Im Browser zusätzlich sofort, sobald die Seite wieder sichtbar ist.
- Der Host hält den Platz frei und zeigt „Lena verbindet sich neu …“. Die anderen spielen weiter.
- Beim Wiederverbinden schickt der Client `resume` (Token, letzte empfangene Nachrichtennummer). Der Host antwortet mit `state_snapshot` (aktuelle Phase, schon empfangene Antworten) und fehlenden Nachrichten.
- Antworten, die offline gegeben wurden, schickt der Client danach nach. Sie sind über die Frage-ID eindeutig, doppelt gesendete Antworten zählen nur einmal.
- Der Host speichert den Match-Zustand laufend auf dem Gerät. Startet die Host-App neu, öffnet sie das Match wieder, und die Clients verbinden sich von selbst.
- Nach 2 Minuten ohne Rückkehr fragt der Host: „Warten“ oder „Ohne Lena weiterspielen“.

**Duell vs. Party:**
- *Duell* (2 Spieler, 2 Geräte): Regeln wie Abschnitt 5, beide spielen gleichzeitig.
- *Party* (3–8 Spieler): Host wählt Kategorie (oder Abstimmung), Gegnerfragen rotieren (jeder wählt für den nächsten Spieler im Kreis), Rangliste am Ende.

---

## 8. KI-Prompt (zum Kopieren in der App)

Wird in `lib/features/sets/prompt_text.dart` als Konstante abgelegt. Platzhalter in `{{…}}` füllt der Nutzer im Chat aus (oder die App setzt sie aus einem kleinen Formular: Thema, Anzahl Kategorien, Fragen je Kategorie, Schwierigkeit).

```text
Du bist ein Quiz-Autor. Erstelle ein Fragen-Set für die Quiz-App „Quizzy“.

THEMA: {{Thema, z. B. „Filme der 90er“}}
ANZAHL KATEGORIEN: {{z. B. 4}}
FRAGEN PRO KATEGORIE: {{mindestens 5, empfohlen 12}}
SCHWIERIGKEIT: {{leicht / gemischt / schwer}}
SPRACHE: Deutsch

REGELN:
- Jede Frage hat genau 1 richtige und genau 3 falsche Antworten.
- Falsche Antworten müssen plausibel sein, gleicher Typ und ähnliche Länge wie die richtige.
- Antworten höchstens 60 Zeichen, Fragen höchstens 200 Zeichen.
- Keine Fragen, deren Antwort sich schnell ändert (aktuelle Rekorde, Amtsinhaber usw.), außer mit Jahresangabe.
- Nur Fakten, bei denen du dir sicher bist. Keine doppelten Fragen.
- "difficulty": 1 = leicht, 2 = mittel, 3 = schwer.
- "icon" ist genau einer dieser Werte: quiz, public, history_edu, science, sports_soccer, movie, music_note, menu_book, palette, pets, restaurant, computer, flag, calculate, theater_comedy, star
- "explanation" ist ein kurzer Satz mit Hintergrundinfo (optional, aber erwünscht).

AUSGABE:
Gib AUSSCHLIESSLICH gültiges JSON aus, ohne Erklärtext davor oder danach, ohne Kommentare, in genau dieser Struktur:

{
  "format": "quizzy-set",
  "version": 1,
  "name": "<Name des Sets, max. 40 Zeichen>",
  "description": "<ein Satz>",
  "language": "de",
  "categories": [
    {
      "name": "<Kategoriename, max. 30 Zeichen>",
      "icon": "<icon>",
      "questions": [
        {
          "question": "<Frage>",
          "correct": "<richtige Antwort>",
          "wrong": ["<falsch 1>", "<falsch 2>", "<falsch 3>"],
          "explanation": "<kurzer Satz>",
          "difficulty": 2
        }
      ]
    }
  ]
}

Wenn die Ausgabe zu lang wird, erstelle lieber weniger Fragen, aber immer vollständiges, gültiges JSON.
```

**Import-Robustheit:** Der Importer entfernt vor dem Parsen Markdown-Codezäune (```json … ```) und Text vor der ersten `{` bzw. nach der letzten `}` – Chat-KIs halten sich nicht immer an „nur JSON“.

---

## 9. Aufgaben je Schritt

Format je Task: **Ziel · Dateien · Umsetzung · Akzeptanzkriterien (AK)**. Tasks innerhalb eines Schritts in der angegebenen Reihenfolge abarbeiten; Abhängigkeiten stehen dabei.

### Schritt 1 – Konzept & Grundgerüst

**1.1 Flutter-Projekt anlegen**
- Ziel: Lauffähiges Grundprojekt.
- Umsetzung: `flutter create --org de.dmnkels --project-name quizzy --platforms ios,android .`; `pubspec.yaml` mit Paketen aus Abschnitt 3 (ohne Schritt-4-Pakete); `analysis_options.yaml` mit `flutter_lints` + `prefer_const_constructors`, `always_declare_return_types`; Ordnerstruktur aus Abschnitt 2 mit `.gitkeep`; App-Name „Quizzy“ (Android `android:label`, iOS `CFBundleDisplayName`); Hochformat erzwingen.
- AK: `flutter analyze` sauber; `flutter test` läuft (ein Platzhaltertest); App startet auf Android-Emulator mit leerem Home-Screen „Quizzy“.

**1.2 CI (GitHub Actions)**
- Ziel: Jeder PR wird automatisch geprüft, Android-APK wird gebaut.
- Dateien: `.github/workflows/ci.yml`.
- Umsetzung: Job auf `ubuntu-latest`: `subosito/flutter-action` (stable), `flutter pub get`, `dart format --set-exit-if-changed .`, `flutter analyze`, `flutter test`, `flutter build apk --debug`; APK als Artefakt hochladen (`quizzy-debug.apk`).
- AK: Workflow läuft bei Push/PR grün; APK ist im Actions-Lauf herunterladbar.

**1.3 Theme & Design-Tokens**
- Dateien: `lib/core/theme/colors.dart`, `typography.dart`, `spacing.dart`, `app_theme.dart`, `assets/fonts/*`.
- Umsetzung: Farben aus Abschnitt 6 als `AppColors`; Schriften Inter + Sora als Assets eingebunden (OFL-Lizenzdatei mitliefern); `AppSpacing` (4, 8, 16, 24, 32, 48); `AppRadius` (12, 20); `AppTheme.dark()` mit Material 3, `ColorScheme` aus Tokens, gestylte `FilledButton`, `Card`, `AppBar`, `InputDecoration`.
- AK: Home-Screen nutzt Theme; keine Hex-Werte außerhalb `colors.dart` (Grep-Check); Widget-Test prüft, dass `AppTheme.dark().colorScheme.primary == AppColors.gold`.

**1.4 Strings & Basis-Widgets**
- Dateien: `lib/core/strings.dart`, `lib/core/widgets/primary_button.dart`, `secondary_button.dart`, `app_card.dart`, `answer_tile.dart`, `section_header.dart`, `joker_badge.dart`.
- Umsetzung: `AnswerTile` mit Zuständen `idle, selected, correct, wrong, revealedCorrect`; `JokerBadge` (Blitz-Icon + „Gegnerfrage“, gold).
- AK: Widget-Tests für jeden `AnswerTile`-Zustand (richtige Farbe/Icon); alle Texte aus `S`.

**1.5 Datenmodelle**
- Dateien: `lib/data/models/*.dart` gemäß 4.1; `lib/core/utils/text_normalize.dart` (4.4).
- Umsetzung: Handgeschriebenes `fromJson/toJson`, `copyWith`, `==/hashCode`. `Question.fingerprint` als Getter.
- AK: Unit-Tests: Roundtrip `toJson → fromJson` ist gleich; `normalize("Ä-Bär?!  ")== "ae baer"`; zwei Fragen mit unterschiedlicher Groß-/Kleinschreibung haben gleichen Fingerprint.

**1.6 Default-Set erstellen**
- Datei: `assets/sets/default_de.json` im **Import-Format** (4.2).
- Umsetzung: 16 Kategorien × 15 Fragen = 240 Fragen (rund 45 % leicht, 37 % mittel, 17 % schwer, Schwierigkeit je Frage), Deutsch, mit Erklärung. Erste 8: Geografie, Geschichte, Wissenschaft & Natur, Sport, Film & Serien, Musik, Essen & Trinken, Technik & Internet. Dazu: Literatur, Kunst, Tierwelt, Mathe & Logik, Politik, Weltall, Allgemeinwissen, Theater & Comedy. Nur zeitlose Fakten.
- AK: Datei besteht den `SetValidator` (Task 1.9) ohne Fehler und Warnungen; keine Duplikate; jede Kategorie ≥ 15 Fragen.

**1.7 Logo, App-Icon, Splash**
- Dateien: `assets/branding/logo.svg`, `logo_wordmark.svg`, `icon_1024.png`, `icon_foreground.png`; `docs/DESIGN.md`; Konfiguration `flutter_launcher_icons` + `flutter_native_splash` in `pubspec.yaml`.
- Umsetzung: Logo nach Konzept in Abschnitt 6 als SVG; PNGs daraus exportieren (1024 px, Adaptive-Icon-Vordergrund mit Sicherheitsrand); Icons + Splash generieren.
- AK: App zeigt eigenes Icon auf Android & iOS; Splash in Nachtblau mit Logo; Home-Screen zeigt SVG-Logo; DESIGN.md beschreibt Farben, Schriften, Logo-Verwendung.

**1.8 JsonFileStore & SetRepository (lesend)**
- Dateien: `lib/data/storage/json_file_store.dart`, `lib/data/repositories/set_repository.dart`.
- Umsetzung: `JsonFileStore` (read/write/delete/list im App-Dokumentenordner, Basisordner injizierbar für Tests). `SetRepository.loadAll()` liefert Default-Set (aus Asset, über Importer-Konvertierung) + eigene Sets; `setEnabled(id, bool)`; Riverpod-Provider `setRepositoryProvider`, `setsProvider`.
- AK: Unit-Tests mit temporärem Ordner; Default-Set wird geladen, `isDefault == true`, `enabled` standardmäßig true und umschaltbar (persistiert).

**1.9 SetValidator & SetImporter**
- Dateien: `lib/data/import/set_validator.dart`, `set_importer.dart`.
- Umsetzung: Regeln aus 4.3; `SetImporter.parse(String raw)` säubert Codezäune/Vor- und Nachtext (Abschnitt 8), validiert, konvertiert ins interne Modell, dedupliziert.
- AK: Tests für jede Regel (gültig, fehlendes Feld, 2 falsche Antworten, doppelte Antworten, Kategorie mit 4 Fragen, unbekanntes Icon → Warnung, JSON in ```-Block, Text vor JSON).

**1.10 Navigation & Home**
- Dateien: `lib/core/router.dart`, `lib/features/home/home_screen.dart`, Platzhalter-Screens für alle Routen aus Abschnitt 6.
- AK: Alle Routen erreichbar; Zurück-Navigation funktioniert; Home zeigt Logo + 3 Buttons + Einstellungen.

**Abnahme Schritt 1:** APK aus CI installieren → App mit Icon/Splash startet, Home sieht „edel“ aus, Buttons führen zu Platzhaltern.

### Schritt 2 – Lokaler Modus (ein Gerät, 2 Spieler)

**2.1 QuestionPool**
- Datei: `lib/domain/pool/question_pool.dart`.
- Umsetzung: `QuestionPool.fromSets(List<QuestionSet>)`: nur aktive Sets, Kategorien nach normalisiertem Namen zusammenführen, Fragen per Fingerprint deduplizieren; `playableCategories(minQuestions)`.
- AK: Tests: zwei Sets mit gleicher Kategorie „Geografie“/„geografie“ → eine Kategorie; doppelte Frage erscheint einmal; deaktiviertes Set fließt nicht ein.

**2.2 MatchConfig & MatchState**
- Dateien: `lib/domain/match/match_config.dart`, `match_state.dart`.
- Umsetzung: Config-Werte aus Abschnitt 5; `MatchPhase`-Enum (Abschnitt 1); `MatchState` unveränderlich mit Spielern, Kategorie, Fragen je Spieler, Joker-Zuordnung, Antworten, aktuellem Spieler/Index.
- AK: Kompiliert, Unit-Test für `copyWith` und Standardwerte.

**2.3 MatchEngine**
- Datei: `lib/domain/match/match_engine.dart`.
- Umsetzung: Reine Funktionen mit injizierbarem `Random` (deterministische Tests): `categoryOptions()`, `jokerOptions(forPlayer)`, `buildQuestions()` (Regeln Abschnitt 5.3), `answer(questionIndex, chosenIndex, timeMs)`, `nextPhase()`. Antworten mischen und `shownAnswers/correctIndex` festhalten.
- AK: Tests mit festem Seed: 4 unterschiedliche Kategorien; 4 Joker-Optionen ohne Überschneidung mit den gemeinsamen 4 Fragen; jeder Spieler hat 5 Fragen, die letzte ist `isJoker`; Phasenfolge exakt wie Abschnitt 1.

**2.4 Scoring**
- Datei: `lib/domain/match/scoring.dart`.
- AK: Tests: Joker richtig = 2 Punkte; Gleichstand → schnellerer gewinnt; exakt gleich → Unentschieden; Zeitüberschreitung = falsch.

**2.5 LocalMatchController**
- Datei: `lib/features/local_match/local_match_controller.dart` (Riverpod `Notifier<MatchState>`).
- Umsetzung: verbindet Engine mit UI, Timer-Logik (Ticker, pausiert bei App im Hintergrund), Abbruch-Funktion.
- AK: Controller-Tests mit `ProviderContainer` durchlaufen ein komplettes Match.

**2.6 Setup-Screen**
- Umsetzung: 2 Namensfelder (vorbelegt mit zuletzt genutzten Namen), Set-Auswahl als Chips (Standard: alle aktiven), Hinweis, wenn < 4 spielbare Kategorien; Start-Button.
- AK: Leere Namen → Start deaktiviert; Namen werden gespeichert; Widget-Test.

**2.7 Kategorie- & Joker-Screens**
- Umsetzung: 4 Kategorie-Karten mit Icon und Name; Joker-Screen zeigt „<Name>, wähle eine Gegnerfrage für <Gegner>“, 4 Fragetexte, `JokerBadge`; davor Übergabe-Screen.
- AK: Auswahl führt zur nächsten Phase; Widget-Tests.

**2.8 Übergabe-Screen**
- Umsetzung: Vollflächig, „Gib das Handy an <Name>“, Tippen zum Starten; keine Infos über Antworten des Vorgängers.
- AK: Wird vor jedem Spielerwechsel gezeigt.

**2.9 Frage-Screen**
- Umsetzung: Fortschritt (1/5), Kategorie, Timer-Balken, Frage, 4 `AnswerTile`s; Gegnerfrage mit goldenem Rahmen + Badge; nach Antwort Feedback + „Weiter“; Haptik.
- AK: Timer läuft ab → als falsch gewertet, richtige Antwort wird gezeigt; Doppeltipp verhindert; Widget-Test.

**2.10 Ergebnis-Screen**
- Umsetzung: Gewinner groß, Punkte animiert hochzählend, je Spieler richtig/falsch, Ø-Zeit, Joker-Ergebnis; Buttons „Fragen ansehen“, „Revanche“, „Zum Menü“.
- AK: Revanche startet neues Match mit gleichen Spielern/Sets; Werte stimmen mit Scoring überein.

**2.11 Review-Screen**
- Umsetzung: Tabs je Spieler; je Frage: Text, alle 4 Antworten in gezeigter Reihenfolge, richtige grün, gewählte (falls falsch) rot, Joker-Badge, Erklärung.
- AK: Zeigt beide Spieler; „Zeit abgelaufen“ wird angezeigt, wenn keine Antwort.

**2.12 Verlauf**
- Dateien: `lib/data/repositories/history_repository.dart`, `lib/features/history/history_screen.dart`.
- Umsetzung: Match-Ende speichert `MatchRecord`; Liste neueste zuerst (Datum, Modus-Icon, Gegner, Ergebnis „4:3“, Sieg/Niederlage aus Sicht des zuerst eingetragenen Spielers); Kopf: Anzahl Spiele, Siege je Name, Trefferquote; „Verlauf löschen“ mit Bestätigung.
- AK: Repository-Tests (speichern, laden, Limit 200); leerer Zustand mit freundlichem Text.

**2.13 Einstellungen**
- Umsetzung: Zeitlimit (10/20/30/aus), Ton, Haptik, App-Version.
- AK: Werte persistiert und im Match berücksichtigt.

**Abnahme Schritt 2:** Zwei Personen spielen ein komplettes Match auf einem Handy, sehen Auswertung + Review, Match erscheint im Verlauf.

### Schritt 3 – Eigene Sets

**3.1 Prompt-Screen**
- Umsetzung: Kleines Formular (Thema, Anzahl Kategorien 1–8, Fragen je Kategorie 5–50, Schwierigkeit) → setzt Platzhalter im Prompt (Abschnitt 8); „Prompt kopieren“ (Zwischenablage + Snackbar); 3-Schritte-Anleitung („1. Kopieren 2. In ChatGPT/Claude/Gemini einfügen 3. Antwort kopieren und hier einfügen“).
- AK: Kopierter Text enthält ausgefüllte Werte; Widget-Test.

**3.2 Import-Screen**
- Umsetzung: Großes Textfeld „JSON einfügen“ + Button „Aus Zwischenablage einfügen“ + „Datei wählen“ (`file_picker`, `.json`/`.txt`); „Prüfen“ → Vorschau (Name editierbar, Kategorien mit Fragenanzahl, Warnungen gelb, Fehler rot) → „Set speichern“.
- AK: Fehlerhafte Eingabe zeigt verständliche deutsche Meldung; gültige Eingabe wird gespeichert und erscheint in `/sets`.

**3.3 SetRepository schreibend**
- Umsetzung: `save(set)`, `rename(id, name)`, `delete(id)` (wirft bei `isDefault`), Namenskonflikt → automatisch „(2)“ anhängen.
- AK: Tests: Default nicht löschbar; Umbenennen persistiert.

**3.4 Set-Liste & Detail**
- Umsetzung: Liste mit Schalter aktiv/inaktiv, Fragenanzahl, Default mit Schloss-Symbol; Wischen/Menü zum Löschen (Bestätigungsdialog); Detail: Kategorien + Fragenanzahl, Umbenennen, Löschen, „Fragen ansehen“ (einfache Liste).
- AK: Mindestens ein Set muss aktiv bleiben (letztes nicht deaktivierbar, Hinweis); Widget-Tests.

**3.5 Set-Auswahl beim Spielen**
- Umsetzung: Setup-Screen (2.6) nutzt die aktiven Sets als Vorauswahl; Spieler kann einzelne für dieses Match abwählen; Pool wird dedupliziert (2.1).
- AK: Match mit nur eigenem Set funktioniert; Anzeige „X Fragen in Y Kategorien“.

**3.6 Set exportieren/teilen (klein)**
- Umsetzung: In Set-Detail „Als JSON kopieren“ (Import-Format), damit Sets zwischen Geräten per Messenger geteilt werden können.
- AK: Export → Import ergibt identisches Set (Test).

**Abnahme Schritt 3:** Prompt kopieren → in externer KI ausführen → Antwort einfügen → Set gespeichert → Match nur mit diesem Set spielen.

### Schritt 4 – Duell & Party offline

**4.0 (entfällt, siehe Entscheidung in Abschnitt 12)**
- Umsetzung: Mini-Demo-App im Branch `spike/nearby`: (a) TCP über Hotspot, (b) `nearby_cross` iOS↔Android ohne WLAN.
- AK: Ergebnis-Tabelle in `docs/NETWORK_SPIKE.md` (verbindet? Latenz? Abbrüche? Setup-Aufwand), Entscheidung ob Transport B ausgeliefert wird.

**4.1 Transport-Schnittstelle & Protokoll**
- Dateien: `lib/features/multiplayer/transport/transport.dart`, `protocol.dart`.
- Umsetzung: `abstract class Transport { Stream<PeerEvent> events; Future<void> host(); Future<void> join(PeerAddress); void send(String peerId, Message m); void broadcast(Message m); Future<void> close(); }`; `Message`-Typen aus Abschnitt 7 mit `toJson/fromJson`; `FakeTransport` für Tests (In-Memory).
- AK: Unit-Tests für (De-)Serialisierung aller Nachrichtentypen.

**4.2 LanTransport**
- Umsetzung: TCP-Server/Client (`dart:io`), Zeilen-basiertes JSON, Heartbeat (ping alle 3 s, Timeout 10 s), UDP-Broadcast-Discovery (Port 47475) mit Host-Name + Spielerzahl; iOS-Info.plist-Einträge, Android-Permissions (`INTERNET`, `ACCESS_WIFI_STATE`, `CHANGE_WIFI_MULTICAST_STATE`).
- AK: Integrationstest mit zwei `LanTransport`-Instanzen über `localhost`.

**4.3 Lobby (Host & Beitreten)**
- Umsetzung: „Spiel erstellen“ (zeigt QR-Code + Liste verbundener Spieler) / „Spiel beitreten“ (gefundene Hosts automatisch, oder QR scannen); Hinweistext zu Hotspot/Flugmodus (Abschnitt 7).
- AK: Zwei Geräte im selben WLAN finden sich und erscheinen gegenseitig in der Lobby.

**4.4 Set-Abgleich**
- Umsetzung: Nach Abschnitt 7.1. Jeder Spieler wählt seine Sets; Clients senden nur `sets_summary`; Host kombiniert über Fingerprints (dedupliziert), zeigt „X Fragen aus Y Sets“, holt per `questions_request` nur benötigte Fragetexte und verteilt vor Spielstart ein `match_package`.
- AK: Test mit `FakeTransport`: zwei Spieler mit überlappenden Sets → keine Duplikate; kein ganzes Set wird übertragen (Test prüft Nachrichtengröße); Spiel startet erst nach Bestätigung des Pakets durch alle Clients.

**4.5 NetworkMatchController (Duell)**
- Umsetzung: Nutzt `MatchEngine` auf dem Host; Clients bekommen Kategorien/Fragen; beide antworten parallel; Ergebnis erst wenn beide fertig („Warte auf <Name>…“).
- AK: Komplettes Duell über `FakeTransport` im Test; danach auf zwei Geräten.

**4.6 Party (3–8 Spieler)**
- Umsetzung: Joker-Rotation, Rangliste, Verlauf speichert alle Teilnehmer.
- AK: Test mit 4 Fake-Spielern; Rangliste korrekt.

**4.7 Verbindungsabbrüche**
- Umsetzung: Nach Abschnitt 7.1: Sitzungs-Token, automatisches Wiederverbinden bis 2 Minuten, `resume`/`state_snapshot`, offline gegebene Antworten werden nachgereicht (idempotent über Frage-ID), Host speichert Match-Zustand und kann nach Neustart fortsetzen. Erst nach 2 Minuten fragt der Host „Warten“ oder „Ohne <Name> weiterspielen“.
- AK: Tests mit `FakeTransport`: Abbruch mitten in der Fragerunde, Client antwortet offline weiter, verbindet neu, Ergebnis stimmt; doppelte Antwort zählt einmal; Host-Neustart setzt das Match fort.

**4.8 (entfällt)**  mit `nearby_cross` hinter derselben Schnittstelle; Auswahl in der Lobby „Direkt“ / „WLAN/Hotspot“.

**4.9 Einzelspieler** (klein, nutzt Engine): 10 Fragen, Highscore je Kategorie im Verlauf.

**Stand Spielerzahl und Regel (16.12.2026):** Auswahl in zwei Schritten: erst Spielerzahl (Solo, Lokal, Duell, Party), dann Regel (Klassisch, Blitzrunde, Survival). Blitzrunde und Survival laufen solo und lokal zu zweit (Übergabe zwischen den Läufen, beide bekommen dieselben Fragen). Im Netzwerk noch „Bald verfügbar“. Blitzrunde: 60 Sekunden, richtig +1, falsch −1, Uhr pausiert im Hintergrund. Survival: bis zur ersten falschen Antwort. Verlauf speichert Spielerzahl (`mode`) und Regel (`rule`), Bestwerte je Regel bzw. Kategorie. Regeln in `lib/domain/solo/`, Tests in `test/domain/solo_engine_test.dart` und `test/features/solo/`.

**Abnahme Schritt 4:** Zwei Handys (iOS + Android) spielen ein Duell über Hotspot ohne Internet; Party mit 3 Geräten.

**Stand (16.12.2026):** Umgesetzt sind 4.1 bis 4.7 sowie 4.2b, 4.2c und 4.3b, jeweils mit Tests (`test/features/multiplayer/`).
- Adresserkennung: Der Host kündigt sein Spiel per UDP-Broadcast (Port 47475) an, die Beitrittsseite listet es auf. Das Netz wird als /24 angenommen.
- Ports: TCP 47474 (App), UDP 47475 (Ankündigung), HTTP/WebSocket 47480 (Browser-Beitritt).
- Browser-Beitritt: Der Host zeigt einen QR-Code mit dem Link `http://<IP>:47480/`. Die Seite liegt in `assets/web/` und spricht dasselbe Protokoll.
- Wiederverbinden: Jeder Spieler bekommt ein geheimes Token. Beide Seiten pingen alle 3 s, nach 10 s Stille gilt die Verbindung als weg. Die App versucht es bis zu 10 Minuten und sofort, wenn sie wieder in den Vordergrund kommt. Sie hört dabei auf die Ankündigung des Hosts und findet ihn auch unter einer neuen IP. Antworten, die offline gegeben wurden, gehen nach dem Wiederverbinden nach. In der Lobby wird der Platz beim Abbruch frei und neu vergeben.
- Browser (iPhone): Das Token liegt im `localStorage` je Host. Der Platz bleibt nach Neuladen, nach einem von Safari verworfenen Tab und nach erneutem Scannen. Nach Entsperren, Tab-Wechsel oder Netzwechsel prüft die Seite die Verbindung sofort und baut sie bei Bedarf neu auf. Eine Verbindung ohne Ping vom Host gilt nach 10 s als tot.
- Rückfrage: Ist ein Spieler 2 Minuten weg (oder hat das Spiel verlassen), fragt der Host „Weiter warten“ oder „Ohne <Name> weiter“. Während der Fragen zählen die offenen Fragen dann als nicht beantwortet. Vorher verlässt der Spieler das Spiel und die Runde wird neu aufgesetzt, wenn genug Spieler übrig sind.
- Host-Neustart: Der Host speichert das laufende Spiel (`net/running_match.json`). Nach einem Neustart bietet der Beitritt-Screen „Spiel fortsetzen“ an (bis 30 Minuten). Die anderen verbinden sich mit ihrem Token automatisch wieder.
- Beendet der Host das Spiel, bekommen alle eine Meldung und hören auf, neu zu verbinden.
- Offen: nur noch der Test auf echten Geräten (siehe Checkliste unten).

**Gerätetest Schritt 4 (Checkliste):**
1. Android-Host öffnet den Hotspot, ein zweites Android-Handy findet das Spiel unter „Spiele in deinem Netz“ und spielt ein Duell.
2. Gleicher Test im Flugmodus mit eingeschaltetem WLAN-Hotspot.
3. Ein iPhone scannt den QR-Code mit der Kamera, öffnet Safari und spielt mit.
4. Während der Fragen das iPhone 30 Sekunden sperren, entsperren: Die Seite verbindet sich neu und das Spiel geht an derselben Stelle weiter.
5. Beim Android-Mitspieler WLAN kurz aus- und wieder einschalten: Das Spiel geht weiter.
6. Einen Mitspieler 2 Minuten offline lassen: Der Host bekommt die Rückfrage, „Ohne … weiter“ beendet die Runde korrekt.
7. Die App des Hosts während der Fragen schließen und neu öffnen, „Spiel fortsetzen“ tippen: Alle sind wieder im Spiel.

---

## 10. Vorschläge für weitere Spielmodi (nach Schritt 4)

| Modus | Idee | Aufwand |
|---|---|---|
| **Blitzrunde** | 60 Sekunden, so viele Fragen wie möglich, falsche Antwort = −1 | klein |
| **Survival** | Fragen bis zum ersten Fehler, Highscore | klein |
| **Wetteinsatz** | Vor jeder Frage 1–3 Punkte setzen (nach Kategorie, vor dem Fragetext) | mittel |
| **Turnier (Party)** | Mehrere Runden mit wechselnden Kategorien, Gesamtwertung | mittel |
| **Team-Modus (Party)** | 2 Teams, Team berät sich, ein Gerät pro Team | mittel |
| **Schätzfrage als Joker** | Zahlenfrage, wer näher dran ist gewinnt (neuer Fragetyp `estimate`) | mittel – braucht Formaterweiterung `version: 2` |

---

## 11. Testen auf echten Geräten (wichtig, da du nicht selbst programmierst)

- **Android:** Debug-APK aus jedem CI-Lauf herunterladen (Task 1.2) und auf dem Handy installieren („Unbekannte Quellen erlauben“). Kein Mac nötig.
- **iOS:** Apple erlaubt Installation nur signiert. Optionen: (a) Mac mit Xcode + kostenloser Apple-ID (App läuft 7 Tage), (b) Apple Developer Account (99 €/Jahr) + TestFlight über einen Cloud-Build-Dienst (z. B. Codemagic, hat kostenloses Kontingent). **Entscheidung offen:** kein Mac vorhanden. Weg siehe Abschnitt 12, Punkt 3. Vor Schritt 2 klären.

---

## 12. Entscheidungen (Stand 13.12.2026)

1. **Name der Gegnerfrage:** „Gegnerfrage“ (Badge zeigt „Gegnerfrage“). Code-Bezeichner bleiben `isJoker` usw.
2. **Doppelte Punkte:** Richtige Gegnerfrage = 2 Punkte. Bestätigt.
3. **iOS:** Vorerst kein natives iOS. iPhone-Spieler treten per Browser bei (siehe Abschnitt 13). Der iOS-Testweg für eine native App bleibt offen und wird später entschieden.
   - **Kostenlos:** Build auf einem Cloud-Mac (GitHub Actions macOS oder Codemagic), danach Installation per Sideloadly (Windows) mit kostenloser Apple-ID. Nachteile: App läuft nur 7 Tage, max. 3 Apps gleichzeitig pro Apple-ID, Neuinstallation nötig.
   - **Bequem:** Apple Developer Account (99 €/Jahr), Verteilung über TestFlight. Die App läuft dann ein Jahr.
   - Preise und Limits vor Schritt 1 erneut prüfen. Entscheidung offen.
4. **Design:** Dunkles Design als Standard. Bestätigt.
   - **Logo:** Variante A „Blitz-Monogramm“ (14.12.2026). Schrift für Logo und Überschriften: Sora statt Fraunces, Text weiter Inter.
   - **Animationen:** Gewünscht. Vorschläge als Mockups im Canvas, Umsetzung ab Schritt 2 (Antwort-Feedback, Punktezähler, Gegnerfrage-Enthüllung, Splash).
5. **Netzwerk:** Mehrspieler nur über lokales Netzwerk bzw. Hotspot (TCP + UDP-Discovery, QR-Code als Rückfall). Der Nearby-Spike (4.0) und der optionale NearbyTransport (4.8) entfallen.
   - **Datensparsam und robust (14.12.2026):** Nur nötige Daten übertragen, Fragen eines Matches zu Beginn vorladen, automatisches Wiederverbinden. Details in Abschnitt 7.1.
   - Flugzeug: Funktioniert, wenn ein Android-Gerät den Hotspot öffnet. iPhones öffnen im Flugmodus meist keinen Hotspot.

## 13. Option: Browser-Beitritt für iPhones (Stand 14.12.2026)

**Idee:** Ein Android-Gerät ist Host und startet im Hintergrund einen lokalen Webserver. Die iPhone-Spieler scannen einen QR-Code mit der Kamera-App, die Seite öffnet sich in Safari, und sie spielen ohne Installation. Kein App-Store, kein Mac, keine Apple-ID nötig.

**Machbarkeit: ja.**
- Host (Android): Die Flutter-App startet `HttpServer` aus `dart:io` auf Port 47474. Sie liefert die Web-Oberfläche aus `assets/web/` aus und öffnet einen WebSocket unter `/ws` für das Protokoll aus Abschnitt 7.
- QR-Code: enthält `http://<Host-IP>:47474/?room=<code>`. Die IP des Hosts steht im Hotspot-/WLAN-Netz fest.
- Client (iPhone, Safari): Eine einfache HTML/JS-Seite (kein Flutter Web, damit sie klein bleibt und ohne Build läuft). Sie zeigt Namenseingabe, Lobby, Fragen, Antworten und Auswertung.
- Offline: Funktioniert im Hotspot oder im lokalen WLAN ohne Internet, auch im Flugzeug, sofern der Android-Host den Hotspot öffnet.

**Einschränkungen (ehrlich):**
- Safari braucht eine Seite über `http`, nicht `https`. Das ist im lokalen Netz unproblematisch, bedeutet aber: kein Offline-Cache per Service Worker und kein Kamerazugriff über die Web-Seite (der QR-Scan läuft über die normale Kamera-App).
- iOS pausiert Browser-Tabs, sobald das Handy gesperrt wird oder die App wechselt. Die Verbindung bricht dann ab. Im Spiel muss der Spieler die Seite offen lassen. Das Reconnect aus Task 4.7 greift dann.
- Keine Push-Benachrichtigungen.
- Ob Safari im lokalen Netz ohne Zusatzabfrage funktioniert, testen wir im Spike (Task 4.0b). Nach aktuellem Stand sollte es klappen, ist aber nicht garantiert.

**Zusätzliche Tasks (Schritt 4):**
- **4.0b Spike Browser-Beitritt:** Minimaler `HttpServer` auf Android mit einer Testseite plus WebSocket-Echo. iPhone verbindet sich über QR-Code. AK: Seite lädt in Safari, Echo funktioniert, Flugmodus-Hotspot getestet. Ergebnis in `docs/NETWORK_SPIKE.md`.
- **4.2b Web-Client:** `assets/web/index.html`, `app.js`, `style.css`. Gleiches Protokoll wie 4.1. Responsive, dunkles Design, Texte auf Deutsch. AK: Alle Nachrichtentypen aus 4.1 werden verarbeitet; Test im Browser (Desktop) mit lokalem Server.
- **4.2c Host-Webserver:** Dart-Klasse `WebHost` in `lib/features/multiplayer/transport/web_host.dart`. Liefert `assets/web/`, öffnet `/ws`, gibt QR-URL aus. AK: Test mit zwei Verbindungen aus `dart:io`-Client.
- **4.3b QR-Anzeige:** In der Lobby des Hosts QR-Code und Klartext-URL zeigen. AK: Widget-Test, URL im QR entspricht der Host-IP.

**Konsequenz für den Plan:** Die Spieler-Geräte müssen nicht mehr die App installiert haben. Das macht die Mehrspieler-Funktion für iPhones unabhängig von einem iOS-Build. Der Host bleibt eine Android-App (APK aus CI, Task 1.2).
