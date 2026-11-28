// Central MsSqlProvider - Direct copy from TPV app's ODBC-based MSSQL provider.
// This file provides the same ODBC FFI interface for SQL Server access.
// See tres-zero-fe/lib/server/lib/src/data/mssql_provider.dart for the original.

import 'dart:async';
import 'dart:ffi';
import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:ffi/ffi.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'database_provider.dart';
import '../utils/logging_util.dart';

String formatMsSqlUnicodeLiteral(String value) {
  final escaped = value.replaceAll("'", "''");
  if (escaped.length <= 2000) return "N'$escaped'";
  final chunks = <String>[];
  for (var start = 0; start < value.length;) {
    var end = start + 2000 < value.length ? start + 2000 : value.length;
    // Split before escaping so an apostrophe pair cannot straddle SQL literals.
    if (end < value.length &&
        value.codeUnitAt(end - 1) >= 0xd800 &&
        value.codeUnitAt(end - 1) <= 0xdbff &&
        value.codeUnitAt(end) >= 0xdc00 &&
        value.codeUnitAt(end) <= 0xdfff) {
      end++;
    }
    final chunk = value.substring(start, end).replaceAll("'", "''");
    chunks.add(chunks.isEmpty
        ? "CAST(N'$chunk' AS NVARCHAR(MAX))" : "N'$chunk'");
    start = end;
  }
  return '(${chunks.join(' + ')})';
}

// ODBC Constants
const int SQL_SUCCESS = 0;
const int SQL_SUCCESS_WITH_INFO = 1;
const int SQL_NO_DATA = 100;
const int SQL_ERROR = -1;
const int SQL_INVALID_HANDLE = -2;
const int SQL_HANDLE_ENV = 1;
const int SQL_HANDLE_DBC = 2;
const int SQL_HANDLE_STMT = 3;
const int SQL_ATTR_ODBC_VERSION = 200;
const int SQL_OV_ODBC3 = 3;
const int SQL_NTS = -3;
const int SQL_DRIVER_NOPROMPT = 0;
const int SQL_C_CHAR = 1;
const int SQL_C_WCHAR = -8;
const int SQL_C_BINARY = -2;
const int SQL_CHAR = 1;
const int SQL_VARCHAR = 12;
const int SQL_INTEGER = 4;
const int SQL_C_SLONG = -16;
const int SQL_NULL_DATA = -1;
const int SQL_LONGVARCHAR = -1;
const int SQL_LONGVARBINARY = -4;
const int SQL_VARBINARY = -3;
const int SQL_BINARY = -2;
const int SQL_NO_TOTAL = -4;
const int SQL_ATTR_AUTOCOMMIT = 102;
const int SQL_AUTOCOMMIT_ON = 1;
const int SQL_AUTOCOMMIT_OFF = 0;
const int SQL_COMMIT = 0;
const int SQL_ROLLBACK = 1;

String _decodeNativeString(Pointer<Uint8> buffer, {int? length}) {
  int len = length ?? 0;
  if (length == null) {
    while (buffer[len] != 0) {
      len++;
      if (len > 65536) break;
    }
  } else if (length < 0) {
    return '';
  }
  if (len == 0) return '';
  final bytes = Uint8List(len);
  for (var i = 0; i < len; i++) {
    bytes[i] = buffer[i];
  }
  try {
    return utf8.decode(bytes);
  } catch (_) {
    return latin1.decode(bytes);
  }
}

// ODBC Function typedefs
typedef SQLAllocHandleNative = Int16 Function(Int16 handleType,
    Pointer<Void> inputHandle, Pointer<Pointer<Void>> outputHandle);
typedef SQLAllocHandleDart = int Function(int handleType,
    Pointer<Void> inputHandle, Pointer<Pointer<Void>> outputHandle);
typedef SQLSetEnvAttrNative = Int16 Function(Pointer<Void> envHandle,
    Int32 attribute, Pointer<Void> value, Int32 stringLength);
typedef SQLSetEnvAttrDart = int Function(Pointer<Void> envHandle, int attribute,
    Pointer<Void> value, int stringLength);
typedef SQLDriverConnectNative = Int16 Function(
    Pointer<Void> connHandle,
    Pointer<Void> windowHandle,
    Pointer<Utf8> inConnStr,
    Int16 inConnStrLen,
    Pointer<Utf8> outConnStr,
    Int16 outConnStrMax,
    Pointer<Int16> outConnStrLen,
    Uint16 driverCompletion);
typedef SQLDriverConnectDart = int Function(
    Pointer<Void> connHandle,
    Pointer<Void> windowHandle,
    Pointer<Utf8> inConnStr,
    int inConnStrLen,
    Pointer<Utf8> outConnStr,
    int outConnStrMax,
    Pointer<Int16> outConnStrLen,
    int driverCompletion);
typedef SQLExecDirectNative = Int16 Function(
    Pointer<Void> stmtHandle, Pointer<Utf8> sqlStr, Int32 sqlStrLen);
typedef SQLExecDirectDart = int Function(
    Pointer<Void> stmtHandle, Pointer<Utf8> sqlStr, int sqlStrLen);
typedef SQLExecDirectWNative = Int16 Function(
    Pointer<Void> stmtHandle, Pointer<Utf16> sqlStr, Int32 sqlStrLen);
typedef SQLExecDirectWDart = int Function(
    Pointer<Void> stmtHandle, Pointer<Utf16> sqlStr, int sqlStrLen);
typedef SQLNumResultColsNative = Int16 Function(
    Pointer<Void> stmtHandle, Pointer<Int16> columnCount);
typedef SQLNumResultColsDart = int Function(
    Pointer<Void> stmtHandle, Pointer<Int16> columnCount);
typedef SQLDescribeColNative = Int16 Function(
    Pointer<Void> stmtHandle,
    Uint16 columnNumber,
    Pointer<Utf8> columnName,
    Int16 bufferLength,
    Pointer<Int16> nameLength,
    Pointer<Int16> dataType,
    Pointer<Uint32> columnSize,
    Pointer<Int16> decimalDigits,
    Pointer<Int16> nullable);
typedef SQLDescribeColDart = int Function(
    Pointer<Void> stmtHandle,
    int columnNumber,
    Pointer<Utf8> columnName,
    int bufferLength,
    Pointer<Int16> nameLength,
    Pointer<Int16> dataType,
    Pointer<Uint32> columnSize,
    Pointer<Int16> decimalDigits,
    Pointer<Int16> nullable);
typedef SQLFetchNative = Int16 Function(Pointer<Void> stmtHandle);
typedef SQLFetchDart = int Function(Pointer<Void> stmtHandle);
typedef SQLGetDataNative = Int16 Function(
    Pointer<Void> stmtHandle,
    Uint16 columnNumber,
    Int16 targetType,
    Pointer<Void> targetValue,
    Int64 bufferLength,
    Pointer<Int64> indicator);
