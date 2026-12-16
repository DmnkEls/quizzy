import '../../core/utils/text_normalize.dart';

/// Prompt for an AI chat that writes a set in the Quizzy import format
/// (plan section 8). `{{…}}` placeholders are filled by [buildSetPrompt].
const String setPromptTemplate = r'''Du bist ein Quiz-Autor. Erstelle ein Fragen-Set für die Quiz-App „Quizzy“.

THEMA: {{THEMA}}
KATEGORIEN: {{KATEGORIEN}}
FRAGEN PRO KATEGORIE: {{FRAGEN}}
SCHWIERIGKEIT: {{SCHWIERIGKEIT}}
SPRACHE: Deutsch

REGELN:
- Verwende genau die oben genannten Kategorien mit exakt diesen Namen. Wurden keine genannt, wähle passende Kategorien selbst (2 bis 6).
- Jede Kategorie hat ein eigenes Thema. Keine Frage darf in zwei Kategorien vorkommen, und keine Frage darf sich inhaltlich wiederholen.
- Nur gesicherte Fakten, bei denen du dir sicher bist. Im Zweifel eine andere Frage wählen.
- Keine Fragen zu Dingen, die sich schnell ändern (Rekorde, Amtsinhaber, aktuelle Zahlen, Rankings), außer mit eindeutiger Jahresangabe.
- Jede Frage hat genau eine richtige Antwort. Die Frage muss so eindeutig formuliert sein, dass nur diese Antwort stimmt. Wenn mehrere Antworten passen könnten, wähle eine andere Frage.
- Die richtige Antwort verrät die Frage nicht und umschreibt sie nicht. Vermeide Antworten wie „Der Kontinent“, „Die Stadt“ oder „Das Gleiche“. Nenne stattdessen den konkreten Namen, Begriff, die Zahl oder das Jahr.
- Antworten kurz halten: am besten ein Name, ein Wort, eine Zahl oder ein kurzer Begriff, höchstens 60 Zeichen.
- Falsche Antworten sind plausibel (gleiche Art, ähnliche Länge) und eindeutig falsch. Keine falsche Antwort darf ebenfalls richtig sein oder der richtigen Antwort gleichen.
- Fragen und Antworten jeweils in einer einzigen Zeile. Fragen höchstens 200 Zeichen.
- "explanation" ist ein kurzer Satz mit einem belegbaren Hintergrund.
- "difficulty": 1 = leicht, 2 = mittel, 3 = schwer. Die Verteilung steht bei SCHWIERIGKEIT.
- "icon" ist genau einer dieser Werte: quiz, public, history_edu, science, sports_soccer, movie, music_note, menu_book, palette, pets, restaurant, computer, flag, calculate, theater_comedy, star

AUSGABE:
Gib AUSSCHLIESSLICH gültiges JSON aus, ohne Erklärtext davor oder danach, ohne Kommentare, in genau dieser Struktur.
Wichtig: Kein Markdown (keine Codeblöcke mit ```), keine Escapes wie \[ oder \], keine HTML-Entities wie &amp; oder &quot;. Nur normale Anführungszeichen und normale eckige Klammern verwenden. Umlaute und „ß“ direkt schreiben.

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

/// Fills the placeholders of [setPromptTemplate]. [categories] are the
/// category names the user picked (existing or new); empty means the AI
/// chooses them.
String buildSetPrompt({
  required String topic,
  required List<String> categories,
  required int questionsPerCategory,
  required String difficulty,
}) {
  final names = <String>[];
  final seen = <String>{};
  for (final c in categories) {
    final name = c.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isNotEmpty && seen.add(categoryKey(name))) names.add(name);
  }
  final list = names.isEmpty
      ? 'frei wählen'
      : names.map((n) => '„$n“').join(', ');
  return setPromptTemplate
      .replaceAll('{{THEMA}}', topic.trim())
      .replaceAll('{{KATEGORIEN}}', list)
      .replaceAll('{{FRAGEN}}', '$questionsPerCategory')
      .replaceAll('{{SCHWIERIGKEIT}}', _difficultyText(difficulty));
}

/// Difficulty label plus the difficulty values the AI should use.
String _difficultyText(String difficulty) {
  return switch (difficulty) {
    'leicht' => 'leicht (alle Fragen difficulty 1)',
    'schwer' => 'schwer (alle Fragen difficulty 3)',
    'gemischt' =>
      'gemischt (etwa ein Drittel difficulty 1, ein Drittel 2, ein Drittel 3)',
    _ => difficulty,
  };
}
