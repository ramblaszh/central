import 'dart:convert';
import 'dart:io';

import 'package:central/data/database_provider.dart';
import 'package:central/repositories/rest_api_key_repository.dart';
import 'package:central/services/client_sync_server.dart';
import 'package:flutter_test/flutter_test.dart';

class _RestQueryDatabase implements DatabaseProvider {
  int articleQueries = 0;
  bool allowArticlesPost = true;
  final createdProductItems = <Map<String, dynamic>>[];
  final idempotencyRows = <Map<String, dynamic>>[];

  final _invoices = <Map<String, dynamic>>[
    {
      'ID': 1,
      'IssueDate': '2026-09-13T12:00:00',
    },
    {
      'ID': 2,
      'IssueDate': '2026-09-14T12:00:00',
    },
    {
      'ID': 3,
      'IssueDate': '2026-09-13T13:00:00',
      'InvoiceStatus': 3,
    },
  ];

  @override
  bool get isSqlServer => false;

  @override
  Future<void> init() async {}

  @override
  Future<List<Map<String, dynamic>>> query(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (table == 'RestApiKeys') {
      return [
        {
          'ID': 1,
          'ApiKey': 'RK-TEST',
          'ClientId': 'client-1',
          'IsActive': 1,
        },
      ];
    }
    if (table == 'RestApiKeyPermissions') {
      return [
        {
          'ID': 1,
          'ApiKeyId': 1,
          'Resource': 'Invoices',
          'Method': 'GET',
        },
        {
          'ID': 2,
          'ApiKeyId': 1,
          'Resource': 'Articles',
          'Method': 'GET',
        },
        if (allowArticlesPost)
          {
            'ID': 3,
            'ApiKeyId': 1,
            'Resource': 'Articles',
            'Method': 'POST',
          },
      ];
    }
    return const [];
  }

  @override
  Future<List<Map<String, dynamic>>> rawQuery(
    String sql, [
    List<dynamic>? arguments,
  ]) async {
    if (sql.startsWith('SELECT * FROM [Articles]')) {
      articleQueries++;
      return [
        {
          'ID': 1,
          'Category': null,
          'Family': null,
          'SubFamily': null,
          'Tax': null,
          'TaxCategory': null,
        },
      ];
    }
    if (sql.startsWith('SELECT * FROM [ProductItem] WHERE [Article] = ?')) {
      return createdProductItems;
    }
    if (sql.startsWith('SELECT * FROM [ProductItem] WHERE [ID] = ?')) {
      return createdProductItems.where((item) => item['ID'] == arguments?.first).toList();
    }
    if (sql.startsWith('SELECT [PayloadHash], [RecordId] FROM [RestApiIdempotency]')) {
      return idempotencyRows
          .where((row) => row['Resource'] == arguments?[0] && row['IdempotencyKey'] == arguments?[1])
          .toList();
    }
    if (sql.startsWith('SELECT COUNT(*) AS cnt FROM [Articles]')) {
      return const [
        <String, dynamic>{'cnt': 1}
      ];
    }
    if (sql.contains('INFORMATION_SCHEMA.TABLES')) {
      return [
        <String, dynamic>{'exists': 1}
      ];
    }
    if (sql.contains('INFORMATION_SCHEMA.COLUMNS')) {
      if (arguments?.first == 'Articles') {
        return const [
          {'COLUMN_NAME': 'ID', 'DATA_TYPE': 'int'},
          {'COLUMN_NAME': 'Description', 'DATA_TYPE': 'nvarchar'},
        ];
      }
      if (arguments?.first == 'ProductItem') {
        return const [
          {'COLUMN_NAME': 'ID', 'DATA_TYPE': 'int'},
          {'COLUMN_NAME': 'Article', 'DATA_TYPE': 'int'},
          {'COLUMN_NAME': 'SalePrice', 'DATA_TYPE': 'money'},
        ];
      }
      return const [
        {'COLUMN_NAME': 'ID'},
        {'COLUMN_NAME': 'IssueDate'},
      ];
    }
    if (sql.startsWith('SELECT COUNT(*) AS cnt FROM [Invoices]')) {
      return [
        <String, dynamic>{'cnt': _filteredInvoices(arguments).length}
      ];
    }
    if (sql.startsWith('SELECT * FROM [Invoices]')) {
      return _filteredInvoices(arguments);
    }
    if (sql.startsWith('SELECT * FROM [InvoicePayments]')) {
      return [
        {
          'ID': 10,
          'Invoice': 3,
          'PaymentResult': 20,
          'Amount': 0,
        },
      ];
    }
    if (sql.contains('FROM [PaymentResult]')) {
      return [
        {
          'Amount': 25,
          'Success': 1,
          'PaymentMethodType': 1,
          'TransactionReference': 'tx-20',
        },
      ];
    }
    if (sql.contains('FROM [RefundRequest]')) {
      return [
        {'RequestedAmount': 7.5, 'RefundedAmount': null},
      ];
    }
    return const [];
  }

