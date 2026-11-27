class ValueCalculator {
  static double evaluateCell(String rawInput) {
    final String trimmed = rawInput.trim();
    if (trimmed.isEmpty) return 0;

    final String lower = trimmed.toLowerCase();
    if (lower == 's') return 475;
    if (trimmed == '+') return 6669;

    final int? parsed = int.tryParse(trimmed);
    if (parsed == null || parsed < 0) return 0;

    final int effectiveValue = parsed < 100 ? parsed * 100 : parsed;

    if (effectiveValue <= 2199) return 702;
    if (effectiveValue <= 3199) return 1323;
    if (effectiveValue <= 4199) return 1445;
    if (effectiveValue <= 4699) return 1553;
    if (effectiveValue <= 5199) return 1755;
    if (effectiveValue <= 5699) return 2000;
    return 2300;
  }

  static double evaluateRow(List<String> rowCells) {
    double total = 0;
    for (final String cell in rowCells) {
      total += evaluateCell(cell);
    }
    return total;
  }
}
