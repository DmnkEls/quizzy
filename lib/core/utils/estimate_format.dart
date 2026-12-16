/// A Schätzung as the German players write it: no trailing zeros, comma as
/// the decimal mark.
String formatEstimate(double value) {
  final text = value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value
            .toStringAsFixed(2)
            .replaceFirst(RegExp(r'0+$'), '')
            .replaceFirst(RegExp(r'\.$'), '');
  return text.replaceAll('.', ',');
}
