import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:central/models/sync_tiers.dart';
import 'package:central/services/central_server_manager.dart';
import 'package:central/services/sync/wire_serializer.dart';

List<String> _schemaAssetTableNames(String schemaSql) {
  final matches = RegExp(
    r'CREATE TABLE\s+\[dbo\]\.\[(?<name>[^\]]+)\]',
    caseSensitive: false,
  ).allMatches(schemaSql);

  return matches
      .map((match) => match.namedGroup('name') ?? '')
      .where((tableName) => tableName.isNotEmpty)
      .toList(growable: false);
}

void main() {
  test('provider changes retain identities and assignments across the wire', () {
    for (final entry in {
      'Providers': {'ID': 71, 'Name': 'Supplier'},
      'ArticleProviders': {'ID': 81, 'ArticleId': 51, 'ProviderId': 71},
    }.entries) {
      for (final type in [1, 2, 3]) {
        final changes = [
          {
            'changeLogId': 10,
            'recordId': entry.value['ID'],
            'changeType': type,
            'changeData': jsonEncode(entry.value),
          },
        ];
        final decoded = WireSerializer.decode(WireSerializer.encode({
          'type': 'data_sync',
          'tableName': entry.key,
          'sourceTERMId': 'CONTROL',
          'sourceSTOREId': 'STORE',
          'changes': changes,
        }));
        expect(decoded['type'], 'data_sync');
        final data = decoded;
        expect(data['tableName'], entry.key);
        expect(data['sourceSTOREId'], 'STORE');
        expect(data['changes'], changes);
      }
    }
  });

  test('providers sync as shared reference data to stores and Control', () {
    const providerTables = ['Providers', 'ArticleProviders'];
    expect(filterCentralSyncTables(providerTables), providerTables);
    expect(kControlReplicaTables, containsAll(providerTables));
    for (final table in providerTables) {
      expect(shouldSyncToCentral(table), isTrue);
      expect(isReferenceData(table), isTrue);
      expect(shouldReplicateToMaster(table), isTrue);
      expect(kCentralSyncTableOrder, contains(table));
    }
    for (final parent in ['Articles', 'Providers']) {
      expect(
        kCentralSyncTableOrder.indexOf(parent),
        lessThan(kCentralSyncTableOrder.indexOf('ArticleProviders')),
      );
    }
    expect(filterCentralSyncTables(['ProvidersConfig']), isEmpty);
    expect(shouldSyncToCentral('ProvidersConfig'), isFalse);
    expect(kControlReplicaTables, isNot(contains('ProvidersConfig')));
  });

  test('default Central sync order includes every transactional table', () {
    expect(kCentralSyncTableOrder, containsAll(kTier2TransactionalTables));
  });

  test('expanded Control restore scope retains translations, promotions and shared print routing', () {
    const requestedTables = [
      'ArticleGroupModifierLanguage', 'ArticleModifierItemLanguage',
      'Promotion', 'PromotionTarget', 'KitchenMonitorGroupDeviceConfiguration',
      'NamedTicketDesign', 'StorePrinterDescriptor', 'PrintRouteTemplate',
      'StorePrinterTicketProfile', 'PrintRouteDestination',
      'PrintRouteDestinationDepartment', 'PrintRouteDestinationArticle', 'DiningAreaPrintRoute',
    ];
    expect(filterCentralSyncTables(requestedTables), requestedTables);
    expect(kCentralSyncTableOrder, containsAll(requestedTables));
    expect(kControlReplicaTables, containsAll(requestedTables));
    expect(_schemaAssetTableNames(File('assets/sql/tpv3_client.sql').readAsStringSync()), containsAll(requestedTables));
  });

  test('Control catch-up preserves the complete restore read-cut scope', () {
    const requestedTables = [
      'Allergen',
      'AllergenTranslation',
      'ArticleCategory',
      'ArticleCategoryRestaurant',
      'ArticleCategoryLanguage',
      'ArticleGroupModifier',
      'ArticleGroupModifier_ArticleModifierItem',
      'ArticleLanguage',
      'ArticleModifier',
      'ArticleModifierItem',
      'ArticleRestaurantArticles_AllergenAllergens',
      'ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers',
      'ArticleUnits',
      'Articles',
      'ArticlesEan',
      'ArticleRestaurant',
      'Media',
      'MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers',
      'PriceItem',
      'PriceList',
      'PriceListItem',
      'Prices',
      'ProductItem',
      'Invoices',
      'InvoiceItems',
      'InvoiceItemModifiers',
      'InvoiceTaxes',
      'InvoicePayments',
      'InvoiceRelations',
    ];

    expect(filterCentralSyncTables(requestedTables), requestedTables);
    expect(kCentralSyncTableOrder, containsAll(requestedTables));
    expect(kControlReplicaTables, containsAll(requestedTables));
  });

  test(
    'store live state is mirrored to Central and control without becoming transactional',
    () {
      expect(shouldSyncToCentral('RestaurantTable'), isTrue);
      expect(shouldSyncToCentral('TableOrder'), isTrue);
      expect(shouldSyncToCentral('OrderArticle'), isTrue);

      expect(isCentralStoreStateData('RestaurantTable'), isTrue);
      expect(isCentralStoreStateData('TableOrder'), isTrue);
      expect(isTransactionalData('TableOrder'), isFalse);
      expect(kControlReplicaTables, contains('TableOrder'));
    },
  );

  test('PaymentResult is also replicated into the REST master database', () {
    expect(isCentralStoreStateData('PaymentResult'), isTrue);
    expect(isTransactionalData('PaymentResult'), isFalse);
    expect(shouldSyncToCentral('PaymentResult'), isTrue);
    expect(shouldReplicateToMaster('PaymentResult'), isTrue);
    expect(shouldSyncToCentral('RefundRequest'), isTrue);
    expect(shouldSyncToCentral('RefundResult'), isTrue);
    expect(shouldReplicateToMaster('RefundRequest'), isTrue);
    expect(shouldReplicateToMaster('RefundResult'), isTrue);
    expect(shouldReplicateToMaster('PaymentMethods'), isTrue);
    expect(isReferenceData('PaymentMethods'), isTrue);
    expect(isTransactionalData('PaymentMethods'), isFalse);
    expect(kMasterReplicatedForeignKeys['InvoiceItems'], {'Invoice': 'Invoices'});
    expect(kMasterReplicatedForeignKeys['InvoicePayments'], {
      'Invoice': 'Invoices',
      'PaymentResult': 'PaymentResult',
    });
    expect(kMasterReplicatedForeignKeys['RefundResult'], {
      'RefundRequest': 'RefundRequest',
    });
  });

  test('REST resources expose payment methods but not points of sale', () {
    expect(CentralServerManager.availableResources, contains('PaymentMethods'));
    expect(CentralServerManager.availableResources,
        isNot(contains('PointOfSales')));
  });

  test('central overwrite table order covers store state and excludes local-only',
      () {
    expect(kCentralSyncTableOrder, contains('RestaurantTable'));
    expect(kCentralSyncTableOrder, contains('TableOrder'));
    expect(kCentralSyncTableOrder, contains('OrderArticle'));
    expect(kCentralSyncTableOrder, contains('TableSession'));

    expect(kCentralSyncTableOrder, isNot(contains('ChangeLog')));
    expect(kCentralSyncTableOrder, isNot(contains('PrintJob')));
    expect(kCentralSyncTableOrder, isNot(contains('VerifactuQueue')));
  });

  test(
    'control replica includes master data and excludes local configuration',
    () {
      expect(kControlReplicaTables, contains('Articles'));
      expect(kControlReplicaTables, contains('ArticlesEan'));
      expect(kControlReplicaTables, contains('ArticleCategory'));
      expect(kControlReplicaTables, contains('ArticleGrocery'));
      expect(kControlReplicaTables, contains('ProductItem'));
      expect(
        kControlReplicaTables,
        contains('ArticleGroupModifier_ArticleModifierItem'),
      );

      expect(kControlReplicaTables, isNot(contains('Configuration')));
      expect(kControlReplicaTables, isNot(contains('DeviceConfiguration')));
      expect(kControlReplicaTables, isNot(contains('WebSocketConfiguration')));
    },
  );

  test('menu tree tables are reference data synced through Central', () {
    const menuTables = [
      'Menu',
      'MenuPlate',
      'MenuItem',
      'MenuItemMedia',
    ];

    for (final tableName in menuTables) {
      expect(isReferenceData(tableName), isTrue);
      expect(shouldSyncToCentral(tableName), isTrue);
      expect(kCentralSyncTableOrder, contains(tableName));
      expect(kControlReplicaTables, contains(tableName));
    }
  });

  test(
    'control replica schema asset includes modifier junction table',
    () {
      final schemaSql = File('assets/sql/tpv3_client.sql').readAsStringSync();

      expect(
        schemaSql,
        contains('CREATE TABLE [dbo].[ArticleGroupModifier_ArticleModifierItem]'),
      );
    },
  );

  test(
    'central client schema asset covers sync tables and required extras',
    () {
      final schemaSql = File('assets/sql/tpv3_client.sql').readAsStringSync();
      final tableNames = _schemaAssetTableNames(schemaSql).toSet();

      expect(tableNames, containsAll(kCentralSyncTableOrder));
      expect(tableNames, contains('ArticleGrocery'));
      expect(tableNames, contains('__SchemaVersion'));
    },
  );
}