typedef SQLGetDataDart = int Function(
    Pointer<Void> stmtHandle,
    int columnNumber,
    int targetType,
    Pointer<Void> targetValue,
    int bufferLength,
    Pointer<Int64> indicator);
typedef SQLFreeHandleNative = Int16 Function(
    Int16 handleType, Pointer<Void> handle);
typedef SQLFreeHandleDart = int Function(int handleType, Pointer<Void> handle);
typedef SQLDisconnectNative = Int16 Function(Pointer<Void> connHandle);
typedef SQLDisconnectDart = int Function(Pointer<Void> connHandle);
typedef SQLRowCountNative = Int16 Function(
    Pointer<Void> stmtHandle, Pointer<Int64> rowCount);
typedef SQLRowCountDart = int Function(
    Pointer<Void> stmtHandle, Pointer<Int64> rowCount);
typedef SQLMoreResultsNative = Int16 Function(Pointer<Void> stmtHandle);
typedef SQLMoreResultsDart = int Function(Pointer<Void> stmtHandle);
typedef SQLGetDiagRecNative = Int16 Function(
    Int16 handleType,
    Pointer<Void> handle,
    Int16 recNumber,
    Pointer<Utf8> sqlState,
    Pointer<Int32> nativeError,
    Pointer<Utf8> messageText,
    Int16 bufferLength,
    Pointer<Int16> textLength);
typedef SQLGetDiagRecDart = int Function(
    int handleType,
    Pointer<Void> handle,
    int recNumber,
    Pointer<Utf8> sqlState,
    Pointer<Int32> nativeError,
    Pointer<Utf8> messageText,
    int bufferLength,
    Pointer<Int16> textLength);
typedef SQLSetConnectAttrNative = Int16 Function(Pointer<Void> connHandle,
    Int32 attribute, Pointer<Void> value, Int32 stringLength);
typedef SQLSetConnectAttrDart = int Function(Pointer<Void> connHandle,
    int attribute, Pointer<Void> value, int stringLength);
typedef SQLEndTranNative = Int16 Function(
    Int16 handleType, Pointer<Void> handle, Int16 completionType);
typedef SQLEndTranDart = int Function(
    int handleType, Pointer<Void> handle, int completionType);

