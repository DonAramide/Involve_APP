import 'package:drift/drift.dart';
import 'package:involve_app/features/stock/data/datasources/app_database.dart';
import 'package:involve_app/features/stock/domain/uom/decimal_qty.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_repository.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_validator.dart';

class ProductUomLocalRepository implements ProductUomRepository {
  final AppDatabase db;

  ProductUomLocalRepository(this.db);

  @override
  Future<ProductUomProfileDraft?> getProfile({
    required String tenantId,
    required int itemId,
  }) async {
    final row = await (db.select(db.productUomProfiles)
          ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
        .getSingleOrNull();
    if (row == null) return null;

    final units = await (db.select(db.productSellingUnits)
          ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId))
          ..orderBy([(t) => OrderingTerm.asc(t.sortOrder)]))
        .get();

    return ProductUomProfileDraft(
      itemId: row.itemId,
      tenantId: row.tenantId,
      enabled: row.enabled,
      categoryId: row.categoryId,
      categoryCode: row.categoryCode,
      categoryName: row.categoryName,
      categoryDimensionFamily: row.categoryDimensionFamily,
      baseUnitId: row.baseUnitId,
      baseUnitCode: row.baseUnitCode,
      baseUnitName: row.baseUnitName,
      baseUnitAbbreviation: row.baseUnitAbbreviation,
      baseDimensionCode: row.baseDimensionCode,
      stockQtyBase: row.stockQtyBase,
      minStockQtyBase: row.minStockQtyBase,
      allowsFractionalSelling: row.allowsFractionalSelling,
      minSellQty: row.minSellQty,
      precision: row.precision,
      profileVersion: row.profileVersion,
      syncState: _parseSync(row.syncState, row.pendingCloudSync),
      updatedAt: row.updatedAt,
      note: row.note,
      sellingUnits: units
          .map(
            (u) => ProductSellingUnitDraft(
              localId: u.id.toString(),
              unitId: u.unitId,
              unitCode: u.unitCode,
              unitName: u.unitName,
              unitAbbreviation: u.unitAbbreviation,
              dimensionCode: u.dimensionCode,
              conversionToBase: u.conversionToBase,
              allowsFractional: u.allowsFractional,
              precision: u.precision,
              minSellQty: u.minSellQty,
              unitPriceOverride: u.unitPriceOverride,
              sortOrder: u.sortOrder,
              isActive: u.isActive,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<void> saveProfile(ProductUomProfileDraft profile) async {
    if (profile.itemId == null) {
      throw ArgumentError('itemId is required to save a product UOM profile');
    }
    final validation = ProductUomValidator.validate(profile);
    if (!validation.isValid) {
      throw StateError(validation.errors.join('\n'));
    }

    final now = DateTime.now().toUtc();
    final itemId = profile.itemId!;
    final tenantId = profile.tenantId;

    await db.transaction(() async {
      // Prefer delete+insert over UPSERT for older Android SQLite (< 3.24).
      final existing = await (db.select(db.productUomProfiles)
            ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
          .getSingleOrNull();
      final createdAt = existing?.createdAt ?? now;
      await (db.delete(db.productUomProfiles)
            ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
          .go();
      await db.into(db.productUomProfiles).insert(
            ProductUomProfilesCompanion.insert(
              itemId: itemId,
              tenantId: tenantId,
              enabled: Value(profile.enabled),
              categoryId: Value(profile.categoryId),
              categoryCode: Value(profile.categoryCode),
              categoryName: Value(profile.categoryName),
              categoryDimensionFamily: Value(profile.categoryDimensionFamily),
              baseUnitId: Value(profile.baseUnitId),
              baseUnitCode: Value(profile.baseUnitCode),
              baseUnitName: Value(profile.baseUnitName),
              baseUnitAbbreviation: Value(profile.baseUnitAbbreviation),
              baseDimensionCode: Value(profile.baseDimensionCode),
              stockQtyBase: Value(profile.stockQtyBase),
              minStockQtyBase: Value(profile.minStockQtyBase),
              allowsFractionalSelling: Value(profile.allowsFractionalSelling),
              minSellQty: Value(profile.minSellQty),
              precision: Value(profile.precision),
              profileVersion: Value(profile.profileVersion),
              syncState: const Value('pending_cloud'),
              pendingCloudSync: const Value(true),
              createdAt: createdAt,
              updatedAt: now,
              note: Value(
                profile.note ??
                    'Local profile only. Cloud product-UOM API (Phase B) not available.',
              ),
            ),
          );

      await (db.delete(db.productSellingUnits)
            ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
          .go();

      var order = 0;
      for (final su in profile.sellingUnits) {
        if (!su.isActive) continue;
        await db.into(db.productSellingUnits).insert(
              ProductSellingUnitsCompanion.insert(
                itemId: itemId,
                tenantId: tenantId,
                unitId: su.unitId,
                unitCode: su.unitCode,
                unitName: su.unitName,
                unitAbbreviation: su.unitAbbreviation,
                dimensionCode: Value(su.dimensionCode),
                conversionToBase: su.conversionToBase,
                allowsFractional: Value(su.allowsFractional),
                precision: Value(su.precision),
                minSellQty: Value(su.minSellQty),
                unitPriceOverride: Value(su.unitPriceOverride),
                sortOrder: Value(su.sortOrder > 0 ? su.sortOrder : order),
                isActive: Value(su.isActive),
                conversionVersion: const Value(1),
                updatedAt: now,
              ),
            );
        order++;
      }
    });
  }

  @override
  Future<void> deleteProfile({
    required String tenantId,
    required int itemId,
  }) async {
    await db.transaction(() async {
      await (db.delete(db.productSellingUnits)
            ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
          .go();
      await (db.delete(db.productUomProfiles)
            ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
          .go();
    });
  }

  @override
  Future<bool> hasProfile({
    required String tenantId,
    required int itemId,
  }) async {
    final row = await (db.select(db.productUomProfiles)
          ..where((t) => t.tenantId.equals(tenantId) & t.itemId.equals(itemId)))
        .getSingleOrNull();
    return row != null;
  }

  ProductUomSyncState _parseSync(String state, bool pending) {
    if (pending || state == 'pending_cloud') return ProductUomSyncState.pendingCloud;
    if (state == 'synced') return ProductUomSyncState.synced;
    return ProductUomSyncState.error;
  }
}

/// Price preview helper — display only; uses minor-unit integer math.
String? previewSellingUnitPrice({
  required String? override,
  required String basePriceRaw,
  required String conversionToBase,
}) {
  if (override != null && override.trim().isNotEmpty) return override.trim();
  try {
    final baseMinor = DecimalQty.moneyMinorFromDecimalString(basePriceRaw);
    final conv = DecimalQty.parse(conversionToBase);
    final scaledConv = conv.toScaled(conv.scale);
    final product = BigInt.from(baseMinor) * scaledConv;
    final div = BigInt.from(10).pow(conv.scale);
    final half = div ~/ BigInt.from(2);
    final rounded = (product + half) ~/ div;
    return DecimalQty.moneyDecimalFromMinor(rounded.toInt());
  } catch (_) {
    return null;
  }
}
