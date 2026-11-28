/// Sync Tier Classification for Multi-Store Architecture
///
/// Tier 1 – Reference Data: Synced everywhere (Tienda ↔ Central ↔ all stores)
///   Catalog, configuration, tax setup – identical across the organization.
///
/// Tier 2 – Transactional Data: Synced Tienda ↔ Central only
///   Sales, invoices, Z-reports, cash ops – each store's transactions replicated to Central.
///
/// Tier 3 – Operative Data: Synced within Tienda only (between TPV terminals),
/// except the store-scoped live state subset mirrored one-way to Central/control
/// for read-only visibility.
///   Live table state, orders, sessions – real-time within a single store.
///
/// Tier 4 – Local-only Data: Never synced
///   Print jobs, verifactu queue, changelog itself.

/// Tier 1: Reference/catalog tables – sync everywhere (all stores via Central).
///
/// These names must match the SQL Server table names used by the TPV/store
/// runtime. Keep this file aligned with tres-zero-fe's sync contract.
const Set<String> kTier1ReferenceTables = {
  // Lookup / type tables
  'ActionLogType',
  'CashOperationType',
  'EntityCategorys',
  'EntityDocumentTypes',
  'EntityTypes',
  'OrderGroup',
  'OrderGroupStatus',
  'ReasonText',
  'ReasonTextType',
  'States',
  // Geo
  'Countries',
  'Cities',
  // Currency
  'Currencies',
  'ExchangeRate',
  // Tax setup
  'TaxCategories',
  'TaxRates',
  'TaxTypes',
  'TaxTypesTaxes_TaxCategoriesCategories',
  // Articles & catalog
  'ArticleUnits',
  'ArticleCategory',
  'ArticleCategoryRestaurant',
  'ArticleCategoryLanguage',
  'ArticleGroupModifier',
  'ArticleGroupModifierLanguage',
  'ArticleGroupModifier_ArticleModifierItem',
  'ArticleModifierItem',
  'ArticleModifierItemLanguage',
  'Articles',
  'ArticlesEan',
  'Providers',
  'ArticleProviders',
  'ArticleGrocery',
  'ArticleRestaurant',
  'ArticleLanguage',
  'ArticleModifier',
  'Allergen',
  'AllergenTranslation',
  'ArticleRestaurantArticles_AllergenAllergens',
  'ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers',
  'ProductItem',
  'Prices',
  'PriceList',
  'PriceListItem',
  'PriceItem',
  // Menu
  'Menu',
  'MenuPlate',
  'MenuItem',
  'MenuItemMedia',
  'MenuItemMenuItems_AllergenArticleAllergens',
  'MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers',
  'PlateLanguage',
  'Media',
  'Promotion',
  'PromotionTarget',
  // Organization
  'Company',
  'PointOfSales',
  'Configuration',
  'DeviceConfiguration',
  'KitchenMonitorGroupDeviceConfiguration',
  'Operator',
  'OperatorRole',
  'OperatorAssignedOperators_ConfigurationAssignedTPVs',
  'OperatorRoleOperatorRoles_OperatorOperators',
  // Clients & entities
  'Entitys',
  'Clients',
  'ClientAddresses',
  // Payments config
  'PaymentMethods',
  'PaymentTerms',
  // Printer config
  'PrinterGroup',
  'PrinterConfiguration',
  'PrinterGroupPrinterConfiguration',
  'NamedTicketDesign',
  'StorePrinterDescriptor',
  'PrintRouteTemplate',
  'StorePrinterTicketProfile',
  'PrintRouteDestination',
  'PrintRouteDestinationDepartment',
  'PrintRouteDestinationArticle',
  'DiningAreaPrintRoute',
  'WebSocketConfiguration',
  // Layout & UI
  'DiningArea',
  'TableLayout',
  'Layout',
  'DashboardTab',
  'Theme',
  'ThemeConfiguration',
};

/// Tier 2: Transactional tables – sync Tienda ↔ Central (per-store)
const Set<String> kTier2TransactionalTables = {
  'Sales',
  'SalesItemModifiers',
  'Invoices',
  'InvoiceItems',
  'InvoiceItemModifiers',
  'InvoiceTaxes',
  'InvoicePayments',
  'InvoiceRelations',
  'ZReports',
  'CashOperation',
  'CashDrawerState',
  'ActionLog',
};