class _MsSqlConnection
    implements DatabaseProvider, BoundedRawQueryDatabaseProvider {
  final String connectionString;
  bool _isConnected = false;
  final Object _lockZoneKey = Object();
  static const Duration _lockWaitLogThreshold = Duration(milliseconds: 250);
  static const Duration _operationLogThreshold = Duration(seconds: 1);

  @override
  bool get isSqlServer => true;

  Completer<void>? _queryLock;
  Object? _activeLockToken;
  String? _activeLockOperation;
  DateTime? _activeLockStartedAt;
  int _transactionDepth = 0;

  bool get _isInsideTransaction => _transactionDepth > 0;

  bool _setAutoCommit(bool enabled) {
    final result = _sqlSetConnectAttr(
      _connHandle,
      SQL_ATTR_AUTOCOMMIT,
      Pointer.fromAddress(enabled ? SQL_AUTOCOMMIT_ON : SQL_AUTOCOMMIT_OFF),
      0,
    );
    return _isSuccess(result);
  }

  String _summarizeSql(String sql, {int maxLength = 180}) {
    final singleLine = sql.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (singleLine.length <= maxLength) {
      return singleLine;
    }
    return '${singleLine.substring(0, maxLength)}...';
  }

  Future<T> _runLocked<T>(String operation, Future<T> Function() fn) async {
    final waitStartedAt = DateTime.now();
    while (_queryLock != null) {
      await _queryLock!.future;
    }

    final waited = DateTime.now().difference(waitStartedAt);
    if (waited >= _lockWaitLogThreshold) {
      LoggingUtil.warning(
        '[MsSqlProvider] Lock wait ${waited.inMilliseconds}ms before $operation '
        '(previous=${_activeLockOperation ?? '<unknown>'})',
      );
    }

    _queryLock = Completer<void>();
    final token = Object();
    _activeLockToken = token;
    _activeLockOperation = operation;
    _activeLockStartedAt = DateTime.now();
    try {
      return await runZoned(
        () => fn(),
        zoneValues: {_lockZoneKey: token},
      );
    } finally {
      final startedAt = _activeLockStartedAt;
      final duration = startedAt == null
          ? Duration.zero
          : DateTime.now().difference(startedAt);
      if (duration >= _operationLogThreshold) {
        LoggingUtil.info(
          '[MsSqlProvider] Completed $operation in ${duration.inMilliseconds}ms',
        );
      }
      _activeLockToken = null;
      _activeLockOperation = null;
      _activeLockStartedAt = null;
      final completer = _queryLock!;
      _queryLock = null;
      completer.complete();
    }
  }

  Future<T> _withLock<T>(Future<T> Function() fn, {required String operation}) async {
    final zoneToken = Zone.current[_lockZoneKey];
    if (zoneToken != null && identical(zoneToken, _activeLockToken)) {
      return fn();
    }
    return _runLocked(operation, fn);
  }

  late DynamicLibrary _odbc;
  Pointer<Void> _envHandle = nullptr;
  Pointer<Void> _connHandle = nullptr;

  late SQLAllocHandleDart _sqlAllocHandle;
  late SQLSetEnvAttrDart _sqlSetEnvAttr;
  late SQLDriverConnectDart _sqlDriverConnect;
  late SQLExecDirectDart _sqlExecDirect;
  late SQLExecDirectWDart _sqlExecDirectW;
  late SQLNumResultColsDart _sqlNumResultCols;
  late SQLDescribeColDart _sqlDescribeCol;
  late SQLFetchDart _sqlFetch;
  late SQLGetDataDart _sqlGetData;
  late SQLFreeHandleDart _sqlFreeHandle;
  late SQLDisconnectDart _sqlDisconnect;
  late SQLRowCountDart _sqlRowCount;
  late SQLMoreResultsDart _sqlMoreResults;
  late SQLGetDiagRecDart _sqlGetDiagRec;
  late SQLSetConnectAttrDart _sqlSetConnectAttr;
  late SQLEndTranDart _sqlEndTran;

  _MsSqlConnection(this.connectionString);

  String _toOdbcConnectionString(String connStr) {
    if (connStr.toLowerCase().contains('driver=')) return connStr;
    final params = <String, String>{};
    for (var part in connStr.split(';')) {
      final idx = part.indexOf('=');
      if (idx > 0) {
        params[part.substring(0, idx).trim().toLowerCase()] =
            part.substring(idx + 1).trim();
      }
    }
    final odbcParts = <String>['Driver={ODBC Driver 17 for SQL Server}'];
    if (params.containsKey('data source') || params.containsKey('server')) {
      odbcParts.add('Server=${params['data source'] ?? params['server']}');
    }
    if (params.containsKey('initial catalog') ||
        params.containsKey('database')) {
      odbcParts
          .add('Database=${params['initial catalog'] ?? params['database']}');
    }
    if (params.containsKey('integrated security') &&
        (params['integrated security']!.toLowerCase() == 'sspi' ||
            params['integrated security']!.toLowerCase() == 'true')) {
      odbcParts.add('Trusted_Connection=yes');
    }
    if (params.containsKey('user id') || params.containsKey('uid')) {
      odbcParts.add('Uid=${params['user id'] ?? params['uid']}');
    }
    if (params.containsKey('password') || params.containsKey('pwd')) {
      odbcParts.add('Pwd=${params['password'] ?? params['pwd']}');
    }
    if (params.containsKey('trustservercertificate') &&
        params['trustservercertificate']!.toLowerCase() == 'true') {
      odbcParts.add('TrustServerCertificate=yes');
    }
    return odbcParts.join(';');
  }

  void _loadOdbcFunctions() {
    _odbc = DynamicLibrary.open('odbc32.dll');
    _sqlAllocHandle =
        _odbc.lookupFunction<SQLAllocHandleNative, SQLAllocHandleDart>(
            'SQLAllocHandle');
    _sqlSetEnvAttr =
        _odbc.lookupFunction<SQLSetEnvAttrNative, SQLSetEnvAttrDart>(
            'SQLSetEnvAttr');
    _sqlDriverConnect =
        _odbc.lookupFunction<SQLDriverConnectNative, SQLDriverConnectDart>(
            'SQLDriverConnectA');
    _sqlExecDirect =
        _odbc.lookupFunction<SQLExecDirectNative, SQLExecDirectDart>(
            'SQLExecDirectA');
    _sqlExecDirectW =
        _odbc.lookupFunction<SQLExecDirectWNative, SQLExecDirectWDart>(
            'SQLExecDirectW');
    _sqlNumResultCols =
        _odbc.lookupFunction<SQLNumResultColsNative, SQLNumResultColsDart>(
            'SQLNumResultCols');
    _sqlDescribeCol =
        _odbc.lookupFunction<SQLDescribeColNative, SQLDescribeColDart>(
            'SQLDescribeColA');
    _sqlFetch = _odbc.lookupFunction<SQLFetchNative, SQLFetchDart>('SQLFetch');
    _sqlGetData =
        _odbc.lookupFunction<SQLGetDataNative, SQLGetDataDart>('SQLGetData');
    _sqlFreeHandle =
        _odbc.lookupFunction<SQLFreeHandleNative, SQLFreeHandleDart>(
            'SQLFreeHandle');
    _sqlDisconnect =
        _odbc.lookupFunction<SQLDisconnectNative, SQLDisconnectDart>(
            'SQLDisconnect');
    _sqlRowCount =
        _odbc.lookupFunction<SQLRowCountNative, SQLRowCountDart>('SQLRowCount');
    _sqlMoreResults =
        _odbc.lookupFunction<SQLMoreResultsNative, SQLMoreResultsDart>(
            'SQLMoreResults');
    _sqlGetDiagRec =
        _odbc.lookupFunction<SQLGetDiagRecNative, SQLGetDiagRecDart>(
            'SQLGetDiagRecA');
    _sqlSetConnectAttr =
        _odbc.lookupFunction<SQLSetConnectAttrNative, SQLSetConnectAttrDart>(
            'SQLSetConnectAttr');
    _sqlEndTran =
        _odbc.lookupFunction<SQLEndTranNative, SQLEndTranDart>('SQLEndTran');
  }

  bool _isSuccess(int result) =>
      result == SQL_SUCCESS ||
      result == SQL_SUCCESS_WITH_INFO ||
      result == SQL_NO_DATA;

  String _getErrorMessage(int handleType, Pointer<Void> handle) {
    final sqlState = calloc<Uint8>(6);
    final nativeError = calloc<Int32>();
    final messageText = calloc<Uint8>(1024);
    final textLength = calloc<Int16>();
    final result = _sqlGetDiagRec(handleType, handle, 1, sqlState.cast(),
        nativeError, messageText.cast(), 1024, textLength);
    String errorMsg = "Unknown error";
    if (_isSuccess(result)) {
      final stateStr = _decodeNativeString(sqlState);
      final msgStr = _decodeNativeString(messageText, length: textLength.value);
      errorMsg = "[$stateStr] $msgStr (Native error: ${nativeError.value})";
    }
    calloc.free(sqlState);
    calloc.free(nativeError);
    calloc.free(messageText);
    calloc.free(textLength);
    return errorMsg;
  }

  @override
  Future<void> init() async {
    _loadOdbcFunctions();
    final envHandlePtr = calloc<Pointer<Void>>();
    var result = _sqlAllocHandle(SQL_HANDLE_ENV, nullptr, envHandlePtr);
    if (!_isSuccess(result)) {
      calloc.free(envHandlePtr);
      throw Exception("Failed to allocate ODBC env handle");
    }
    _envHandle = envHandlePtr.value;
    calloc.free(envHandlePtr);
    result = _sqlSetEnvAttr(_envHandle, SQL_ATTR_ODBC_VERSION,
        Pointer.fromAddress(SQL_OV_ODBC3), 0);
    if (!_isSuccess(result)) throw Exception("Failed to set ODBC version");
    final connHandlePtr = calloc<Pointer<Void>>();
    result = _sqlAllocHandle(SQL_HANDLE_DBC, _envHandle, connHandlePtr);
    if (!_isSuccess(result)) {
      calloc.free(connHandlePtr);
      throw Exception("Failed to allocate ODBC conn handle");
    }
    _connHandle = connHandlePtr.value;
    calloc.free(connHandlePtr);
    final odbcConnStr = _toOdbcConnectionString(connectionString);
    final connStrPtr = odbcConnStr.toNativeUtf8();
    final outConnStr = calloc<Uint8>(1024).cast<Utf8>();
    final outConnStrLen = calloc<Int16>();
    result = _sqlDriverConnect(_connHandle, nullptr, connStrPtr, SQL_NTS,
        outConnStr, 1024, outConnStrLen, SQL_DRIVER_NOPROMPT);
    calloc.free(connStrPtr);
    calloc.free(outConnStr);
    calloc.free(outConnStrLen);
    if (!_isSuccess(result)) {
      final errorMsg = _getErrorMessage(SQL_HANDLE_DBC, _connHandle);
      throw Exception("Failed to connect to SQL Server: $errorMsg");
    }
    _isConnected = true;
    _setAutoCommit(true);
    try {
      await execute("SET IMPLICIT_TRANSACTIONS OFF");
    } catch (_) {}
  }

  Pointer<Void> _allocateStatement() {
    final stmtHandlePtr = calloc<Pointer<Void>>();
    final result = _sqlAllocHandle(SQL_HANDLE_STMT, _connHandle, stmtHandlePtr);
    if (!_isSuccess(result)) {
      calloc.free(stmtHandlePtr);
      throw Exception("Failed to allocate statement handle");
    }
    final stmtHandle = stmtHandlePtr.value;
    calloc.free(stmtHandlePtr);
    return stmtHandle;
  }

  List<String> _getColumnNames(Pointer<Void> stmtHandle, int columnCount) {
    final columnNames = <String>[];
    for (var i = 1; i <= columnCount; i++) {
      final colName = calloc<Uint8>(256);
      final nameLen = calloc<Int16>();
      final dataType = calloc<Int16>();
      final colSize = calloc<Uint32>();
      final decDigits = calloc<Int16>();
      final nullable = calloc<Int16>();
      _sqlDescribeCol(stmtHandle, i, colName.cast(), 256, nameLen, dataType,
          colSize, decDigits, nullable);
      columnNames.add(_decodeNativeString(colName, length: nameLen.value));
      calloc.free(colName);
      calloc.free(nameLen);
      calloc.free(dataType);
      calloc.free(colSize);
      calloc.free(decDigits);
      calloc.free(nullable);
    }
    return columnNames;
  }

  Map<String, int> _getColumnInfo(Pointer<Void> stmtHandle, int columnCount) {
    final columnTypes = <String, int>{};
    for (var i = 1; i <= columnCount; i++) {
      final colName = calloc<Uint8>(256);
      final nameLen = calloc<Int16>();
      final dataType = calloc<Int16>();
      final colSize = calloc<Uint32>();
      final decDigits = calloc<Int16>();
      final nullable = calloc<Int16>();
      _sqlDescribeCol(stmtHandle, i, colName.cast(), 256, nameLen, dataType,
          colSize, decDigits, nullable);
      columnTypes[_decodeNativeString(colName, length: nameLen.value)] =
          dataType.value;
      calloc.free(colName);
      calloc.free(nameLen);
      calloc.free(dataType);
      calloc.free(colSize);
      calloc.free(decDigits);
      calloc.free(nullable);
    }
    return columnTypes;
  }

  bool _isBinaryType(int sqlType) =>
      sqlType == SQL_BINARY ||
      sqlType == SQL_VARBINARY ||
      sqlType == SQL_LONGVARBINARY;

  List<int>? _readBinaryColumn(Pointer<Void> stmtHandle, int colIndex) {
    const chunkSize = 8192;
    final buffer = calloc<Uint8>(chunkSize);
    final indicator = calloc<Int64>();
    final allData = <int>[];
    try {
      while (true) {
        final result = _sqlGetData(stmtHandle, colIndex, SQL_C_BINARY,
            buffer.cast(), chunkSize, indicator);
        if (indicator.value == SQL_NULL_DATA) return null;
        if (result != SQL_SUCCESS && result != SQL_SUCCESS_WITH_INFO) break;
        int bytesToRead = (indicator.value > chunkSize || indicator.value == -4)
            ? chunkSize
            : indicator.value;
        if (bytesToRead <= 0) break;
        for (var i = 0; i < bytesToRead; i++) allData.add(buffer[i]);
        if (indicator.value >= 0 && indicator.value <= chunkSize) break;
      }
      return allData.isEmpty ? null : allData;
    } finally {
      calloc.free(buffer);
      calloc.free(indicator);
    }
  }

  String? _readStringColumn(Pointer<Void> stmtHandle, int colIndex) {
    const bufferBytes = 16384;
    final buffer = calloc<Uint16>(bufferBytes ~/ 2);
    final indicator = calloc<Int64>();
    final allChars = StringBuffer();
    try {
      while (true) {
        final result = _sqlGetData(stmtHandle, colIndex, SQL_C_WCHAR,
            buffer.cast(), bufferBytes, indicator);
        if (indicator.value == SQL_NULL_DATA) return null;
        if (result != SQL_SUCCESS && result != SQL_SUCCESS_WITH_INFO) break;
        int bytesAvailable = (indicator.value == -4)
            ? bufferBytes
            : (indicator.value < 0 ? -1 : indicator.value);
        if (bytesAvailable < 0) break;
        int charsToRead = (result == SQL_SUCCESS_WITH_INFO)
            ? (bufferBytes - 2) ~/ 2
            : bytesAvailable ~/ 2;
        if (charsToRead <= 0) break;
        for (var i = 0; i < charsToRead; i++) {
          final charCode = buffer[i];
          if (charCode == 0) break;
          allChars.writeCharCode(charCode);
        }
        if (result == SQL_SUCCESS) break;
      }
      return allChars.toString();
    } finally {
      calloc.free(buffer);
      calloc.free(indicator);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> query(String table,
      {String? where, List<dynamic>? whereArgs}) {
    final whereSummary = where == null || where.isEmpty ? '' : ' where=$where';
    return _withLock(
      () => _queryImpl(table, where: where, whereArgs: whereArgs),
      operation: 'query [$table]$whereSummary',
    );
  }

  Future<List<Map<String, dynamic>>> _queryImpl(String table,
      {String? where, List<dynamic>? whereArgs}) async {
    if (!_isConnected) throw Exception("Database not connected");
    var sql = "SELECT * FROM [$table]";
    if (where != null && where.isNotEmpty) {
      var processedWhere = where;
      if (whereArgs != null) {
        for (var arg in whereArgs)
          processedWhere =
              processedWhere.replaceFirst('?', _formatSqlValue(arg));
      }
      sql += " WHERE $processedWhere";
    }
    final stmtHandle = _allocateStatement();
    try {
      var result = _executeWide(stmtHandle, sql);
      if (!_isSuccess(result))
        throw Exception(
            "Failed to execute query: ${_getErrorMessage(SQL_HANDLE_STMT, stmtHandle)}\nSQL: $sql");
      final colCountPtr = calloc<Int16>();
      _sqlNumResultCols(stmtHandle, colCountPtr);
      final columnCount = colCountPtr.value;
      calloc.free(colCountPtr);
      final columnNames = _getColumnNames(stmtHandle, columnCount);
      final columnTypes = _getColumnInfo(stmtHandle, columnCount);
      final results = <Map<String, dynamic>>[];
      while (_sqlFetch(stmtHandle) == SQL_SUCCESS) {
        final row = <String, dynamic>{};
        for (var i = 1; i <= columnCount; i++) {
          final colName = columnNames[i - 1];
          final colType = columnTypes[colName] ?? 0;
          row[colName] = _isBinaryType(colType)
              ? _readBinaryColumn(stmtHandle, i)
              : _readStringColumn(stmtHandle, i);
        }
        results.add(row);
      }
      return results;
    } finally {
      _sqlFreeHandle(SQL_HANDLE_STMT, stmtHandle);
    }
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql,
      [List<dynamic>? arguments]) {
    return _withLock(
      () => _rawQueryImpl(sql, arguments),
      operation: 'rawQuery ${_summarizeSql(sql)}',
    );
  }

  @override
  Future<List<Map<String, dynamic>>> rawQueryBounded(
    String sql, {
    List<dynamic>? arguments,
    required int maxResultBytes,
  }) {
    return _withLock(
      () => _rawQueryImpl(sql, arguments, maxResultBytes),
      operation: 'bounded rawQuery ${_summarizeSql(sql)}',
    );
  }

  Future<List<Map<String, dynamic>>> _rawQueryImpl(
    String sql, [
    List<dynamic>? arguments,
    int? maxResultBytes,
  ]) async {
    if (!_isConnected) throw Exception("Database not connected");
    var processedSql = sql;
    if (arguments != null) {
      // Split on ? placeholders first, then interleave with formatted values.
      // This avoids the bug where a formatted value containing ? corrupts
      // subsequent placeholder replacements.
      final parts = processedSql.split('?');
      final sb = StringBuffer(parts[0]);
      for (var i = 0; i < arguments.length; i++) {
        sb.write(_formatSqlValue(arguments[i]));
        if (i + 1 < parts.length) sb.write(parts[i + 1]);
      }
      processedSql = sb.toString();
    }
    final stmtHandle = _allocateStatement();
    try {
      var result = _executeWide(stmtHandle, processedSql);
      if (!_isSuccess(result))
        throw Exception(
            "Failed to execute raw query: ${_getErrorMessage(SQL_HANDLE_STMT, stmtHandle)}\nSQL: $processedSql");
      final colCountPtr = calloc<Int16>();
      _sqlNumResultCols(stmtHandle, colCountPtr);
      final columnCount = colCountPtr.value;
      calloc.free(colCountPtr);
      final columnNames = _getColumnNames(stmtHandle, columnCount);
      final columnTypes = _getColumnInfo(stmtHandle, columnCount);
      final results = <Map<String, dynamic>>[];
      var resultBytes = 0;
      while (_sqlFetch(stmtHandle) == SQL_SUCCESS) {
        final row = <String, dynamic>{};
        for (var i = 1; i <= columnCount; i++) {
          final colName = columnNames[i - 1];
          final colType = columnTypes[colName] ?? 0;
          row[colName] = _isBinaryType(colType)
              ? _readBinaryColumn(stmtHandle, i)
              : _readStringColumn(stmtHandle, i);
        }
        if (maxResultBytes != null) {
          final rowCounter = _BoundedByteCounter(
            maxBytes: maxResultBytes - resultBytes - 1,
          );
          final encoder =
              JsonUtf8Encoder().startChunkedConversion(rowCounter);
          encoder
            ..add(row)
            ..close();
          final rowBytes = rowCounter.bytesWritten + 1;
          if (rowBytes > maxResultBytes - resultBytes) {
            throw StateError(
              'SQL Server query result exceeds $maxResultBytes bytes',
            );
          }
          resultBytes += rowBytes;
        }
        results.add(row);
      }
      return results;
    } finally {
      _sqlFreeHandle(SQL_HANDLE_STMT, stmtHandle);
    }
  }

  String _formatSqlValue(dynamic v) {
    if (v == null) return 'NULL';
    if (v is DateTime) return _formatSqlValue(v.toIso8601String());
    if (v is bool) return v ? '1' : '0';
    if (v is int || v is double) return v.toString();
    if (v is List) {
      final buffer = StringBuffer('0x');
      for (var byte in v)
        buffer.write((byte as int).toRadixString(16).padLeft(2, '0'));
      return buffer.toString();
    }
    if (v is String) {
      final iso8601Pattern =
          RegExp(r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}:\d{2}:\d{2})');
      final match = iso8601Pattern.firstMatch(v);
      if (match != null) {
        var milliseconds = '';
        final dotIndex = v.indexOf('.');
        if (dotIndex != -1) {
          final fractional = v.substring(dotIndex + 1);
          milliseconds =
              '.${fractional.substring(0, fractional.length > 3 ? 3 : fractional.length)}';
        }
        return "'${match.group(1)}${match.group(2)}${match.group(3)} ${match.group(4)}$milliseconds'";
      }
      return formatMsSqlUnicodeLiteral(v);
    }
    return v.toString();
  }

  int _executeWide(Pointer<Void> stmtHandle, String sql) {
    final sqlPtr = sql.toNativeUtf16();
    try {
      return _sqlExecDirectW(stmtHandle, sqlPtr, SQL_NTS);
    } finally {
      calloc.free(sqlPtr);
    }
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) {
    return _withLock(
      () => _insertImpl(table, values),
      operation: 'insert [$table] cols=${values.length}',
    );
  }

  Future<int> _insertImpl(String table, Map<String, dynamic> values) async {
    if (!_isConnected) throw Exception("Database not connected");
    final columns = values.keys.map((k) => "[$k]").join(', ');
    final valuePlaceholders = values.values.map(_formatSqlValue).join(', ');
    final sql =
        "INSERT INTO [$table] ($columns) VALUES ($valuePlaceholders); SELECT SCOPE_IDENTITY();";
    final stmtHandle = _allocateStatement();
    try {
      var result = _executeWide(stmtHandle, sql);
      if (!_isSuccess(result))
        throw Exception(
            "Failed to execute insert: ${_getErrorMessage(SQL_HANDLE_STMT, stmtHandle)}\nSQL: $sql");
      var moreResult = _sqlMoreResults(stmtHandle);
      if (_isSuccess(moreResult) && _sqlFetch(stmtHandle) == SQL_SUCCESS) {
        final buffer = calloc<Uint8>(64);
        final indicator = calloc<Int64>();
        _sqlGetData(stmtHandle, 1, SQL_C_CHAR, buffer.cast(), 64, indicator);
        final idStr = _decodeNativeString(buffer);
        calloc.free(buffer);
        calloc.free(indicator);
        final id = int.tryParse(idStr) ?? 0;
        if (!_isInsideTransaction) {
          _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_COMMIT);
        }
        return id;
      }
      if (!_isInsideTransaction) {
        _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_COMMIT);
      }
      return 0;
    } finally {
      _sqlFreeHandle(SQL_HANDLE_STMT, stmtHandle);
    }
  }

  @override
  Future<int> update(String table, Map<String, dynamic> values,
      {String? where, List<dynamic>? whereArgs}) {
    return _withLock(
      () => _updateImpl(table, values, where: where, whereArgs: whereArgs),
      operation: 'update [$table] cols=${values.length}${where == null || where.isEmpty ? '' : ' where=$where'}',
    );
  }

  Future<int> _updateImpl(String table, Map<String, dynamic> values,
      {String? where, List<dynamic>? whereArgs}) async {
    if (!_isConnected) throw Exception("Database not connected");
    final setClause = values.entries
        .map((e) => "[${e.key}] = ${_formatSqlValue(e.value)}")
        .join(', ');
    var sql = "UPDATE [$table] SET $setClause";
    if (where != null && where.isNotEmpty) {
      var processedWhere = where;
      if (whereArgs != null) {
        for (var arg in whereArgs)
          processedWhere =
              processedWhere.replaceFirst('?', _formatSqlValue(arg));
      }
      sql += " WHERE $processedWhere";
    }
    final stmtHandle = _allocateStatement();
    try {
      var result = _executeWide(stmtHandle, sql);
      if (!_isSuccess(result))
        throw Exception(
            "Failed to execute update: ${_getErrorMessage(SQL_HANDLE_STMT, stmtHandle)}\nSQL: $sql");
      final rowCountPtr = calloc<Int64>();
      _sqlRowCount(stmtHandle, rowCountPtr);
      final rowCount = rowCountPtr.value;
      calloc.free(rowCountPtr);
      if (!_isInsideTransaction) {
        _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_COMMIT);
      }
      return rowCount;
    } finally {
      _sqlFreeHandle(SQL_HANDLE_STMT, stmtHandle);
    }
  }

  @override
  Future<int> delete(String table, {String? where, List<dynamic>? whereArgs}) {
    return _withLock(
      () => _deleteImpl(table, where: where, whereArgs: whereArgs),
      operation: 'delete [$table]${where == null || where.isEmpty ? '' : ' where=$where'}',
    );
  }

  Future<int> _deleteImpl(String table,
      {String? where, List<dynamic>? whereArgs}) async {
    if (!_isConnected) throw Exception("Database not connected");
    var sql = "DELETE FROM [$table]";
    if (where != null && where.isNotEmpty) {
      var processedWhere = where;
      if (whereArgs != null) {
        for (var arg in whereArgs)
          processedWhere =
              processedWhere.replaceFirst('?', _formatSqlValue(arg));
      }
      sql += " WHERE $processedWhere";
    }
    final stmtHandle = _allocateStatement();
    try {
      var result = _executeWide(stmtHandle, sql);
      if (!_isSuccess(result))
        throw Exception(
            "Failed to execute delete: ${_getErrorMessage(SQL_HANDLE_STMT, stmtHandle)}\nSQL: $sql");
      final rowCountPtr = calloc<Int64>();
      _sqlRowCount(stmtHandle, rowCountPtr);
      final rowCount = rowCountPtr.value;
      calloc.free(rowCountPtr);
      return rowCount;
    } finally {
      _sqlFreeHandle(SQL_HANDLE_STMT, stmtHandle);
    }
  }

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) {
    return _withLock(
      () => _executeImpl(sql, arguments),
      operation: 'execute ${_summarizeSql(sql)}',
    );
  }

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) {
    return _withLock(() async {
      if (_transactionDepth > 0) {
        _transactionDepth++;
        try {
          return await action();
        } finally {
          _transactionDepth--;
        }
      }

      if (!_setAutoCommit(false)) {
        throw Exception('Failed to disable auto-commit for transaction: '
            '${_getErrorMessage(SQL_HANDLE_DBC, _connHandle)}');
      }

      _transactionDepth = 1;
      try {
        final result = await action();
        final commitResult =
            _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_COMMIT);
        if (!_isSuccess(commitResult)) {
          throw Exception('Failed to commit transaction: '
              '${_getErrorMessage(SQL_HANDLE_DBC, _connHandle)}');
        }
        return result;
      } catch (_) {
        final rollbackResult =
            _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_ROLLBACK);
        if (!_isSuccess(rollbackResult)) {
          print(
              '[MsSqlProvider] WARNING: transaction rollback failed (result=$rollbackResult)');
        }
        rethrow;
      } finally {
        _transactionDepth = 0;
        if (!_setAutoCommit(true)) {
          print(
              '[MsSqlProvider] WARNING: failed to restore auto-commit after transaction');
        }
      }
    }, operation: 'transaction depth=${_transactionDepth + 1}');
  }

  Future<void> beginRemoteTransaction() {
    return _withLock(() async {
      if (_transactionDepth > 0) {
        _transactionDepth++;
        return;
      }
      if (!_setAutoCommit(false)) {
        throw Exception('Failed to disable auto-commit for transaction: '
            '${_getErrorMessage(SQL_HANDLE_DBC, _connHandle)}');
      }
      _transactionDepth = 1;
    }, operation: 'begin transaction');
  }

  Future<void> commitRemoteTransaction() {
    return _withLock(() async {
      if (_transactionDepth <= 0) return;
      if (_transactionDepth > 1) {
        _transactionDepth--;
        return;
      }
      try {
        final result = _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_COMMIT);
        if (!_isSuccess(result)) {
          throw Exception('Failed to commit transaction: '
              '${_getErrorMessage(SQL_HANDLE_DBC, _connHandle)}');
        }
      } catch (error, stackTrace) {
        try {
          final rollbackResult = _sqlEndTran(
            SQL_HANDLE_DBC,
            _connHandle,
            SQL_ROLLBACK,
          );
          if (!_isSuccess(rollbackResult)) {
            LoggingUtil.warning(
              '[MsSqlProvider] Transaction rollback after failed commit failed '
              '(result=$rollbackResult)',
            );
          }
        } catch (rollbackError) {
          LoggingUtil.warning(
            '[MsSqlProvider] Transaction rollback after failed commit threw: '
            '$rollbackError',
          );
        }
        Error.throwWithStackTrace(error, stackTrace);
      } finally {
        _transactionDepth = 0;
        if (!_setAutoCommit(true)) {
          LoggingUtil.warning(
            '[MsSqlProvider] Failed to restore auto-commit after transaction',
          );
        }
      }
    }, operation: 'commit transaction');
  }

  Future<void> rollbackRemoteTransaction() {
    return _withLock(() async {
      if (_transactionDepth <= 0) return;
      try {
        final result = _sqlEndTran(SQL_HANDLE_DBC, _connHandle, SQL_ROLLBACK);
        if (!_isSuccess(result)) {
          LoggingUtil.warning(
            '[MsSqlProvider] Transaction rollback failed (result=$result)',
          );
        }
      } finally {
        _transactionDepth = 0;
        if (!_setAutoCommit(true)) {
          LoggingUtil.warning(
            '[MsSqlProvider] Failed to restore auto-commit after transaction',
          );
        }
      }
    }, operation: 'rollback transaction');
  }

  Future<void> _executeImpl(String sql, [List<dynamic>? arguments]) async {
    if (!_isConnected) throw Exception("Database not connected");
    var processedSql = sql;
    if (arguments != null) {
      for (var arg in arguments)
        processedSql = processedSql.replaceFirst('?', _formatSqlValue(arg));
    }
    final stmtHandle = _allocateStatement();
    try {
      var result = _executeWide(stmtHandle, processedSql);
      if (!_isSuccess(result))
        throw Exception(
            "Failed to execute SQL: ${_getErrorMessage(SQL_HANDLE_STMT, stmtHandle)}\nSQL: $processedSql");
    } finally {
      _sqlFreeHandle(SQL_HANDLE_STMT, stmtHandle);
    }
  }

  @override
  Future<void> dispose() async {
    if (_connHandle != nullptr) {
      if (_isConnected) _sqlDisconnect(_connHandle);
      _sqlFreeHandle(SQL_HANDLE_DBC, _connHandle);
      _connHandle = nullptr;
    }
    if (_envHandle != nullptr) {
      _sqlFreeHandle(SQL_HANDLE_ENV, _envHandle);
      _envHandle = nullptr;
    }
    _isConnected = false;
    _transactionDepth = 0;
  }
}

