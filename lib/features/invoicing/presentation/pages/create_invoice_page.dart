import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:involve_app/features/invoicing/presentation/bloc/invoice_bloc.dart';
import 'package:involve_app/features/invoicing/presentation/bloc/invoice_state.dart';
import 'package:involve_app/features/invoicing/domain/entities/invoice.dart';
import 'package:involve_app/features/stock/presentation/bloc/stock_bloc.dart';
import 'package:involve_app/features/stock/presentation/bloc/stock_state.dart';
import 'package:involve_app/features/stock/domain/entities/item.dart';
import 'package:involve_app/features/stock/domain/catalog_category.dart';
import 'package:involve_app/features/invoicing/presentation/widgets/invoice_preview_dialog.dart';
import 'package:involve_app/features/services/domain/entities/service_customer.dart';
import 'package:involve_app/features/services/domain/repositories/services_repository.dart';
import 'package:involve_app/features/settings/presentation/bloc/settings_bloc.dart';
import 'package:involve_app/features/settings/presentation/bloc/settings_state.dart';
import 'package:involve_app/features/settings/domain/entities/settings.dart';
import 'package:involve_app/core/utils/phone_number_input.dart';
import 'package:involve_app/core/utils/currency_formatter.dart';
import 'package:involve_app/features/invoicing/presentation/widgets/service_booking_dialog.dart';
import 'package:involve_app/features/invoicing/domain/repositories/invoice_repository.dart';
import 'package:involve_app/features/settings/domain/entities/staff.dart';
import 'package:involve_app/features/invoicing/presentation/widgets/staff_auth_dialog.dart';
import 'dart:convert';
import 'package:involve_app/core/utils/terminology.dart';
import 'package:involve_app/features/school/presentation/bloc/school_bloc.dart';
import 'package:involve_app/features/school/presentation/bloc/school_state.dart';
import 'package:involve_app/features/invoicing/presentation/history/pages/invoice_history_page.dart';
import 'package:involve_app/core/widgets/invify_loading_indicator.dart';
import 'package:involve_app/core/widgets/barcode_scanner_dialog.dart';
import 'package:involve_app/core/utils/soft_keyboard.dart';
import 'package:get_it/get_it.dart';
import 'package:involve_app/features/settings/domain/services/security_service.dart';
import 'package:involve_app/features/stock/data/datasources/app_database.dart';
import 'package:involve_app/features/stock/data/uom/product_uom_local_repository.dart';
import 'package:involve_app/features/stock/domain/uom/product_uom_entities.dart';
import 'package:involve_app/features/invoicing/presentation/widgets/invoice_uom_unit_sheet.dart';

class CreateInvoicePage extends StatefulWidget {
  const CreateInvoicePage({super.key});

  @override
  State<CreateInvoicePage> createState() => _CreateInvoicePageState();
}

