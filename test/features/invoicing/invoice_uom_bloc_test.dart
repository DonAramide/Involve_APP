import 'package:flutter_test/flutter_test.dart';
import 'package:involve_app/features/invoicing/domain/repositories/invoice_repository.dart';
import 'package:involve_app/features/invoicing/domain/services/invoice_calculation_service.dart';
import 'package:involve_app/features/invoicing/presentation/bloc/invoice_bloc.dart';
import 'package:involve_app/features/invoicing/presentation/bloc/invoice_state.dart';
import 'package:involve_app/features/stock/domain/entities/item.dart';

class _StubInvoiceRepository extends Fake implements InvoiceRepository {}

void main() {
  late InvoiceBloc bloc;
  final item = Item(
    id: 7,
    name: 'Palo',
    category: ItemCategory.food,
    price: 10,
    stockQty: 100,
    type: 'product',
  );

  setUp(() {
    bloc = InvoiceBloc(
      calculationService: InvoiceCalculationService(),
      repository: _StubInvoiceRepository(),
    );
  });

  tearDown(() async {
    await bloc.close();
  });

  test('carton and piece lines do not collapse together', () async {
    bloc.add(AddItemToInvoice(
      item,
      24,
      unitPrice: 10,
      sellingUnitId: 'ctn',
      sellingUnitAbbr: 'ctn',
      sellingUnitName: 'Carton',
      baseUnitAbbr: 'pc',
      enteredSellingQtyDelta: 1,
      conversionToBase: '24',
      displaySellingUnitPrice: 240,
    ));
    await pumpEventQueue();
    bloc.add(AddItemToInvoice(
      item,
      1,
      unitPrice: 10,
      sellingUnitId: 'pc',
      sellingUnitAbbr: 'pc',
      sellingUnitName: 'Piece',
      baseUnitAbbr: 'pc',
      enteredSellingQtyDelta: 1,
      conversionToBase: '1',
      displaySellingUnitPrice: 10,
    ));
    await pumpEventQueue();

    expect(bloc.state.items.length, 2);
    expect(bloc.state.items.map((e) => e.sellingUnitId).toSet(), {'ctn', 'pc'});
    expect(bloc.state.items.fold<int>(0, (a, b) => a + b.quantity), 25);
  });

  test('same selling unit collapses and accumulates entered qty', () async {
    bloc.add(AddItemToInvoice(
      item,
      24,
      unitPrice: 10,
      sellingUnitId: 'ctn',
      sellingUnitAbbr: 'ctn',
      enteredSellingQtyDelta: 1,
      conversionToBase: '24',
      displaySellingUnitPrice: 240,
      baseUnitAbbr: 'pc',
    ));
    await pumpEventQueue();
    bloc.add(AddItemToInvoice(
      item,
      24,
      unitPrice: 10,
      sellingUnitId: 'ctn',
      sellingUnitAbbr: 'ctn',
      enteredSellingQtyDelta: 1,
      conversionToBase: '24',
      displaySellingUnitPrice: 240,
      baseUnitAbbr: 'pc',
    ));
    await pumpEventQueue();

    expect(bloc.state.items.length, 1);
    expect(bloc.state.items.single.quantity, 48);
    expect(bloc.state.items.single.enteredSellingQty, 2);
    expect(bloc.state.items.single.uomCartSubtitle, '2 ctn (= 48 pc)');
  });
}
