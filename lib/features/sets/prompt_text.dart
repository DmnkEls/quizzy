/// Prompt for an AI chat that writes a set in the Quizzy import format
/// (plan section 8). `{{…}}` placeholders are filled by [buildSetPrompt].
const String setPromptTemplate = r'''Du bist ein Quiz-Autor. Erstelle ein Fragen-Set für die Quiz-App „Quizzy“.

THEMA: {{THEMA}}
ANZAHL KATEGORIEN: {{KATEGORIEN}}
FRAGEN PRO KATEGORIE: {{FRAGEN}}
SCHWIERIGKEIT: {{SCHWIERIGKEIT}}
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

Wenn die Ausgabe zu lang wird, erstelle lieber weniger Fragen, aber immer vollständiges, gültiges JSON.''';

/// Fills the placeholders of [setPromptTemplate].
String buildSetPrompt({
  required String topic,
  required int categories,
  required int questionsPerCategory,
  required String difficulty,
}) => setPromptTemplate
    .replaceAll('{{THEMA}}', topic.trim())
    .replaceAll('{{KATEGORIEN}}', '$categories')
    .replaceAll('{{FRAGEN}}', '$questionsPerCategory')
    .replaceAll('{{SCHWIERIGKEIT}}', difficulty);
