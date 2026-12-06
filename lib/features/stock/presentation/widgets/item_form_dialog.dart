import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:collection/collection.dart';
import 'package:get_it/get_it.dart';
import 'package:image_picker/image_picker.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../core/services/finance_api_client.dart';
import '../../../../core/utils/app_config.dart';
import '../../../../core/utils/validators.dart';
import '../../domain/entities/item.dart';
import '../../domain/entities/category.dart';
import '../../data/datasources/app_database.dart';
import '../../data/uom/product_uom_local_repository.dart';
import '../../data/uom/uom_local_data_source.dart';
import '../../data/uom/uom_remote_data_source.dart';
import '../../data/uom/uom_repository_impl.dart';
import '../../domain/uom/product_uom_entities.dart';
import '../../domain/uom/product_uom_validator.dart';
import '../../domain/uom/uom_repository.dart';
import '../bloc/stock_bloc.dart';
import '../bloc/stock_state.dart';
import '../uom/product_uom_form_section.dart';
import '../../../settings/presentation/bloc/settings_bloc.dart';
import '../../../settings/presentation/bloc/settings_state.dart';
import '../../../settings/domain/entities/settings.dart';
import '../../../settings/domain/services/security_service.dart';
import '../../../../core/utils/terminology.dart';
import '../../../../core/widgets/barcode_scanner_dialog.dart';
import '../../../dashboard/presentation/pages/dashboard_page.dart';

class ItemFormDialog extends StatefulWidget {
  final Item? item;
  final StockBloc stockBloc;

  const ItemFormDialog({super.key, this.item, required this.stockBloc});

  @override
  State<ItemFormDialog> createState() => _ItemFormDialogState();
}

class _ItemFormDialogState extends State<ItemFormDialog> {
  var _formKey = GlobalKey<FormState>();
  int _formGeneration = 0;
  late String _name;
  final _priceController = TextEditingController();
  final _costPriceController = TextEditingController();
  final _barcodeController = TextEditingController();
  late int _stockQty;
  ItemCategory _legacyCategory = ItemCategory.drink; // Fallback
  int? _selectedCategoryId;
  Uint8List? _imageBytes;
  late double _minStockLevel;
  
  // Phase 3: Service Billing
  String _type = 'product';
  String? _billingType;
  String? _serviceCategory; 
  late String _businessMode;
  bool _saveSubmitted = false;

  // UOM F2
  final _uomSectionKey = GlobalKey<ProductUomFormSectionState>();
  ProductUomProfileDraft? _uomDraft;
  ProductUomProfileDraft? _loadedUomProfile;
  late final UomRepository _uomRepository;
  late final ProductUomLocalRepository _productUomRepository;
  String _tenantId = 'unknown';
  bool _uomEnabled = false;
  bool _uomReady = false;

  @override
  void initState() {
    super.initState();
    _name = widget.item?.name ?? '';
    _priceController.text = widget.item == null ? '0' : (widget.item!.price % 1 == 0 ? widget.item!.price.toInt().toString() : widget.item!.price.toString());
    if (widget.item == null) {
      final mode = context.read<SettingsBloc>().state.settings?.businessMode;
      _costPriceController.text = mode == 'school' ? '' : '0';
    } else if (widget.item!.costPrice == 0) {
      final mode = widget.item!.businessMode;
      _costPriceController.text = mode == 'school' ? '' : '0';
    } else {
      _costPriceController.text = widget.item!.costPrice % 1 == 0
          ? widget.item!.costPrice.toInt().toString()
          : widget.item!.costPrice.toString();
    }
    _barcodeController.text = widget.item?.barcode ?? '';
    _stockQty = widget.item?.stockQty ?? 0;
    _legacyCategory = widget.item?.category ?? ItemCategory.drink;
    _selectedCategoryId = widget.item?.categoryId;
    _imageBytes = widget.item?.image;
    _minStockLevel = widget.item?.minStockQty ?? 0;
    
    // Initialize Phase 3 fields
    if (widget.item != null) {
      _type = widget.item!.type;
      _billingType = widget.item!.billingType;
      _serviceCategory = widget.item!.serviceCategory;
      _businessMode = widget.item!.businessMode;
    } else {
      final sState = context.read<SettingsBloc>().state;
      _businessMode = sState.settings?.businessMode ?? 'retail';
      if (_businessMode == 'school') {
        // Default to service for Schools
        _type = 'service';
        _billingType = 'fixed';
      }
    }

    final sl = GetIt.instance;
    final db = sl.isRegistered<AppDatabase>() ? sl<AppDatabase>() : AppDatabase();
    FinanceApiClient api;
    if (sl.isRegistered<FinanceApiClient>()) {
      api = sl<FinanceApiClient>();
    } else {
      api = FinanceApiClient(
        baseUrl: AppConfig.baseUrl,
        getToken: () => SecurityService().getOfflineToken(),
        getTenantId: () => SecurityService().getTenantId(),
      );
    }
    _uomRepository = UomRepositoryImpl.create(
      remote: UomRemoteDataSourceImpl(api),
      local: UomLocalDataSourceImpl(db),
    );
    _productUomRepository = ProductUomLocalRepository(db);
    _initTenantAndProfile();
    
    // Ensure categories are loaded
    final businessMode = context.read<SettingsBloc>().state.settings?.businessMode;
    widget.stockBloc.add(LoadCategories(businessMode: businessMode));
    widget.stockBloc.add(ResetStockStatus());
  }