/// Tier 3: Operative tables – sync within Tienda only (between TPV terminals)
const Set<String> kTier3OperativeTables = {
  'RestaurantTable',
  'RestaurantSubTable',
  'TableOrder',
  'GlobalState',
  'GlobalOrderArticle',
  'GlobalPayment',
  'OrderArticle',
  'ParkedTicket',
  'TableReservation',
  'PaymentState',
  'PaymentRequest',
  'PaymentResult',
  'RefundRequest',
  'RefundResult',
};

/// Tier 4: Local-only tables – never synced
const Set<String> kTier4LocalOnlyTables = {
  'ChangeLog',
  'PrintJob',
  'VerifactuQueue',
  '__SchemaVersion',
};

/// Closed-session analytics that must remain available in store replicas,
/// Central, and control, even though they originate from operative flows.
const Set<String> kMirroredAnalyticsTables = {'TableSession'};

/// Operative tables that are also copied into the REST master database.
///
/// Payment and refund results are store-scoped live state, but external
/// payment reporting needs the completed result rows in the REST master DB.
const Set<String> kRestMasterReplicatedTables = {
  'PaymentResult',
  'RefundRequest',
  'RefundResult',
};

/// Foreign keys that must be translated when transactional rows receive new
/// IDs in the REST master database.
const Map<String, Map<String, String>> kMasterReplicatedForeignKeys = {
  'InvoiceItems': {'Invoice': 'Invoices'},
  'InvoiceItemModifiers': {'InvoiceItem': 'InvoiceItems'},
  'InvoiceTaxes': {'Invoice': 'Invoices'},
  'InvoicePayments': {
    'Invoice': 'Invoices',
    'PaymentResult': 'PaymentResult',
  },
  'InvoiceRelations': {'Invoice': 'Invoices'},
  'RefundResult': {'RefundRequest': 'RefundRequest'},
};

/// Store-scoped live state mirrored TPV mode 4 -> Central -> control.
///
/// These rows are unique per store and must not be fanned out to other stores.
/// Central keeps them in the source store replica and exposes them to control
/// clients as read-only state.
const Set<String> kCentralStoreStateTables = {
  'RestaurantTable',
  'RestaurantSubTable',
  'TableOrder',
  'OrderArticle',
  'GlobalState',
  'GlobalOrderArticle',
  'GlobalPayment',
  'ParkedTicket',
  'TableReservation',
  'PaymentState',
  'PaymentRequest',
  'PaymentResult',
};

/// Ordered full-database table list used by initial sync, restore, and
/// consistency checks.
///
/// This list intentionally includes a few tables that are not part of the
/// tiered sync model but are still covered by Central restore/consistency
/// workflows.
const List<String> kFullDatabaseSyncOrder = [
  // Reference / lookup tables
  'ActionLogType',
  'CashOperationType',
  'EntityCategorys',
  'EntityDocumentTypes',
  'EntityTypes',
  'Countries',
  'TaxCategories',
  'TaxRates',
  'OrderGroup',
  'OrderGroupStatus',
  'ReasonTextType',
  'PrinterGroup',
  'PriceList',
  'Media',
  'WebSocketConfiguration',
  'OperatorRole',

  // Core master data
  'States',
  'Cities',
  'Currencies',
  'ExchangeRate',
  'PaymentMethods',
  'PaymentTerms',
  'TaxTypes',
  'TaxTypesTaxes_TaxCategoriesCategories',
  'ArticleUnits',
  'ArticleCategory',
  'ArticleGroupModifier',
  'ArticleGroupModifierLanguage',
  'ArticleGroupModifier_ArticleModifierItem',
  'ArticleModifierItem',
  'ArticleModifierItemLanguage',
  'ArticleCategoryRestaurant',
  'ArticleCategoryLanguage',
  'Articles',
  'ArticlesEan',
  'Providers',
  'ArticleProviders',
  'ArticleGrocery',
  'ArticleRestaurant',
  'Allergen',
  'AllergenTranslation',
  'ArticleRestaurantArticles_AllergenAllergens',
  'ArticleRestaurantArticles_ArticleGroupModifierArticleGroupModifiers',
  'ProductItem',
  'Prices',
  'PriceListItem',

  // Menu system
  'Menu',
  'MenuPlate',
  'MenuItem',
  'MenuItemMedia',
  'MenuItemMenuItems_AllergenArticleAllergens',
  'MenuItemMenuItems_ArticleGroupModifierArticleGroupModifiers',
  'PlateLanguage',
  'PriceItem',
  'ArticleLanguage',
  'ArticleModifier',
  'Promotion',
  'PromotionTarget',

  // Company / entity / client
  'Company',
  'PointOfSales',
  'Entitys',
  'Clients',
  'ClientAddresses',

  // Configuration
  'Configuration',
  'DeviceConfiguration',
  'KitchenMonitorGroupDeviceConfiguration',
  'PrinterConfiguration',
  'PrinterGroupPrinterConfiguration',
  'NamedTicketDesign',
  'StorePrinterDescriptor',
  'PrintRouteTemplate',
  'StorePrinterTicketProfile',
  'PrintRouteDestination',
  'PrintRouteDestinationDepartment',
  'PrintRouteDestinationArticle',

  // Operators
  'Operator',
  'OperatorAssignedOperators_ConfigurationAssignedTPVs',
  'OperatorRoleOperatorRoles_OperatorOperators',

  // UI / Layout / Theme
  'DiningArea',
  'DiningAreaPrintRoute',
  'RestaurantTable',
  'RestaurantSubTable',
  'TableLayout',
  'Layout',
  'DashboardTab',
  'Theme',
  'ThemeConfiguration',

  // Payments
  'PaymentState',
  'PaymentRequest',
  'PaymentResult',

  // Orders / live state
  'GlobalState',
  'GlobalOrderArticle',
  'GlobalPayment',
  'ParkedTicket',
  'TableOrder',
  'OrderArticle',
  'TableReservation',
  'TableSession',

  // Sales & invoices
  'Sales',
  'SalesItemModifiers',
  'Invoices',
  'InvoiceItems',
  'InvoiceItemModifiers',
  'InvoiceTaxes',
  'InvoicePayments',
  'InvoiceRelations',
  'RefundRequest',
  'RefundResult',

  // Operations & logging
  'ActionLog',
  'CashOperation',
  'CashDrawerState',
  'ReasonText',
  'PrintJob',
  'VerifactuQueue',
  'ZReports',

  // System / integration
  'ChangeLog',
  'Integration',
  'ExternalDevice',
  'License',
];

