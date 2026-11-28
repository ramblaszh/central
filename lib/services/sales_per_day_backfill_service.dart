import 'dart:convert';

import '../data/database_provider.dart';
import '../data/db_utils.dart';

class SalesPerDayBackfillService {
  final DatabaseProvider _db;

  SalesPerDayBackfillService(this._db);

  /// SQL expression that resolves to the effective accounting date,
  /// falling back to SaleDate when AccountDate is NULL.
  static const _effectiveDateExpr =
      'COALESCE([AccountDate], CAST([SaleDate] AS date))';

  Future<void> backfillAllIfEmpty() async {
    if (!await _hasSalesPerDayTable()) {
      return;
    }

    final salesCount = await _countRows('Sales');
    if (salesCount == 0) {
      return;
    }

    final summaryCount = await _countRows('SalesPerDay');
    if (summaryCount > 0) {
      return;
    }

    final rows = await _db.rawQuery(
      'SELECT DISTINCT CONVERT(VARCHAR(10), $_effectiveDateExpr, 120) AS [AccountDay] '
      'FROM [dbo].[Sales] ORDER BY [AccountDay] ASC',
    );

    final dates = <DateTime>[];
    for (final row in rows) {
      final parsed = DateTime.tryParse(row['AccountDay']?.toString() ?? '');
      if (parsed != null) {
        dates.add(DateTime(parsed.year, parsed.month, parsed.day));
      }
    }

    await refreshDays(dates, markBackfilled: true);
  }

  Future<void> refreshDays(
    Iterable<DateTime> dates, {
    bool markBackfilled = false,
  }) async {
    if (!await _hasSalesPerDayTable()) {
      return;
    }

    final distinctDates = <String, DateTime>{};
    for (final date in dates) {
      final normalized = DateTime(date.year, date.month, date.day);
      distinctDates[_dateKey(normalized)] = normalized;
    }

    if (distinctDates.isEmpty) {
      return;
    }

    final validColumns = await _getTableColumns('SalesPerDay');
    if (validColumns.isEmpty) {
      return;
    }

    for (final dateKey in distinctDates.keys) {
      final rows = await _db.rawQuery(
        _salesColumnsQuery,
        [dateKey, dateKey],
      );

      if (rows.isEmpty) {
        await _db.delete(
          'SalesPerDay',
          where: 'AccountDate = ?',
          whereArgs: [dateKey],
        );
        continue;
      }

      final existing = await _db.query(
        'SalesPerDay',
        where: 'AccountDate = ?',
        whereArgs: [dateKey],
      );

      final data = _aggregateRows(
        rows,
        distinctDates[dateKey]!,
        validColumns: validColumns,
        markBackfilled:
            markBackfilled || ((_parseInt(existing.firstOrNull?['IsBackfilled']) ?? 0) == 1),
      );

      if (existing.isEmpty) {
        await _db.insert('SalesPerDay', data);
        continue;
      }

      final id = _parseInt(existing.first['ID']);
      if (id == null) {
        continue;
      }

      final updateData = Map<String, dynamic>.from(data)..remove('AccountDate');
      await _db.update('SalesPerDay', updateData, where: 'ID = ?', whereArgs: [id]);
    }
  }

  Future<bool> _hasSalesPerDayTable() async {
    final rows = await _db.rawQuery(
      'SELECT 1 FROM INFORMATION_SCHEMA.TABLES WHERE TABLE_NAME = ?',
      ['SalesPerDay'],
    );
    return rows.isNotEmpty;
  }

  Future<Set<String>> _getTableColumns(String tableName) async {
    final rows = await _db.rawQuery(
      'SELECT COLUMN_NAME FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = ?',
      [tableName],
    );
    return rows
        .map((row) => row['COLUMN_NAME']?.toString() ?? '')
        .where((column) => column.isNotEmpty)
        .toSet();
  }

