import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/stock/domain/uom/invoice_uom_math.dart';

void main() {
  group('InvoiceUomMath', () {
    test('whole carton conversion yields integer base qty', () {
      final r = InvoiceUomMath.convertLine(
        sellingQty: 1,
        conversionToBase: '24',
        itemBasePrice: 10,
      );
      expect(r.baseQty, 24);
      expect(r.pricePerBase, 10);
      expect(r.displayPricePerSellingUnit, 240);
    });

    test('multiple selling units scale base qty', () {
      expect(
        InvoiceUomMath.baseQtyFromSelling(sellingQty: 3, conversionToBase: '24'),
        72,
      );
    });

    test('rejects non-whole base conversion', () {
      expect(
        () => InvoiceUomMath.baseQtyFromSelling(sellingQty: 1, conversionToBase: '0.12'),
        throwsA(isA<InvoiceUomConversionException>()),
      );
    });

    test('price override distributes across base units', () {
      final r = InvoiceUomMath.convertLine(
        sellingQty: 1,
        conversionToBase: '24',
        itemBasePrice: 10,
        unitPriceOverride: '200',
      );
      expect(r.baseQty, 24);
      expect(r.displayPricePerSellingUnit, 200);
      expect(r.pricePerBase, closeTo(200 / 24, 0.0001));
    });

    test('cart subtitle format', () {
      expect(
        InvoiceUomMath.cartSubtitle(
          enteredSellingQty: 3,
          sellingUnitAbbr: 'ctn',
          baseQty: 72,
          baseUnitAbbr: 'pc',
        ),
        '3 ctn (= 72 pc)',
      );
    });
  });
}
