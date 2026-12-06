import 'package:involve_app/core/services/finance_api_client.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_exceptions.dart';

/// Phase A backend UOM APIs — production catalog comes from the server only.
abstract class UomRemoteDataSource {
  Future<UomSettingsSnapshot> fetchSettings(String tenantId);
  Future<void> setCategoryEnabled(String categoryId, bool enabled);
  Future<void> setAllCategoriesEnabled(bool enabled);
  Future<void> patchUnit(String unitId, Map<String, dynamic> body);
  Future<void> createCustomUnit(Map<String, dynamic> body);
  Future<void> deactivateCustomUnit(String unitId);
}

class UomRemoteDataSourceImpl implements UomRemoteDataSource {
  final FinanceApiClient api;

  UomRemoteDataSourceImpl(this.api);

  @override
  Future<UomSettingsSnapshot> fetchSettings(String tenantId) async {
    try {
      final res = await api.get('/api/inventory/uom/settings');
      final data = Map<String, dynamic>.from(res.data as Map);
      return _parseSnapshot(tenantId, data, fromCache: false, isOffline: false);
    } on FinanceApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> setCategoryEnabled(String categoryId, bool enabled) async {
    try {
      await api.patch('/api/inventory/uom/categories/$categoryId', data: {'enabled': enabled});
    } on FinanceApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> setAllCategoriesEnabled(bool enabled) async {
    try {
      await api.post('/api/inventory/uom/categories/enable-all', data: {'enabled': enabled});
    } on FinanceApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> patchUnit(String unitId, Map<String, dynamic> body) async {
    try {
      await api.patch('/api/inventory/uom/units/$unitId', data: body);
    } on FinanceApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> createCustomUnit(Map<String, dynamic> body) async {
    try {
      await api.post('/api/inventory/uom/units/custom', data: body);
    } on FinanceApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  @override
  Future<void> deactivateCustomUnit(String unitId) async {
    try {
      await api.post('/api/inventory/uom/units/$unitId/deactivate');
    } on FinanceApiException catch (e) {
      throw _mapApiException(e);
    }
  }

  static UomSettingsSnapshot _parseSnapshot(
    String tenantId,
    Map<String, dynamic> data, {
    required bool fromCache,
    required bool isOffline,
  }) {
    final categories = (data['categories'] as List? ?? [])
        .whereType<Map>()
        .map((e) => UomCategory.fromJson(Map<String, dynamic>.from(e)))
        .toList()
      ..sort((a, b) => a.sortOrder.compareTo(b.sortOrder));
    final units = (data['units'] as List? ?? [])
        .whereType<Map>()
        .map((e) => UomUnit.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final seed = data['seed'] is Map ? Map<String, dynamic>.from(data['seed'] as Map) : const {};
    return UomSettingsSnapshot(
      tenantId: tenantId,
      categories: categories,
      units: units,
      fetchedAt: DateTime.now().toUtc(),
      fromCache: fromCache,
      isOffline: isOffline,
      seedCategoryCount: (seed['categories'] as num?)?.toInt() ?? categories.length,
      seedUnitCount: (seed['units'] as num?)?.toInt() ?? units.length,
    );
  }

  Exception _mapApiException(FinanceApiException e) {
    if (e.statusCode == 503 || e.codeLike == 'UOM_PERSISTENCE_UNAVAILABLE') {
      return UomPersistenceUnavailableException(e.message);
    }
    if (e is UnauthorizedException || e.statusCode == 401) {
      return UomForbiddenException(e.message);
    }
    if (e.statusCode == 403) {
      return UomForbiddenException(e.message);
    }
    if (e is NetworkException) {
      return const UomException(
        'No internet connection.',
        code: 'UOM_NETWORK',
      );
    }
    final code = e.data is Map ? (e.data['code']?.toString()) : null;
    if (code == 'UOM_PERSISTENCE_UNAVAILABLE') {
      return UomPersistenceUnavailableException(e.message);
    }
    return UomException(e.message, code: code ?? 'UOM_API_ERROR', statusCode: e.statusCode);
  }
}

extension on FinanceApiException {
  String? get codeLike {
    if (data is Map && data['code'] != null) return data['code'].toString();
    return null;
  }
}
