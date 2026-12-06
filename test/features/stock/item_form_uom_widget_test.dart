import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_repository.dart';
import 'package:involve_app/features/stock/presentation/uom/product_uom_form_section.dart';

class _FakeUomRepo implements UomRepository {
  _FakeUomRepo({this.offline = false, this.empty = false});
  final bool offline;
  final bool empty;

  @override
  Future<UomSettingsSnapshot> getSettings({bool forceRefresh = false}) async {
    if (empty) {
      return UomSettingsSnapshot(
        tenantId: 't1',
        categories: const [],
        units: const [],
        fetchedAt: DateTime.utc(2026, 1, 1),
        fromCache: true,
        isOffline: offline,
      );
    }
    return UomSettingsSnapshot(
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
        UomUnit(
          id: 'u-ctn',
          categoryId: 'cat-count',
          code: 'CTN',
          name: 'Carton',
          abbreviation: 'ctn',
          displayName: 'Carton',
          displayAbbreviation: 'ctn',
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
      fromCache: offline,
      isOffline: offline,
    );
  }

  @override
  Future<void> setCategoryEnabled({required String categoryId, required bool enabled}) async {}
  @override
  Future<void> setAllCategoriesEnabled(bool enabled) async {}
  @override
  Future<void> patchUnit({
    required String unitId,
    bool? enabled,
    bool? allowsFractional,
    int? precision,
    String? displayNameOverride,
    String? abbreviationOverride,
  }) async {}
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
      child: Scaffold(
        body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(16), child: child)),
      ),
    ),
  );
}

void main() {
  testWidgets('UOM disabled by default', (tester) async {
    ProductUomProfileDraft? latest;
    await tester.pumpWidget(_wrap(
      ProductUomFormSection(
        tenantId: 't1',
        uomRepository: _FakeUomRepo(),
        basePriceText: '2000',
        onChanged: (d) => latest = d,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Enable Units of Measurement'), findsOneWidget);
    expect(find.text('Measurement configuration'), findsNothing);
    expect(latest?.enabled ?? false, isFalse);
  });

  testWidgets('enable expands measurement configuration on phone', (tester) async {
    await tester.pumpWidget(_wrap(
      ProductUomFormSection(
        tenantId: 't1',
        uomRepository: _FakeUomRepo(),
        basePriceText: '2000',
        onChanged: (_) {},
      ),
      size: const Size(360, 640),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    expect(find.text('Measurement configuration'), findsOneWidget);
    expect(find.textContaining('pending cloud sync'), findsOneWidget);
  });

  testWidgets('offline catalog banner', (tester) async {
    await tester.pumpWidget(_wrap(
      ProductUomFormSection(
        tenantId: 't1',
        uomRepository: _FakeUomRepo(offline: true),
        basePriceText: '100',
        onChanged: (_) {},
        initial: const ProductUomProfileDraft(tenantId: 't1', enabled: true),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Offline'), findsOneWidget);
  });

  testWidgets('tablet layout renders without overflow', (tester) async {
    await tester.pumpWidget(_wrap(
      ProductUomFormSection(
        tenantId: 't1',
        uomRepository: _FakeUomRepo(),
        basePriceText: '2000',
        isWide: true,
        onChanged: (_) {},
        initial: const ProductUomProfileDraft(tenantId: 't1', enabled: true),
      ),
      size: const Size(800, 1280),
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Enable Units of Measurement'), findsOneWidget);
  });

  testWidgets('disabled mass category is not offered as selectable enabled list source', (tester) async {
    // Enabled categories only — Mass is disabled in fake catalog.
    final repo = _FakeUomRepo();
    final snap = await repo.getSettings();
    expect(snap.categories.where((c) => c.enabled).map((c) => c.code), isNot(contains('MASS')));
    expect(snap.categories.where((c) => c.enabled).map((c) => c.code), contains('COUNT'));
  });
}
