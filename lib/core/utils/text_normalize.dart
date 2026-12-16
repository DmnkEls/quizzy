import 'dart:convert';

import 'package:crypto/crypto.dart';

final RegExp _nonWord = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
final RegExp _spaces = RegExp(r'\s+');

/// Normalizes text for duplicate detection (plan section 4.4):
/// lower case, umlauts to ae/oe/ue/ss, punctuation removed, single spaces.
String normalizeText(String input) {
  final lower = input
      .toLowerCase()
      .replaceAll('ä', 'ae')
      .replaceAll('ö', 'oe')
      .replaceAll('ü', 'ue')
      .replaceAll('ß', 'ss');
  return lower.replaceAll(_nonWord, ' ').replaceAll(_spaces, ' ').trim();
}

/// SHA-1 fingerprint of a question: normalized question text plus the
/// normalized correct answer.
String questionFingerprint(String question, String correctAnswer) {
  final input = '${normalizeText(question)}|${normalizeText(correctAnswer)}';
  return sha1.convert(utf8.encode(input)).toString();
}

/// Turns a display name into a stable id slug, e.g. "Film & Serien" ->
/// "film-serien".
String slugify(String input) {
  final slug = normalizeText(input).replaceAll(' ', '-');
  return slug.isEmpty ? 'kategorie' : slug;
}

const Set<String> _fillerWords = {'und', 'and', 'der', 'die', 'das'};

/// Key that treats category names as equal when they only differ in case,
/// punctuation, "&"/"und" or word order, e.g. "Wissenschaft & Natur" and
/// "Natur und Wissenschaft".
String categoryKey(String name) {
  final words =
      normalizeText(name)
          .split(' ')
          .where((w) => w.isNotEmpty && !_fillerWords.contains(w))
          .toList()
        ..sort();
  return words.isEmpty ? slugify(name) : words.join('-');
}
