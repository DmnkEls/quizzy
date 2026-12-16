<div align="center">

# Quizzy

**Das Quizduell für unterwegs – allein, zu zweit oder in der Gruppe.**

Quizzy ist eine Quiz-App für Android und iOS, gebaut mit Flutter. Spiele gegen Freunde über das lokale Netzwerk oder einen Hotspot, auch ohne Internet und sogar im Flugzeug.

[![Build](https://github.com/dmnkels/quizzy/actions/workflows/ci.yml/badge.svg)](https://github.com/dmnkels/quizzy/actions)
![Flutter](https://img.shields.io/badge/Flutter-3.50-02569B?logo=flutter&logoColor=white)
![Plattform](https://img.shields.io/badge/Plattform-Android%20%7C%20iOS-3DDC84)
![Lizenz](https://img.shields.io/badge/Lizenz-Alle%20Rechte%20vorbehalten-E3B65B)

<p>
  <img src="docs/screenshots/home.png" alt="Startseite" width="200">
  <img src="docs/screenshots/match.png" alt="Match: Frage mit vier Antworten" width="200">
  <img src="docs/screenshots/result.png" alt="Auswertung eines Matches" width="200">
  <img src="docs/screenshots/lobby.png" alt="Mehrspieler-Lobby mit QR-Code" width="200">
</p>

</div>

---

## Inhalt

- [Spielmodi](#spielmodi)
- [Eigene Fragen-Sets](#eigene-fragen-sets)
- [Mehrspieler ohne Internet](#mehrspieler-ohne-internet)
- [Installation](#installation)
- [Entwicklung](#entwicklung)
- [Projektstruktur](#projektstruktur)
- [Dokumentation](#dokumentation)
- [Lizenz](#lizenz)

## Spielmodi

| Modus | Spieler | Beschreibung |
|---|---|---|
| **Lokal** | 2 | Ein Gerät, zwei Spieler nacheinander. Ideal zum Ausprobieren. |
| **Duell** | 2 | Jeder beantwortet seine Fragen auf eigenem Gerät. Das Ergebnis erscheint, sobald beide fertig sind. |
| **Party** | 3–8 | Wie das Duell, mit Rangliste für alle Mitspieler. |

Ein Match läuft so ab: Der Spieler wählt eine von vier zufälligen Kategorien. Danach bekommt jeder vier Fragen, und eine Frage darf der Gegner aussuchen, die **Gegnerfrage**. Sie ist markiert und zählt doppelt. Am Ende gibt es eine Auswertung mit allen Fragen, deiner Antwort und der richtigen Lösung.

Der Verlauf speichert jedes Match: Gegner, Ergebnis und richtige sowie falsche Antworten.

## Eigene Fragen-Sets

Quizzy wird mit einem Standard-Set mit Fragen aus 16 Kategorien ausgeliefert. Eigene Sets erstellst du so:

1. In der App den **Prompt** kopieren. Er legt das JSON-Format fest.
2. Den Prompt in eine KI deiner Wahl einfügen und Themen oder Kategorien angeben.
3. Das erzeugte JSON in der App **importieren**. Du kannst Sets benennen, deaktivieren und löschen.

Beim Spielen entscheidet jeder Spieler selbst, welche seiner Sets zählen. Doppelte Fragen werden automatisch erkannt und nur einmal gespielt. Das Standard-Set bleibt immer erhalten, es lässt sich nur deaktivieren.

## Mehrspieler ohne Internet

- **Gleiches WLAN oder Hotspot:** Ein Gerät öffnet ein Spiel. Die anderen finden es in der Liste „Spiele in deinem Netz“ oder scannen den QR-Code.
- **Hotspot im Flugzeug:** Ein Android-Gerät kann auch im Flugmodus einen Hotspot öffnen (WLAN wieder einschalten). Die Mitspieler verbinden sich mit diesem Netz.
- **iPhone ohne App:** Der Host zeigt einen QR-Code. Die Kamera-App öffnet die Spielseite in Safari, dort wird ohne Installation mitgespielt.
- **Verbindungsabbruch:** Die Verbindung baut sich automatisch wieder auf, und der Platz bleibt erhalten. Wartet der Host zu lange, fragt er, ob er ohne den Spieler weiterspielen soll.
- **Host-Neustart:** Ein laufendes Spiel wird gespeichert und kann nach einem Neustart der App fortgesetzt werden.

Alle Verbindungen laufen im lokalen Netz. Es werden keine Daten ins Internet gesendet.

## Installation

**Für Tester (Android):** Die aktuelle APK findest du als Artefakt im [CI-Lauf auf main](https://github.com/dmnkels/quizzy/actions). Lade die Datei `quizzy-arm64-apk` herunter, öffne die APK auf dem Gerät und erlaube die Installation aus unbekannten Quellen.

**iOS:** Eine native iOS-App ist noch nicht veröffentlicht. iPhones können im Browser mitspielen, siehe [Mehrspieler ohne Internet](#mehrspieler-ohne-internet).

## Entwicklung

Voraussetzungen: [Flutter](https://docs.flutter.dev/get-started/install) (Version 3.50 oder neuer), ein Android-SDK oder Xcode für iOS.

```bash
git clone https://github.com/dmnkels/quizzy.git
cd quizzy
flutter pub get
flutter run              # auf einem verbundenen Gerät oder Emulator
flutter test             # alle Tests
flutter analyze          # statische Analyse
```

Für ein Release-APK pro Architektur: `flutter build apk --split-per-abi`.

**Technik:** Flutter, Riverpod für den Zustand, go_router für die Navigation, JSON-Dateien und shared_preferences für die Speicherung. Die Netzwerkspiele nutzen TCP und UDP im lokalen Netz sowie einen kleinen HTTP- und WebSocket-Server für Browser-Mitspieler.

## Projektstruktur

```
lib/
├── core/        Themes, Texte, gemeinsame Widgets
├── data/        Modelle, Speicher, Repositories (Sets, Verlauf, Einstellungen)
├── domain/      Spielregeln und Auswertung (ohne Flutter)
└── features/    Bildschirme: Start, Sets, Lokal, Mehrspieler, Verlauf, Einstellungen
assets/
├── sets/        Standard-Fragen
├── web/         Browser-Mitspieler (HTML, JS, CSS)
└── branding/    Logo und Icons
test/            Tests je Schicht, Duell-Test über echtes TCP
```

## Dokumentation

- [docs/PLAN.md](docs/PLAN.md): Konzept, Architektur, Netzwerkprotokoll und Aufgaben je Schritt
- [docs/DESIGN.md](docs/DESIGN.md): Gestaltung, Farben, Typografie und Animationen

## Lizenz

Alle Rechte vorbehalten. Dieses Projekt ist nicht Open Source. Der Code darf ohne ausdrückliche Zustimmung des Urhebers weder kopiert, verändert noch weitergegeben werden.
