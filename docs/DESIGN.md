# Quizzy – Design

Stand: 14.12.2026. Vorlage sind die Mockups im Canvas „Quizzy Mockups“ (Screens, Logo A, Animationen).

## Farben (`lib/core/theme/colors.dart`)

| Name | Wert | Einsatz |
|---|---|---|
| Nachtblau | `#0E1424` | Hintergrund |
| Fläche | `#171F33` | Karten, Eingabefelder |
| Fläche hoch | `#1F2A44` | Kacheln, inaktive Elemente |
| Kontur | `#2A3654` | Rahmen von Zweitbuttons |
| Gold | `#E3B65B` | Hauptaktion, Gegnerfrage, Highlights |
| Gold hell / dunkel | `#F4CD78` / `#D9A441` | Verlauf im App-Icon |
| Türkis | `#3CC8B4` | richtig, Spieler 2 |
| Koralle | `#E5636B` | falsch |
| Text | `#F2F4F8` | Haupttext |
| Text gedämpft | `#9AA3B8` | Nebentext |

Hex-Werte stehen nur in `colors.dart`. Widgets nutzen `AppColors` oder das Theme.

## Schriften

- **Sora** (SemiBold, Bold, ExtraBold) für Logo und Überschriften.
- **Inter** (Regular bis Bold) für Text, Antworten und Buttons.
- Beide sind als Dateien in `assets/fonts/` gebündelt (kein Download, funktioniert im Flugmodus). Lizenz: SIL Open Font License, siehe `assets/fonts/OFL-*.txt`.

## Abstände und Formen

- 8er-Raster: `AppSpacing` 4, 8, 16, 24, 32, 48.
- Radien: `AppRadius.small` 12 (Buttons, Felder), `AppRadius.card` 20 (Karten).
- Tippflächen mindestens 56 px hoch, eine Hauptaktion pro Screen.

## Logo (Variante A „Blitz-Monogramm“)

- Kräftiges Q aus einem dicken Ring, der Q-Strich ist ein Blitz (Zeichen der Gegnerfrage).
- **App-Icon:** nachtblaues Q auf goldener Fläche mit leichtem Verlauf. Datei `assets/branding/app_icon.svg`.
- **Bildmarke ohne Fläche:** goldenes Q auf dunklem Grund. Datei `assets/branding/logo.svg`.
- **Wortmarke:** „Quizzy“ in Sora ExtraBold neben oder unter dem Icon (`logo_wordmark.svg`, in der App als `AppLogo`-Widget).
- Mindestabstand rund um das Icon: ein Viertel seiner Breite. Nicht verzerren, nicht umfärben außer in die invertierte Variante (Gold auf Nachtblau).

## App-Icon und Splash

- `icon_1024.png`: Icon für iOS und ältere Android-Versionen.
- `icon_foreground.png`: Vordergrund des Android-Adaptive-Icons (Hintergrundfarbe Gold), Q im sicheren Bereich.
- Splash: Nachtblau mit dem App-Icon (`splash_logo.png`), Android 12+ mit goldenem Kreis (`splash_android12.png`).
- Neu erzeugen: Splash mit `dart run flutter_native_splash:create`. Für die Icons kollidiert `flutter_launcher_icons` 0.14 derzeit mit `flutter_svg` (Abhängigkeit `cli_util`). Deshalb ist es nicht dauerhaft eingebunden: zum Neuerzeugen `flutter_svg` und `file_picker` kurz aus `pubspec.yaml` nehmen, `flutter_launcher_icons: ^0.14.4` als Dev-Abhängigkeit ergänzen, `dart run flutter_launcher_icons` ausführen, danach `pubspec.yaml` zurücksetzen. Die Konfiguration steht in `pubspec.yaml` unter `flutter_launcher_icons`.

## Bewegung

- Dauer 200–300 ms, Kurve `easeOut`. Antwort-Feedback, Kartenauswahl, Punktezähler.
- Größere Momente laut Mockups: App-Start (Icon springt auf, Blitz schlägt ein), Gegnerfrage (Karte dreht sich), Auswertung (Punkte zählen hoch, Pokal, Funken).
- Bei „Bewegung reduzieren“ im System nur Überblendungen.