List<String> filterCentralSyncTables(Iterable<String> tableNames) {
  final filteredTables = <String>[];
  final seenTables = <String>{};

  for (final tableName in tableNames) {
    if (tableName.isEmpty || !shouldSyncToCentral(tableName)) {
      continue;
    }
    if (seenTables.add(tableName)) {
      filteredTables.add(tableName);
    }
  }

  return filteredTables;
}

final List<String> kCentralSyncTableOrder =
    List.unmodifiable(filterCentralSyncTables(kFullDatabaseSyncOrder));

const Set<String> kControlReplicaExcludedTables = {
  'Configuration',
  'DeviceConfiguration',
  'WebSocketConfiguration',
  'PrinterConfiguration',
  'PrinterGroup',
  'PrinterGroupPrinterConfiguration',
  'OperatorAssignedOperators_ConfigurationAssignedTPVs',
};

final List<String> kControlReplicaTables = List.unmodifiable([
  ...kTier1ReferenceTables.where(
    (table) => !kControlReplicaExcludedTables.contains(table),
  ),
  ...kTier2TransactionalTables,
  ...kCentralStoreStateTables,
  ...kMirroredAnalyticsTables,
]);

/// Returns true if the given [tableName] should be synced to Central
/// (i.e., it belongs to Tier 1 or Tier 2).
bool shouldSyncToCentral(String tableName) {
  return kTier1ReferenceTables.contains(tableName) ||
      kTier2TransactionalTables.contains(tableName) ||
      kCentralStoreStateTables.contains(tableName) ||
  kMirroredAnalyticsTables.contains(tableName) ||
  kRestMasterReplicatedTables.contains(tableName);
}

/// Returns true if [tableName] is store-scoped live state mirrored to Central
/// and read-only control clients.
bool isCentralStoreStateData(String tableName) {
  return kCentralStoreStateTables.contains(tableName);
}

/// Returns true if the given [tableName] is reference data that should
/// fan-out across all stores via Central.
bool isReferenceData(String tableName) {
  return kTier1ReferenceTables.contains(tableName);
}

/// Returns true if the given [tableName] is transactional data that stays
/// within its originating store at Central.
bool isTransactionalData(String tableName) {
  return kTier2TransactionalTables.contains(tableName) ||
      kMirroredAnalyticsTables.contains(tableName);
}

bool shouldReplicateToMaster(String tableName) {
  return isReferenceData(tableName) ||
      isTransactionalData(tableName) ||
      kRestMasterReplicatedTables.contains(tableName);
}

/// Returns true if the given [tableName] is operative (real-time within Tienda).
bool isOperativeData(String tableName) {
  return kTier3OperativeTables.contains(tableName);
}
