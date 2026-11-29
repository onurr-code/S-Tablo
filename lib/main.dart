import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'models/excel_sheet_data.dart';
import 'services/excel_storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ExcelNotApp());
}

class TableScrollBehavior extends MaterialScrollBehavior {
  @override
  Set<PointerDeviceKind> get dragDevices => {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };
}

class ExcelNotApp extends StatelessWidget {
  const ExcelNotApp({super.key});

  @override
  Widget build(BuildContext context) {
    final DateTime now = DateTime.now();
    return MaterialApp(
      title: 'S-Tablo',
      debugShowCheckedModeBanner: false,
      scrollBehavior: TableScrollBehavior(),
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: ExcelHomeScreen(year: now.year, month: now.month),
    );
  }
}

class MonthsScreen extends StatefulWidget {
  final int year;
  final int activeMonth;

  const MonthsScreen({
    super.key,
    required this.year,
    required this.activeMonth,
  });

  @override
  State<MonthsScreen> createState() => _MonthsScreenState();
}

class _MonthsScreenState extends State<MonthsScreen> {
  static const List<String> _months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  final ExcelStorageService _storageService = ExcelStorageService();
  final Map<int, double> _monthTotals = {};
  late int _selectedYear;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedYear = widget.year;
    _loadAllMonthTotals(_selectedYear);
  }

  Future<void> _loadAllMonthTotals(int year) async {
    setState(() {
      _isLoading = true;
    });
    final Map<int, double> totals = {};
    for (int m = 1; m <= 12; m++) {
      final ExcelSheetData sheet = await _storageService.loadSheetForMonth(
        year,
        m,
      );
      totals[m] = sheet.grandTotal();
    }
    if (!mounted || _selectedYear != year) return;
    setState(() {
      _monthTotals
        ..clear()
        ..addAll(totals);
      _isLoading = false;
    });
  }

  Future<void> _exportBackup() async {
    try {
      final String jsonPayload = await _storageService.exportAllSheetsJson();
      await Clipboard.setData(ClipboardData(text: jsonPayload));
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tüm ay/yıl verileri JSON olarak panoya kopyalandı.'),
        ),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Yedek oluşturulurken hata oluştu.')),
      );
    }
  }

  Future<void> _importBackup() async {
    final TextEditingController importController = TextEditingController();
    final String? pastedJson = await showDialog<String>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('JSON Yedek Geri Yükle'),
          content: TextField(
            controller: importController,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Kopyalanan JSON yedeğini buraya yapıştırın...',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(context, importController.text.trim()),
              child: const Text('Geri Yükle'),
            ),
          ],
        );
      },
    );
    importController.dispose();

    if (pastedJson == null || pastedJson.isEmpty || !mounted) return;

    try {
      final int count = await _storageService.importSheetsFromJson(pastedJson);
      if (!mounted) return;
      await _loadAllMonthTotals(_selectedYear);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$count ay kaydı başarıyla geri yüklendi.')),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Geçersiz veya bozuk JSON yedeği.')),
      );
    }
  }

  double get _yearlyTotal {
    double sum = 0;
    for (final double value in _monthTotals.values) {
      sum += value;
    }
    return sum;
  }

  List<int> _availableYears() {
    final int currentYear = DateTime.now().year;
    final int startYear = currentYear - 2 < 2024 ? 2024 : currentYear - 2;
    final int endYear = currentYear + 10;
    final Set<int> years = {
      for (int y = startYear; y <= endYear; y++) y,
      _selectedYear,
      widget.year,
    };
    final List<int> sorted = years.toList()..sort();
    return sorted;
  }

  Future<void> _openYearsDialog() async {
    final List<int> years = _availableYears();
    final int? pickedYear = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Yıl Seç'),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final int y in years)
                    ChoiceChip(
                      label: Text('$y'),
                      selected: y == _selectedYear,
                      onSelected: (_) => Navigator.pop(context, y),
                    ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Kapat'),
            ),
          ],
        );
      },
    );

    if (pickedYear != null && pickedYear != _selectedYear) {
      setState(() {
        _selectedYear = pickedYear;
      });
      await _loadAllMonthTotals(pickedYear);
    }
  }

  String _formatAmount(double value) {
    if (value == 0) return '0 ₺';
    if (value == value.roundToDouble()) {
      return '${value.toInt()} ₺';
    }
    return '${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',')} ₺';
  }

  Future<void> _openMonth(int month) async {
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ExcelHomeScreen(year: _selectedYear, month: month),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final DateTime now = DateTime.now();

    return Scaffold(
      appBar: AppBar(
        title: Text('$_selectedYear'),
        centerTitle: false,
        actions: [
          IconButton(
            tooltip: 'JSON Yedekle',
            onPressed: _exportBackup,
            icon: const Icon(Icons.upload_file_outlined, size: 20),
          ),
          IconButton(
            tooltip: 'JSON Geri Yükle',
            onPressed: _importBackup,
            icon: const Icon(Icons.download_outlined, size: 20),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: TextButton.icon(
              onPressed: _openYearsDialog,
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: const Text('Yıllar'),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(10),
                    itemCount: 12,
                    separatorBuilder: (_, __) => const SizedBox(height: 6),
                    itemBuilder: (context, index) {
                      final int monthNumber = index + 1;
                      final String monthName = _months[index];
                      final int daysCount = ExcelSheetData.daysInMonthCount(
                        _selectedYear,
                        monthNumber,
                      );
                      final bool isCurrent =
                          _selectedYear == now.year && monthNumber == now.month;
                      final double total = _monthTotals[monthNumber] ?? 0;

                      return Card(
                        elevation: 0,
                        color: isCurrent
                            ? colorScheme.primaryContainer.withValues(
                                alpha: 0.45,
                              )
                            : colorScheme.surfaceContainerLow,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(
                            color: isCurrent
                                ? colorScheme.primary
                                : colorScheme.outlineVariant,
                          ),
                        ),
                        child: ListTile(
                          onTap: () => _openMonth(monthNumber),
                          title: Text(
                            monthName,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Text('$daysCount gün'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                _formatAmount(total),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: total > 0
                                      ? colorScheme.primary
                                      : colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(Icons.chevron_right),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
                  child: Card(
                    elevation: 0,
                    color: colorScheme.primaryContainer.withValues(alpha: 0.6),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(color: colorScheme.primary),
                    ),
                    child: ListTile(
                      dense: true,
                      title: Text(
                        '$_selectedYear Yıllık Toplam',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                      trailing: Text(
                        _formatAmount(_yearlyTotal),
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: colorScheme.onPrimaryContainer,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class ExcelHomeScreen extends StatefulWidget {
  final int year;
  final int month;

  const ExcelHomeScreen({super.key, required this.year, required this.month});

  @override
  State<ExcelHomeScreen> createState() => _ExcelHomeScreenState();
}

class _ExcelHomeScreenState extends State<ExcelHomeScreen> {
  static const double _dayColWidth = 48;
  static const double _dataColWidth = 64;
  static const double _totalColWidth = 74;
  static const double _headerHeight = 38;
  static const double _rowHeight = 36;
  static const double _footerHeight = 40;
  static const int _maxUndoSteps = 30;

  final ExcelStorageService _storageService = ExcelStorageService();

  final ScrollController _verticalController = ScrollController();
  final ScrollController _horizontalHeaderController = ScrollController();
  final List<ScrollController> _rowHorizontalControllers = [];

  bool _isSyncingHorizontal = false;
  bool _isPointerDraggingTable = false;

  late ExcelSheetData _sheet;
  List<List<TextEditingController>> _controllers = [];
  final List<ExcelSheetData> _undoStack = [];
  int? _selectedColIndex;
  bool _isLoading = true;

  static const List<String> _months = [
    'Ocak',
    'Şubat',
    'Mart',
    'Nisan',
    'Mayıs',
    'Haziran',
    'Temmuz',
    'Ağustos',
    'Eylül',
    'Ekim',
    'Kasım',
    'Aralık',
  ];

  @override
  void initState() {
    super.initState();
    _sheet = ExcelSheetData.forMonth(widget.year, widget.month);
    _rebuildControllers(_sheet);
    _rebuildRowHorizontalControllers(_sheet.rows.length);
    _horizontalHeaderController.addListener(
      () => _syncHorizontalFrom(_horizontalHeaderController),
    );
    _loadData();
  }

  void _disposeControllers() {
    for (final row in _controllers) {
      for (final controller in row) {
        controller.dispose();
      }
    }
    _controllers = [];
  }

  void _rebuildControllers(ExcelSheetData data) {
    _disposeControllers();
    _controllers = [
      for (int r = 0; r < data.rows.length; r++)
        [
          for (int c = 0; c < data.rows[r].length; c++)
            TextEditingController(text: data.rows[r][c]),
        ],
    ];
  }

  void _disposeRowHorizontalControllers() {
    for (final c in _rowHorizontalControllers) {
      c.dispose();
    }
    _rowHorizontalControllers.clear();
  }

  void _rebuildRowHorizontalControllers(int rowCount) {
    _disposeRowHorizontalControllers();
    for (int i = 0; i < rowCount; i++) {
      final controller = ScrollController();
      controller.addListener(() => _syncHorizontalFrom(controller));
      _rowHorizontalControllers.add(controller);
    }
  }

  void _syncHorizontalFrom(ScrollController source) {
    if (_isSyncingHorizontal || !source.hasClients) return;
    _isSyncingHorizontal = true;
    final double offset = source.offset;

    if (_horizontalHeaderController.hasClients &&
        _horizontalHeaderController != source) {
      final double maxH = _horizontalHeaderController.position.maxScrollExtent;
      final double target = offset.clamp(0.0, maxH);
      if ((_horizontalHeaderController.offset - target).abs() > 0.5) {
        _horizontalHeaderController.jumpTo(target);
      }
    }

    for (final c in _rowHorizontalControllers) {
      if (c != source && c.hasClients) {
        final double maxR = c.position.maxScrollExtent;
        final double target = offset.clamp(0.0, maxR);
        if ((c.offset - target).abs() > 0.5) {
          c.jumpTo(target);
        }
      }
    }

    _isSyncingHorizontal = false;
  }

  void _scrollTableHorizontallyBy(double deltaX) {
    if (!_horizontalHeaderController.hasClients) return;
    final double maxH = _horizontalHeaderController.position.maxScrollExtent;
    if (maxH <= 0) return;

    final double nextOffset = (_horizontalHeaderController.offset - deltaX)
        .clamp(0.0, maxH);
    if ((_horizontalHeaderController.offset - nextOffset).abs() > 0.2) {
      _horizontalHeaderController.jumpTo(nextOffset);
    }
  }

  void _pushUndoSnapshot(ExcelSheetData previousState) {
    _undoStack.add(
      previousState.copyWith(
        columns: List<String>.from(previousState.columns),
        rows: [for (final row in previousState.rows) List<String>.from(row)],
      ),
    );
    if (_undoStack.length > _maxUndoSteps) {
      _undoStack.removeAt(0);
    }
  }

  Future<void> _undoLastChange() async {
    if (_undoStack.isEmpty) return;

    final ExcelSheetData previous = _undoStack.removeLast();
    final bool structureChanged =
        previous.rows.length != _controllers.length ||
        (previous.rows.isNotEmpty &&
            _controllers.isNotEmpty &&
            previous.rows.first.length != _controllers.first.length);

    setState(() {
      _sheet = previous;
      _selectedColIndex = null;
      if (structureChanged) {
        _rebuildControllers(previous);
        _rebuildRowHorizontalControllers(previous.rows.length);
      } else {
        for (int r = 0; r < previous.rows.length; r++) {
          for (int c = 0; c < previous.rows[r].length; c++) {
            final String targetText = previous.rows[r][c];
            if (_controllers[r][c].text != targetText) {
              _controllers[r][c].text = targetText;
            }
          }
        }
      }
    });

    await _persistSheet(previous);
  }

  @override
  void dispose() {
    _disposeControllers();
    _disposeRowHorizontalControllers();
    _verticalController.dispose();
    _horizontalHeaderController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    try {
      final ExcelSheetData loaded = await _storageService
          .loadSheetForMonth(widget.year, widget.month)
          .timeout(const Duration(seconds: 3));
      if (!mounted) return;
      setState(() {
        _sheet = loaded;
        _undoStack.clear();
        _rebuildControllers(loaded);
        _rebuildRowHorizontalControllers(loaded.rows.length);
        _selectedColIndex = null;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      final ExcelSheetData fallback = ExcelSheetData.forMonth(
        widget.year,
        widget.month,
      );
      setState(() {
        _sheet = fallback;
        _undoStack.clear();
        _rebuildControllers(fallback);
        _rebuildRowHorizontalControllers(fallback.rows.length);
        _selectedColIndex = null;
        _isLoading = false;
      });
    }
  }

  Future<void> _persistSheet(ExcelSheetData updated) async {
    await _storageService.saveSheet(updated);
  }

  String _currentMonthName(int month) => _months[month - 1];

  String _formatTotal(double value) {
    if (value == 0) return '';
    if (value == value.roundToDouble()) {
      return '${value.toInt()} ₺';
    }
    return '${value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '').replaceAll('.', ',')} ₺';
  }

  void _toggleSelectColumn(int colIndex) {
    setState(() {
      _selectedColIndex = _selectedColIndex == colIndex ? null : colIndex;
    });
  }

  Future<void> _onCellChanged(int rowIndex, int colIndex, String value) async {
    _pushUndoSnapshot(_sheet);
    final List<List<String>> newRows = [
      for (int r = 0; r < _sheet.rows.length; r++)
        [
          for (int c = 0; c < _sheet.rows[r].length; c++)
            (r == rowIndex && c == colIndex) ? value : _sheet.rows[r][c],
        ],
    ];
    final ExcelSheetData updated = _sheet.copyWith(rows: newRows);
    setState(() {
      _sheet = updated;
    });
    await _persistSheet(updated);
  }

  Future<void> _addColumn() async {
    _pushUndoSnapshot(_sheet);
    final int nextNumber = _sheet.columns.length + 1;
    final List<String> newColumns = [..._sheet.columns, '$nextNumber'];
    final List<List<String>> newRows = _sheet.rows
        .map((row) => [...row, ''])
        .toList();
    final ExcelSheetData updated = _sheet.copyWith(
      columns: newColumns,
      rows: newRows,
    );

    setState(() {
      _sheet = updated;
      for (final rowControllers in _controllers) {
        rowControllers.add(TextEditingController());
      }
    });
    await _persistSheet(updated);
  }

  bool _columnHasData(int colIndex) {
    for (final row in _sheet.rows) {
      if (colIndex < row.length && row[colIndex].trim().isNotEmpty) {
        return true;
      }
    }
    return false;
  }

  Future<void> _removeSelectedColumn() async {
    final int? targetCol = _selectedColIndex;
    if (targetCol == null ||
        targetCol < 0 ||
        targetCol >= _sheet.columns.length) {
      return;
    }

    if (_sheet.columns.length <= ExcelSheetData.minAllowedColumns) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('En az bir sütun kalmalıdır.')),
      );
      return;
    }

    if (_columnHasData(targetCol)) {
      final String colTitle = _sheet.columns[targetCol];
      final bool? confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Sütunu Kaldır'),
            content: Text(
              '"$colTitle" sütununda kayıtlı veriler bulunuyor. Sütunu kaldırmak istediğinize emin misiniz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('İptal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Kaldır'),
              ),
            ],
          );
        },
      );
      if (confirmed != true || !mounted) return;
    }

    _pushUndoSnapshot(_sheet);

    final List<String> newColumns = List<String>.from(_sheet.columns)
      ..removeAt(targetCol);
    final List<List<String>> newRows = _sheet.rows
        .map((row) => List<String>.from(row)..removeAt(targetCol))
        .toList();

    for (final rowControllers in _controllers) {
      if (targetCol < rowControllers.length) {
        final TextEditingController removed = rowControllers.removeAt(
          targetCol,
        );
        removed.dispose();
      }
    }

    final ExcelSheetData updated = _sheet.copyWith(
      columns: newColumns,
      rows: newRows,
    );

    setState(() {
      _sheet = updated;
      _selectedColIndex = null;
    });
    await _persistSheet(updated);
  }

  Future<void> _goToMonthsScreen() async {
    await _storageService.saveSheet(_sheet);
    if (!mounted) return;
    await Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            MonthsScreen(year: widget.year, activeMonth: widget.month),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final String monthLabel = _currentMonthName(widget.month);
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color borderColor = colorScheme.outlineVariant;
    final Color headerBg = colorScheme.surfaceContainerHighest;
    final Color selectedHeaderBg = colorScheme.primaryContainer;
    final Color selectedCellBg = colorScheme.primaryContainer.withValues(
      alpha: 0.22,
    );

    final bool canRemoveColumn =
        _selectedColIndex != null && _sheet.columns.length > 1;
    final int rowCount = _sheet.rows.length;
    final int colCount = _sheet.columns.length;
    final double totalSum = _sheet.grandTotal();

    final DateTime today = DateTime.now();
    final bool isCurrentYearAndMonth =
        widget.year == today.year && widget.month == today.month;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 36,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: colorScheme.surface,
        leadingWidth: 92,
        leading: TextButton.icon(
          onPressed: _goToMonthsScreen,
          icon: const Icon(Icons.arrow_back, size: 18),
          label: const Text(
            'Aylar',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double availableMiddleWidth =
                      (constraints.maxWidth - _dayColWidth - _totalColWidth)
                          .clamp(0.0, double.infinity);
                  final double effectiveColWidth = colCount > 0
                      ? (availableMiddleWidth / colCount).clamp(
                          _dataColWidth,
                          double.infinity,
                        )
                      : _dataColWidth;
                  final double gridContentWidth = colCount * effectiveColWidth;

                  return Column(
                    children: [
                      // Sabit üst başlık satırı
                      Row(
                        children: [
                          Container(
                            width: _dayColWidth,
                            height: _headerHeight,
                            decoration: BoxDecoration(
                              color: headerBg,
                              border: Border.all(
                                color: borderColor,
                                width: 0.8,
                              ),
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: Text(
                              monthLabel,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            child: ClipRect(
                              clipBehavior: Clip.hardEdge,
                              child: SingleChildScrollView(
                                controller: _horizontalHeaderController,
                                scrollDirection: Axis.horizontal,
                                child: SizedBox(
                                  width: gridContentWidth,
                                  child: Row(
                                    children: [
                                      for (int c = 0; c < colCount; c++)
                                        InkWell(
                                          onTap: () => _toggleSelectColumn(c),
                                          child: Container(
                                            width: effectiveColWidth,
                                            height: _headerHeight,
                                            decoration: BoxDecoration(
                                              color: _selectedColIndex == c
                                                  ? selectedHeaderBg
                                                  : headerBg,
                                              border: Border(
                                                top: BorderSide(
                                                  color: borderColor,
                                                  width: 0.8,
                                                ),
                                                right: BorderSide(
                                                  color: borderColor,
                                                  width: 0.8,
                                                ),
                                                bottom: BorderSide(
                                                  color: borderColor,
                                                  width: 0.8,
                                                ),
                                              ),
                                            ),
                                            alignment: Alignment.center,
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 4,
                                            ),
                                            child: Text(
                                              _sheet.columns[c],
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                                color: _selectedColIndex == c
                                                    ? colorScheme
                                                          .onPrimaryContainer
                                                    : null,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: _totalColWidth,
                            height: _headerHeight,
                            decoration: BoxDecoration(
                              color: headerBg,
                              border: Border(
                                top: BorderSide(color: borderColor, width: 0.8),
                                right: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                                bottom: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                              ),
                            ),
                            alignment: Alignment.center,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: const Text(
                              'Toplam',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),

                      // Sabit yükseklikli ve hizalı satır listesi
                      Expanded(
                        child: Scrollbar(
                          controller: _verticalController,
                          thumbVisibility: true,
                          child: ListView.builder(
                            controller: _verticalController,
                            itemExtent: _rowHeight,
                            itemCount: rowCount,
                            itemBuilder: (context, r) {
                              final bool isTodayRow =
                                  isCurrentYearAndMonth && (r + 1 == today.day);
                              final Color? rowTint = isTodayRow
                                  ? colorScheme.primaryContainer.withValues(
                                      alpha: 0.25,
                                    )
                                  : null;
                              final Color dayCellBg = isTodayRow
                                  ? colorScheme.primaryContainer.withValues(
                                      alpha: 0.65,
                                    )
                                  : headerBg.withValues(alpha: 0.45);

                              return SizedBox(
                                height: _rowHeight,
                                child: Row(
                                  children: [
                                    Container(
                                      width: _dayColWidth,
                                      height: _rowHeight,
                                      decoration: BoxDecoration(
                                        color: dayCellBg,
                                        border: Border(
                                          left: BorderSide(
                                            color: borderColor,
                                            width: 0.8,
                                          ),
                                          right: BorderSide(
                                            color: borderColor,
                                            width: 0.8,
                                          ),
                                          bottom: BorderSide(
                                            color: borderColor,
                                            width: 0.8,
                                          ),
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '${r + 1}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isTodayRow
                                              ? FontWeight.bold
                                              : FontWeight.w600,
                                          color: isTodayRow
                                              ? colorScheme.onPrimaryContainer
                                              : null,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      child: Listener(
                                        onPointerDown: (_) {
                                          _isPointerDraggingTable = false;
                                        },
                                        onPointerMove: (event) {
                                          if (event.delta.dx.abs() > 2 &&
                                              event.delta.dx.abs() >
                                                  event.delta.dy.abs()) {
                                            if (!_isPointerDraggingTable) {
                                              _isPointerDraggingTable = true;
                                              FocusManager.instance.primaryFocus
                                                  ?.unfocus();
                                            }
                                            _scrollTableHorizontallyBy(
                                              event.delta.dx,
                                            );
                                          }
                                        },
                                        onPointerUp: (_) {
                                          _isPointerDraggingTable = false;
                                        },
                                        child: ClipRect(
                                          clipBehavior: Clip.hardEdge,
                                          child: SingleChildScrollView(
                                            controller:
                                                _rowHorizontalControllers[r],
                                            scrollDirection: Axis.horizontal,
                                            child: SizedBox(
                                              width: gridContentWidth,
                                              height: _rowHeight,
                                              child: Row(
                                                children: [
                                                  for (
                                                    int c = 0;
                                                    c < colCount;
                                                    c++
                                                  )
                                                    Container(
                                                      width: effectiveColWidth,
                                                      height: _rowHeight,
                                                      decoration: BoxDecoration(
                                                        color:
                                                            _selectedColIndex ==
                                                                c
                                                            ? selectedCellBg
                                                            : rowTint,
                                                        border: Border(
                                                          right: BorderSide(
                                                            color: borderColor,
                                                            width: 0.8,
                                                          ),
                                                          bottom: BorderSide(
                                                            color: borderColor,
                                                            width: 0.8,
                                                          ),
                                                        ),
                                                      ),
                                                      alignment:
                                                          Alignment.center,
                                                      child: TextField(
                                                        controller:
                                                            _controllers[r][c],
                                                        maxLines: 1,
                                                        scrollPhysics:
                                                            const NeverScrollableScrollPhysics(),
                                                        style: const TextStyle(
                                                          fontSize: 13,
                                                        ),
                                                        textAlignVertical:
                                                            TextAlignVertical
                                                                .center,
                                                        decoration:
                                                            const InputDecoration(
                                                              isDense: true,
                                                              contentPadding:
                                                                  EdgeInsets.symmetric(
                                                                    horizontal:
                                                                        6,
                                                                    vertical: 6,
                                                                  ),
                                                              border:
                                                                  InputBorder
                                                                      .none,
                                                            ),
                                                        onChanged: (value) =>
                                                            _onCellChanged(
                                                              r,
                                                              c,
                                                              value,
                                                            ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                    Container(
                                      width: _totalColWidth,
                                      height: _rowHeight,
                                      decoration: BoxDecoration(
                                        color: isTodayRow
                                            ? colorScheme.primaryContainer
                                                  .withValues(alpha: 0.35)
                                            : headerBg.withValues(alpha: 0.35),
                                        border: Border(
                                          right: BorderSide(
                                            color: borderColor,
                                            width: 0.8,
                                          ),
                                          bottom: BorderSide(
                                            color: borderColor,
                                            width: 0.8,
                                          ),
                                        ),
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                      ),
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        _formatTotal(_sheet.rowTotal(r)),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ),

                      // Sabit genel toplam satırı
                      Row(
                        children: [
                          Container(
                            width: 112,
                            height: _footerHeight,
                            decoration: BoxDecoration(
                              color: headerBg.withValues(alpha: 0.4),
                              border: Border(
                                left: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                                top: BorderSide(color: borderColor, width: 0.8),
                                bottom: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.centerLeft,
                            child: const Text(
                              'Genel Toplam',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          Expanded(
                            child: Container(
                              height: _footerHeight,
                              decoration: BoxDecoration(
                                color: headerBg.withValues(alpha: 0.4),
                                border: Border(
                                  top: BorderSide(
                                    color: borderColor,
                                    width: 0.8,
                                  ),
                                  bottom: BorderSide(
                                    color: borderColor,
                                    width: 0.8,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Container(
                            width: _totalColWidth,
                            height: _footerHeight,
                            decoration: BoxDecoration(
                              color: colorScheme.primaryContainer.withValues(
                                alpha: 0.55,
                              ),
                              border: Border(
                                left: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                                right: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                                top: BorderSide(color: borderColor, width: 0.8),
                                bottom: BorderSide(
                                  color: borderColor,
                                  width: 0.8,
                                ),
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            alignment: Alignment.centerRight,
                            child: Text(
                              totalSum == 0 ? '0 ₺' : _formatTotal(totalSum),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: colorScheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _addColumn,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.view_column_outlined, size: 15),
                  label: const Text(
                    'Sütun Ekle',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: canRemoveColumn ? _removeSelectedColumn : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.delete_outline, size: 15),
                  label: const Text(
                    'Sütun Kaldır',
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _undoStack.isNotEmpty ? _undoLastChange : null,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 34),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 4,
                    ),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.undo, size: 15),
                  label: const Text('Geri Al', style: TextStyle(fontSize: 12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
