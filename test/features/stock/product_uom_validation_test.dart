import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/stock/domain/uom/decimal_qty.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_validator.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';

ProductUomProfileDraft _base({
  bool enabled = true,
  String? categoryId = 'cat-count',
  String? baseUnitId = 'u-pc',
  List<ProductSellingUnitDraft> sellingUnits = const [],
  bool fractional = false,
  String? stockQtyBase = '10',
}) {
  return ProductUomProfileDraft(
    tenantId: 'tenant-a',
    enabled: enabled,
    categoryId: categoryId,
    categoryCode: 'COUNT',
    categoryName: 'Count',
    categoryDimensionFamily: 'count',
    baseUnitId: baseUnitId,
    baseUnitCode: 'PC',
    baseUnitName: 'Piece',
    baseUnitAbbreviation: 'pc',
    baseDimensionCode: 'count',
    stockQtyBase: stockQtyBase,
    allowsFractionalSelling: fractional,
    precision: fractional ? 2 : 0,
    sellingUnits: sellingUnits,
  );
}

void main() {
  group('DecimalQty', () {
    test('parses and normalizes without floating storage', () {
      expect(DecimalQty.parse('24.50').value, '24.5');
      expect(DecimalQty.parse('0.25').isWhole, isFalse);
      expect(DecimalQty.parse('12').toNonNegativeIntOrNull(), 12);
      expect(DecimalQty.parse('0.5').toNonNegativeIntOrNull(), isNull);
    });

    test('rejects non-positive comparisons for factors', () {
      expect(DecimalQty.parse('0').isPositive, isFalse);
      expect(DecimalQty.parse('-1').isPositive, isFalse);
      expect(DecimalQty.parse('24') > DecimalQty.parse('1'), isTrue);
    });

    test('money minor units are exact at 2dp', () {
      expect(DecimalQty.moneyMinorFromDecimalString('12.34'), 1234);
      expect(DecimalQty.moneyDecimalFromMinor(1100), '11');
    });
  });

  group('ProductUomValidator', () {
    test('disabled profile is always valid', () {
      final r = ProductUomValidator.validate(_base(enabled: false, categoryId: null, baseUnitId: null));
      expect(r.isValid, isTrue);
    });

    test('requires category and base unit when enabled', () {
      final r = ProductUomValidator.validate(_base(categoryId: null, baseUnitId: null));
      expect(r.isValid, isFalse);
      expect(r.errors.any((e) => e.contains('category')), isTrue);
      expect(r.errors.any((e) => e.contains('base')), isTrue);
    });

    test('rejects zero or negative conversion factors', () {
      final r = ProductUomValidator.validate(
        _base(
          sellingUnits: [
            const ProductSellingUnitDraft(
              unitId: 'u-ctn',
              unitCode: 'CTN',
              unitName: 'Carton',
              unitAbbreviation: 'ctn',
              dimensionCode: 'count',
              conversionToBase: '0',
            ),
          ],
        ),
      );
      expect(r.isValid, isFalse);
      expect(r.errors.any((e) => e.contains('greater than zero')), isTrue);
    });

    test('rejects duplicate selling units', () {
      final r = ProductUomValidator.validate(
        _base(
          sellingUnits: const [
            ProductSellingUnitDraft(
              unitId: 'u-ctn',
              unitCode: 'CTN',
              unitName: 'Carton',
              unitAbbreviation: 'ctn',
              dimensionCode: 'count',
              conversionToBase: '24',
            ),
            ProductSellingUnitDraft(
              unitId: 'u-ctn',
              unitCode: 'CTN',
              unitName: 'Carton',
              unitAbbreviation: 'ctn',
              dimensionCode: 'count',
              conversionToBase: '12',
            ),
          ],
        ),
      );
      expect(r.isValid, isFalse);
      expect(r.errors.any((e) => e.toLowerCase().contains('duplicate')), isTrue);
    });

    test('rejects cross-dimension conversion without density model', () {
      final r = ProductUomValidator.validate(
        _base(
          sellingUnits: const [
            ProductSellingUnitDraft(
              unitId: 'u-l',
              unitCode: 'L',
              unitName: 'Litre',
              unitAbbreviation: 'L',
              dimensionCode: 'volume',
              conversionToBase: '1',
            ),
          ],
        ),
      );
      expect(r.isValid, isFalse);
      expect(r.errors.any((e) => e.contains('density')), isTrue);
    });

    test('accepts product-specific packaging conversion', () {
      final r = ProductUomValidator.validate(
        _base(
          sellingUnits: const [
            ProductSellingUnitDraft(
              unitId: 'u-ctn',
              unitCode: 'CTN',
              unitName: 'Carton',
              unitAbbreviation: 'ctn',
              dimensionCode: 'count',
              conversionToBase: '24',
            ),
          ],
        ),
      );
      expect(r.isValid, isTrue);
    });

    test('accepts packaging dimension selling unit against count base', () {
      final r = ProductUomValidator.validate(
        _base(
          sellingUnits: const [
            ProductSellingUnitDraft(
              unitId: 'u-ctn',
              unitCode: 'carton',
              unitName: 'Carton',
              unitAbbreviation: 'ctn',
              dimensionCode: 'packaging',
              conversionToBase: '24',
            ),
          ],
        ),
      );
      expect(r.isValid, isTrue);
    });

    test('fractional stock requires fractional selling flag', () {
      final r = ProductUomValidator.validate(_base(stockQtyBase: '0.5', fractional: false));
      expect(r.isValid, isFalse);
      expect(r.errors.any((e) => e.contains('Fractional stock')), isTrue);
    });

    test('valid fractional settings pass', () {
      final r = ProductUomValidator.validate(
        _base(stockQtyBase: '0.50', fractional: true).copyWith(minSellQty: '0.25', precision: 2),
      );
      expect(r.isValid, isTrue);
    });

    test('legacy integer stock helper never rounds fractions', () {
      final whole = _base(stockQtyBase: '10');
      final frac = _base(stockQtyBase: '0.5', fractional: true);
      expect(whole.legacyIntegerStockOrNull(), 10);
      expect(frac.legacyIntegerStockOrNull(), isNull);
      expect(frac.blocksLegacyFractionalTransactions, isTrue);
    });

    test('catalog-aware base unit must match category', () {
      final catalog = UomSettingsSnapshot(
        tenantId: 'tenant-a',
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
            categoryId: 'cat-other',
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
      final r = ProductUomValidator.validate(_base(), catalog: catalog);
      expect(r.isValid, isFalse);
      expect(r.errors.any((e) => e.contains('belong')), isTrue);
    });
  });
}
