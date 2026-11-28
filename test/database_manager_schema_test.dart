import 'dart:io';

import 'package:central/models/sync_tiers.dart';
import 'package:central/services/database_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final lineEnding in ['\n', '\r\n']) {
    test('provider schema columns are parsed with ${lineEnding == '\n' ? 'LF' : 'CRLF'} endings', () {
      final schema = [
        'CREATE TABLE [dbo].[Providers] (',
        '  [ID] [int] IDENTITY(1,1) NOT NULL PRIMARY KEY,',
        '  [Name] [nvarchar](255) NOT NULL',
        ');',
        'GO',
      ].join(lineEnding);
      expect(extractSchemaColumnDefinitions(schema)['Providers'], {
        'ID': '[int] IDENTITY(1,1) NOT NULL PRIMARY KEY',
        'Name': '[nvarchar](255) NOT NULL',
      });
    });
  }

  test('bundled schema creates providers and assignments for new and repaired databases', () {
    final schema = File('assets/sql/tpv3_client.sql').readAsStringSync();
    final columns = extractSchemaColumnDefinitions(schema);
    expect(columns['Providers'], {
      'ID': 'INT IDENTITY(1,1) NOT NULL PRIMARY KEY',
      'Name': 'NVARCHAR(255) NOT NULL',
      'TaxId': 'NVARCHAR(100) NULL',
      'Email': 'NVARCHAR(255) NULL',
      'Phone': 'NVARCHAR(100) NULL',
      'Address': 'NVARCHAR(1000) NULL',
      'Notes': 'NVARCHAR(MAX) NULL',
    });
    expect(columns['ArticleProviders'], {
      'ID': 'INT IDENTITY(1,1) NOT NULL PRIMARY KEY',
      'ArticleId': 'INT NOT NULL',
      'ProviderId': 'INT NOT NULL',
    });
    for (final table in ['Providers', 'ArticleProviders']) {
      expect(schema, contains("IF OBJECT_ID('dbo.$table', 'U') IS NULL"));
    }
    expect(
      schema.indexOf('CREATE TABLE [dbo].[Articles]'),
      lessThan(schema.indexOf('CREATE TABLE [dbo].[ArticleProviders]')),
    );
    expect(schema, contains('CONSTRAINT [UQ_ArticleProviders] UNIQUE ([ArticleId], [ProviderId])'));
    expect(schema, contains('REFERENCES [dbo].[Articles]([ID]) ON DELETE CASCADE'));
    expect(schema, contains('REFERENCES [dbo].[Providers]([ID]) ON DELETE CASCADE'));
    expect(schema, contains('CREATE INDEX [IX_ArticleProviders_ProviderId]'));
  });

  test('the bundled schema covers the complete Control replica scope', () {
    final columns = extractSchemaColumnDefinitions(
      File('assets/sql/tpv3_client.sql').readAsStringSync(),
    );
    final schemaTables = columns.keys.map((tableName) => tableName.toLowerCase()).toSet();
    final missingTables = kControlReplicaTables
        .where((tableName) => !schemaTables.contains(tableName.toLowerCase()))
        .toList();

    expect(missingTables, isEmpty, reason: 'Control bootstrap must not query or delete undefined tables');
  });

  test('extracts canonical expanded Control table columns', () {
    final columns = extractSchemaColumnDefinitions(File('assets/sql/tpv3_client.sql').readAsStringSync());
    expect(
      columns['ActionLog']?['ID'],
      '[int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL',
    );
    expect(
      columns['__SchemaVersion']?['Version'],
      '[int] NOT NULL PRIMARY KEY',
    );
    expect(columns['ArticleGroupModifierLanguage']?['ArticleGroupModifierId'], '[int] NOT NULL');
    expect(columns['ArticleModifierItemLanguage']?['Language'], '[nvarchar](10) NOT NULL');
    expect(columns['StorePrinterDescriptor']?['SharedPrinterId'], '[uniqueidentifier] NOT NULL');
    expect(columns['NamedTicketDesign']?['ConfigJson'], '[nvarchar](max) NOT NULL');
    expect(columns['PrintRouteDestination']?['CopyCount'], '[int] NOT NULL DEFAULT 1');
    expect(columns['DiningAreaPrintRoute']?['DiningAreaId'], '[int] NOT NULL');
  });

  test('extracts current protected-table columns from the bundled schema', () {
    final schema = File('assets/sql/tpv3_client.sql').readAsStringSync();
    final columns = extractSchemaColumnDefinitions(schema);

    expect(
      columns['RestaurantTable']?['TipPercentage'],
      '[decimal](18,2) NULL',
    );
    expect(
      columns['RestaurantTable']?['KitchenNote'],
      '[nvarchar](1000) NULL',
    );
    expect(
      columns['RestaurantTable']?['BlockedByTERMId'],
      '[nvarchar](100) NULL',
    );
    expect(
      columns['RestaurantTable']?['BlockedAt'],
      '[datetime] NULL',
    );
    expect(
      columns['RestaurantSubTable']?['KitchenNote'],
      '[nvarchar](1000) NULL',
    );
  });

  test('builds an idempotent guarded column repair statement', () {
    final sql = buildSchemaColumnRepairSql(
      tableName: 'RestaurantTable',
      columnName: 'TipPercentage',
      typeDefinition: '[decimal](18,2) NULL',
    );

    expect(sql, contains("OBJECT_ID(N'dbo.RestaurantTable', 'U')"));
    expect(
      sql,
      contains("COL_LENGTH(N'dbo.RestaurantTable', N'TipPercentage') IS NULL"),
    );
    expect(
      sql,
      contains(
        'ALTER TABLE [dbo].[RestaurantTable] '
        'ADD [TipPercentage] [decimal](18,2) NULL;',
      ),
    );
  });

  test('repairs extracted nullable provider columns with bare SQL types', () {
    final columns = extractSchemaColumnDefinitions(
      File('assets/sql/tpv3_client.sql').readAsStringSync(),
    )['Providers']!;
    for (final columnName in ['TaxId', 'Email', 'Phone', 'Address', 'Notes']) {
      final definition = columns[columnName]!;
      final sql = buildSchemaColumnRepairSql(
        tableName: 'Providers',
        columnName: columnName,
        typeDefinition: definition,
      );
      expect(sql, contains("COL_LENGTH(N'dbo.Providers', N'$columnName') IS NULL"));
      expect(sql, contains('ADD [$columnName] $definition;'));
    }
  });

  test('bare SQL types retain required-column and unsafe-definition guards', () {
    for (final definition in [
      'INT NOT NULL',
      'INT NULL; DROP TABLE [Providers]',
      'INT NULL REFERENCES [Providers]([ID])',
      'INT NULL CHECK (1 = 1)',
      'NVARCHAR(MAX) NULL -- ignored',
    ]) {
      expect(
        () => buildSchemaColumnRepairSql(
          tableName: 'Providers',
          columnName: 'Unsafe',
          typeDefinition: definition,
        ),
        throwsArgumentError,
      );
    }
    expect(
      buildSchemaColumnRepairSql(
        tableName: 'Providers',
        columnName: 'Count',
        typeDefinition: 'INT NOT NULL DEFAULT 0',
      ),
      contains('ADD [Count] INT NOT NULL DEFAULT 0;'),
    );
  });

  test('preserves identity and required attributes for safe repairs', () {
    final sql = buildSchemaColumnRepairSql(
      tableName: 'RestaurantTable',
      columnName: 'ID',
      typeDefinition: '[int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL',
    );
    expect(
      sql,
      contains(
        'ADD [ID] [int] IDENTITY(1,1) NOT FOR REPLICATION NOT NULL;',
      ),
    );
    expect(
      () => buildSchemaColumnRepairSql(
        tableName: 'RestaurantTable',
        columnName: 'RequiredValue',
        typeDefinition: '[int] NOT NULL',
      ),
      throwsArgumentError,
    );
  });
}