import 'package:drift/drift.dart';

/// Local product UOM profile (F2). Exact quantities stored as TEXT decimals.
/// Cloud sync requires Phase B — [pendingCloudSync] stays true until then.
@DataClassName('ProductUomProfileRow')
class ProductUomProfiles extends Table {
  IntColumn get itemId => integer()();
  TextColumn get tenantId => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(false))();
  TextColumn get categoryId => text().nullable()();
  TextColumn get categoryCode => text().nullable()();
  TextColumn get categoryName => text().nullable()();
  TextColumn get categoryDimensionFamily => text().nullable()();
  TextColumn get baseUnitId => text().nullable()();
  TextColumn get baseUnitCode => text().nullable()();
  TextColumn get baseUnitName => text().nullable()();
  TextColumn get baseUnitAbbreviation => text().nullable()();
  TextColumn get baseDimensionCode => text().nullable()();
  /// Exact base-unit stock (TEXT decimal). Never dual-written as float into items.stock_qty.
  TextColumn get stockQtyBase => text().nullable()();
  TextColumn get minStockQtyBase => text().nullable()();
  BoolColumn get allowsFractionalSelling => boolean().withDefault(const Constant(false))();
  TextColumn get minSellQty => text().nullable()();
  IntColumn get precision => integer().withDefault(const Constant(0))();
  IntColumn get profileVersion => integer().withDefault(const Constant(1))();
  /// pending_cloud | synced | error
  TextColumn get syncState => text().withDefault(const Constant('pending_cloud'))();
  BoolColumn get pendingCloudSync => boolean().withDefault(const Constant(true))();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  TextColumn get note => text().nullable()();

  @override
  Set<Column> get primaryKey => {tenantId, itemId};
}

@DataClassName('ProductSellingUnitRow')
class ProductSellingUnits extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get itemId => integer()();
  TextColumn get tenantId => text()();
  TextColumn get unitId => text()();
  TextColumn get unitCode => text()();
  TextColumn get unitName => text()();
  TextColumn get unitAbbreviation => text()();
  TextColumn get dimensionCode => text().withDefault(const Constant(''))();
  /// Product-specific conversion: 1 selling unit = N base units (TEXT decimal).
  TextColumn get conversionToBase => text()();
  BoolColumn get allowsFractional => boolean().withDefault(const Constant(false))();
  IntColumn get precision => integer().withDefault(const Constant(0))();
  TextColumn get minSellQty => text().nullable()();
  /// Money override as TEXT decimal (2 dp). Null = derive preview from base price.
  TextColumn get unitPriceOverride => text().nullable()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  IntColumn get conversionVersion => integer().withDefault(const Constant(1))();
  DateTimeColumn get updatedAt => dateTime()();
}
