import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:involve_app/features/stock/data/uom/product_uom_local_repository.dart';
import 'package:involve_app/features/stock/domain/uom/decimal_qty.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_entities.dart';
import 'package:involve_app/features/stock/domain/uom/uom_repository.dart';

/// Expandable UOM configuration for Add/Edit Product (F2).
class ProductUomFormSection extends StatefulWidget {
  final String tenantId;
  final UomRepository uomRepository;
  final ProductUomProfileDraft? initial;
  final String basePriceText;
  final ValueChanged<ProductUomProfileDraft> onChanged;
  final bool isWide;

  const ProductUomFormSection({
    super.key,
    required this.tenantId,
    required this.uomRepository,
    required this.onChanged,
    required this.basePriceText,
    this.initial,
    this.isWide = false,
  });

  @override
  State<ProductUomFormSection> createState() => ProductUomFormSectionState();
}

class ProductUomFormSectionState extends State<ProductUomFormSection> {
  late ProductUomProfileDraft _draft;
  UomSettingsSnapshot? _catalog;
  String? _catalogError;
  bool _loadingCatalog = true;
  bool _expanded = false;

  final _stockCtrl = TextEditingController();
  final _minStockCtrl = TextEditingController();
  final _minSellCtrl = TextEditingController();
  final _precisionCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    _draft = widget.initial ??
        ProductUomProfileDraft(
          tenantId: widget.tenantId,
          enabled: false,
          syncState: ProductUomSyncState.pendingCloud,
        );
    _expanded = _draft.enabled;
    _stockCtrl.text = _draft.stockQtyBase ?? '';
    _minStockCtrl.text = _draft.minStockQtyBase ?? '';
    _minSellCtrl.text = _draft.minSellQty ?? '';
    _precisionCtrl.text = _draft.precision.toString();
    _loadCatalog();
  }

  @override
  void dispose() {
    _stockCtrl.dispose();
    _minStockCtrl.dispose();
    _minSellCtrl.dispose();
    _precisionCtrl.dispose();
    super.dispose();
  }

  ProductUomProfileDraft get draft => _draft.copyWith(
        stockQtyBase: _stockCtrl.text.trim().isEmpty ? null : _stockCtrl.text.trim(),
        minStockQtyBase: _minStockCtrl.text.trim().isEmpty ? null : _minStockCtrl.text.trim(),
        minSellQty: _minSellCtrl.text.trim().isEmpty ? null : _minSellCtrl.text.trim(),
        precision: (int.tryParse(_precisionCtrl.text) ?? 0).clamp(0, DecimalQty.maxScale),
      );

  Future<void> _loadCatalog() async {
    setState(() {
      _loadingCatalog = true;
      _catalogError = null;
    });
    try {
      final snap = await widget.uomRepository.getSettings();
      if (!mounted) return;
      setState(() {
        _catalog = snap;
        _loadingCatalog = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _catalogError = e.toString();
        _loadingCatalog = false;
      });
    }
  }

  void _emit(ProductUomProfileDraft next) {
    setState(() => _draft = next);
    widget.onChanged(draft);
  }

  /// SnackBars paint behind [AlertDialog] hosts — use a nested dialog instead.
  Future<void> _showVisibleMessage(String message) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
        ],
      ),
    );
  }

  List<UomCategory> get _enabledCategories =>
      (_catalog?.categories ?? []).where((c) => c.enabled).toList();

  List<UomUnit> get _unitsInCategory {
    final id = _draft.categoryId;
    if (id == null || _catalog == null) return const [];
    return _catalog!.unitsForCategory(id).where((u) => u.enabled && u.isActive).toList();
  }

  Future<void> _pickCategory() async {
    final selected = await _searchPick<UomCategory>(
      title: 'Measurement category',
      items: _enabledCategories,
      labelOf: (c) => '${c.name} (${c.code})',
      filter: (c, q) =>
          c.name.toLowerCase().contains(q) || c.code.toLowerCase().contains(q),
    );
    if (selected == null) return;
    final hasDependents =
        _draft.baseUnitId != null || _draft.sellingUnits.isNotEmpty;
    if (hasDependents && selected.id != _draft.categoryId) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Change category?'),
          content: const Text(
            'Changing the measurement category clears the base unit and selling-unit conversions for this product. Existing conversion factors will not be silently remapped.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('CLEAR & CHANGE')),
          ],
        ),
      );
      if (ok != true) return;
      _emit(
        _draft.copyWith(
          enabled: true,
          clearCategory: true,
          clearBase: true,
          categoryId: selected.id,
          categoryCode: selected.code,
          categoryName: selected.name,
          categoryDimensionFamily: selected.dimensionFamily,
          sellingUnits: const [],
        ),
      );
      return;
    }
    _emit(
      _draft.copyWith(
        enabled: true,
        categoryId: selected.id,
        categoryCode: selected.code,
        categoryName: selected.name,
        categoryDimensionFamily: selected.dimensionFamily,
      ),
    );
  }

  Future<void> _pickBaseUnit() async {
    final units = _unitsInCategory;
    if (units.isEmpty) {
      await _showVisibleMessage('Select an enabled measurement category first.');
      return;
    }
    final selected = await _searchPick<UomUnit>(
      title: 'Base stock unit',
      items: units,
      labelOf: (u) => '${u.displayName} (${u.displayAbbreviation})',
      filter: (u, q) =>
          u.displayName.toLowerCase().contains(q) ||
          u.code.toLowerCase().contains(q) ||
          u.displayAbbreviation.toLowerCase().contains(q),
    );
    if (selected == null) return;
    if (_draft.baseUnitId != null &&
        _draft.baseUnitId != selected.id &&
        _draft.sellingUnits.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Change base unit?'),
          content: const Text(
            'Changing the base unit invalidates existing selling-unit conversions. They will be cleared. Stock quantities are not reinterpreted.',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
            ElevatedButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('CLEAR & CHANGE')),
          ],
        ),
      );
      if (ok != true) return;
      _emit(
        _draft.copyWith(
          baseUnitId: selected.id,
          baseUnitCode: selected.code,
          baseUnitName: selected.displayName,
          baseUnitAbbreviation: selected.displayAbbreviation,
          baseDimensionCode: selected.dimensionCode.isNotEmpty
              ? selected.dimensionCode
              : _draft.categoryDimensionFamily,
          sellingUnits: const [],
        ),
      );
      return;
    }
    _emit(
      _draft.copyWith(
        baseUnitId: selected.id,
        baseUnitCode: selected.code,
        baseUnitName: selected.displayName,
        baseUnitAbbreviation: selected.displayAbbreviation,
        baseDimensionCode: selected.dimensionCode.isNotEmpty
            ? selected.dimensionCode
            : _draft.categoryDimensionFamily,
      ),
    );
  }

  Future<void> _addSellingUnit() async {
    final units = _unitsInCategory;
    if (_draft.baseUnitId == null) {
      await _showVisibleMessage('Select a base stock unit first.');
      return;
    }
    final selected = await _searchPick<UomUnit>(
      title: 'Selling unit',
      items: units,
      labelOf: (u) => '${u.displayName} (${u.displayAbbreviation})',
      filter: (u, q) =>
          u.displayName.toLowerCase().contains(q) || u.code.toLowerCase().contains(q),
    );
    if (selected == null) return;
    if (_draft.sellingUnits.any((s) => s.unitId == selected.id)) {
      await _showVisibleMessage('That selling unit is already added.');
      return;
    }

    var factor = '1';
    if (selected.id == _draft.baseUnitId) {
      factor = '1';
    } else {
      final suggested = DecimalQty.suggestMetricFactor(
        fromCode: selected.code,
        toCode: _draft.baseUnitCode ?? '',
      );
      // Suggest when selling is larger unit expressed in base (e.g. kg selling, g base) — inverse cases left blank.
      factor = suggested?.value ?? '';
    }

    if (!mounted) return;
    final parentContext = context;
    final confirmed = await showDialog<ProductSellingUnitDraft>(
      context: parentContext,
      builder: (ctx) {
        return _AddSellingUnitDialog(
          selected: selected,
          baseUnitAbbreviation: _draft.baseUnitAbbreviation ?? 'base',
          baseDimensionCode: _draft.baseDimensionCode ?? '',
          initialFactor: factor,
          helperText: suggestedHelper(selected),
          sortOrder: _draft.sellingUnits.length,
        );
      },
    );
    if (!mounted) return;
    // Let the nested dialog route finish detaching before parent rebuild/focus changes.
    await Future<void>.delayed(Duration.zero);
    if (!mounted) return;
    if (confirmed != null) {
      _emit(_draft.copyWith(sellingUnits: [..._draft.sellingUnits, confirmed]));
    }
  }

  String? suggestedHelper(UomUnit selected) {
    final s = DecimalQty.suggestMetricFactor(
      fromCode: selected.code,
      toCode: _draft.baseUnitCode ?? '',
    );
    if (s == null) return 'Packaging units require an explicit product factor (e.g. 24).';
    return 'Suggested metric factor: ${s.value} (editable)';
  }

  Future<T?> _searchPick<T>({
    required String title,
    required List<T> items,
    required String Function(T) labelOf,
    required bool Function(T, String) filter,
  }) async {
    if (!mounted) return null;
    final result = await showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return _SearchPickSheet<T>(
          title: title,
          items: items,
          labelOf: labelOf,
          filter: filter,
        );
      },
    );
    if (!mounted) return null;
    await Future<void>.delayed(Duration.zero);
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          title: const Text('Enable Units of Measurement'),
          subtitle: const Text('Product setup only — does not enable fractional invoice/POS sales'),
          value: _draft.enabled,
          onChanged: (v) {
            setState(() {
              _draft = _draft.copyWith(enabled: v);
              _expanded = v;
            });
            widget.onChanged(draft);
          },
        ),
        if (_draft.enabled) ...[
          if (_draft.isPendingCloud)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              color: Theme.of(context).colorScheme.surfaceContainerHighest,
              child: const Text(
                'Local profile — pending cloud sync. Product UOM cloud API (Phase B) is not available yet. This is not cloud-synchronized.',
                style: TextStyle(fontSize: 12),
              ),
            ),
          if (_loadingCatalog) const LinearProgressIndicator(minHeight: 2),
          if (_catalogError != null)
            Column(
              children: [
                Text(_catalogError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
                TextButton(onPressed: _loadCatalog, child: const Text('Retry catalog')),
              ],
            ),
          if (_catalog != null && _catalog!.isOffline)
            const Padding(
              padding: EdgeInsets.only(bottom: 8),
              child: Text('Offline — using cached unit catalog.', style: TextStyle(fontSize: 12)),
            ),
          ExpansionTile(
            initiallyExpanded: _expanded,
            title: const Text('Measurement configuration'),
            childrenPadding: const EdgeInsets.only(bottom: 8),
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_draft.categoryName ?? 'Measurement category'),
                subtitle: Text(_draft.categoryCode ?? 'Select enabled category'),
                trailing: const Icon(Icons.search),
                onTap: _enabledCategories.isEmpty ? null : _pickCategory,
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  _draft.baseUnitName == null
                      ? 'Base stock unit'
                      : 'Base: ${_draft.baseUnitName} (${_draft.baseUnitAbbreviation})',
                ),
                subtitle: const Text('Authoritative unit for this product’s stock'),
                trailing: const Icon(Icons.search),
                onTap: _pickBaseUnit,
              ),
              _DecimalQtyField(
                controller: _stockCtrl,
                decoration: InputDecoration(
                  labelText: 'Stock quantity (${_draft.baseUnitAbbreviation ?? 'base'})',
                  helperText: _draft.allowsFractionalSelling
                      ? 'Stored as exact decimal locally. Not written into integer stock_qty when fractional.'
                      : 'Whole numbers also update legacy integer stock for list display.',
                ),
                onChanged: (_) => widget.onChanged(draft),
              ),
              _DecimalQtyField(
                controller: _minStockCtrl,
                decoration: InputDecoration(
                  labelText: 'Min stock (${_draft.baseUnitAbbreviation ?? 'base'})',
                ),
                onChanged: (_) => widget.onChanged(draft),
              ),
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                title: const Text('Allow fractional selling (setup)'),
                subtitle: const Text('Does not authorize fractional invoice/POS transactions'),
                value: _draft.allowsFractionalSelling,
                onChanged: (v) {
                  _emit(_draft.copyWith(allowsFractionalSelling: v));
                },
              ),
              if (_draft.allowsFractionalSelling) ...[
                TextField(
                  controller: _precisionCtrl,
                  decoration: InputDecoration(
                    labelText: 'Decimal places',
                    helperText: 'Whole number only (0–${DecimalQty.maxScale}). Not a quantity field.',
                  ),
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(1),
                  ],
                  onChanged: (_) => widget.onChanged(draft),
                ),
                _DecimalQtyField(
                  controller: _minSellCtrl,
                  decoration: const InputDecoration(labelText: 'Minimum selling quantity'),
                  onChanged: (_) => widget.onChanged(draft),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                children: [
                  Text('Selling units', style: Theme.of(context).textTheme.titleSmall),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: _addSellingUnit,
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ],
              ),
              if (_draft.sellingUnits.isEmpty)
                const Text(
                  'No selling units yet. Add at least the base unit (1:1) or packaging units with explicit factors.',
                  style: TextStyle(fontSize: 12),
                ),
              ..._draft.sellingUnits.asMap().entries.map((e) {
                final i = e.key;
                final su = e.value;
                final preview = previewSellingUnitPrice(
                  override: su.unitPriceOverride,
                  basePriceRaw: widget.basePriceText.isEmpty ? '0' : widget.basePriceText,
                  conversionToBase: su.conversionToBase,
                );
                return Card(
                  margin: const EdgeInsets.symmetric(vertical: 4),
                  child: ListTile(
                    title: Text('${su.unitName} (${su.unitAbbreviation})'),
                    subtitle: Text(
                      '${su.conversionHint(baseAbbreviation: _draft.baseUnitAbbreviation ?? 'base')}'
                      '${preview != null ? '\nPrice preview: $preview / ${su.unitAbbreviation}' : ''}',
                    ),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () {
                        final next = [..._draft.sellingUnits]..removeAt(i);
                        _emit(_draft.copyWith(sellingUnits: next));
                      },
                    ),
                  ),
                );
              }),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Price / Rate above is per ${_draft.baseUnitAbbreviation ?? 'base unit'}.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class _AddSellingUnitDialog extends StatefulWidget {
  final UomUnit selected;
  final String baseUnitAbbreviation;
  final String baseDimensionCode;
  final String initialFactor;
  final String? helperText;
  final int sortOrder;

  const _AddSellingUnitDialog({
    required this.selected,
    required this.baseUnitAbbreviation,
    required this.baseDimensionCode,
    required this.initialFactor,
    required this.helperText,
    required this.sortOrder,
  });

  @override
  State<_AddSellingUnitDialog> createState() => _AddSellingUnitDialogState();
}

