class ValueCalculator {
  static double _evaluateSingleToken(String rawToken) {
    final String token = rawToken.trim();
    if (token.isEmpty) return 0;

    final String lower = token.toLowerCase();
    if (lower == 's') return 475;
    if (token == '+') return 6669;

    final int? parsed = int.tryParse(token);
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

  static double evaluateCell(String rawInput) {
    final String trimmed = rawInput.trim();
    if (trimmed.isEmpty) return 0;

    // Boşlukla ayrılmış ifadeleri ve bitişik '+' / 's' eklerini parçalara ayırır
    final String normalized = trimmed
        .replaceAllMapped(RegExp(r'\s+'), (_) => ' ')
        .replaceAll('+', ' + ')
        .replaceAllMapped(
          RegExp(r'(?<=[0-9+])s\b', caseSensitive: false),
          (_) => ' s',
        );

    double total = 0;
    for (final String part in normalized.split(' ')) {
      total += _evaluateSingleToken(part);
    }
    return total;
  }

  static double evaluateRow(List<String> rowCells) {
    double total = 0;
    for (final String cell in rowCells) {
      total += evaluateCell(cell);
    }
    return total;
  }
}
