import 'package:material_ui/material_ui.dart';

/// Maps the allowed icon names of the set format to Material icons.
IconData categoryIcon(String name) => switch (name) {
  'public' => Icons.public,
  'history_edu' => Icons.history_edu,
  'science' => Icons.science_outlined,
  'sports_soccer' => Icons.sports_soccer,
  'movie' => Icons.movie_outlined,
  'music_note' => Icons.music_note,
  'menu_book' => Icons.menu_book_outlined,
  'palette' => Icons.palette_outlined,
  'pets' => Icons.pets,
  'restaurant' => Icons.restaurant,
  'computer' => Icons.computer,
  'flag' => Icons.flag_outlined,
  'calculate' => Icons.calculate_outlined,
  'theater_comedy' => Icons.theater_comedy_outlined,
  'star' => Icons.star_outline,
  _ => Icons.quiz_outlined,
};