class _CreateInvoicePageState extends State<CreateInvoicePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final settings = context.read<SettingsBloc>().state.settings;
        if (settings != null) {
          context.read<InvoiceBloc>().add(UpdateInvoiceSettings(
                taxRate: settings.taxRate,
                taxEnabled: settings.taxEnabled,
                discountEnabled: settings.discountEnabled,
              ));

          if (settings.staffManagementEnabled &&
              context.read<InvoiceBloc>().state.staffId == null) {
            _showStaffAuth(context);
          }

          // Set business mode in bloc
          context.read<InvoiceBloc>().add(UpdateBusinessMode(settings.businessMode));
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: BlocBuilder<SettingsBloc, SettingsState>(
          builder: (context, state) => Text(
            state.settings?.newSaleLabel ?? 'NEW INVOICE',
            style: const TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1.2),
          ),
        ),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                Theme.of(context).colorScheme.primary,
                Color.lerp(
                    Theme.of(context).colorScheme.primary, Colors.black, 0.2)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        foregroundColor: Colors.white,
      ),
      body: MultiBlocListener(
        listeners: [
          BlocListener<SettingsBloc, SettingsState>(
            listener: (context, settingsState) {
              final settings = settingsState.settings;
              if (settings != null) {
                context.read<InvoiceBloc>().add(UpdateInvoiceSettings(
                      taxRate: settings.taxRate,
                      taxEnabled: settings.taxEnabled,
                      discountEnabled: settings.discountEnabled,
                    ));

                // Check for staff authentication if enabled
                if (settings.staffManagementEnabled &&
                    context.read<InvoiceBloc>().state.staffId == null) {
                  _showStaffAuth(context);
                }
              }
            },
          ),
          BlocListener<InvoiceBloc, InvoiceState>(
            listenWhen: (prev, curr) => (!prev.isSaved && curr.isSaved) || (prev.error != curr.error && curr.error != null),
            listener: (context, state) {
              if (state.error != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Error: ${state.error}'),
                    backgroundColor: Colors.red,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
                return;
              }

              if (state.isSaved) {
                // 1. Reload stock (since items were sold)
                context.read<StockBloc>().add(LoadItems());
                try {
                  context.read<SchoolBloc>().add(LoadSchoolData());
                } catch (_) {}

                // 2. Reset flow for next transaction
                context.read<InvoiceBloc>().add(ResetInvoice());
              }
            },
          ),
        ],
        child: BlocBuilder<SettingsBloc, SettingsState>(
          builder: (context, settingsState) {
            return LayoutBuilder(
              builder: (context, constraints) {
                final isMobile = constraints.maxWidth < 800;

                if (isMobile) {
                  return Stack(
                    children: [
                      _ItemSelector(isMobile: true),
                      Positioned(
                        bottom: 16,
                        right: 16,
                        child: _MobileCartButton(),
                      ),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _ItemSelector(isMobile: false),
                    ),
                    _CartSummary(isSidePanel: true),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }

  Future<void> _showStaffAuth(BuildContext context) async {
    // We need to wait a bit for the UI to settle before showing dialog on load
    await Future.delayed(const Duration(milliseconds: 500));
    if (!mounted) return;

    final staff = await showDialog<Staff>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => const StaffAuthDialog(),
    );

    if (staff != null && mounted) {
      context.read<InvoiceBloc>().add(UpdateStaffInfo(
            staffId: staff.id,
            staffName: staff.name,
          ));
    } else if (mounted) {
      // If cancelled, exit the page
      Navigator.pop(context);
    }
  }
}
class _MobileCartButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<InvoiceBloc, InvoiceState>(
      builder: (context, state) {
        if (state.items.isEmpty) return const SizedBox.shrink();

        return FloatingActionButton.extended(
          onPressed: () {
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (sheetContext) => DraggableScrollableSheet(
                initialChildSize: 0.85,
                minChildSize: 0.5,
                maxChildSize: 1.0,
                builder: (_, controller) => Scaffold(
                  // Local scaffold so SnackBars/toasts appear above the cart sheet
                  backgroundColor: Colors.transparent,
                  body: Container(
                    decoration: BoxDecoration(
                      color: Theme.of(sheetContext).colorScheme.surface,
                      borderRadius:
                          const BorderRadius.vertical(top: Radius.circular(20)),
                    ),
                    child: _CartSummary(
                      isSidePanel: false,
                      scrollController: controller,
                    ),
                  ),
                ),
              ),
            );
          },
          label: Row(
            children: [
              Text(
                'VIEW CART (${state.items.length})',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(width: 12),
              const Text('|', style: TextStyle(color: Colors.white54)),
              const SizedBox(width: 12),
              Text(
                CurrencyFormatter.formatWithSymbol(
                  state.total,
                  symbol: context.watch<SettingsBloc>().state.settings?.currency ?? '₦',
                ),
                style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
              ),
            ],
          ),
          icon: const Icon(Icons.shopping_cart),
          backgroundColor: Theme.of(context).colorScheme.primary,
        );
      },
    );
  }
}

class _ItemSelector extends StatefulWidget {
  final bool isMobile;
  const _ItemSelector({required this.isMobile});

  @override
  State<_ItemSelector> createState() => _ItemSelectorState();
}

class _ItemSelectorState extends State<_ItemSelector> {
  int? _selectedCategoryId;
  String? _selectedCatalogLabel;
  String? _selectedServiceType; // New: For service type filtering
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  final Map<int, ProductUomProfileDraft> _uomByItemId = {};
  String? _uomTenantId;
  String? _uomFingerprint;
  bool _uomLoadInFlight = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final mode = context.read<SettingsBloc>().state.settings?.businessMode;
        context.read<StockBloc>().add(LoadItems(businessMode: mode));
        context.read<StockBloc>().add(LoadCategories(businessMode: mode));
      }
    });
    
    // Listen to search changes
    _searchController.addListener(() {
      setState(() {
        _searchQuery = _searchController.text.toLowerCase();
      });
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _ensureUomProfiles(List<Item> items) async {
    final productIds = items
        .where((i) => i.type != 'service' && i.id != null)
        .map((i) => i.id!)
        .toList()
      ..sort();
    final fingerprint = productIds.join(',');
    if (fingerprint.isEmpty) return;
    if (_uomLoadInFlight) return;
    if (fingerprint == _uomFingerprint && _uomTenantId != null) return;

    _uomLoadInFlight = true;
    try {
      final tenantId = await SecurityService().getTenantId();
      if (!mounted) return;
      final sl = GetIt.instance;
      final db = sl.isRegistered<AppDatabase>() ? sl<AppDatabase>() : AppDatabase();
      final repo = ProductUomLocalRepository(db);
      final next = <int, ProductUomProfileDraft>{};
      for (final id in productIds) {
        final profile = await repo.getProfile(tenantId: tenantId, itemId: id);
        if (profile != null && profile.enabled) {
          next[id] = profile;
        }
      }
      if (!mounted) return;
      setState(() {
        _uomTenantId = tenantId;
        _uomFingerprint = fingerprint;
        _uomByItemId
          ..clear()
          ..addAll(next);
      });
    } catch (_) {
      // UOM labels are additive; invoice still works without profiles.
    } finally {
      _uomLoadInFlight = false;
    }
  }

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

  void _addUomPick(Item item, InvoiceUomPickResult pick) {
    context.read<InvoiceBloc>().add(AddItemToInvoice(
          item,
          pick.baseQty,
          unitPrice: pick.pricePerBase,
          sellingUnitId: pick.sellingUnitId,
          sellingUnitAbbr: pick.sellingUnitAbbr,
          sellingUnitName: pick.sellingUnitName,
          baseUnitAbbr: pick.baseUnitAbbr,
          enteredSellingQtyDelta: pick.enteredSellingQty,
          conversionToBase: pick.conversionToBase,
          displaySellingUnitPrice: pick.displaySellingUnitPrice,
        ));
    _clearBarcodeSearch();
  }

  Future<void> _openUomPicker(Item item, AppSettings? settings) async {
    final profile = item.id == null ? null : _uomByItemId[item.id!];
    if (profile == null || !profile.enabled) {
      await _showVisibleMessage(
        'No Units of Measurement configured for this product. '
        'Enable UOM on the product, or tap to add in base units.',
      );
      return;
    }
    final pick = await showInvoiceUomUnitSheet(
      context: context,
      item: item,
      profile: profile,
      currency: settings?.currency ?? '₦',
    );
    if (pick == null || !mounted) return;
    _addUomPick(item, pick);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return BlocBuilder<SettingsBloc, SettingsState>(
      builder: (context, settingsState) {
        final settings = settingsState.settings;
        final serviceTypes = settings?.serviceTypes ?? [];

        return BlocBuilder<StockBloc, StockState>(
          builder: (context, state) {
            if (state is StockLoaded) {
              // Warm UOM profile cache for product cards (async; labels appear when ready).
              WidgetsBinding.instance.addPostFrameCallback((_) {
                _ensureUomProfiles(state.items);
              });

              // Filter Items Logic
              List<Item> filteredItems = state.items;

              if (_selectedServiceType != null) {
                // Filter by Service Type
                filteredItems = filteredItems.where((i) => 
                  i.type == 'service' && i.serviceCategory == _selectedServiceType
                ).toList();
              } else if (_selectedCategoryId != null) {
                 // Filter by Stock Category
                 filteredItems = filteredItems.where((i) => i.categoryId == _selectedCategoryId).toList();
              } else if (_selectedCatalogLabel != null) {
                filteredItems = filteredItems.where((i) =>
                  catalogCategoryLabel(i, state.categories) == _selectedCatalogLabel
                ).toList();
              }
              
              // Apply search filter
              if (_searchQuery.trim().isNotEmpty) {
                final query = _searchQuery.trim().toLowerCase();
                filteredItems = filteredItems
                    .where((i) => i.name.toLowerCase().contains(query) ||
                                  (i.barcode != null && i.barcode!.toLowerCase().contains(query)))
                    .toList();
              }

              return Column(
                children: [
                  // Search Bar
                  Padding(
                padding: const EdgeInsets.all(12.0),
                child: TextField(
                  controller: _searchController,
                  // HID barcode scanners suppress the soft IME; tap re-requests it.
                  onTap: SoftKeyboard.forceShow,
                  decoration: InputDecoration(
                    hintText: settings?.searchItemsHint ?? 'Search products...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                            },
                          )
                        : IconButton(
                            icon: const Icon(Icons.qr_code_scanner),
                            onPressed: () async {
                              final result = await showDialog<String>(
                                context: context,
                                builder: (ctx) => const BarcodeScannerDialog(),
                              );
                              if (result != null && result.isNotEmpty) {
                                _searchController.text = result;
                              }
                            },
                          ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    filled: true,
                    fillColor: isDark ? theme.colorScheme.surface : Colors.grey[100],
                  ),
                ),
              ),
              
              // Category Chips
              Container(
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    _buildFilterChip('All', null, null),
                    // Standard Categories
                    ...state.categories.map((cat) => _buildFilterChip(cat.name, cat.id, null)),
                    if (settings?.businessMode == 'school')
                      ..._catalogLabels(state).map(_buildCatalogChip),
                    // Service Types (if enabled)
                    if (settings?.serviceBillingEnabled == true)
                      ...serviceTypes.map((type) => _buildFilterChip(type, null, type, isService: true)),
                  ],
                ),
              ),
              const Divider(height: 1),
              
              // Item Grid
              Expanded(
                child: filteredItems.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.search_off, size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 16),
                            Text(
                              _searchQuery.isNotEmpty
                                  ? '${settings?.noItemsFound ?? 'No items found'} for "$_searchQuery"'
                                  : 'No items in this category.',
                              style: TextStyle(color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.all(16),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: widget.isMobile ? 2 : 3,
                          childAspectRatio: 0.85, 
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                        ),
                        itemCount: filteredItems.length,
                        itemBuilder: (context, index) {
                          final item = filteredItems[index];
                          return BlocBuilder<InvoiceBloc, InvoiceState>(
                            builder: (context, invState) {
                              final lines = invState.items.where((i) => i.item.id == item.id).toList();
                              final quantity = lines.fold<int>(0, (a, b) => a + b.quantity);
                              final cartItem = lines.isEmpty ? null : lines.first;
                              final uom = item.id == null ? null : _uomByItemId[item.id!];
                              final badgeSellingQty = lines
                                  .where((l) => l.hasUomSnapshot)
                                  .fold<int>(0, (a, b) => a + (b.enteredSellingQty ?? 0));

                                return _POSItemCard(
                                  item: item,
                                  quantity: quantity,
                                  badgeLabel: badgeSellingQty > 0
                                      ? 'x$badgeSellingQty'
                                      : (quantity > 0 ? 'x$quantity' : null),
                                  uomProfile: uom,
                                  onAdd: () => _handleItemAdd(context, item, settings),
                                  onLongPress: () => _openUomPicker(item, settings),
                                  onRemove: quantity > 0
                                      ? () {
                                          final line = lines.last;
                                          final step = line.hasUomSnapshot ? line.baseUnitsPerSelling : 1;
                                          final sellStep = line.hasUomSnapshot ? 1 : null;
                                          context.read<InvoiceBloc>().add(
                                                AddItemToInvoice(
                                                  item,
                                                  -step,
                                                  serviceMeta: line.serviceMeta,
                                                  sellingUnitId: line.sellingUnitId,
                                                  sellingUnitAbbr: line.sellingUnitAbbr,
                                                  sellingUnitName: line.sellingUnitName,
                                                  baseUnitAbbr: line.baseUnitAbbr,
                                                  conversionToBase: line.conversionToBase,
                                                  displaySellingUnitPrice: line.displaySellingUnitPrice,
                                                  unitPrice: line.unitPrice,
                                                  enteredSellingQtyDelta: sellStep == null ? null : -sellStep,
                                                ),
                                              );
                                        }
                                      : null,
                                  settings: settings,
                                );
                            },
                          );
                        },
                      ),
              ),
              ],
              );
            }
            return const InvifyLoadingIndicator(message: 'LOADING SECURE CATALOG...');
          },
        );
      },
    );
  }

  List<String> _catalogLabels(StockLoaded state) {
    final named = state.categories.map((category) => category.name).toSet();
    final labels = <String>[];
    for (final item in state.items) {
      final label = catalogCategoryLabel(item, state.categories);
      if (named.contains(label) || labels.contains(label)) continue;
      labels.add(label);
    }
    labels.sort();
    return labels;
  }

  Widget _buildCatalogChip(String label) {
    final isSelected = _selectedCatalogLabel == label &&
        _selectedCategoryId == null &&
        _selectedServiceType == null;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        labelStyle: TextStyle(
          color: isSelected ? Colors.white : null,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (_) {
          setState(() {
            _selectedCatalogLabel = label;
            _selectedCategoryId = null;
            _selectedServiceType = null;
          });
        },
      ),
    );
  }

  Widget _buildFilterChip(String label, int? categoryId, String? serviceType, {bool isService = false}) {
    final isSelected = (serviceType != null && _selectedServiceType == serviceType) || 
                       (serviceType == null && _selectedServiceType == null && _selectedCatalogLabel == null && _selectedCategoryId == categoryId);
    
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: FilterChip(
        label: Text(label),
        selected: isSelected,
        selectedColor: isService ? Colors.orangeAccent.withOpacity(0.2) : null,
        checkmarkColor: isService ? Colors.orange[800] : null,
        labelStyle: TextStyle(
          color: isSelected ? (isService ? Colors.orange[900] : Colors.white) : null,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        ),
        onSelected: (selected) {
          setState(() {
            _selectedCatalogLabel = null;
            if (serviceType != null) {
              _selectedServiceType = serviceType;
              _selectedCategoryId = null;
            } else {
              _selectedCategoryId = categoryId;
              _selectedServiceType = null;
            }
          });
        },
      ),
    );
  }

  /// Clears barcode/search input after a product is selected so the next scan is ready.
  void _clearBarcodeSearch() {
    if (_searchController.text.isEmpty && _searchQuery.isEmpty) return;
    _searchController.clear();
  }

  Future<void> _handleItemAdd(BuildContext context, Item item, AppSettings? settings) async {
    final schoolFee = settings?.businessMode == 'school' || item.businessMode == 'school';
    if (item.type == 'service' && !schoolFee) {
      // Show booking dialog
      final result = await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (ctx) => ServiceBookingDialog(
          item: item,
          checkAvailability: (start, end) => 
            context.read<InvoiceRepository>().checkServiceAvailability(item.id!, start, end),
        ),
      );

      if (result != null) {
        // Add service item with meta
        final qty = (result['quantity'] as num).toInt(); // Convert double to int if needed, or update bloc to accept double
        // InvoiceItem quantity is int? "final int quantity;"
        // If billing is per hour/day, quantity might be 1.5 days?
        // InvoiceItem.quantity is int.
        // If I need partial days, I might need to change quantity to double or use a different field.
        // For now, I'll stick to int or ceil. Dialog returns double.
        // If I need to support partial, I should change InvoiceItem quantity to double.
        // But for now, let's cast to int.
        context.read<InvoiceBloc>().add(AddItemToInvoice(
          item, 
          qty,
          serviceMeta: jsonEncode(result),
        ));
        _clearBarcodeSearch();
      }
    } else {
      final uom = item.id == null ? null : _uomByItemId[item.id!];
      if (settings?.confirmPriceOnSelection == true) {
        final added = await _showPriceConfirmation(context, item, settings?.currency ?? '₦');
        if (added) {
          _clearBarcodeSearch();
        }
      } else if (uom != null && uom.enabled) {
        // Fast tap: add 1 base unit with UOM snapshot for labels.
        final baseId = uom.baseUnitId ?? 'base';
        final baseAbbr = uom.baseUnitAbbreviation ?? 'base';
        context.read<InvoiceBloc>().add(AddItemToInvoice(
              item,
              1,
              unitPrice: item.price,
              sellingUnitId: baseId,
              sellingUnitAbbr: baseAbbr,
              sellingUnitName: uom.baseUnitName ?? 'Base unit',
              baseUnitAbbr: baseAbbr,
              enteredSellingQtyDelta: 1,
              conversionToBase: '1',
              displaySellingUnitPrice: item.price,
            ));
        _clearBarcodeSearch();
      } else {
        context.read<InvoiceBloc>().add(AddItemToInvoice(item, 1));
        _clearBarcodeSearch();
      }
    }
  }

  Future<bool> _showPriceConfirmation(BuildContext context, Item item, String currency) async {
    final controller = TextEditingController(text: item.price.toStringAsFixed(2));
    final invoiceBloc = context.read<InvoiceBloc>();
    
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Price'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Item: ${item.name}', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Price ($currency)',
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () {
              final newPrice = double.tryParse(controller.text);
              if (newPrice != null) {
                // Update item price and add to invoice
                final updatedItem = item.copyWith(price: newPrice);
                invoiceBloc.add(AddItemToInvoice(updatedItem, 1));
                Navigator.pop(ctx, true);
              }
            },
            child: const Text('CONFIRM'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }
}

