import 'dart:convert';

import '../services/value_calculator.dart';

class ExcelSheetData {
  static const int defaultColumnCount = 5;
  static const int minAllowedColumns = 1;

  final int year;
  final int month;
  final List<String> columns;
  final List<List<String>> rows;

  const ExcelSheetData({
    required this.year,
    required this.month,
    required this.columns,
    required this.rows,
  });

  static int daysInMonthCount(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static List<String> _buildDefaultColumns(int count) {
    return List<String>.generate(count, (index) => '${index + 1}');
  }

  factory ExcelSheetData.forMonth(
    int year,
    int month, {
    int colCount = defaultColumnCount,
  }) {
    final int dayCount = daysInMonthCount(year, month);
    final List<String> cols = _buildDefaultColumns(colCount);
    final List<List<String>> emptyRows = List<List<String>>.generate(
      dayCount,
      (_) => List<String>.filled(colCount, ''),
    );
    return ExcelSheetData(
      year: year,
      month: month,
      columns: cols,
      rows: emptyRows,
    );
  }

  ExcelSheetData normalizedToMonth(
    int targetYear,
    int targetMonth, {
    int minColumnCount = minAllowedColumns,
  }) {
    final int targetDayCount = daysInMonthCount(targetYear, targetMonth);
    final int targetColCount = columns.length < minColumnCount
        ? minColumnCount
        : columns.length;
    final List<String> baseCols = _buildDefaultColumns(targetColCount);

    final List<String> safeCols = List<String>.generate(
      targetColCount,
      (i) => (i < columns.length && columns[i].trim().isNotEmpty)
          ? columns[i]
          : baseCols[i],
    );

    final List<List<String>> adjustedRows = List<List<String>>.generate(
      targetDayCount,
      (r) {
        if (r < rows.length) {
          final List<String> existing = List<String>.from(rows[r]);
          if (existing.length < targetColCount) {
            existing.addAll(
              List<String>.filled(targetColCount - existing.length, ''),
            );
          } else if (existing.length > targetColCount) {
            return existing.sublist(0, targetColCount);
          }
          return existing;
        }
        return List<String>.filled(targetColCount, '');
      },
    );

    return ExcelSheetData(
      year: targetYear,
      month: targetMonth,
      columns: safeCols,
      rows: adjustedRows,
    );
  }

  double rowTotal(int rowIndex) {
    if (rowIndex < 0 || rowIndex >= rows.length) return 0;
    return ValueCalculator.evaluateRow(rows[rowIndex]);
  }

  ExcelSheetData copyWith({
    int? year,
    int? month,
    List<String>? columns,
    List<List<String>>? rows,
  }) {
    return ExcelSheetData(
      year: year ?? this.year,
      month: month ?? this.month,
      columns: columns ?? this.columns,
      rows: rows ?? this.rows,
    );
  }

  Map<String, dynamic> toMap() {
    return {'year': year, 'month': month, 'columns': columns, 'rows': rows};
  }

  factory ExcelSheetData.fromMap(Map<String, dynamic> map) {
    final DateTime now = DateTime.now();
    final int parsedYear = (map['year'] as int?) ?? now.year;
    final int parsedMonth = (map['month'] as int?) ?? now.month;
    final List<String> parsedColumns = (map['columns'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();

    final int colCount = parsedColumns.length;
    final List<List<String>> parsedRows = (map['rows'] as List<dynamic>? ?? [])
        .map((row) {
          final List<String> cells = (row as List<dynamic>)
              .map((cell) => cell.toString())
              .toList();
          while (cells.length < colCount) {
            cells.add('');
          }
          if (cells.length > colCount) {
            return cells.sublist(0, colCount);
          }
          return cells;
        })
        .toList();

    return ExcelSheetData(
      year: parsedYear,
      month: parsedMonth,
      columns: parsedColumns,
      rows: parsedRows,
    ).normalizedToMonth(now.year, now.month, minColumnCount: minAllowedColumns);
  }

  String toJson() => jsonEncode(toMap());

  factory ExcelSheetData.fromJson(String source) =>
      ExcelSheetData.fromMap(jsonDecode(source) as Map<String, dynamic>);

  double grandTotal() {
    double sum = 0;
    for (int r = 0; r < rows.length; r++) {
      sum += rowTotal(r);
    }
    return sum;
  }
}
