import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/excel_sheet_data.dart';

class ExcelStorageService {
  static const String _keyPrefix = 'excel_sheet_data_v1';

  String _keyFor(int year, int month) => '${_keyPrefix}_${year}_$month';

  Future<ExcelSheetData> loadSheetForMonth(int year, int month) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? raw = prefs.getString(_keyFor(year, month));
    if (raw == null || raw.isEmpty) {
      final ExcelSheetData fresh = ExcelSheetData.forMonth(year, month);
      await saveSheet(fresh);
      return fresh;
    }

    final ExcelSheetData parsed = ExcelSheetData.fromJson(raw);
    final ExcelSheetData synced = parsed.normalizedToMonth(year, month);
    if (synced.columns.length != parsed.columns.length ||
        synced.rows.length != parsed.rows.length ||
        synced.year != year ||
        synced.month != month) {
      final ExcelSheetData corrected = synced.copyWith(
        year: year,
        month: month,
      );
      await saveSheet(corrected);
      return corrected;
    }
    return synced;
  }

  Future<void> saveSheet(ExcelSheetData data) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyFor(data.year, data.month), data.toJson());
  }

  Future<String> exportAllSheetsJson() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final Map<String, dynamic> backup = {};
    for (final String key in prefs.getKeys()) {
      if (key.startsWith('${_keyPrefix}_')) {
        final String? value = prefs.getString(key);
        if (value != null && value.isNotEmpty) {
          backup[key] = value;
        }
      }
    }
    return jsonEncode(backup);
  }

  Future<int> importSheetsFromJson(String jsonSource) async {
    final Object? decoded = jsonDecode(jsonSource);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Geçersiz yedek formatı.');
    }

    final SharedPreferences prefs = await SharedPreferences.getInstance();
    int restoredCount = 0;

    for (final entry in decoded.entries) {
      final String key = entry.key;
      if (!key.startsWith('${_keyPrefix}_')) continue;

      final String rawSheet = entry.value is String
          ? entry.value as String
          : jsonEncode(entry.value);

      // Geçerli bir ExcelSheetData JSON'u olduğunu doğrula
      ExcelSheetData.fromJson(rawSheet);
      await prefs.setString(key, rawSheet);
      restoredCount++;
    }

    if (restoredCount == 0) {
      throw const FormatException(
        'Yedek içinde geri yüklenecek ay kaydı bulunamadı.',
      );
    }

    return restoredCount;
  }
}