  List<Map<String, dynamic>> _filteredInvoices(List<dynamic>? arguments) {
    final threshold = arguments == null || arguments.isEmpty
        ? null
        : DateTime.parse(arguments.first.toString());
    return _invoices
        .where((invoice) {
          final issueDate = DateTime.parse(invoice['IssueDate'] as String);
          return threshold == null || issueDate.isAfter(threshold);
        })
        .map(Map<String, dynamic>.from)
        .toList();
  }

  @override
  Future<int> insert(String table, Map<String, dynamic> values) async {
    if (table == 'RestApiIdempotency') {
      idempotencyRows.add(values);
      return 1;
    }
    if (table == 'ProductItem') {
      createdProductItems.add({'ID': 10, ...values});
      return 10;
    }
    return 1;
  }

  @override
  Future<int> update(
    String table,
    Map<String, dynamic> values, {
    String? where,
    List<dynamic>? whereArgs,
  }) async {
    if (table == 'RestApiIdempotency') {
      idempotencyRows
          .singleWhere((row) => row['Resource'] == whereArgs?[0] && row['IdempotencyKey'] == whereArgs?[1])
          .addAll(values);
    }
    return 1;
  }

  @override
  Future<int> delete(
    String table, {
    String? where,
    List<dynamic>? whereArgs,
  }) async =>
      1;

  @override
  Future<void> execute(String sql, [List<dynamic>? arguments]) async {}

  @override
  Future<T> withTransaction<T>(Future<T> Function() action) => action();

  @override
  Future<void> dispose() async {}
}