void _mssqlWorkerMain(List<dynamic> bootstrap) {
  final parentPort = bootstrap[0] as SendPort;
  final connectionString = bootstrap[1] as String;
  final commands = ReceivePort();
  final connection = _MsSqlConnection(connectionString);
  var commandQueue = Future<void>.value();

  parentPort.send(['ready', commands.sendPort]);
  commands.listen((dynamic message) {
    commandQueue = commandQueue.then((_) async {
      final request = message as List<dynamic>;
      final requestId = request[0] as int;
      final operation = request[1] as String;
      final arguments = request[2] as Map<String, dynamic>;
      dynamic result;
      try {
        switch (operation) {
          case 'init':
            await connection.init();
            break;
          case 'reconnect':
            await connection.dispose();
            await connection.init();
            break;
          case 'query':
            result = await connection.query(
              arguments['table'] as String,
              where: arguments['where'] as String?,
              whereArgs: arguments['whereArgs'] as List<dynamic>?,
            );
            break;
          case 'rawQuery':
            result = await connection.rawQuery(
              arguments['sql'] as String,
              arguments['arguments'] as List<dynamic>?,
            );
            break;
          case 'rawQueryBounded':
            result = await connection.rawQueryBounded(
              arguments['sql'] as String,
              arguments: arguments['arguments'] as List<dynamic>?,
              maxResultBytes: arguments['maxResultBytes'] as int,
            );
            break;
          case 'insert':
            result = await connection.insert(
              arguments['table'] as String,
              arguments['values'] as Map<String, dynamic>,
            );
            break;
          case 'update':
            result = await connection.update(
              arguments['table'] as String,
              arguments['values'] as Map<String, dynamic>,
              where: arguments['where'] as String?,
              whereArgs: arguments['whereArgs'] as List<dynamic>?,
            );
            break;
          case 'delete':
            result = await connection.delete(
              arguments['table'] as String,
              where: arguments['where'] as String?,
              whereArgs: arguments['whereArgs'] as List<dynamic>?,
            );
            break;
          case 'execute':
            await connection.execute(
              arguments['sql'] as String,
              arguments['arguments'] as List<dynamic>?,
            );
            break;
          case 'beginTransaction':
            await connection.beginRemoteTransaction();
            break;
          case 'commitTransaction':
            await connection.commitRemoteTransaction();
            break;
          case 'rollbackTransaction':
            await connection.rollbackRemoteTransaction();
            break;
          case 'dispose':
            await connection.dispose();
            parentPort.send([requestId, true, null]);
            commands.close();
            return;
          default:
            throw UnsupportedError('Unknown database operation: $operation');
        }
        parentPort.send([requestId, true, result]);
      } catch (error, stackTrace) {
        parentPort.send([requestId, false, error.toString(), stackTrace.toString()]);
      }
    }).catchError((Object _) {});
  });
}

