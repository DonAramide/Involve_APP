import 'package:drift/drift.dart' show GeneratedColumn;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/stock/data/datasources/app_database.dart';
import 'package:involve_app/features/stock/data/uom/product_uom_local_repository.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';

void main() {
  late AppDatabase db;
  late ProductUomLocalRepository repo;

  setUp(() {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    repo = ProductUomLocalRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  ProductUomProfileDraft profile({
    required String tenantId,
    required int itemId,
    String conversion = '24',
  }) {
    return ProductUomProfileDraft(
      itemId: itemId,
      tenantId: tenantId,
      enabled: true,
      categoryId: 'cat-count',
      categoryCode: 'COUNT',
      categoryName: 'Count',
      categoryDimensionFamily: 'count',
      baseUnitId: 'u-pc',
      baseUnitCode: 'PC',
      baseUnitName: 'Piece',
      baseUnitAbbreviation: 'pc',
      baseDimensionCode: 'count',
      stockQtyBase: '48',
      minStockQtyBase: '6',
      sellingUnits: [
        ProductSellingUnitDraft(
          unitId: 'u-ctn',
          unitCode: 'CTN',
          unitName: 'Carton',
          unitAbbreviation: 'ctn',
          dimensionCode: 'count',
          conversionToBase: conversion,
          unitPriceOverride: '1100.00',
        ),
        const ProductSellingUnitDraft(
          unitId: 'u-pc',
          unitCode: 'PC',
          unitName: 'Piece',
          unitAbbreviation: 'pc',
          dimensionCode: 'count',
          conversionToBase: '1',
        ),
      ],
      syncState: ProductUomSyncState.pendingCloud,
    );
  }

  test('schema version is 102 for F2 additive migration', () {
    expect(db.schemaVersion, 102);
  });

  test('add and retrieve product profile with exact decimal conversion', () async {
    await repo.saveProfile(profile(tenantId: 't1', itemId: 1, conversion: '24'));
    final loaded = await repo.getProfile(tenantId: 't1', itemId: 1);
    expect(loaded, isNotNull);
    expect(loaded!.enabled, isTrue);
    expect(loaded.stockQtyBase, '48');
    expect(loaded.sellingUnits.length, 2);
    expect(loaded.sellingUnits.firstWhere((s) => s.unitCode == 'CTN').conversionToBase, '24');
    expect(loaded.isPendingCloud, isTrue);
    expect(loaded.syncState, ProductUomSyncState.pendingCloud);
  });

  test('edit existing profile replaces selling units', () async {
    await repo.saveProfile(profile(tenantId: 't1', itemId: 2, conversion: '24'));
    await repo.saveProfile(profile(tenantId: 't1', itemId: 2, conversion: '36'));
    final loaded = await repo.getProfile(tenantId: 't1', itemId: 2);
    expect(loaded!.sellingUnits.where((s) => s.unitCode == 'CTN').single.conversionToBase, '36');
  });

  test('tenant isolation of profiles', () async {
    await repo.saveProfile(profile(tenantId: 'tenant-a', itemId: 9, conversion: '12'));
    await repo.saveProfile(profile(tenantId: 'tenant-b', itemId: 9, conversion: '48'));
    final a = await repo.getProfile(tenantId: 'tenant-a', itemId: 9);
    final b = await repo.getProfile(tenantId: 'tenant-b', itemId: 9);
    expect(a!.sellingUnits.first.conversionToBase, '12');
    expect(b!.sellingUnits.first.conversionToBase, '48');
    expect(await repo.getProfile(tenantId: 'tenant-a', itemId: 9), isNotNull);
    expect(await repo.getProfile(tenantId: 'tenant-c', itemId: 9), isNull);
  });

  test('legacy product without profile returns null', () async {
    expect(await repo.getProfile(tenantId: 't1', itemId: 99), isNull);
  });

  test('delete profile removes rows', () async {
    await repo.saveProfile(profile(tenantId: 't1', itemId: 3));
    await repo.deleteProfile(tenantId: 't1', itemId: 3);
    expect(await repo.getProfile(tenantId: 't1', itemId: 3), isNull);
  });

  test('invalid profile is not persisted', () async {
    expect(
      () => repo.saveProfile(
        const ProductUomProfileDraft(
          itemId: 4,
          tenantId: 't1',
          enabled: true,
        ),
      ),
      throwsA(isA<StateError>()),
    );
  });

  test('items.stockQty column remains integer in generated schema', () {
    // Drift Items.stockQty is IntColumn — F2 must not alter it.
    expect(db.items.stockQty.$name, 'stock_qty');
    expect(db.items.stockQty, isA<GeneratedColumn<int>>());
  });
}