  Future<int> _countRows(String tableName) async {
    try {
      final rows = await _db.rawQuery(
        'SELECT COUNT(*) AS [cnt] FROM [dbo].[$tableName]',
      );
      if (rows.isEmpty) {
        return 0;
      }
      return _parseInt(rows.first['cnt']) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  Map<String, dynamic> _aggregateRows(
    List<Map<String, dynamic>> rows,
    DateTime date, {
    required Set<String> validColumns,
    required bool markBackfilled,
  }) {
    double totalSales = 0;
    double totalCost = 0;
    double totalDiscount = 0;
    int itemCount = 0;
    int refundCount = 0;
    double refundAmount = 0;
    final invoiceNumbers = <String>{};

    final operatorMap = <String, _BreakdownAccumulator>{};
    final categoryMap = <String, _BreakdownAccumulator>{};
    final diningAreaMap = <String, _BreakdownAccumulator>{};
    final paymentMethodMap = <String, _BreakdownAccumulator>{};
    final hourlyMap = <int, _HourlyAccumulator>{};

    for (final row in rows) {
      final isCancelled = (_parseInt(row['IsCancelled']) ?? 0) == 1;
      final quantity = _parseDouble(row['Quantity']) ?? 0;
      final unitPrice = _parseDouble(row['UnitPrice']) ?? 0;
      final unitCost = _parseDouble(row['UnitCost']) ?? 0;
      final discount = _parseDouble(row['Discount']) ?? 0;
      final discountTicket = _parseDouble(row['DiscountAmountTicket']) ?? 0;
      final invoiceNumber = row['InvoiceNumber']?.toString() ?? '';
      final operatorName = row['OperatorName']?.toString() ?? 'Sin operador';
      final category = row['CategoryDescription']?.toString() ?? 'Sin categoria';
      final diningArea = row['DiningArea']?.toString() ?? 'Sin area';
      final paymentMethod = row['PaymentMethod']?.toString() ?? 'Sin metodo';
      final saleDate = DateTime.tryParse(row['SaleDate']?.toString() ?? '');
      final hour = saleDate?.hour ?? 0;

      final lineTotal = (quantity * unitPrice) - discount - discountTicket;

      if (isCancelled || quantity < 0) {
        refundCount++;
        refundAmount += lineTotal.abs();
      }

      totalSales += lineTotal;
      totalCost += quantity.abs() * unitCost;
      totalDiscount += discount + discountTicket;
      itemCount += quantity.abs().round();

      if (invoiceNumber.isNotEmpty) {
        invoiceNumbers.add(invoiceNumber);
      }

      _accumulateBreakdown(
        operatorMap,
        operatorName,
        lineTotal,
        quantity,
        unitCost,
        invoiceNumber,
      );
      _accumulateBreakdown(
        categoryMap,
        category,
        lineTotal,
        quantity,
        unitCost,
        invoiceNumber,
      );
      _accumulateBreakdown(
        diningAreaMap,
        diningArea,
        lineTotal,
        quantity,
        unitCost,
        invoiceNumber,
      );
      _accumulateBreakdown(
        paymentMethodMap,
        paymentMethod,
        lineTotal,
        quantity,
        unitCost,
        invoiceNumber,
      );

      final hourAccumulator = hourlyMap.putIfAbsent(
        hour,
        () => _HourlyAccumulator(),
      );
      hourAccumulator.totalSales += lineTotal;
      hourAccumulator.itemCount += quantity.abs().round();
      if (invoiceNumber.isNotEmpty) {
        hourAccumulator.invoiceNumbers.add(invoiceNumber);
      }
    }

    final ticketCount = invoiceNumbers.length;
    final avgTicket = ticketCount > 0 ? totalSales / ticketCount : 0.0;
    final dateKey = _dateKey(date);

    return <String, dynamic>{
      if (validColumns.contains('AccountDate')) 'AccountDate': dateKey,
      if (validColumns.contains('Turn')) 'Turn': 1,
      if (validColumns.contains('TotalSales')) 'TotalSales': totalSales,
      if (validColumns.contains('TicketCount')) 'TicketCount': ticketCount,
      if (validColumns.contains('ItemCount')) 'ItemCount': itemCount,
      if (validColumns.contains('TotalCost')) 'TotalCost': totalCost,
      if (validColumns.contains('TotalDiscount')) 'TotalDiscount': totalDiscount,
      if (validColumns.contains('RefundCount')) 'RefundCount': refundCount,
      if (validColumns.contains('RefundAmount')) 'RefundAmount': refundAmount,
      if (validColumns.contains('AvgTicket')) 'AvgTicket': avgTicket,
      if (validColumns.contains('OperatorBreakdownJson'))
        'OperatorBreakdownJson': _encodeBreakdowns(operatorMap),
      if (validColumns.contains('CategoryBreakdownJson'))
        'CategoryBreakdownJson': _encodeBreakdowns(categoryMap),
      if (validColumns.contains('DiningAreaBreakdownJson'))
        'DiningAreaBreakdownJson': _encodeBreakdowns(diningAreaMap),
      if (validColumns.contains('PaymentMethodBreakdownJson'))
        'PaymentMethodBreakdownJson': _encodeBreakdowns(paymentMethodMap),
      if (validColumns.contains('HourlyBreakdownJson'))
        'HourlyBreakdownJson': _encodeHourly(hourlyMap),
      if (validColumns.contains('IsBackfilled')) 'IsBackfilled': markBackfilled ? 1 : 0,
      if (validColumns.contains('NeedsCompaction')) 'NeedsCompaction': 0,
      if (validColumns.contains('LastModified'))
        'LastModified': DateTime.now().toIso8601String(),
    };
  }

  void _accumulateBreakdown(
    Map<String, _BreakdownAccumulator> map,
    String name,
    double lineTotal,
    double quantity,
    double unitCost,
    String invoiceNumber,
  ) {
    final accumulator = map.putIfAbsent(name, () => _BreakdownAccumulator());
    accumulator.totalSales += lineTotal;
    accumulator.itemCount += quantity.abs().round();
    accumulator.totalCost += quantity.abs() * unitCost;
    if (invoiceNumber.isNotEmpty) {
      accumulator.invoiceNumbers.add(invoiceNumber);
    }
  }

  String? _encodeBreakdowns(Map<String, _BreakdownAccumulator> map) {
    if (map.isEmpty) {
      return null;
    }

    final list = map.entries
        .map(
          (entry) => {
            'n': entry.key,
            's': entry.value.totalSales,
            't': entry.value.invoiceNumbers.length,
            'i': entry.value.itemCount,
            'c': entry.value.totalCost,
          },
        )
        .toList();
    return jsonEncode(list);
  }

  String? _encodeHourly(Map<int, _HourlyAccumulator> map) {
    if (map.isEmpty) {
      return null;
    }

    final list = map.entries
        .map(
          (entry) => {
            'h': entry.key,
            's': entry.value.totalSales,
            't': entry.value.invoiceNumbers.length,
            'i': entry.value.itemCount,
          },
        )
        .toList()
      ..sort((a, b) => (a['h'] as int).compareTo(b['h'] as int));
    return jsonEncode(list);
  }

  int? _parseInt(dynamic value) {
    return parseInt(value);
  }

  double? _parseDouble(dynamic value) {
    return parseDouble(value);
  }

  static const _salesColumnsQuery =
      'SELECT [Quantity], [UnitPrice], [UnitCost], [Discount], '
      '[DiscountAmountTicket], [InvoiceNumber], [OperatorName], '
      '[CategoryDescription], [DiningArea], [PaymentMethod], '
      '[SaleDate], [IsCancelled] '
      'FROM [dbo].[Sales] WHERE $_effectiveDateExpr >= ? AND $_effectiveDateExpr <= ?';
}

class _BreakdownAccumulator {
  double totalSales = 0;
  int itemCount = 0;
  double totalCost = 0;
  final Set<String> invoiceNumbers = <String>{};
}

class _HourlyAccumulator {
  double totalSales = 0;
  int itemCount = 0;
  final Set<String> invoiceNumbers = <String>{};
}