void main() {
  late HttpServer httpServer;
  late HttpClient httpClient;
  late ClientSyncServer clientServer;
  late _RestQueryDatabase database;

  setUp(() async {
    database = _RestQueryDatabase();
    clientServer = ClientSyncServer(
      clientId: 'client-1',
      port: 0,
      restApiKeyRepo: RestApiKeyRepository(database),
      getMasterDb: () async => database,
    );
    httpServer = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    httpServer.listen(clientServer.handleRequest);
    httpClient = HttpClient();
  });

  tearDown(() async {
    httpClient.close(force: true);
    await httpServer.close(force: true);
    await clientServer.dispose();
  });

  test('filters Invoices modifiedSince by IssueDate', () async {
    final request = await httpClient.getUrl(
      Uri.parse(
        'http://127.0.0.1:${httpServer.port}/api/v1/data/Invoices'
        '?modifiedSince=2026-09-14T00:00:00Z',
      ),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.ok, reason: body.toString());
    expect(body['totalCount'], 1);
    expect((body['data'] as List).single['ID'], 2);
  });

  test('returns the refunded amount for refunded invoice payments', () async {
    final request = await httpClient.getUrl(
      Uri.parse(
        'http://127.0.0.1:${httpServer.port}/api/v1/data/Invoices',
      ),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.ok, reason: body.toString());
    final refundedInvoice = (body['data'] as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((invoice) => invoice['ID'] == 3);
    final payment = (refundedInvoice['InvoicePayments'] as List)
        .cast<Map<String, dynamic>>()
        .single;
    expect(payment['Amount'], 7.5);
  });

  test('loads Articles with batched enrichment queries', () async {
    final request = await httpClient.getUrl(
      Uri.parse(
        'http://127.0.0.1:${httpServer.port}/api/v1/data/Articles',
      ),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    final response = await request.close();
    final responseBody = await utf8.decoder.bind(response).join();
    final body = jsonDecode(responseBody) as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.ok, reason: body.toString());
    expect(response.contentLength, utf8.encode(responseBody).length);
    expect(body['limit'], 30);
    expect(database.articleQueries, 1);
  });

  test('POST Articles creates a linked ProductItem with SalePrice', () async {
    final fanoutTables = <String>[];
    clientServer.onRestApiWrite = ({
      required tableName,
      required changes,
      targetStoreIds,
    }) async {
      fanoutTables.add(tableName);
      expect(targetStoreIds, {'MAD-01'});
      return true;
    };
    final request = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/Articles?targetStoreIds=MAD-01'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    request.headers.set('Idempotency-Key', 'article-with-price');
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({
      'record': {
        'Description': 'Coffee',
        'ProductItem': [
          {'SalePrice': 4.25},
        ],
      },
    }));

    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.created, reason: body.toString());
    expect(database.createdProductItems, [
      {'ID': 10, 'Article': 1, 'SalePrice': 4.25},
    ]);
    expect(fanoutTables, ['Articles', 'ProductItem']);
    expect((body['record'] as Map<String, dynamic>)['ProductItem'], database.createdProductItems);
    expect((body['productItemFanout'] as List).single['queued'], true);

    final replayRequest = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/Articles?targetStoreIds=MAD-01'),
    );
    replayRequest.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    replayRequest.headers.set('Idempotency-Key', 'article-with-price');
    replayRequest.headers.contentType = ContentType.json;
    replayRequest.write(jsonEncode({
      'record': {
        'Description': 'Coffee',
        'ProductItem': [
          {'SalePrice': 4.25},
        ],
      },
    }));
    final replayResponse = await replayRequest.close();
    await utf8.decoder.bind(replayResponse).join();
    expect(replayResponse.statusCode, HttpStatus.created);
    expect(replayResponse.headers.value('Idempotent-Replay'), 'true');
    expect(database.createdProductItems.length, 1);
    expect(fanoutTables, ['Articles', 'ProductItem']);
  });

  test('POST Articles rejects malformed ProductItem before inserting', () async {
    final request = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/Articles'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    request.headers.set('Idempotency-Key', 'invalid-product-item');
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({
      'record': {
        'Description': 'Coffee',
        'ProductItem': [42],
      },
    }));

    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.badRequest, reason: body.toString());
    expect(database.idempotencyRows, isEmpty);
    expect(database.createdProductItems, isEmpty);
  });

  test('POST Articles links a single ProductItem to the new article', () async {
    final request = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/Articles'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    request.headers.set('Idempotency-Key', 'single-product-item');
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({
      'record': {
        'Description': 'Coffee',
        'ProductItem': {'Article': 999, 'SalePrice': 4.25},
      },
    }));

    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.created, reason: body.toString());
    expect(database.createdProductItems.single['Article'], 1);
    expect(database.createdProductItems.single['SalePrice'], 4.25);
  });

  test('POST Articles grants nested ProductItem the Articles permission', () async {
    final request = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/Articles'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    request.headers.set('Idempotency-Key', 'article-permission-for-product-item');
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({
      'record': {
        'Description': 'Coffee',
        'ProductItem': {'SalePrice': 4.25},
      },
    }));

    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.created, reason: body.toString());
    expect(database.createdProductItems.single['Article'], body['id']);
    expect(database.createdProductItems.single['SalePrice'], 4.25);
  });

  test('direct POST ProductItem is not exposed', () async {
    final request = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/ProductItem'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    request.headers.set('Idempotency-Key', 'direct-product-item');
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({'Article': 1, 'SalePrice': 4.25}));

    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.notFound, reason: body.toString());
    expect(database.createdProductItems, isEmpty);
  });

  test('POST Articles requires Articles permission for nested items', () async {
    database.allowArticlesPost = false;
    final request = await httpClient.postUrl(
      Uri.parse('http://127.0.0.1:${httpServer.port}/api/v1/data/Articles'),
    );
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer RK-TEST');
    request.headers.set('Idempotency-Key', 'no-articles-permission');
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode({
      'record': {
        'Description': 'Coffee',
        'ProductItem': {'SalePrice': 4.25},
      },
    }));

    final response = await request.close();
    final body = jsonDecode(await utf8.decoder.bind(response).join())
        as Map<String, dynamic>;

    expect(response.statusCode, HttpStatus.forbidden, reason: body.toString());
    expect(database.idempotencyRows, isEmpty);
    expect(database.createdProductItems, isEmpty);
  });
}
