import 'package:drift/drift.dart';

/// Tenant-scoped UOM settings cache metadata (Phase F1).
@DataClassName('UomSettingsMetaRow')
class UomSettingsMeta extends Table {
  TextColumn get tenantId => text()();
  DateTimeColumn get fetchedAt => dateTime()();
  TextColumn get sourceHash => text().withDefault(const Constant(''))();
  BoolColumn get lastFetchOnline => boolean().withDefault(const Constant(true))();

  @override
  Set<Column> get primaryKey => {tenantId};
}

@DataClassName('UomCategoryCacheRow')
class UomCategoriesCache extends Table {
  TextColumn get tenantId => text()();
  TextColumn get categoryId => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  IntColumn get sortOrder => integer().withDefault(const Constant(0))();
  TextColumn get dimensionFamily => text().withDefault(const Constant(''))();
  BoolColumn get isSystem => boolean().withDefault(const Constant(true))();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {tenantId, categoryId};
}

@DataClassName('UomUnitCacheRow')
class UomUnitsCache extends Table {
  TextColumn get tenantId => text()();
  TextColumn get unitId => text()();
  TextColumn get categoryId => text()();
  TextColumn get code => text()();
  TextColumn get name => text()();
  TextColumn get abbreviation => text()();
  TextColumn get displayName => text()();
  TextColumn get displayAbbreviation => text()();
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();
  BoolColumn get allowsFractional => boolean().withDefault(const Constant(false))();
  IntColumn get precision => integer().withDefault(const Constant(0))();
  TextColumn get dimensionCode => text().withDefault(const Constant(''))();
  TextColumn get unitType => text().withDefault(const Constant('discrete'))();
  BoolColumn get isSystem => boolean().withDefault(const Constant(true))();
  TextColumn get ownerTenantId => text().nullable()();
  BoolColumn get isActive => boolean().withDefault(const Constant(true))();
  TextColumn get categoryCode => text().withDefault(const Constant(''))();
  TextColumn get categoryName => text().withDefault(const Constant(''))();
  TextColumn get payloadJson => text().withDefault(const Constant('{}'))();

  @override
  Set<Column> get primaryKey => {tenantId, unitId};
}
