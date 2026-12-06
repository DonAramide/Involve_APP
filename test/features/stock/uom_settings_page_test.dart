import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_exceptions.dart';
import 'package:involve_app/features/stock/domain/uom/uom_repository.dart';
import 'package:involve_app/features/stock/presentation/uom/units_of_measurement_page.dart';

class _FakeRepo implements UomRepository {
  _FakeRepo({
    this.snapshot,
    this.error,
    this.delay = Duration.zero,
  });

  UomSettingsSnapshot? snapshot;
  Exception? error;
  Duration delay;
  final List<String> mutations = [];

  UomSettingsSnapshot get _default => UomSettingsSnapshot(
        tenantId: 't1',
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
          UomCategory(
            id: 'cat-mass',
            code: 'MASS',
            name: 'Mass',
            sortOrder: 2,
            dimensionFamily: 'mass',
            isSystem: true,
            enabled: false,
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
      );

  @override
  Future<UomSettingsSnapshot> getSettings({bool forceRefresh = false}) async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (error != null) throw error!;
    return snapshot ?? _default;
  }

  @override
  Future<void> setCategoryEnabled({required String categoryId, required bool enabled}) async {
    mutations.add('cat:$categoryId:$enabled');
  }

  @override
  Future<void> setAllCategoriesEnabled(bool enabled) async {
    mutations.add('all:$enabled');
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
    mutations.add('unit:$unitId:$enabled:$allowsFractional');
  }

  @override
  Future<void> createCustomUnit({
    required String categoryId,
    required String name,
    required String abbreviation,
    bool allowsFractional = false,
    int defaultPrecision = 0,
  }) async {}

  @override
  Future<void> deactivateCustomUnit(String unitId) async {}

  @override
  Future<void> clearCacheForTenant(String tenantId) async {}
}

Widget _wrap(Widget child, {Size size = const Size(412, 915)}) {
  return MaterialApp(
    home: MediaQuery(
      data: MediaQueryData(size: size),
      child: child,
    ),
  );
}

void main() {
  testWidgets('shows loading then catalog on phone layout', (tester) async {
    final repo = _FakeRepo(delay: const Duration(milliseconds: 50));
    await tester.pumpWidget(_wrap(
      UnitsOfMeasurementPage(repository: repo),
      size: const Size(360, 640),
    ));
    expect(find.textContaining('LOADING UNIT SETTINGS'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('Units of Measurement'), findsOneWidget);
    expect(find.text('Count'), findsWidgets);
    expect(find.textContaining('Piece'), findsOneWidget);
  });

  testWidgets('shows error with retry', (tester) async {
    final repo = _FakeRepo(error: const UomPersistenceUnavailableException('Service unavailable'));
    await tester.pumpWidget(_wrap(UnitsOfMeasurementPage(repository: repo)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Service unavailable'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    repo.error = null;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('Count'), findsWidgets);
  });

  testWidgets('shows empty state', (tester) async {
    final repo = _FakeRepo(
      snapshot: const UomSettingsSnapshot(
        tenantId: 't1',
        categories: [],
        units: [],
        fetchedAt: null,
        fromCache: false,
        isOffline: false,
      ),
    );
    await tester.pumpWidget(_wrap(UnitsOfMeasurementPage(repository: repo)));
    await tester.pumpAndSettle();
    expect(find.textContaining('No measurement categories'), findsOneWidget);
  });

  testWidgets('offline banner is read-only (switches disabled)', (tester) async {
    final repo = _FakeRepo(
      snapshot: UomSettingsSnapshot(
        tenantId: 't1',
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
        fromCache: true,
        isOffline: true,
      ),
    );
    await tester.pumpWidget(_wrap(UnitsOfMeasurementPage(repository: repo)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);
    expect(find.text('Enable all'), findsNothing);

    final switches = tester.widgetList<Switch>(find.byType(Switch));
    expect(switches, isNotEmpty);
    expect(switches.every((s) => s.onChanged == null), isTrue);
  });

  testWidgets('unauthorized role is view-only', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_wrap(
      UnitsOfMeasurementPage(
        repository: repo,
        systemPasswordVerified: true,
        staffRole: 'CASHIER',
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('View only'), findsOneWidget);
    expect(find.text('Enable all'), findsNothing);
  });

  testWidgets('tablet wide layout shows category pane + units', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_wrap(
      UnitsOfMeasurementPage(repository: repo),
      size: const Size(800, 1280),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Count'), findsWidgets);
    expect(find.text('Mass'), findsOneWidget);
    expect(find.textContaining('Piece'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('toggle category calls repository when authorized', (tester) async {
    final repo = _FakeRepo();
    await tester.pumpWidget(_wrap(
      UnitsOfMeasurementPage(
        repository: repo,
        systemPasswordVerified: true,
        staffRole: 'ADMIN',
      ),
      size: const Size(800, 1280),
    ));
    await tester.pumpAndSettle();

    final switches = find.byType(Switch);
    expect(switches, findsWidgets);
    await tester.tap(switches.first);
    await tester.pumpAndSettle();
    expect(repo.mutations.any((m) => m.startsWith('cat:')), isTrue);
  });
}
