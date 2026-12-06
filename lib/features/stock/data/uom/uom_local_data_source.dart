import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:involve_app/features/stock/data/datasources/app_database.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';

abstract class UomLocalDataSource {
  Future<UomSettingsSnapshot?> readCache(String tenantId);
  Future<void> writeCache(UomSettingsSnapshot snapshot);
  Future<void> clearTenant(String tenantId);
}

class UomLocalDataSourceImpl implements UomLocalDataSource {
  final AppDatabase db;

  UomLocalDataSourceImpl(this.db);

  @override
  Future<UomSettingsSnapshot?> readCache(String tenantId) async {
    final meta = await (db.select(db.uomSettingsMeta)..where((t) => t.tenantId.equals(tenantId)))
        .getSingleOrNull();
    if (meta == null) return null;

    final cats = await (db.select(db.uomCategoriesCache)..where((t) => t.tenantId.equals(tenantId))).get();
    final units = await (db.select(db.uomUnitsCache)..where((t) => t.tenantId.equals(tenantId))).get();

    final categories = cats
        .map(
          (r) => UomCategory(
            id: r.categoryId,
            code: r.code,
            name: r.name,
            sortOrder: r.sortOrder,
            dimensionFamily: r.dimensionFamily,
            isSystem: r.isSystem,
            enabled: r.enabled,
          ),
        )
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));

    final unitEntities = units
        .map(
          (r) => UomUnit(
            id: r.unitId,
            categoryId: r.categoryId,
            code: r.code,
            name: r.name,
            abbreviation: r.abbreviation,
            displayName: r.displayName,
            displayAbbreviation: r.displayAbbreviation,
            enabled: r.enabled,
            allowsFractional: r.allowsFractional,
            precision: r.precision,
            dimensionCode: r.dimensionCode,
            unitType: r.unitType,
            isSystem: r.isSystem,
            tenantId: r.ownerTenantId,
            isActive: r.isActive,
            categoryCode: r.categoryCode,
            categoryName: r.categoryName,
          ),
        )
        .toList();

    return UomSettingsSnapshot(
      tenantId: tenantId,
      categories: categories,
      units: unitEntities,
      fetchedAt: meta.fetchedAt,
      fromCache: true,
      isOffline: true,
    );
  }

  @override
  Future<void> writeCache(UomSettingsSnapshot snapshot) async {
    final tenantId = snapshot.tenantId;
    await db.transaction(() async {
      await (db.delete(db.uomCategoriesCache)..where((t) => t.tenantId.equals(tenantId))).go();
      await (db.delete(db.uomUnitsCache)..where((t) => t.tenantId.equals(tenantId))).go();

      // Avoid INSERT ... ON CONFLICT (UPSERT): older Android SQLite (< 3.24)
      // raises near "ON": syntax error and breaks catalog cache writes.
      await (db.delete(db.uomSettingsMeta)..where((t) => t.tenantId.equals(tenantId))).go();
      await db.into(db.uomSettingsMeta).insert(
            UomSettingsMetaCompanion.insert(
              tenantId: tenantId,
              fetchedAt: snapshot.fetchedAt ?? DateTime.now().toUtc(),
              sourceHash: Value(_hashSnapshot(snapshot)),
              lastFetchOnline: const Value(true),
            ),
          );

      for (final c in snapshot.categories) {
        await db.into(db.uomCategoriesCache).insert(
              UomCategoriesCacheCompanion.insert(
                tenantId: tenantId,
                categoryId: c.id,
                code: c.code,
                name: c.name,
                sortOrder: Value(c.sortOrder),
                dimensionFamily: Value(c.dimensionFamily),
                isSystem: Value(c.isSystem),
                enabled: Value(c.enabled),
                payloadJson: Value(jsonEncode(c.toJson())),
              ),
            );
      }

      for (final u in snapshot.units) {
        await db.into(db.uomUnitsCache).insert(
              UomUnitsCacheCompanion.insert(
                tenantId: tenantId,
                unitId: u.id,
                categoryId: u.categoryId,
                code: u.code,
                name: u.name,
                abbreviation: u.abbreviation,
                displayName: u.displayName,
                displayAbbreviation: u.displayAbbreviation,
                enabled: Value(u.enabled),
                allowsFractional: Value(u.allowsFractional),
                precision: Value(u.precision),
                dimensionCode: Value(u.dimensionCode),
                unitType: Value(u.unitType),
                isSystem: Value(u.isSystem),
                ownerTenantId: Value(u.tenantId),
                isActive: Value(u.isActive),
                categoryCode: Value(u.categoryCode),
                categoryName: Value(u.categoryName),
                payloadJson: Value(jsonEncode(u.toJson())),
              ),
            );
      }
    });
  }

  @override
  Future<void> clearTenant(String tenantId) async {
    await db.transaction(() async {
      await (db.delete(db.uomCategoriesCache)..where((t) => t.tenantId.equals(tenantId))).go();
      await (db.delete(db.uomUnitsCache)..where((t) => t.tenantId.equals(tenantId))).go();
      await (db.delete(db.uomSettingsMeta)..where((t) => t.tenantId.equals(tenantId))).go();
    });
  }

  String _hashSnapshot(UomSettingsSnapshot snapshot) {
    final raw = jsonEncode({
      'c': snapshot.categories.map((e) => e.toJson()).toList(),
      'u': snapshot.units.map((e) => e.toJson()).toList(),
    });
    return raw.hashCode.toRadixString(16);
  }
}