class _AddSellingUnitDialogState extends State<_AddSellingUnitDialog> {
  late final TextEditingController _factorCtrl;
  late final TextEditingController _priceCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _factorCtrl = TextEditingController(text: widget.initialFactor);
    _priceCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _factorCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final f = DecimalQty.tryParse(_factorCtrl.text);
    if (f == null || !f.isPositive) {
      setState(() => _error = 'Enter a positive conversion factor (e.g. 0.12 or 24).');
      return;
    }
    Navigator.pop(
      context,
      ProductSellingUnitDraft(
        unitId: widget.selected.id,
        unitCode: widget.selected.code,
        unitName: widget.selected.displayName,
        unitAbbreviation: widget.selected.displayAbbreviation,
        dimensionCode: widget.selected.dimensionCode.isNotEmpty
            ? widget.selected.dimensionCode
            : widget.baseDimensionCode,
        conversionToBase: f.value,
        unitPriceOverride: _priceCtrl.text.trim().isEmpty ? null : _priceCtrl.text.trim(),
        sortOrder: widget.sortOrder,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Add ${widget.selected.displayName}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Product-specific conversion (not a global catalog rule).\n'
              '1 ${widget.selected.displayAbbreviation} = ? ${widget.baseUnitAbbreviation}',
            ),
            const SizedBox(height: 8),
            _DecimalQtyField(
              controller: _factorCtrl,
              decoration: InputDecoration(
                labelText: 'Conversion to ${widget.baseUnitAbbreviation}',
                helperText: widget.helperText,
                errorText: _error,
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            _DecimalQtyField(
              controller: _priceCtrl,
              decoration: const InputDecoration(
                labelText: 'Price override (optional)',
                helperText: 'Leave blank to preview from base price × conversion',
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusScope.of(context).unfocus();
            Navigator.pop(context);
          },
          child: const Text('CANCEL'),
        ),
        ElevatedButton(onPressed: _submit, child: const Text('ADD')),
      ],
    );
  }
}

