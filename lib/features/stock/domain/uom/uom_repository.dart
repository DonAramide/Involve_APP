import 'uom_entities.dart';

abstract class UomRepository {
  Future<UomSettingsSnapshot> getSettings({bool forceRefresh = false});

  Future<void> setCategoryEnabled({
    required String categoryId,
    required bool enabled,
  });

  Future<void> setAllCategoriesEnabled(bool enabled);

  Future<void> patchUnit({
    required String unitId,
    bool? enabled,
    bool? allowsFractional,
    int? precision,
    String? displayNameOverride,
    String? abbreviationOverride,
  });

  Future<void> createCustomUnit({
    required String categoryId,
    required String name,
    required String abbreviation,
    bool allowsFractional = false,
    int defaultPrecision = 0,
  });

  Future<void> deactivateCustomUnit(String unitId);

  /// Test/helper: clear cache for a tenant.
  Future<void> clearCacheForTenant(String tenantId);
}
