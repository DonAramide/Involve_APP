import 'product_uom_entities.dart';

abstract class ProductUomRepository {
  Future<ProductUomProfileDraft?> getProfile({
    required String tenantId,
    required int itemId,
  });

  /// Upsert profile + selling units atomically. Always marks pending cloud until Phase B.
  Future<void> saveProfile(ProductUomProfileDraft profile);

  Future<void> deleteProfile({
    required String tenantId,
    required int itemId,
  });

  /// True when any profile exists for tenant/item (enabled or not).
  Future<bool> hasProfile({
    required String tenantId,
    required int itemId,
  });
}
