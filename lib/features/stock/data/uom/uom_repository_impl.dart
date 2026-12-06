import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:involve_app/features/settings/domain/services/security_service.dart';
import 'package:involve_app/features/stock/data/uom/uom_local_data_source.dart';
import 'package:involve_app/features/stock/data/uom/uom_remote_data_source.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_exceptions.dart';
import 'package:involve_app/features/stock/domain/uom/uom_repository.dart';

typedef ConnectivityChecker = Future<bool> Function();
typedef TenantIdGetter = Future<String> Function();

class UomRepositoryImpl implements UomRepository {
  final UomRemoteDataSource remote;
  final UomLocalDataSource local;
  final ConnectivityChecker isOnline;
  final TenantIdGetter getTenantId;
  final bool Function() canManage;

  UomRepositoryImpl({
    required this.remote,
    required this.local,
    required this.isOnline,
    required this.getTenantId,
    required this.canManage,
  });

  factory UomRepositoryImpl.create({
    required UomRemoteDataSource remote,
    required UomLocalDataSource local,
    SecurityService? security,
    Connectivity? connectivity,
    bool Function()? canManage,
  }) {
    final sec = security ?? SecurityService();
    final net = connectivity ?? Connectivity();
    return UomRepositoryImpl(
      remote: remote,
      local: local,
      getTenantId: () => sec.getTenantId(),
      isOnline: () async {
        final result = await net.checkConnectivity();
        return result.isNotEmpty && !result.contains(ConnectivityResult.none);
      },
      canManage: canManage ?? () => true,
    );
  }

  @override
  Future<UomSettingsSnapshot> getSettings({bool forceRefresh = false}) async {
    final tenantId = await getTenantId();
    final online = await isOnline();

    if (online) {
      try {
        final fresh = await remote.fetchSettings(tenantId);
        await local.writeCache(fresh);
        return fresh;
      } on UomPersistenceUnavailableException {
        // Backend 503 must surface so the UI can show retry — do not hide behind cache.
        rethrow;
      } on UomException catch (e) {
        if (e.code == 'UOM_NETWORK') {
          final cached = await local.readCache(tenantId);
          if (cached != null) {
            return UomSettingsSnapshot(
              tenantId: cached.tenantId,
              categories: cached.categories,
              units: cached.units,
              fetchedAt: cached.fetchedAt,
              fromCache: true,
              isOffline: true,
              seedCategoryCount: cached.seedCategoryCount,
              seedUnitCount: cached.seedUnitCount,
            );
          }
        }
        rethrow;
      }
    }

    final cached = await local.readCache(tenantId);
    if (cached != null) {
      return UomSettingsSnapshot(
        tenantId: cached.tenantId,
        categories: cached.categories,
        units: cached.units,
        fetchedAt: cached.fetchedAt,
        fromCache: true,
        isOffline: true,
        seedCategoryCount: cached.seedCategoryCount,
        seedUnitCount: cached.seedUnitCount,
      );
    }
    throw const UomCacheEmptyException();
  }

  Future<void> _assertOnlineMutationAllowed() async {
    if (!canManage()) {
      throw const UomForbiddenException();
    }
    if (!await isOnline()) {
      throw const UomOfflineMutationException();
    }
  }

  @override
  Future<void> setCategoryEnabled({required String categoryId, required bool enabled}) async {
    await _assertOnlineMutationAllowed();
    await remote.setCategoryEnabled(categoryId, enabled);
    await getSettings(forceRefresh: true);
  }

  @override
  Future<void> setAllCategoriesEnabled(bool enabled) async {
    await _assertOnlineMutationAllowed();
    await remote.setAllCategoriesEnabled(enabled);
    await getSettings(forceRefresh: true);
  }

  @override
  Future<void> patchUnit({
    required String unitId,
    bool? enabled,
    bool? allowsFractional,
    int? precision,
    String? displayNameOverride,
    String? abbreviationOverride,
  }) async {
    await _assertOnlineMutationAllowed();
    final body = <String, dynamic>{};
    if (enabled != null) body['enabled'] = enabled;
    if (allowsFractional != null) body['allows_fractional'] = allowsFractional;
    if (precision != null) body['precision'] = precision;
    if (displayNameOverride != null) body['display_name_override'] = displayNameOverride;
    if (abbreviationOverride != null) body['abbreviation_override'] = abbreviationOverride;
    await remote.patchUnit(unitId, body);
    await getSettings(forceRefresh: true);
  }

  @override
  Future<void> createCustomUnit({
    required String categoryId,
    required String name,
    required String abbreviation,
    bool allowsFractional = false,
    int defaultPrecision = 0,
  }) async {
    await _assertOnlineMutationAllowed();
    await remote.createCustomUnit({
      'category_id': categoryId,
      'name': name,
      'abbreviation': abbreviation,
      'allows_fractional_default': allowsFractional,
      'default_precision': defaultPrecision,
    });
    await getSettings(forceRefresh: true);
  }

  @override
  Future<void> deactivateCustomUnit(String unitId) async {
    await _assertOnlineMutationAllowed();
    await remote.deactivateCustomUnit(unitId);
    await getSettings(forceRefresh: true);
  }

  @override
  Future<void> clearCacheForTenant(String tenantId) => local.clearTenant(tenantId);
}
