import 'package:involve_app/features/stock/domain/uom/decimal_qty.dart';

class InvoiceUomConversionResult {
  final int baseQty;
  final String conversionToBase;
  final double pricePerBase;
  final double displayPricePerSellingUnit;

  const InvoiceUomConversionResult({
    required this.baseQty,
    required this.conversionToBase,
    required this.pricePerBase,
    required this.displayPricePerSellingUnit,
  });
}

class InvoiceUomConversionException implements Exception {
  final String message;
  const InvoiceUomConversionException(this.message);

  @override
  String toString() => message;
}

/// F5-lite helpers: selling qty → whole integer base qty for legacy stock deduct.
class InvoiceUomMath {
  /// [sellingQty] × [conversionToBase] must be a positive whole number of base units.
  static int baseQtyFromSelling({
    required int sellingQty,
    required String conversionToBase,
  }) {
    if (sellingQty <= 0) {
      throw const InvoiceUomConversionException('Selling quantity must be greater than zero.');
    }
    final factor = DecimalQty.tryParse(conversionToBase);
    if (factor == null || !factor.isPositive) {
      throw const InvoiceUomConversionException('Conversion factor must be a positive decimal.');
    }
    final total = DecimalQty.fromInt(sellingQty) * factor;
    final whole = total.toNonNegativeIntOrNull();
    if (whole == null || whole <= 0) {
      throw InvoiceUomConversionException(
        'Invoice requires a whole base quantity. '
        '$sellingQty × ${factor.value} = ${total.value} is not a whole number of base units.',
      );
    }
    return whole;
  }

  /// Price stored on the line is always **per base unit**.
  /// Display price per selling unit uses override when set, else basePrice × conversion.
  static InvoiceUomConversionResult convertLine({
    required int sellingQty,
    required String conversionToBase,
    required double itemBasePrice,
    String? unitPriceOverride,
  }) {
    final baseQty = baseQtyFromSelling(
      sellingQty: sellingQty,
      conversionToBase: conversionToBase,
    );
    final factor = DecimalQty.parse(conversionToBase);

    double displayPerSelling;
    double pricePerBase;

    if (unitPriceOverride != null && unitPriceOverride.trim().isNotEmpty) {
      final override = double.tryParse(unitPriceOverride.trim());
      if (override == null || override < 0) {
        throw const InvoiceUomConversionException('Selling-unit price override is invalid.');
      }
      displayPerSelling = override;
      // Distribute override across base units without inventing float stock.
      pricePerBase = baseQty == 0 ? itemBasePrice : (override * sellingQty) / baseQty;
    } else {
      pricePerBase = itemBasePrice;
      final displayMinor = (DecimalQty.parse(itemBasePrice.toStringAsFixed(2)) * factor)
          .toScaled(2)
          .toInt();
      displayPerSelling = displayMinor / 100.0;
    }

    return InvoiceUomConversionResult(
      baseQty: baseQty,
      conversionToBase: factor.value,
      pricePerBase: pricePerBase,
      displayPricePerSellingUnit: displayPerSelling,
    );
  }

  static String cartSubtitle({
    required int enteredSellingQty,
    required String sellingUnitAbbr,
    required int baseQty,
    required String? baseUnitAbbr,
  }) {
    final base = (baseUnitAbbr == null || baseUnitAbbr.isEmpty) ? 'base' : baseUnitAbbr;
    return '$enteredSellingQty $sellingUnitAbbr (= $baseQty $base)';
  }
}