class _SearchPickSheet<T> extends StatefulWidget {
  final String title;
  final List<T> items;
  final String Function(T) labelOf;
  final bool Function(T, String) filter;

  const _SearchPickSheet({
    required this.title,
    required this.items,
    required this.labelOf,
    required this.filter,
  });

  @override
  State<_SearchPickSheet<T>> createState() => _SearchPickSheetState<T>();
}

class _SearchPickSheetState<T> extends State<_SearchPickSheet<T>> {
  late final TextEditingController _controller;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final filtered =
        widget.items.where((e) => widget.filter(e, _query.toLowerCase())).toList();
    return SafeArea(
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.7,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: TextField(
                controller: _controller,
                decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search…',
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            Expanded(
              child: ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final item = filtered[i];
                  return ListTile(
                    title: Text(widget.labelOf(item)),
                    onTap: () {
                      FocusScope.of(context).unfocus();
                      Navigator.pop(context, item);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Quantity / money field that keeps a decimal keyboard and a `.` insert control
/// for Android OEMs that omit the decimal key on the number pad.
class _DecimalQtyField extends StatelessWidget {
  final TextEditingController controller;
  final InputDecoration decoration;
  final ValueChanged<String>? onChanged;

  const _DecimalQtyField({
    required this.controller,
    required this.decoration,
    this.onChanged,
  });

  void _insertDecimal() {
    final text = controller.text;
    if (text.contains('.')) return;
    final sel = controller.selection;
    final start = sel.isValid ? sel.start : text.length;
    final end = sel.isValid ? sel.end : text.length;
    final next = text.replaceRange(start, end, '.');
    controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: start + 1),
    );
    onChanged?.call(controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      decoration: decoration.copyWith(
        suffixIcon: IconButton(
          tooltip: 'Insert decimal point',
          onPressed: _insertDecimal,
          icon: const Text(
            '.',
            style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700, height: 1),
          ),
        ),
      ),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      inputFormatters: [
        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
      ],
      onChanged: onChanged,
    );
  }
}
