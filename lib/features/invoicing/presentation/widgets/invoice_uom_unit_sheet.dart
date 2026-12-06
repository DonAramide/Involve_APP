import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:involve_app/core/utils/currency_formatter.dart';
import 'package:involve_app/features/stock/domain/entities/item.dart';
import 'package:involve_app/features/stock/domain/uom/invoice_uom_math.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';

class InvoiceUomPickResult {
  final String sellingUnitId;
  final String sellingUnitAbbr;
  final String sellingUnitName;
  final String baseUnitAbbr;
  final String conversionToBase;
  final int enteredSellingQty;
  final int baseQty;
  final double pricePerBase;
  final double displaySellingUnitPrice;

  const InvoiceUomPickResult({
    required this.sellingUnitId,
    required this.sellingUnitAbbr,
    required this.sellingUnitName,
    required this.baseUnitAbbr,
    required this.conversionToBase,
    required this.enteredSellingQty,
    required this.baseQty,
    required this.pricePerBase,
    required this.displaySellingUnitPrice,
  });
}

class _SellOption {
  final String unitId;
  final String name;
  final String abbr;
  final String conversionToBase;
  final String? priceOverride;

  const _SellOption({
    required this.unitId,
    required this.name,
    required this.abbr,
    required this.conversionToBase,
    this.priceOverride,
  });
}

/// Long-press / unit picker for F5-lite invoice selling units.
Future<InvoiceUomPickResult?> showInvoiceUomUnitSheet({
  required BuildContext context,
  required Item item,
  required ProductUomProfileDraft profile,
  required String currency,
}) {
  final options = <_SellOption>[];
  final baseId = profile.baseUnitId ?? 'base';
  final baseAbbr = profile.baseUnitAbbreviation ?? 'base';
  final baseName = profile.baseUnitName ?? 'Base unit';
  options.add(_SellOption(
    unitId: baseId,
    name: baseName,
    abbr: baseAbbr,
    conversionToBase: '1',
  ));
  for (final su in profile.sellingUnits.where((s) => s.isActive)) {
    if (su.unitId == baseId) continue;
    options.add(_SellOption(
      unitId: su.unitId,
      name: su.unitName,
      abbr: su.unitAbbreviation,
      conversionToBase: su.conversionToBase,
      priceOverride: su.unitPriceOverride,
    ));
  }

  return showModalBottomSheet<InvoiceUomPickResult>(
    context: context,
    isScrollControlled: true,
    builder: (ctx) {
      return _InvoiceUomUnitSheetBody(
        item: item,
        profile: profile,
        currency: currency,
        options: options,
        baseAbbr: baseAbbr,
      );
    },
  );
}

class _InvoiceUomUnitSheetBody extends StatefulWidget {
  final Item item;
  final ProductUomProfileDraft profile;
  final String currency;
  final List<_SellOption> options;
  final String baseAbbr;

  const _InvoiceUomUnitSheetBody({
    required this.item,
    required this.profile,
    required this.currency,
    required this.options,
    required this.baseAbbr,
  });

  @override
  State<_InvoiceUomUnitSheetBody> createState() => _InvoiceUomUnitSheetBodyState();
}

class _InvoiceUomUnitSheetBodyState extends State<_InvoiceUomUnitSheetBody> {
  late _SellOption _selected;
  late final TextEditingController _qtyCtrl;
  late final TextEditingController _priceCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selected = widget.options.first;
    _qtyCtrl = TextEditingController(text: '1');
    _priceCtrl = TextEditingController(text: _displayPriceFor(_selected).toStringAsFixed(2));
  }

  @override
  void dispose() {
    _qtyCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  double _displayPriceFor(_SellOption o) {
    try {
      return InvoiceUomMath.convertLine(
        sellingQty: 1,
        conversionToBase: o.conversionToBase,
        itemBasePrice: widget.item.price,
        unitPriceOverride: o.priceOverride,
      ).displayPricePerSellingUnit;
    } catch (_) {
      return widget.item.price;
    }
  }

  void _select(_SellOption o) {
    setState(() {
      _selected = o;
      _error = null;
      _priceCtrl.text = _displayPriceFor(o).toStringAsFixed(2);
    });
  }

  void _confirm() {
    FocusScope.of(context).unfocus();
    final qty = int.tryParse(_qtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      setState(() => _error = 'Enter a whole selling quantity (1, 2, 3…).');
      return;
    }
    try {
      final converted = InvoiceUomMath.convertLine(
        sellingQty: qty,
        conversionToBase: _selected.conversionToBase,
        itemBasePrice: widget.item.price,
        unitPriceOverride: _priceCtrl.text.trim(),
      );
      Navigator.pop(
        context,
        InvoiceUomPickResult(
          sellingUnitId: _selected.unitId,
          sellingUnitAbbr: _selected.abbr,
          sellingUnitName: _selected.name,
          baseUnitAbbr: widget.baseAbbr,
          conversionToBase: converted.conversionToBase,
          enteredSellingQty: qty,
          baseQty: converted.baseQty,
          pricePerBase: converted.pricePerBase,
          displaySellingUnitPrice: converted.displayPricePerSellingUnit,
        ),
      );
    } on InvoiceUomConversionException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = e.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: SafeArea(
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.72,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                child: Text(
                  'Sell ${widget.item.name}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Text(
                  'Choose unit of measure. Stock deducts in whole ${widget.baseAbbr}.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  itemCount: widget.options.length,
                  itemBuilder: (_, i) {
                    final o = widget.options[i];
                    final selected = o.unitId == _selected.unitId;
                    final price = _displayPriceFor(o);
                    return ListTile(
                      selected: selected,
                      leading: Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off),
                      title: Text('${o.name} (${o.abbr})'),
                      subtitle: Text(
                        o.conversionToBase == '1'
                            ? '1 ${o.abbr} = 1 ${widget.baseAbbr}'
                            : '1 ${o.abbr} = ${o.conversionToBase} ${widget.baseAbbr}',
                      ),
                      trailing: Text(
                        CurrencyFormatter.formatWithSymbol(price, symbol: widget.currency),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onTap: () => _select(o),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _qtyCtrl,
                            decoration: InputDecoration(
                              labelText: 'Qty (${_selected.abbr})',
                              border: const OutlineInputBorder(),
                            ),
                            keyboardType: TextInputType.number,
                            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _priceCtrl,
                            decoration: InputDecoration(
                              labelText: 'Price / ${_selected.abbr}',
                              border: const OutlineInputBorder(),
                              prefixText: widget.currency,
                            ),
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          ),
                        ),
                      ],
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                    ],
                    const SizedBox(height: 12),
                    ElevatedButton(
                      onPressed: _confirm,
                      child: const Text('ADD TO CART'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
