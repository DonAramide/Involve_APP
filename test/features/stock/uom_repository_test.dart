import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/stock/data/uom/uom_local_data_source.dart';
import 'package:involve_app/features/stock/data/uom/uom_remote_data_source.dart';
import 'package:involve_app/features/stock/data/uom/uom_repository_impl.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_exceptions.dart';
import 'package:involve_app/features/stock/domain/uom/uom_repository.dart';

class _FakeRemote implements UomRemoteDataSource {
  _FakeRemote({this.settings, this.fetchError, this.mutationError});

  UomSettingsSnapshot? settings;
  Exception? fetchError;
  Exception? mutationError;
  final List<String> calls = [];

  @override
  Future<UomSettingsSnapshot> fetchSettings(String tenantId) async {
    calls.add('fetch:$tenantId');
    if (fetchError != null) throw fetchError!;
    return settings ??
        UomSettingsSnapshot(
          tenantId: tenantId,
          categories: const [
            UomCategory(
              id: 'cat-count',
              code: 'COUNT',
              name: 'Count',
              sortOrder: 1,
              dimensionFamily: 'count',
              isSystem: true,
              enabled: true,
            ),
          ],
          units: const [
            UomUnit(
              id: 'u-pc',
              categoryId: 'cat-count',
              code: 'PC',
              name: 'Piece',
              abbreviation: 'pc',
              displayName: 'Piece',
              displayAbbreviation: 'pc',
              enabled: true,
              allowsFractional: false,
              precision: 0,
              dimensionCode: 'count',
              unitType: 'discrete',
              isSystem: true,
              tenantId: null,
              isActive: true,
              categoryCode: 'COUNT',
              categoryName: 'Count',
            ),
          ],
          fetchedAt: DateTime.utc(2026, 1, 1),
          fromCache: false,
          isOffline: false,
          seedCategoryCount: 1,
          seedUnitCount: 1,
        );
  }

  @override
  Future<void> setCategoryEnabled(String categoryId, bool enabled) async {
    calls.add('setCategory:$categoryId:$enabled');
    if (mutationError != null) throw mutationError!;
  }

  @override
  Future<void> setAllCategoriesEnabled(bool enabled) async {
    calls.add('setAll:$enabled');
    if (mutationError != null) throw mutationError!;
  }

  @override
  Future<void> patchUnit(String unitId, Map<String, dynamic> body) async {
    calls.add('patch:$unitId');
    if (mutationError != null) throw mutationError!;
  }

  @override
  Future<void> createCustomUnit(Map<String, dynamic> body) async {
    calls.add('createCustom');
    if (mutationError != null) throw mutationError!;
  }

  @override
  Future<void> deactivateCustomUnit(String unitId) async {
    calls.add('deactivate:$unitId');
    if (mutationError != null) throw mutationError!;
  }
}

class _MemoryLocal implements UomLocalDataSource {
  final Map<String, UomSettingsSnapshot> store = {};

  @override
  Future<UomSettingsSnapshot?> readCache(String tenantId) async => store[tenantId];

  @override
  Future<void> writeCache(UomSettingsSnapshot snapshot) async {
    store[snapshot.tenantId] = snapshot;
  }

  @override
  Future<void> clearTenant(String tenantId) async {
    store.remove(tenantId);
  }
}