  Future<void> _initTenantAndProfile() async {
    try {
      _tenantId = await SecurityService().getTenantId();
    } catch (_) {
      _tenantId = 'unknown';
    }
    if (widget.item?.id != null) {
      final profile = await _productUomRepository.getProfile(
        tenantId: _tenantId,
        itemId: widget.item!.id!,
      );
      if (!mounted) return;
      setState(() {
        _loadedUomProfile = profile;
        _uomDraft = profile;
        _uomEnabled = profile?.enabled == true;
        _uomReady = true;
      });
    } else if (mounted) {
      setState(() => _uomReady = true);
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _costPriceController.dispose();
    _barcodeController.dispose();
    super.dispose();
  }

  Future<void> _pickImageFrom(ImageSource source) async {
    try {
      if (kIsWeb) {
        FilePickerResult? result = await FilePicker.platform.pickFiles(
          type: FileType.image,
          allowMultiple: false,
        );
        if (result != null && result.files.isNotEmpty) {
          setState(() {
            _imageBytes = result.files.first.bytes;
          });
        }
        return;
      }

      final picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: source,
        maxWidth: 600,
        imageQuality: 85,
      );

      if (image != null) {
        final bytes = await image.readAsBytes();
        setState(() {
          _imageBytes = bytes;
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to pick image: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Access settings for Service Billing config
    final settingsState = context.read<SettingsBloc>().state;
    final isServiceBillingEnabled = settingsState.settings?.serviceBillingEnabled ?? false;
    final serviceTypes = settingsState.settings?.serviceTypes ?? [];

    final term = settingsState.settings!;

    return BlocListener<StockBloc, StockState>(
      bloc: widget.stockBloc,
      listenWhen: (previous, current) => previous.status != current.status,
      listener: (context, state) {
        if (state.status == StockStatus.success && _saveSubmitted) {
          _saveSubmitted = false;
          final savedName = _name;
          if (widget.item == null) {
            _showPostAddSuccessPrompt(context, savedName);
          } else {
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '${context.read<SettingsBloc>().state.settings!.productLabel} updated successfully.',
                ),
              ),
            );
          }
        }
        if (state.status == StockStatus.failure && state.error != null) {
          _saveSubmitted = false;
          showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Could not save'),
              content: Text(state.error!),
              actions: [
                TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
              ],
            ),
          );
        }
      },
      child: AlertDialog(
        title: Text(widget.item == null ? 'Add New ${term.productLabel}' : 'Edit ${term.productLabel}'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: KeyedSubtree(
            key: ValueKey('item-form-$_formGeneration'),
            child: _buildFormFields(context, settingsState, term, isServiceBillingEnabled, serviceTypes),
          ),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
        ElevatedButton(
          onPressed: _submit,
          child: BlocBuilder<StockBloc, StockState>(
            bloc: widget.stockBloc,
            builder: (context, state) {
              if (state.status == StockStatus.loading) {
                return const Text('SAVING...', style: TextStyle(fontWeight: FontWeight.bold));
              }
              return Text(widget.item == null ? 'ADD' : 'SAVE');
            },
          ),
        ),
      ],
      ),
    );
  }

  Widget _buildFormFields(
    BuildContext context,
    SettingsState settingsState,
    AppSettings term,
    bool isServiceBillingEnabled,
    List<String> serviceTypes,
  ) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
              // Image Picker
              GestureDetector(
                onTap: () => _pickImageFrom(ImageSource.gallery),
                child: Container(
                  height: 100,
                  width: 100,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.grey[400]!),
                    image: _imageBytes != null 
                        ? DecorationImage(image: MemoryImage(_imageBytes!), fit: BoxFit.cover)
                        : null,
                  ),
                  child: _imageBytes == null
                      ? const Icon(Icons.add_a_photo, color: Colors.grey)
                      : null,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickImageFrom(ImageSource.camera),
                      icon: const Icon(Icons.camera_alt_outlined, size: 18),
                      label: const Text('Take photo'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickImageFrom(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined, size: 18),
                      label: const Text('Gallery'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              
              if (isServiceBillingEnabled) ...[
                DropdownButtonFormField<String>(
                  value: _type,
                  decoration: InputDecoration(labelText: '${term.productLabel} Type'),
                  items: [
                    DropdownMenuItem(value: 'product', child: Text(term.productLabel)),
                    DropdownMenuItem(value: 'service', child: Text('Service')),
                  ],
                  onChanged: (val) {
                    setState(() {
                      _type = val!;
                      // Reset service fields if switched to product
                      if (_type == 'product') {
                        _billingType = null;
                        _serviceCategory = null;
                      }
                    });
                  },
                ),
                const SizedBox(height: 10),
              ],

              TextFormField(
                initialValue: _name,
                decoration: const InputDecoration(labelText: 'Item Name'),
                onSaved: (val) => _name = val ?? '',
                validator: (val) => InputValidator.validateNotEmpty(val, 'Item Name'),
              ),
              
              TextFormField(
                controller: _barcodeController,
                decoration: InputDecoration(
                  labelText: 'Barcode (Optional)',
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.qr_code_scanner),
                    onPressed: () async {
                      final result = await showDialog<String>(
                        context: context,
                        builder: (ctx) => const BarcodeScannerDialog(),
                      );
                      if (result != null && result.isNotEmpty) {
                        setState(() {
                          _barcodeController.text = result;
                        });
                      }
                    },
                  ),
                ),
              ),

              // Conditional Fields based on Type
              if (_type == 'product') ...[
                BlocBuilder<StockBloc, StockState>(
                  bloc: widget.stockBloc,
                  builder: (context, state) {
                    List<Category> categories = [];
                    if (state is StockLoaded) {
                      categories = state.categories;
                    }

                    if (categories.isNotEmpty) {
                      // Safety check: Ensure the selected ID exists in the loaded categories
                      final bool isValidId = _selectedCategoryId != null && 
                                           categories.any((c) => c.id == _selectedCategoryId);
                      
                      return DropdownButtonFormField<int>(
                        value: isValidId ? _selectedCategoryId : null,
                        decoration: InputDecoration(labelText: term.categoryLabel),
                        items: categories.map((cat) {
                          return DropdownMenuItem(value: cat.id, child: Text(cat.name));
                        }).toList(),
                        onChanged: (val) => setState(() => _selectedCategoryId = val),
                        validator: (val) => val == null ? 'Please select a category' : null,
                      );
                    } else {
                      return DropdownButtonFormField<ItemCategory>(
                        value: _legacyCategory,
                        decoration: InputDecoration(labelText: '${term.categoryLabel} (Legacy)'),
                        items: ItemCategory.values.map((cat) {
                          return DropdownMenuItem(value: cat, child: Text(cat.name.toUpperCase()));
                        }).toList(),
                        onChanged: (val) => setState(() => _legacyCategory = val!),
                      );
                    }
                  },
                ),
                
                if (_type == 'product' && !_uomEnabled) ...[
                  TextFormField(
                    initialValue: _stockQty.toString(),
                    decoration: const InputDecoration(labelText: 'Stock Quantity'),
                    keyboardType: TextInputType.number,
                    onSaved: (val) => _stockQty = int.tryParse(val ?? '0') ?? 0,
                    validator: (val) => InputValidator.validateNumber(val, 'Stock', allowDecimal: false),
                  ),
                  TextFormField(
                    initialValue: _minStockLevel % 1 == 0 ? _minStockLevel.toInt().toString() : _minStockLevel.toString(),
                    decoration: const InputDecoration(labelText: 'Min Stock Alert Level'),
                    keyboardType: TextInputType.number,
                    onSaved: (val) => _minStockLevel = double.tryParse(val ?? '0') ?? 0,
                    validator: (val) => InputValidator.validateNumber(val, 'Min Stock'),
                  ),
                ],
                if (_type == 'product' && _uomReady) ...[
                  const SizedBox(height: 8),
                  ProductUomFormSection(
                    key: _uomSectionKey,
                    tenantId: _tenantId,
                    uomRepository: _uomRepository,
                    initial: _loadedUomProfile,
                    basePriceText: _priceController.text,
                    onChanged: (draft) {
                      setState(() {
                        _uomDraft = draft;
                        _uomEnabled = draft.enabled;
                      });
                    },
                  ),
                ],
                ] else ...[
                // Service Fields
                BlocBuilder<StockBloc, StockState>(
                  bloc: widget.stockBloc,
                  builder: (context, state) {
                    return DropdownButtonFormField<String>(
                      value: _selectedCategoryId?.toString(),
                      decoration: InputDecoration(labelText: term.categoryLabel),
                      items: state.categories.map((c) => DropdownMenuItem(value: c.id.toString(), child: Text(c.name))).toList(),
                      onChanged: (val) {
                        setState(() {
                          _selectedCategoryId = int.tryParse(val ?? '');
                          _serviceCategory = state.categories.firstWhereOrNull((c) => c.id == _selectedCategoryId)?.name;
                        });
                      },
                      validator: (val) => val == null ? 'Select service category' : null,
                    );
                  },
                ),
                if (settingsState.settings?.businessMode != 'school')
                DropdownButtonFormField<String>(
                  value: _billingType,
                  decoration: const InputDecoration(labelText: 'Billing Type'),
                  items: const [
                    DropdownMenuItem(value: 'fixed', child: Text('Fixed Price')),
                    DropdownMenuItem(value: 'per_day', child: Text('Per Day (e.g. Hotel)')),
                    DropdownMenuItem(value: 'per_half_day', child: Text('Per Half Day')),
                    DropdownMenuItem(value: 'per_hour', child: Text('Per Hour (e.g. Lounge)')),
                  ],
                  onChanged: (val) => setState(() => _billingType = val),
                  validator: (val) => val == null ? 'Select billing type' : null,
                ),
              ],
              
              TextFormField(
                controller: _priceController,
                decoration: InputDecoration(labelText: '${term.sellingPriceLabel} / Rate'),
                keyboardType: TextInputType.number,
                validator: (val) => InputValidator.validateNumber(val, term.sellingPriceLabel),
              ),
              if (_type == 'product' || term.businessMode == 'school') ...[
                const SizedBox(height: 10),
                TextFormField(
                  controller: _costPriceController,
                  decoration: InputDecoration(
                    labelText: '${term.costPriceLabel} (Optional)',
                    hintText: term.businessMode == 'school' ? 'Leave blank if not used' : null,
                  ),
                  keyboardType: TextInputType.number,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty || val == '0' || val == '0.0') return null;
                    
                    final costErr = InputValidator.validateNumber(val, term.costPriceLabel);
                    if (costErr != null) return costErr;

                    final cost = double.tryParse(val) ?? 0.0;
                    final price = double.tryParse(_priceController.text) ?? 0.0;

                    if (cost > price) {
                      return '${term.costPriceLabel} cannot exceed ${term.sellingPriceLabel}';
                    }
                    return null;
                  },
                ),
              ],
            ],
    );
  }

  Future<void> _showPostAddSuccessPrompt(BuildContext context, String savedName) async {
    final settings = context.read<SettingsBloc>().state.settings!;
    final label = settings.productLabel;
    final labelLower = label.toLowerCase();

    final addMore = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('$label added successfully'),
        content: Text(
          'Your $labelLower "$savedName" was saved.\n\n'
          'Would you like to add another $labelLower before going to the dashboard?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('GO TO DASHBOARD'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ADD MORE'),
          ),
        ],
      ),
    );

    if (!mounted) return;

    if (addMore == true) {
      widget.stockBloc.add(ResetStockStatus());
      _resetFormForAnotherEntry(settings);
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    if (!mounted) return;
    Navigator.of(context).pushNamedAndRemoveUntil(
      DashboardPage.routeName,
      (route) => false,
    );
  }

  void _resetFormForAnotherEntry(AppSettings settings) {
    setState(() {
      _formKey = GlobalKey<FormState>();
      _formGeneration++;
      _name = '';
      _priceController.text = '0';
      _costPriceController.text = settings.businessMode == 'school' ? '' : '0';
      _barcodeController.clear();
      _stockQty = 0;
      _legacyCategory = ItemCategory.drink;
      _selectedCategoryId = null;
      _imageBytes = null;
      _minStockLevel = 0;
      _loadedUomProfile = null;
      _uomDraft = null;
      _uomEnabled = false;
      _businessMode = settings.businessMode;
      if (settings.businessMode == 'school') {
        _type = 'service';
        _billingType = 'fixed';
      } else {
        _type = 'product';
        _billingType = null;
        _serviceCategory = null;
      }
    });
  }

  void _submit() {
    if (_formKey.currentState!.validate()) {
      _formKey.currentState!.save();

      ProductUomProfileDraft? profile;
      if (_type == 'product') {
        profile = _uomSectionKey.currentState?.draft ?? _uomDraft;
        if (profile != null && profile.enabled) {
          final validation = ProductUomValidator.validate(profile);
          if (!validation.isValid) {
            // SnackBars render behind this AlertDialog and are effectively invisible.
            showDialog<void>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: const Text('Check Units of Measurement'),
                content: Text(validation.errors.join('\n')),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('OK')),
                ],
              ),
            );
            return;
          }
        }
      }

      _saveSubmitted = true;

      final price = double.tryParse(_priceController.text) ?? 0.0;
      final costPrice = double.tryParse(_costPriceController.text) ?? 0.0;

      // Legacy integer stock: unchanged for non-UOM; for UOM only write when whole (never round fractional).
      var stockQty = _type == 'service' ? 999999 : _stockQty;
      var minStock = _minStockLevel;
      if (_type == 'product' && profile != null && profile.enabled) {
        final legacy = profile.legacyIntegerStockOrNull();
        if (legacy != null) {
          stockQty = legacy;
        } else {
          // Keep existing integer stock; do not round fractional base qty into stock_qty.
          stockQty = widget.item?.stockQty ?? 0;
        }
        final minBase = profile.minStockQtyBase;
        if (minBase != null && minBase.isNotEmpty) {
          final wholeMin = int.tryParse(minBase);
          if (wholeMin != null) {
            minStock = wholeMin.toDouble();
          }
        }
      }

      final newItem = Item(
        id: widget.item?.id,
        name: _name,
        category: _legacyCategory, 
        categoryId: _selectedCategoryId,
        price: price,
        costPrice: costPrice,
        stockQty: stockQty,
        minStockQty: minStock,
        image: _imageBytes,
        type: _type,
        billingType: _billingType,
        serviceCategory: _serviceCategory,
        requiresTimeTracking: _billingType == 'per_day' || _billingType == 'per_hour' || _billingType == 'per_half_day',
        businessMode: _businessMode,
        barcode: _barcodeController.text.trim().isEmpty ? null : _barcodeController.text.trim(),
      );

      final uomPayload = (_type == 'product')
          ? (profile ?? ProductUomProfileDraft(tenantId: _tenantId, enabled: false))
          : null;

      if (widget.item == null) {
        widget.stockBloc.add(AddStockItem(newItem, uomProfile: uomPayload));
      } else {
        widget.stockBloc.add(UpdateStockItem(newItem, uomProfile: uomPayload));
      }
    }
  }
}