class _POSItemCard extends StatelessWidget {
  final Item item;
  final int quantity;
  final String? badgeLabel;
  final ProductUomProfileDraft? uomProfile;
  final VoidCallback onAdd;
  final VoidCallback? onLongPress;
  final VoidCallback? onRemove;
  final AppSettings? settings;

  const _POSItemCard({
    required this.item,
    required this.quantity,
    required this.onAdd,
    this.badgeLabel,
    this.uomProfile,
    this.onLongPress,
    this.onRemove,
    this.settings,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final currency = settings?.currency ?? '₦';
    final uomEnabled = uomProfile != null && uomProfile!.enabled;
    final baseAbbr = uomProfile?.baseUnitAbbreviation;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: quantity > 0 ? Theme.of(context).colorScheme.primary.withOpacity(0.05) : (isDark ? theme.colorScheme.surface : Colors.white),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: quantity > 0 ? Theme.of(context).colorScheme.primary : (isDark ? theme.colorScheme.outline : Colors.grey[200]!),
          width: quantity > 0 ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: quantity > 0 
                ? Theme.of(context).colorScheme.primary.withOpacity(0.2) 
                : Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          children: [
            InkWell(
              onTap: onAdd,
              onLongPress: onLongPress,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Image Area
                  Expanded(
                    flex: 3,
                    child: Container(
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF2A2A2A) : Colors.grey[100],
                        gradient: LinearGradient(
                          colors: isDark
                              ? [const Color(0xFF2C2C2C), const Color(0xFF1E1E1E)]
                              : [Colors.grey[100]!, Colors.grey[200]!],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                      child: item.image != null
                          ? Image.memory(item.image!, fit: BoxFit.cover)
                          : Icon(Icons.inventory_2_outlined, size: 40, color: Theme.of(context).colorScheme.primary.withOpacity(0.3)),
                    ),
                  ),
                  // Info Area
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item.name.toUpperCase(),
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            uomEnabled && baseAbbr != null && baseAbbr.isNotEmpty
                                ? '${CurrencyFormatter.formatWithSymbol(item.price, symbol: currency)} / $baseAbbr'
                                : CurrencyFormatter.formatWithSymbol(item.price, symbol: currency),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                          if (item.type != 'service') ...[
                            const SizedBox(height: 2),
                            Text(
                              uomEnabled && baseAbbr != null && baseAbbr.isNotEmpty
                                  ? 'Rem: ${item.stockQty} $baseAbbr'
                                  : 'Rem: ${item.stockQty}',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: item.stockQty <= item.minStockQty ? Colors.red : Colors.grey[600],
                              ),
                            ),
                          ],
                          if (uomEnabled)
                            Text(
                              'Hold for units',
                              style: TextStyle(fontSize: 9, color: Colors.grey[500]),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // Quantity Badge
            if (quantity > 0 && badgeLabel != null)
              Positioned(
                top: 8,
                right: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(color: Theme.of(context).colorScheme.primary.withOpacity(0.3), blurRadius: 4, spreadRadius: 1),
                    ],
                  ),
                  child: Text(
                    badgeLabel!,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickBtn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _QuickBtn({required this.icon, required this.color, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color.withOpacity(0.1),
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Padding(
          padding: const EdgeInsets.all(6.0),
          child: Icon(icon, color: color, size: 20),
        ),
      ),
    );
  }
}

class _CartSummary extends StatelessWidget {
  final bool isSidePanel;
  final ScrollController? scrollController;

  const _CartSummary({required this.isSidePanel, this.scrollController});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsBloc>().state.settings;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: isSidePanel ? 400 : double.infinity, 
      decoration: BoxDecoration(
        color: isDark ? theme.colorScheme.surface : Colors.white,
        border: isSidePanel ? Border(left: BorderSide(color: isDark ? theme.colorScheme.outline.withOpacity(0.2) : Colors.grey[200]!)) : null,
        boxShadow: isSidePanel ? [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(-5, 0)),
        ] : null,
      ),
      child: BlocBuilder<InvoiceBloc, InvoiceState>(
        builder: (context, state) {
          return ClipRect(
            child: Column(
            children: [
              // Header
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: isDark ? theme.colorScheme.surface : Colors.grey[50],
                  border: Border(bottom: BorderSide(color: isDark ? theme.dividerColor : Colors.grey[100]!)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.shopping_cart_outlined, color: Colors.blue),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'YOUR CART',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, letterSpacing: 1.1),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(color: Theme.of(context).colorScheme.primary, borderRadius: BorderRadius.circular(12)),
                      child: Text(
                        '${state.items.length}',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
              // Cart Items List
              Expanded(
                child: ListView.builder(
                  controller: scrollController,
                  itemCount: state.items.length,
                  itemBuilder: (context, index) {
                    final item = state.items[index];
                    return Dismissible(
                      key: ValueKey('${item.item.id}-${item.sellingUnitId}-$index-${item.serviceMeta}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 20),
                        color: Colors.red,
                        child: const Icon(Icons.delete, color: Colors.white),
                      ),
                      onDismissed: (_) {
                        context.read<InvoiceBloc>().add(RemoveItemFromInvoice(item.item));
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border(bottom: BorderSide(color: isDark ? theme.dividerColor : Colors.grey[100]!)),
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Row 1: Name and Unit Price
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.item.name,
                                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                      if (item.uomCartSubtitle != null)
                                        Text(
                                          item.uomCartSubtitle!,
                                          style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                        ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      item.hasUomSnapshot && item.displaySellingUnitPrice != null
                                          ? '${CurrencyFormatter.formatWithSymbol(item.displaySellingUnitPrice!, symbol: settings?.currency ?? '₦')} / ${item.sellingUnitAbbr ?? 'unit'}'
                                          : CurrencyFormatter.formatWithSymbol(item.unitPrice, symbol: settings?.currency ?? '₦'),
                                      style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                    ),
                                    if (settings?.customReceiptPricingEnabled == true)
                                      InkWell(
                                        onTap: () => _showPrintPriceDialog(context, item, settings?.currency ?? '₦'),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.edit_note, size: 16, color: Colors.blue[300]),
                                            const SizedBox(width: 2),
                                            Text(
                                              item.printPrice != null 
                                                ? CurrencyFormatter.formatWithSymbol(item.printPrice!, symbol: settings?.currency ?? '₦')
                                                : 'Set Receipt Price',
                                              style: TextStyle(
                                                fontSize: 11, 
                                                color: item.printPrice != null ? Colors.blue[700] : Colors.grey[400],
                                                fontWeight: item.printPrice != null ? FontWeight.bold : FontWeight.normal,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                            if (item.type == 'service' && item.serviceMeta != null) ...[
                              const SizedBox(height: 4),
                              _ServiceDetailsText(serviceMeta: item.serviceMeta!),
                            ],
                            const SizedBox(height: 12),
                            // Row 2: Total and Controls
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Total Price (Left)
                                Text(
                                  CurrencyFormatter.formatWithSymbol(
                                    item.total,
                                    symbol: settings?.currency ?? '₦',
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold, 
                                    fontSize: 16, 
                                    color: Theme.of(context).colorScheme.primary
                                  ),
                                ),
                                // Controls (Right)
                                Container(
                                  decoration: BoxDecoration(
                                    color: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(24),
                                  ),
                                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      _QuickBtn(
                                        icon: Icons.remove,
                                        color: Colors.red[700]!,
                                        onTap: () => context.read<InvoiceBloc>().add(
                                          _uomAwareQtyDelta(item, -1),
                                        ),
                                      ),
                                      GestureDetector(
                                        onLongPress: () => _showQuantityDialog(context, item),
                                        child: SizedBox(
                                          width: 40,
                                          child: Text(
                                            item.hasUomSnapshot
                                                ? '${item.enteredSellingQty ?? item.quantity}'
                                                : '${item.quantity}',
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                            textAlign: TextAlign.center,
                                          ),
                                        ),
                                      ),
                                      _QuickBtn(
                                        icon: Icons.add,
                                        color: Colors.green[700]!,
                                        onTap: () => context.read<InvoiceBloc>().add(
                                          _uomAwareQtyDelta(item, 1),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              // Summary Area (Flexible Layout)
              Flexible(
                flex: state.items.isEmpty ? 0 : 1,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.grey[50],
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
                  ),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _buildSummaryRow(context, 'Subtotal', state.subtotal, settings?.currency ?? '₦'),
                        _buildSummaryRow(context, 'Tax (${(state.taxRate * 100).toStringAsFixed(0)}%)', state.tax, settings?.currency ?? '₦'),
                        if (state.discount > 0)
                          _buildSummaryRow(context, 'Discount', -state.discount, settings?.currency ?? '₦'),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8.0),
                          child: Divider(),
                        ),
                        if (settings?.discountEnabled == true) ...[
                          SizedBox(
                            width: double.infinity,
                            child: TextButton.icon(
                              onPressed: () => _showDiscountDialog(context, state.discount, state.discountType),
                              icon: const Icon(Icons.add_circle_outline, size: 18),
                              label: Text(state.discount > 0 ? 'CHANGE DISCOUNT' : 'ADD DISCOUNT'),
                              style: TextButton.styleFrom(
                                foregroundColor: Theme.of(context).colorScheme.primary,
                                padding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        _buildSummaryRow(context, 'Total Amount', state.total, settings?.currency ?? '₦', isTotal: true),
                        const SizedBox(height: 12),
                        const Divider(),
                        if (settings?.businessMode == 'school') ...[
                          _buildSchoolAssigneeSection(context, state, settings),
                          const Divider(),
                          _buildSchoolInfoTile(context, state),
                        ] else
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              state.customerName != null
                                  ? '${state.customerName}${state.customerPhone != null ? " (${state.customerPhone})" : ""}'
                                  : (settings?.assignToCustomerLabel ??
                                      'Add Customer Name & Phone'),
                              style: TextStyle(
                                  color: state.customerName != null
                                      ? (isDark ? Colors.white : Colors.black)
                                      : Colors.blue),
                            ),
                            subtitle: state.customerAddress != null
                                ? Text(state.customerAddress!)
                                : null,
                            leading: Icon(Icons.person_outline,
                                color: state.customerName != null
                                    ? Theme.of(context).colorScheme.primary
                                    : Colors.grey),
                            trailing: const Icon(Icons.edit, size: 16),
                            onTap: () => _showCustomerDialog(
                                context,
                                state.customerName,
                                state.customerPhone,
                                state.customerAddress),
                          ),
                        if (settings?.warrantyEnabled == true && settings?.businessMode != 'school') ...[
                          const Divider(),
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4.0),
                            child: DropdownButtonFormField<String?>(
                              decoration: InputDecoration(
                                labelText: 'Warranty Duration',
                                prefixIcon: const Icon(Icons.security, size: 20),
                                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                              ),
                              value: state.warrantyDuration,
                              items: [null, '1 Month', '2 Months', '3 Months', '4 Months', '5 Months', '6 Months', '9 Months', '1 Year', '2 Years', '3 Years']
                                  .map((opt) => DropdownMenuItem<String?>(value: opt, child: Text(opt ?? 'None')))
                                  .toList(),
                              onChanged: (val) {
                                context.read<InvoiceBloc>().add(UpdateWarrantyDuration(val));
                              },
                            ),
                          ),
                        ],
                        if (settings?.businessMode == 'school' &&
                            state.customerName?.trim().isNotEmpty != true) ...[
                          const SizedBox(height: 8),
                          Material(
                            color: Colors.orange.shade50,
                            borderRadius: BorderRadius.circular(10),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline,
                                      size: 18, color: Colors.orange.shade800),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Select a student or add an external customer before checkout.',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.orange.shade900,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        SizedBox(
                          width: double.infinity,
                          height: 54,
                          child: ElevatedButton(
                            onPressed: state.items.isEmpty ? null : () => _showPreview(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Theme.of(context).colorScheme.primary,
                              foregroundColor: Colors.white,
                              elevation: 0,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            child: const Text('PROCEED TO CHECKOUT', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummaryRow(BuildContext context, String label, double amount, String currency, {bool isTotal = false}) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: isTotal ? 18 : 14,
                fontWeight: isTotal ? FontWeight.bold : FontWeight.w500,
                color: isTotal ? (isDark ? Colors.white : Colors.black) : (isDark ? Colors.grey[400] : Colors.grey[600]),
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            CurrencyFormatter.formatWithSymbol(
              amount,
              symbol: currency,
            ),
            style: TextStyle(
              fontSize: isTotal ? 20 : 15,
              fontWeight: isTotal ? FontWeight.bold : FontWeight.w600,
              color: isTotal ? theme.colorScheme.primary : (isDark ? Colors.white : Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  void _showPreview(BuildContext context) {
    final settings = context.read<SettingsBloc>().state.settings;
    final invoiceState = context.read<InvoiceBloc>().state;
    if (settings?.businessMode == 'school') {
      final assigned = invoiceState.customerName?.trim().isNotEmpty == true;
      if (!assigned) {
        // Dialog sits above the cart modal sheet (SnackBar would paint behind it).
        showDialog<void>(
          context: context,
          useRootNavigator: true,
          builder: (ctx) => AlertDialog(
            icon: Icon(Icons.person_outline,
                color: Colors.orange.shade800, size: 36),
            title: const Text('Who is this bill for?'),
            content: const Text(
              'Assign a roster student or add an external customer/student before checkout so the receipt has their details.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('OK'),
              ),
            ],
          ),
        );
        return;
      }
    }
    showDialog(
      context: context,
      builder: (_) =>
          InvoicePreviewDialog(invoiceBloc: context.read<InvoiceBloc>()),
    );
  }

  Widget _buildSchoolAssigneeSection(
    BuildContext context,
    InvoiceState state,
    AppSettings? settings,
  ) {
    final hasAssignee = state.customerName?.trim().isNotEmpty == true;
    final isRosterStudent = state.studentId != null;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (hasAssignee)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: theme.colorScheme.primary.withOpacity(0.2),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isRosterStudent ? Icons.school_outlined : Icons.person_add_alt_1,
                  color: theme.colorScheme.primary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isRosterStudent
                            ? 'Student (roster)'
                            : 'External customer/student',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.primary,
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        state.customerName!,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      if (state.customerPhone?.isNotEmpty == true)
                        Text(
                          state.customerPhone!,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey[400] : Colors.grey[700],
                          ),
                        ),
                      if (!isRosterStudent &&
                          state.customerAddress?.isNotEmpty == true)
                        Text(
                          state.customerAddress!,
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                      if (isRosterStudent &&
                          state.admissionNumber?.isNotEmpty == true)
                        Text(
                          'ID: ${state.admissionNumber}${state.className != null ? ' · ${state.className}' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            settings?.assignToCustomerLabel ?? 'Assign to Student',
            style: TextStyle(
              color: isRosterStudent ? (isDark ? Colors.white : Colors.black) : Colors.blue,
              fontWeight: isRosterStudent ? FontWeight.w600 : FontWeight.normal,
            ),
          ),
          subtitle: Text(
            isRosterStudent
                ? 'Tap to change student'
                : 'Pick from school roster',
            style: const TextStyle(fontSize: 11),
          ),
          leading: Icon(
            Icons.school_outlined,
            color: isRosterStudent ? theme.colorScheme.primary : Colors.grey,
          ),
          trailing: const Icon(Icons.chevron_right, size: 18),
          onTap: () => _showStudentPicker(context),
        ),
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          title: Text(
            settings?.assignExternalCustomerLabel ??
                'Add External Customer/Student',
            style: TextStyle(
              color: hasAssignee && !isRosterStudent ? (isDark ? Colors.white : Colors.black) : Colors.blue,
              fontWeight: hasAssignee && !isRosterStudent
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          ),
          subtitle: const Text(
            'First & last name, phone (email optional)',
            style: TextStyle(fontSize: 11),
          ),
          leading: Icon(
            Icons.person_add_alt_1,
            color: hasAssignee && !isRosterStudent
                ? theme.colorScheme.primary
                : Colors.grey,
          ),
          trailing: const Icon(Icons.edit, size: 16),
          onTap: () => _showExternalCustomerDialog(
            context,
            currentName: !isRosterStudent ? state.customerName : null,
            currentPhone: !isRosterStudent ? state.customerPhone : null,
            currentEmail: !isRosterStudent ? state.customerAddress : null,
          ),
        ),
      ],
    );
  }

  Widget _buildSchoolInfoTile(BuildContext context, InvoiceState state) {
    return BlocBuilder<SchoolBloc, SchoolState>(
      builder: (context, schoolState) {
        final activeYear = schoolState.activeYear;
        final activeTerm = schoolState.terms.where((t) => t.isActive).firstOrNull ?? schoolState.terms.firstOrNull;
        
        // Auto-update bloc if not set
        if (state.academicYearId == null && activeYear != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
             context.read<InvoiceBloc>().add(UpdateSchoolInfo(
               academicYearId: activeYear.id,
               termId: activeTerm?.id,
             ));
          });
        }

        return Column(
          children: [
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(activeYear != null ? 'Year: ${activeYear.name}' : 'No Active Year'),
              subtitle: Text(activeTerm != null ? 'Term: ${activeTerm.name}' : 'No Active Term'),
              leading: const Icon(Icons.calendar_today, size: 20),
              trailing: const Icon(Icons.settings, size: 16),
              onTap: () => _showSchoolSetupWarning(context),
            ),
          ],
        );
      },
    );
  }

  void _showSchoolSetupWarning(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Change academic year/term in Academic Setup.')),
    );
  }

  void _showDiscountDialog(BuildContext context, double currentPriceDiscount, DiscountType currentDiscountType) {
    final controller = TextEditingController(text: currentPriceDiscount > 0 ? (currentPriceDiscount % 1 == 0 ? currentPriceDiscount.toInt().toString() : currentPriceDiscount.toString()) : '');
    final invoiceBloc = context.read<InvoiceBloc>();
    final currency = context.read<SettingsBloc>().state.settings?.currency ?? '₦';
    
    // We need to track local state for the dialog
    DiscountType selectedType = currentDiscountType;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setState) {
          final theme = Theme.of(ctx);
          final isDark = theme.brightness == Brightness.dark;

          return AlertDialog(
            title: const Text('Apply Discount'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Toggle Button for Discount Type
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.grey[200],
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => selectedType = DiscountType.amount),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: selectedType == DiscountType.amount ? (isDark ? theme.cardColor : Colors.white) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: selectedType == DiscountType.amount ? [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)] : null,
                              ),
                              child: const Text('AMOUNT', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ),
                        Expanded(
                          child: InkWell(
                            onTap: () => setState(() => selectedType = DiscountType.percentage),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              decoration: BoxDecoration(
                                color: selectedType == DiscountType.percentage ? (isDark ? theme.cardColor : Colors.white) : Colors.transparent,
                                borderRadius: BorderRadius.circular(8),
                                boxShadow: selectedType == DiscountType.percentage ? [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 4)] : null,
                              ),
                              child: const Text('PERCENTAGE', textAlign: TextAlign.center, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  TextField(
                    controller: controller,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    autofocus: true,
                    decoration: InputDecoration(
                      labelText: selectedType == DiscountType.amount ? 'Discount Amount ($currency)' : 'Discount Percentage (%)',
                      border: const OutlineInputBorder(),
                      prefixText: selectedType == DiscountType.amount ? currency : null,
                      suffixText: selectedType == DiscountType.percentage ? '%' : null,
                    ),
                  ),
                  if (selectedType == DiscountType.percentage) ...[
                    const SizedBox(height: 8),
                    const Text('Enter percentage (0-100) to apply to subtotal + tax.', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
              if (currentPriceDiscount > 0)
                TextButton(
                  onPressed: () {
                    invoiceBloc.add(UpdateDiscount(0));
                    Navigator.pop(ctx);
                  },
                  child: const Text('REMOVE', style: TextStyle(color: Colors.red)),
                ),
              ElevatedButton(
                onPressed: () {
                  final discount = double.tryParse(controller.text.trim()) ?? 0;
                  final bill = invoiceBloc.state;
                  final cost = CurrencyFormatter.roundMoney(bill.subtotal + bill.tax);
                  if (invoiceBloc.calculationService.discountExceedsCost(
                    bill.subtotal,
                    bill.tax,
                    discount,
                    selectedType,
                  )) {
                    showDialog(
                      context: ctx,
                      builder: (alertContext) => AlertDialog(
                        title: const Text('Discount not allowed'),
                        content: Text(
                          'This discount is more than the actual cost of ${CurrencyFormatter.formatWithSymbol(cost, symbol: currency)}. The discount was not applied.',
                        ),
                        actions: [
                          ElevatedButton(
                            onPressed: () => Navigator.pop(alertContext),
                            child: const Text('OK'),
                          ),
                        ],
                      ),
                    );
                    return;
                  }
                  invoiceBloc.add(UpdateDiscount(discount, type: selectedType));
                  Navigator.pop(ctx);
                },
                child: const Text('APPLY'),
              ),
            ],
          );
        },
      ),
    );
  }
}


class _ServiceDetailsText extends StatelessWidget {
  final String serviceMeta;
  const _ServiceDetailsText({required this.serviceMeta});

  @override
  Widget build(BuildContext context) {
    try {
      final meta = jsonDecode(serviceMeta) as Map<String, dynamic>;
      final startStr = meta['startDate'];
      final endStr = meta['endDate'];
      
      if (startStr == null || endStr == null) return const SizedBox.shrink();
      
      final start = DateTime.parse(startStr);
      final end = DateTime.parse(endStr);
      
      return Text(
        '${_formatDate(start)} - ${_formatDate(end)}',
        style: const TextStyle(fontSize: 12, color: Colors.blueGrey, fontStyle: FontStyle.italic),
      );
    } catch (_) {
      return const SizedBox.shrink();
    }
  }
  
  String _formatDate(DateTime dt) {
    return dt.toString().substring(0, 16); // YYYY-MM-DD HH:MM
  }
}

void _showCustomerDialog(BuildContext context, String? currentName, String? currentPhone, String? currentAddress) {
  final settings = context.read<SettingsBloc>().state.settings;
  if (settings?.businessMode == 'school') {
    _showStudentPicker(context);
    return;
  }
  
  final formKey = GlobalKey<FormState>();
  final nameController = TextEditingController(text: currentName);
  final phoneController = TextEditingController(text: currentPhone);
  final addrController = TextEditingController(text: currentAddress);
  final invoiceBloc = context.read<InvoiceBloc>();
  String? selectedCustomerId = invoiceBloc.state.customerId;
  String? existingCustomerName;

  showDialog(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) => AlertDialog(
        title: Text(settings?.customerInfoLabel ?? 'Customer Information'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (selectedCustomerId != null)
                  Container(
                    padding: const EdgeInsets.all(8),
                    margin: const EdgeInsets.only(bottom: 12),
                    decoration: BoxDecoration(color: Colors.green.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle, color: Colors.green, size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            existingCustomerName != null ? 'Linked: $existingCustomerName' : 'Linked to Customer Profile',
                            style: const TextStyle(color: Colors.green, fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                        ),
                        InkWell(
                          onTap: () => setState(() {
                            selectedCustomerId = null;
                            existingCustomerName = null;
                          }),
                          child: const Icon(Icons.close, color: Colors.grey, size: 16),
                        ),
                      ],
                    ),
                  )
                else
                  TextButton.icon(
                    onPressed: () async {
                      final ServiceCustomer? customer = await _showCustomerPicker(context);
                      if (customer != null) {
                        setState(() {
                          selectedCustomerId = customer.id;
                          existingCustomerName = customer.name;
                          nameController.text = customer.name;
                          phoneController.text = customer.phone ?? '';
                          addrController.text = customer.address ?? '';
                        });
                      }
                    },
                    icon: const Icon(Icons.search),
                    label: const Text('Search Existing Customer'),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: settings?.customerNameLabel ?? 'Customer Name', 
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.person),
                  ),
                  autofocus: true,
                  validator: (val) {
                    final label = settings?.customerLabel.toLowerCase() ?? 'customer';
                    return (val == null || val.trim().isEmpty) ? 'Please enter $label name' : null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: phoneController,
                  decoration: InputDecoration(
                    labelText: settings?.customerPhoneLabel ?? 'Customer Phone', 
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.phone),
                    hintText: 'e.g. 08012345678',
                  ),
                  keyboardType: TextInputType.phone,
                  inputFormatters: PhoneNumberInput.formatters,
                  maxLength: PhoneNumberInput.maxDigits,
                  onChanged: (val) async {
                    final phone = val.trim();
                    if (phone.length >= 10 && selectedCustomerId == null) {
                      final repo = context.read<IServicesRepository>();
                      final existing = await repo.getCustomerByPhone(phone);
                      if (existing != null) {
                        setState(() {
                          selectedCustomerId = existing.id;
                          existingCustomerName = existing.name;
                          if (nameController.text.trim().isEmpty) {
                            nameController.text = existing.name;
                          }
                          if (addrController.text.trim().isEmpty && existing.address != null) {
                            addrController.text = existing.address!;
                          }
                        });
                      }
                    }
                  },
                  validator: (val) {
                    if (val == null || val.isEmpty) return 'Phone number required';
                    final digitsOnly = val.replaceAll(RegExp(r'\D'), '');
                    if (digitsOnly.length < 11 || digitsOnly.length > PhoneNumberInput.maxDigits) {
                      return 'Phone must be 11 to ${PhoneNumberInput.maxDigits} digits';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: addrController,
                  decoration: InputDecoration(
                    labelText: settings?.customerAddressLabel ?? 'Customer Address', 
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.location_on),
                  ),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          ElevatedButton(
            onPressed: () async {
              if (formKey.currentState?.validate() ?? false) {
                final phone = phoneController.text.trim();
                final name = nameController.text.trim();
                final addr = addrController.text.trim();

                String? finalCustId = selectedCustomerId;
                final repo = context.read<IServicesRepository>();
                if (finalCustId == null && phone.isNotEmpty) {
                  final existing = await repo.getCustomerByPhone(phone);
                  if (existing != null) {
                    finalCustId = existing.id;
                  } else {
                    try {
                      final created = await repo.createCustomer(
                        name: name,
                        phone: phone,
                        address: addr.isEmpty ? null : addr,
                      );
                      finalCustId = created.id;
                    } catch (_) {}
                  }
                }

                invoiceBloc.add(UpdateCustomerInfo(
                  name: name,
                  phone: phone,
                  address: addr.isEmpty ? null : addr,
                  customerId: finalCustId,
                ));
                Navigator.pop(ctx);
              }
            },
            child: const Text('SAVE'),
          ),
        ],
      ),
    ),
  );
}

Future<ServiceCustomer?> _showCustomerPicker(BuildContext context) async {
  final repo = context.read<IServicesRepository>();
  List<ServiceCustomer> customers = [];
  bool isLoading = true;
  String query = '';
  
  return showModalBottomSheet<ServiceCustomer>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) {
        if (isLoading && customers.isEmpty) {
          repo.getCustomers().then((list) {
            if (context.mounted) {
              setState(() {
                customers = list;
                isLoading = false;
              });
            }
          });
        }
        
        final filtered = customers.where((c) => 
          c.name.toLowerCase().contains(query) || 
          (c.phone != null && c.phone!.contains(query))
        ).toList();
        
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? theme.colorScheme.surface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.75,
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(color: isDark ? Colors.grey[700] : Colors.grey[300], borderRadius: BorderRadius.circular(2)),
              ),
              const Text('Select Customer', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              TextField(
                decoration: InputDecoration(
                  hintText: 'Search by name or phone...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.grey[100],
                ),
                onChanged: (val) => setState(() => query = val.toLowerCase()),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: isLoading 
                  ? const Center(child: CircularProgressIndicator())
                  : filtered.isEmpty
                    ? const Center(child: Text('No customers found.'))
                    : ListView.separated(
                        itemCount: filtered.length,
                        separatorBuilder: (_, __) => const Divider(height: 1),
                        itemBuilder: (context, index) {
                          final c = filtered[index];
                          return ListTile(
                            leading: CircleAvatar(
                              backgroundImage: c.image != null ? MemoryImage(c.image!) : null,
                              child: c.image == null ? Text(c.name[0].toUpperCase()) : null,
                            ),
                            title: Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold)),
                            subtitle: Text(c.phone ?? 'No phone'),
                            trailing: c.balance != 0 
                              ? Text(
                                  'Balance: ₦${c.balance.toStringAsFixed(2)}',
                                  style: TextStyle(color: c.balance > 0 ? Colors.red : Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                                )
                              : null,
                            onTap: () => Navigator.pop(ctx, c),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

void _showExternalCustomerDialog(
  BuildContext context, {
  String? currentName,
  String? currentPhone,
  String? currentEmail,
}) {
  final formKey = GlobalKey<FormState>();
  final parts = (currentName ?? '').trim().split(RegExp(r'\s+'));
  final firstController = TextEditingController(
    text: parts.isNotEmpty ? parts.first : '',
  );
  final lastController = TextEditingController(
    text: parts.length > 1 ? parts.sublist(1).join(' ') : '',
  );
  final phoneController = TextEditingController(text: currentPhone ?? '');
  final emailController = TextEditingController(text: currentEmail ?? '');
  final invoiceBloc = context.read<InvoiceBloc>();

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('External Customer / Student'),
      content: Form(
        key: formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Use this for walk-in or non-roster payers. Details appear on the receipt.',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(ctx).brightness == Brightness.dark ? Colors.grey[400] : Colors.black54,
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: firstController,
                decoration: const InputDecoration(
                  labelText: 'First Name *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.person_outline),
                ),
                textCapitalization: TextCapitalization.words,
                autofocus: true,
                validator: (val) =>
                    (val == null || val.trim().isEmpty) ? 'First name required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: lastController,
                decoration: const InputDecoration(
                  labelText: 'Last Name *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
                textCapitalization: TextCapitalization.words,
                validator: (val) =>
                    (val == null || val.trim().isEmpty) ? 'Last name required' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: phoneController,
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.phone),
                  hintText: 'e.g. 08012345678',
                ),
                keyboardType: TextInputType.phone,
                inputFormatters: PhoneNumberInput.formatters,
                maxLength: PhoneNumberInput.maxDigits,
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return 'Phone number required';
                  }
                  final digitsOnly = val.replaceAll(RegExp(r'\D'), '');
                  if (digitsOnly.length < 11 || digitsOnly.length > PhoneNumberInput.maxDigits) {
                    return 'Phone must be 11 to ${PhoneNumberInput.maxDigits} digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: emailController,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.email_outlined),
                ),
                keyboardType: TextInputType.emailAddress,
                validator: (val) {
                  final email = val?.trim() ?? '';
                  if (email.isEmpty) return null;
                  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                    return 'Enter a valid email';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('CANCEL'),
        ),
        ElevatedButton(
          onPressed: () {
            if (formKey.currentState?.validate() ?? false) {
              final first = firstController.text.trim();
              final last = lastController.text.trim();
              final email = emailController.text.trim();
              invoiceBloc.add(UpdateCustomerInfo(
                name: '$first $last',
                phone: phoneController.text.trim(),
                address: email.isEmpty ? null : email,
                clearSchoolLink: true,
              ));
              Navigator.pop(ctx);
            }
          },
          child: const Text('SAVE'),
        ),
      ],
    ),
  );
}

void _showStudentPicker(BuildContext context) {
  final settings = context.read<SettingsBloc>().state.settings;
  final invoiceBloc = context.read<InvoiceBloc>();
  int? selectedClassId;
  String studentSearchQuery = '';

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) => StatefulBuilder(
      builder: (context, setState) {
        final theme = Theme.of(context);
        final isDark = theme.brightness == Brightness.dark;

        return Container(
          decoration: BoxDecoration(
            color: isDark ? theme.colorScheme.surface : Colors.white,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          padding: const EdgeInsets.all(16),
          height: MediaQuery.of(context).size.height * 0.85,
          child: Column(
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[700] : Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Text('Select ${settings?.customerLabel ?? "Customer"}', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              
              // Search Bar for Students
              TextField(
                decoration: InputDecoration(
                  hintText: 'Search by name or admission number...',
                  prefixIcon: const Icon(Icons.search),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: isDark ? theme.colorScheme.surfaceContainerHighest : Colors.grey[100],
                ),
                onChanged: (val) => setState(() => studentSearchQuery = val.toLowerCase()),
              ),
            const SizedBox(height: 12),

            // Class Filter
            BlocBuilder<SchoolBloc, SchoolState>(
              builder: (context, state) {
                return SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      FilterChip(
                        label: const Text('All Classes'),
                        selected: selectedClassId == null,
                        onSelected: (selected) => setState(() => selectedClassId = null),
                      ),
                      const SizedBox(width: 8),
                      ...state.classes.map((cls) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: FilterChip(
                          label: Text(cls.name),
                          selected: selectedClassId == cls.id,
                          onSelected: (selected) => setState(() => selectedClassId = selected ? cls.id : null),
                        ),
                      )),
                    ],
                  ),
                );
              },
            ),
            const Divider(),
            
            Expanded(
              child: BlocBuilder<SchoolBloc, SchoolState>(
                builder: (context, state) {
                  if (state.isLoading) return const InvifyLoadingIndicator(message: 'FETCHING STUDENT ROSTER...');
                  
                  var filteredStudents = state.students;
                  
                  // Filter by Class
                  if (selectedClassId != null) {
                    filteredStudents = filteredStudents.where((s) => s.classId == selectedClassId).toList();
                  }
                  
                  // Filter by Search Query
                  if (studentSearchQuery.isNotEmpty) {
                    filteredStudents = filteredStudents.where((s) => 
                      s.fullName.toLowerCase().contains(studentSearchQuery) || 
                      s.admissionNumber.toLowerCase().contains(studentSearchQuery)
                    ).toList();
                  }

                  if (filteredStudents.isEmpty) {
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.person_off_outlined, size: 64, color: Colors.grey[300]),
                          const SizedBox(height: 16),
                          Text(studentSearchQuery.isEmpty && selectedClassId == null 
                            ? 'No ${settings?.customersLabel.toLowerCase() ?? "customers"} found. Add them first.' 
                            : 'No students matching your filters.',
                            style: TextStyle(color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    );
                  }
                  
                  return ListView.separated(
                    itemCount: filteredStudents.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final student = filteredStudents[index];
                      final className = state.classes.where((c) => c.id == student.classId).firstOrNull?.name ?? 'No Class';
                      
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage: student.image != null ? MemoryImage(student.image!) : null,
                          child: student.image == null ? const Icon(Icons.person) : null,
                        ),
                        title: Text(student.fullName, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Text('ID: ${student.admissionNumber} | Class: $className'),
                        trailing: student.balance > 0 
                          ? Text(
                              'Debt: ${CurrencyFormatter.formatWithSymbol(student.balance, symbol: context.watch<SettingsBloc>().state.settings?.currency ?? '₦')}',
                              style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 12),
                            )
                          : null,
                        onTap: () {
                          invoiceBloc.add(UpdateCustomerInfo(
                            name: student.fullName,
                            phone: student.parentPhone,
                            address: null,
                          ));
                          final term = state.activeTerm;
                          final year = state.activeYear;

                          invoiceBloc.add(UpdateSchoolInfo(
                            studentId: student.id,
                            classId: student.classId,
                            termId: term?.id,
                            academicYearId: year?.id,
                            admissionNumber: student.admissionNumber,
                            className: className,
                            termName: term?.name,
                            academicYearName: year?.name,
                            studentImage: student.image,
                          ));
                          
                          // Carry Forward Logic
                          if (student.balance > 0) {
                            final debtLabel = settings?.businessMode == 'school' ? 'Previous Term Balance' : 'Outstanding Balance';
                            final hasBalanceItem = invoiceBloc.state.items.any((i) => i.item.name == debtLabel);
                            if (!hasBalanceItem) {
                              invoiceBloc.add(AddItemToInvoice(
                                Item(
                                  id: -1, 
                                  name: debtLabel,
                                  price: student.balance,
                                  category: ItemCategory.service,
                                  type: 'service',
                                  stockQty: 0,
                                ),
                                1,
                              ));
                            }
                          }
                          Navigator.pop(ctx);
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      );
    },
  ),
);
}

AddItemToInvoice _uomAwareQtyDelta(InvoiceItem item, int sellingDelta) {
  final step = item.hasUomSnapshot ? item.baseUnitsPerSelling : 1;
  return AddItemToInvoice(
    item.item,
    sellingDelta * step,
    serviceMeta: item.serviceMeta,
    unitPrice: item.unitPrice,
    sellingUnitId: item.sellingUnitId,
    sellingUnitAbbr: item.sellingUnitAbbr,
    sellingUnitName: item.sellingUnitName,
    baseUnitAbbr: item.baseUnitAbbr,
    conversionToBase: item.conversionToBase,
    displaySellingUnitPrice: item.displaySellingUnitPrice,
    enteredSellingQtyDelta: item.hasUomSnapshot ? sellingDelta : null,
  );
}

void _showQuantityDialog(BuildContext context, InvoiceItem item) {
  final isUom = item.hasUomSnapshot;
  final controller = TextEditingController(
    text: (isUom ? (item.enteredSellingQty ?? 1) : item.quantity).toString(),
  );
  final invoiceBloc = context.read<InvoiceBloc>();
  final unitLabel = isUom ? (item.sellingUnitAbbr ?? 'unit') : 'qty';

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Update Quantity: ${item.item.name}'),
      content: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        autofocus: true,
        decoration: InputDecoration(
          labelText: 'Quantity ($unitLabel)',
          border: const OutlineInputBorder(),
          helperText: isUom
              ? 'Selling units. Stock uses ${item.baseUnitAbbr ?? 'base'} (= ×${item.conversionToBase ?? '1'}).'
              : null,
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
        ElevatedButton(
          onPressed: () {
            final newQty = int.tryParse(controller.text);
            if (newQty != null && newQty > 0) {
              if (isUom) {
                final currentSell = item.enteredSellingQty ?? 1;
                final diffSell = newQty - currentSell;
                if (diffSell != 0) {
                  invoiceBloc.add(_uomAwareQtyDelta(item, diffSell));
                }
              } else {
                final diff = newQty - item.quantity;
                invoiceBloc.add(AddItemToInvoice(item.item, diff, serviceMeta: item.serviceMeta));
              }
            } else if (newQty == 0) {
              invoiceBloc.add(RemoveItemFromInvoice(item.item));
            }
            Navigator.pop(ctx);
          },
          child: const Text('UPDATE'),
        ),
      ],
    ),
  );
}

void _showPrintPriceDialog(BuildContext context, InvoiceItem item, String currency) {
  final controller = TextEditingController(
    text: item.printPrice != null ? item.printPrice.toString() : item.unitPrice.toString(),
  );
  final invoiceBloc = context.read<InvoiceBloc>();

  showDialog(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Custom Receipt Price'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Enter the price you want to show ON THE RECEIPT for this item.'),
          const SizedBox(height: 16),
          TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            autofocus: true,
            decoration: InputDecoration(
              labelText: 'Receipt Price ($currency)',
              border: const OutlineInputBorder(),
              prefixText: currency,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Real Price: ${CurrencyFormatter.formatWithSymbol(item.unitPrice, symbol: currency)}',
            style: const TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
        if (item.printPrice != null)
          TextButton(
            onPressed: () {
              invoiceBloc.add(UpdateItemPrintPrice(item.item.id!, null));
              Navigator.pop(ctx);
            },
            child: const Text('RESET', style: TextStyle(color: Colors.red)),
          ),
        ElevatedButton(
          onPressed: () {
            final newPrice = double.tryParse(controller.text);
            if (newPrice != null) {
              invoiceBloc.add(UpdateItemPrintPrice(item.item.id!, newPrice));
            }
            Navigator.pop(ctx);
          },
          child: const Text('SET PRICE'),
        ),
      ],
    ),
  );
}
