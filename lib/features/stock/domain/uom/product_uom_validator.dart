import 'package:involve_app/features/stock/domain/uom/decimal_qty.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';

class ProductUomValidationResult {
  final bool isValid;
  final List<String> errors;

  const ProductUomValidationResult({required this.isValid, this.errors = const []});

  factory ProductUomValidationResult.ok() => const ProductUomValidationResult(isValid: true);

  factory ProductUomValidationResult.fail(List<String> errors) =>
      ProductUomValidationResult(isValid: false, errors: errors);
}

/// Pure validation for product UOM profiles (F2).
class ProductUomValidator {
  static ProductUomValidationResult validate(
    ProductUomProfileDraft profile, {
    UomSettingsSnapshot? catalog,
  }) {
    if (!profile.enabled) {
      return ProductUomValidationResult.ok();
    }

    final errors = <String>[];

    if (profile.categoryId == null || profile.categoryId!.isEmpty) {
      errors.add('Select a measurement category.');
    }
    if (profile.baseUnitId == null || profile.baseUnitId!.isEmpty) {
      errors.add('Select a base stock unit.');
    }

    if (catalog != null && profile.categoryId != null) {
      final cat = catalog.categories.where((c) => c.id == profile.categoryId).toList();
      if (cat.isEmpty || !cat.first.enabled) {
        errors.add('Measurement category is not enabled for this business.');
      }
    }

    if (catalog != null && profile.baseUnitId != null) {
      final units = catalog.units.where((u) => u.id == profile.baseUnitId).toList();
      if (units.isEmpty || !units.first.enabled) {
        errors.add('Base unit is not available or not enabled.');
      } else if (profile.categoryId != null && units.first.categoryId != profile.categoryId) {
        errors.add('Base unit must belong to the selected measurement category.');
      }
    }

    if (profile.stockQtyBase != null && profile.stockQtyBase!.trim().isNotEmpty) {
      final q = DecimalQty.tryParse(profile.stockQtyBase);
      if (q == null) {
        errors.add('Stock quantity in base unit is not a valid decimal.');
      } else if (q.isNegative) {
        errors.add('Stock quantity cannot be negative.');
      } else if (!profile.allowsFractionalSelling && !q.isWhole) {
        errors.add(
          'Fractional stock requires “Allow fractional selling”. '
          'Integer stock is required for legacy transactions until fractional selling is authorized.',
        );
      } else if (profile.precision > 0 && q.scale > profile.precision) {
        errors.add('Stock quantity exceeds configured precision (${profile.precision}).');
      }
    }

    if (profile.minStockQtyBase != null && profile.minStockQtyBase!.trim().isNotEmpty) {
      final q = DecimalQty.tryParse(profile.minStockQtyBase);
      if (q == null) {
        errors.add('Minimum stock is not a valid decimal.');
      } else if (q.isNegative) {
        errors.add('Minimum stock cannot be negative.');
      }
    }

    if (profile.allowsFractionalSelling) {
      if (profile.precision < 0 || profile.precision > DecimalQty.maxScale) {
        errors.add('Precision must be between 0 and ${DecimalQty.maxScale}.');
      }
      if (profile.minSellQty != null && profile.minSellQty!.trim().isNotEmpty) {
        final m = DecimalQty.tryParse(profile.minSellQty);
        if (m == null || !m.isPositive) {
          errors.add('Minimum selling quantity must be a positive decimal.');
        }
      }
    }

    final seenUnits = <String>{};
    final baseDim = profile.baseDimensionCode ?? profile.categoryDimensionFamily ?? '';

    for (var i = 0; i < profile.sellingUnits.length; i++) {
      final su = profile.sellingUnits[i];
      if (!su.isActive) continue;

      if (su.unitId.isEmpty) {
        errors.add('Selling unit #${i + 1}: select a unit.');
        continue;
      }
      if (!seenUnits.add(su.unitId)) {
        errors.add('Duplicate selling unit: ${su.unitCode}.');
      }
      if (su.unitId == profile.baseUnitId) {
        final factor = DecimalQty.tryParse(su.conversionToBase);
        if (factor == null || factor.value != '1') {
          errors.add('Base unit as selling unit must use conversion factor 1.');
        }
      }

      final factor = DecimalQty.tryParse(su.conversionToBase);
      if (factor == null) {
        errors.add('${su.unitCode}: conversion factor is not a valid decimal.');
      } else if (!factor.isPositive) {
        errors.add('${su.unitCode}: conversion factor must be greater than zero.');
      }

      // Cross-dimension block (no density model in F2).
      if (baseDim.isNotEmpty &&
          su.dimensionCode.isNotEmpty &&
          su.dimensionCode != baseDim &&
          !_sameFamily(baseDim, su.dimensionCode)) {
        errors.add(
          '${su.unitCode}: cannot convert ${su.dimensionCode} ↔ $baseDim without a product density model.',
        );
      }

      // Packaging / product-specific: factor must be explicit (already required positive).
      if (_looksLikePackaging(su.unitCode) && (factor == null || factor.value == '1')) {
        // Allow 1 only if user intentionally sells pack as 1:1; warn via soft check — require >0 already.
        // Packaging often needs != 1; do not hard-fail 1 (some products are single-pack).
      }

      if (su.allowsFractional && su.precision < 0) {
        errors.add('${su.unitCode}: invalid fractional precision.');
      }

      if (su.unitPriceOverride != null && su.unitPriceOverride!.trim().isNotEmpty) {
        try {
          DecimalQty.moneyMinorFromDecimalString(su.unitPriceOverride!);
        } catch (_) {
          errors.add('${su.unitCode}: price override must be a valid money amount (max 2 decimals).');
        }
      }

      if (catalog != null) {
        final match = catalog.units.where((u) => u.id == su.unitId).toList();
        if (match.isEmpty || !match.first.enabled) {
          errors.add('${su.unitCode}: unit is not enabled in the catalog.');
        }
      }
    }

    return errors.isEmpty
        ? ProductUomValidationResult.ok()
        : ProductUomValidationResult.fail(errors);
  }

  static bool _sameFamily(String a, String b) {
    final x = a.toLowerCase();
    final y = b.toLowerCase();
    if (x == y) return true;
    // Tolerate catalog naming variance. Packaging ↔ count is product-factor
    // conversion (pcs per carton), not a density model — allow both directions.
    const aliases = {
      'mass': ['mass', 'weight'],
      'weight': ['mass', 'weight'],
      'volume': ['volume', 'liquid'],
      'liquid': ['volume', 'liquid'],
      'count': ['count', 'quantity', 'retail', 'packaging'],
      'quantity': ['count', 'quantity', 'retail', 'packaging'],
      'retail': ['count', 'quantity', 'retail', 'packaging'],
      'packaging': ['packaging', 'count', 'quantity', 'retail'],
      'length': ['length', 'distance'],
      'distance': ['length', 'distance'],
      'area': ['area'],
    };
    final fromX = aliases[x];
    if (fromX != null && fromX.contains(y)) return true;
    final fromY = aliases[y];
    return fromY != null && fromY.contains(x);
  }

  static bool _looksLikePackaging(String code) {
    final c = code.toUpperCase();
    return c.contains('CTN') ||
        c.contains('CARTON') ||
        c.contains('PACK') ||
        c.contains('BOX') ||
        c.contains('DOZ') ||
        c.contains('GROSS');
  }
}