dynamic _makeIsolateSendable(dynamic value) {
  if (value is DateTime) return value.toIso8601String();
  if (value is Map) {
    return value.map((key, entryValue) => MapEntry(
          key.toString(),
          _makeIsolateSendable(entryValue),
        ));
  }
  if (value is List) {
    return value.map(_makeIsolateSendable).toList(growable: false);
  }
  return value;
}

class _BoundedByteCounter implements Sink<List<int>> {
  _BoundedByteCounter({required this.maxBytes});

  final int maxBytes;
  int bytesWritten = 0;

  @override
  void add(List<int> chunk) {
    if (chunk.length > maxBytes - bytesWritten) {
      throw StateError('SQL Server query result exceeds $maxBytes bytes');
    }
    bytesWritten += chunk.length;
  }

  @override
  void close() {}
}

class MsSqlProvider
    implements DatabaseProvider, BoundedRawQueryDatabaseProvider {
  MsSqlProvider(this.connectionString) {
    _responsePort.listen(_handleWorkerMessage);
    _errorPort.listen(_handleWorkerError);
    _exitPort.listen((_) {
      if (!_disposed) {
        if (!_workerReady.isCompleted) {
          _workerReady.completeError(
            StateError('SQL Server worker isolate exited before startup'),
          );
        }
        _failPending(StateError('SQL Server worker isolate exited'));
      }
    });
  }

  @visibleForTesting
  factory MsSqlProvider.withWorker(
    String connectionString,
    void Function(List<dynamic>) workerMain,
  ) {
    return MsSqlProvider(connectionString).._workerMain = workerMain;
  }

  final String connectionString;
  final ReceivePort _responsePort = ReceivePort();
  final ReceivePort _errorPort = ReceivePort();
  final ReceivePort _exitPort = ReceivePort();
  final Completer<void> _workerReady = Completer<void>();
  final Map<int, Completer<dynamic>> _pendingRequests = {};
  final Object _lockZoneKey = Object();
  static const Duration _lockWaitLogThreshold = Duration(milliseconds: 250);
  static const Duration _operationLogThreshold = Duration(seconds: 1);

  Isolate? _worker;
  SendPort? _commandPort;
  Completer<void>? _queryLock;
  Object? _activeLockToken;
  String? _activeLockOperation;
  DateTime? _activeLockStartedAt;
  int _nextRequestId = 0;
  int _transactionDepth = 0;
  bool _disposed = false;
  bool _needsReconnect = false;
  void Function(List<dynamic>) _workerMain = _mssqlWorkerMain;

  @override
  bool get isSqlServer => true;

  @override
  Future<void> init() async {
    if (_disposed) throw StateError('SQL Server provider is disposed');
    if (_worker == null) {
      _worker = await Isolate.spawn<List<dynamic>>(
        _workerMain,
        <dynamic>[_responsePort.sendPort, connectionString],
        onError: _errorPort.sendPort,
        onExit: _exitPort.sendPort,
      );
    }
    await _sendCommand<void>('init');
  }

  void _handleWorkerMessage(dynamic message) {
    if (message is! List || message.isEmpty) return;
    if (message.first == 'ready') {
      _commandPort = message[1] as SendPort;
      if (!_workerReady.isCompleted) _workerReady.complete();
      return;
    }
    final requestId = message[0] as int;
    final completer = _pendingRequests.remove(requestId);
    if (completer == null || completer.isCompleted) return;
    if (message[1] == true) {
      completer.complete(message[2]);
    } else {
      completer.completeError(Exception(message[2] as String));
    }
  }

  void _handleWorkerError(dynamic error) {
    final message = error is List && error.isNotEmpty
        ? error.first.toString()
        : error.toString();
    final exception = StateError('SQL Server worker failed: $message');
    if (!_workerReady.isCompleted) _workerReady.completeError(exception);
    _failPending(exception);
  }

  void _failPending(Object error) {
    for (final completer in _pendingRequests.values) {
      if (!completer.isCompleted) completer.completeError(error);
    }
    _pendingRequests.clear();
  }

  Future<T> _sendCommand<T>(String operation,
      [Map<String, dynamic> arguments = const {}]) async {
    if (_disposed && operation != 'dispose') {
      throw StateError('SQL Server provider is disposed');
    }
    if (_worker == null) {
      throw StateError('SQL Server provider has not been initialized');
    }
    await _workerReady.future;
    if (_needsReconnect &&
        operation != 'init' &&
        operation != 'reconnect' &&
        operation != 'rollbackTransaction' &&
        operation != 'dispose') {
      if (_transactionDepth > 0) {
        throw StateError('SQL Server connection was lost during the transaction');
      }
      await _sendCommand<void>('reconnect');
      _needsReconnect = false;
      LoggingUtil.info('[MsSqlProvider] Reconnected after SQL Server connection loss');
    }
    final requestId = ++_nextRequestId;
    final completer = Completer<dynamic>();
    _pendingRequests[requestId] = completer;
    try {
      _commandPort!.send([
        requestId,
        operation,
        _makeIsolateSendable(arguments),
      ]);
      final result = await completer.future;
      if (operation == 'init') _needsReconnect = false;
      return result as T;
    } catch (error) {
      final diagnostic = error.toString().split('\n').first.toUpperCase();
      final sqlState =
          RegExp(r'\[([A-Z0-9]{5})\]').firstMatch(diagnostic)?.group(1);
      if (sqlState != null &&
          RegExp(r'^(?:08[A-Z0-9]{3}|IMC0[1-6])$').hasMatch(sqlState)) {
        _needsReconnect = true;
      }
      rethrow;
    } finally {
      _pendingRequests.remove(requestId);
    }
  }

  Future<T> _runLocked<T>(String operation, Future<T> Function() action) async {
    final waitStartedAt = DateTime.now();
    while (_queryLock != null) {
      await _queryLock!.future;
    }
    final waited = DateTime.now().difference(waitStartedAt);
    if (waited >= _lockWaitLogThreshold) {
      LoggingUtil.warning(
        '[MsSqlProvider] Lock wait ${waited.inMilliseconds}ms before $operation '
        '(previous=${_activeLockOperation ?? '<unknown>'})',
      );
    }

    _queryLock = Completer<void>();
    final token = Object();
    _activeLockToken = token;
    _activeLockOperation = operation;
    _activeLockStartedAt = DateTime.now();
    try {
      return await runZoned(
        action,
        zoneValues: {_lockZoneKey: token},
      );
    } finally {
      final startedAt = _activeLockStartedAt;
      final duration = startedAt == null
          ? Duration.zero
          : DateTime.now().difference(startedAt);
      if (duration >= _operationLogThreshold) {
        LoggingUtil.info(
          '[MsSqlProvider] Completed $operation in ${duration.inMilliseconds}ms',
        );
      }
      _activeLockToken = null;
      _activeLockOperation = null;
      _activeLockStartedAt = null;
      final completer = _queryLock!;
      _queryLock = null;
      completer.complete();
    }
  }

  Future<T> _withLock<T>(String operation, Future<T> Function() action) {
    final zoneToken = Zone.current[_lockZoneKey];
    if (zoneToken != null && identical(zoneToken, _activeLockToken)) {
      return action();
    }
    return _runLocked(operation, action);
  }

  @override
  Future<List<Map<String, dynamic>>> query(String table,
      {String? where, List<dynamic>? whereArgs}) {
    return _withLock(
      'query [$table]',
      () => _sendCommand<List<Map<String, dynamic>>>('query', {
        'table': table,
        'where': where,
        'whereArgs': whereArgs,
      }),
    );
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(String sql,
      [List<dynamic>? arguments]) {
    return _withLock(
      'rawQuery $sql',
      () => _sendCommand<List<Map<String, dynamic>>>('rawQuery', {
        'sql': sql,
        'arguments': arguments,
      }),
    );
  }

  @override
  Future<List<Map<String, dynamic>>> rawQueryBounded(
    String sql, {
    List<dynamic>? arguments,
    required int maxResultBytes,
  }) {
    return _withLock(
      'bounded rawQuery $sql',
      () => _sendCommand<List<Map<String, dynamic>>>('rawQueryBounded', {
        'sql': sql,
        'arguments': arguments,
        'maxResultBytes': maxResultBytes,
      }),
    );
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) {
    return _withLock(
      'insert [$table]',
      () => _sendCommand<int>('insert', {'table': table, 'values': values}),
    );
  }

  @override
  Future<int> update(String table, Map<String, dynamic> values,
      {String? where, List<dynamic>? whereArgs}) {
    return _withLock(
      'update [$table]',
      () => _sendCommand<int>('update', {
        'table': table,
        'values': values,
        'where': where,
        'whereArgs': whereArgs,
      }),
    );
  }

  @override
  Future<int> delete(String table, {String? where, List<dynamic>? whereArgs}) {
    return _withLock(
      'delete [$table]',
      () => _sendCommand<int>('delete', {
        'table': table,
        'where': where,
        'whereArgs': whereArgs,
      }),
    );
  }

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) {
    return _withLock(
      'execute $sql',
      () => _sendCommand<void>('execute', {
        'sql': sql,
        'arguments': arguments,
      }),
    );
  }

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) {
    return _withLock('transaction depth=${_transactionDepth + 1}', () async {
      if (_transactionDepth > 0) {
        _transactionDepth++;
        try {
          return await action();
        } finally {
          _transactionDepth--;
        }
      }

      await _sendCommand<void>('beginTransaction');
      _transactionDepth = 1;
      try {
        final result = await action();
        await _sendCommand<void>('commitTransaction');
        return result;
      } catch (_) {
        await _sendCommand<void>('rollbackTransaction');
        rethrow;
      } finally {
        _transactionDepth = 0;
      }
    });
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    await _withLock('dispose', () async {
      if (_disposed) return;
      _disposed = true;
      if (_worker != null && _commandPort != null) {
        try {
          await _sendCommand<void>('dispose');
        } finally {
          _worker?.kill(priority: Isolate.immediate);
        }
      }
      _failPending(StateError('SQL Server provider disposed'));
      _responsePort.close();
      _errorPort.close();
      _exitPort.close();
    });
  }
}