void main() {
  group('UomCategory / UomUnit parsing', () {
    test('parses settings DTO without hardcoded catalog', () {
      final cat = UomCategory.fromJson({
        'id': 'c1',
        'code': 'MASS',
        'name': 'Mass',
        'sort_order': 2,
        'dimension_family': 'mass',
        'is_system': true,
        'enabled': true,
      });
      final unit = UomUnit.fromJson({
        'id': 'u1',
        'category_id': 'c1',
        'code': 'KG',
        'name': 'Kilogram',
        'abbreviation': 'kg',
        'enabled': true,
        'allows_fractional': true,
        'precision': 3,
        'unit_type': 'continuous',
        'is_system': true,
      });
      expect(cat.code, 'MASS');
      expect(unit.allowsFractional, isTrue);
      expect(unit.precision, 3);
    });

    test('access policy requires password; ADMIN/FINANCE manage', () {
      expect(
        UomAccessPolicy.canManage(staffRole: 'CASHIER', systemPasswordVerified: true),
        isFalse,
      );
      expect(
        UomAccessPolicy.canManage(staffRole: 'ADMIN', systemPasswordVerified: true),
        isTrue,
      );
      expect(
        UomAccessPolicy.canManage(staffRole: 'ADMIN', systemPasswordVerified: false),
        isFalse,
      );
      expect(
        UomAccessPolicy.canManage(staffRole: null, systemPasswordVerified: true),
        isTrue,
      );
    });
  });

  group('UomRepositoryImpl', () {
    late _FakeRemote remote;
    late _MemoryLocal local;
    late UomRepository repo;
    var online = true;
    var canManage = true;
    var tenantId = 'tenant-a';

    setUp(() {
      remote = _FakeRemote();
      local = _MemoryLocal();
      online = true;
      canManage = true;
      tenantId = 'tenant-a';
      repo = UomRepositoryImpl(
        remote: remote,
        local: local,
        isOnline: () async => online,
        getTenantId: () async => tenantId,
        canManage: () => canManage,
      );
    });

    test('online fetch writes tenant-scoped cache', () async {
      final snap = await repo.getSettings();
      expect(snap.categories, isNotEmpty);
      expect(snap.fromCache, isFalse);
      expect(local.store['tenant-a'], isNotNull);
      expect(local.store['tenant-a']!.categories.first.code, 'COUNT');
    });

    test('cache isolation between tenants', () async {
      await repo.getSettings();
      tenantId = 'tenant-b';
      remote.settings = UomSettingsSnapshot(
        tenantId: 'tenant-b',
        categories: const [
          UomCategory(
            id: 'cat-vol',
            code: 'VOLUME',
            name: 'Volume',
            sortOrder: 1,
            dimensionFamily: 'volume',
            isSystem: true,
            enabled: true,
          ),
        ],
        units: const [],
        fetchedAt: DateTime.utc(2026, 2, 1),
        fromCache: false,
        isOffline: false,
      );
      await repo.getSettings();

      expect(local.store['tenant-a']!.categories.first.code, 'COUNT');
      expect(local.store['tenant-b']!.categories.first.code, 'VOLUME');
      expect(
        local.store['tenant-a']!.categories.first.code,
        isNot(local.store['tenant-b']!.categories.first.code),
      );
    });

    test('offline returns cached catalog as read-only snapshot', () async {
      await repo.getSettings();
      online = false;
      final snap = await repo.getSettings();
      expect(snap.fromCache, isTrue);
      expect(snap.isOffline, isTrue);
      expect(snap.units, isNotEmpty);
    });

    test('offline with empty cache throws UomCacheEmptyException', () async {
      online = false;
      expect(() => repo.getSettings(), throwsA(isA<UomCacheEmptyException>()));
    });

    test('network error falls back to cache', () async {
      await repo.getSettings();
      remote.fetchError = const UomException('No internet connection.', code: 'UOM_NETWORK');
      final snap = await repo.getSettings();
      expect(snap.fromCache, isTrue);
      expect(snap.isOffline, isTrue);
    });

    test('503 persistence unavailable is surfaced (not hidden by cache)', () async {
      await repo.getSettings();
      remote.fetchError = const UomPersistenceUnavailableException();
      expect(
        () => repo.getSettings(),
        throwsA(isA<UomPersistenceUnavailableException>()),
      );
    });

    test('mutations require online connection', () async {
      online = false;
      expect(
        () => repo.setCategoryEnabled(categoryId: 'cat-count', enabled: false),
        throwsA(isA<UomOfflineMutationException>()),
      );
      expect(remote.calls.where((c) => c.startsWith('setCategory')), isEmpty);
    });

    test('mutations require authorization', () async {
      canManage = false;
      expect(
        () => repo.patchUnit(unitId: 'u-pc', enabled: false),
        throwsA(isA<UomForbiddenException>()),
      );
    });

    test('online mutation calls remote then refreshes', () async {
      await repo.setCategoryEnabled(categoryId: 'cat-count', enabled: false);
      expect(remote.calls, contains('setCategory:cat-count:false'));
      expect(remote.calls.any((c) => c.startsWith('fetch:')), isTrue);
    });

    test('does not ship a hardcoded 149-unit production catalog', () async {
      final snap = await repo.getSettings();
      expect(snap.units.length, lessThan(10),
          reason: 'test fixture is tiny; production catalog must come from API/cache only');
      expect(snap.seedUnitCount, isNot(149));
    });
  });
}
