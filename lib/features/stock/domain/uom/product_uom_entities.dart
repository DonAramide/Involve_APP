import 'package:equatable/equatable.dart';
import 'package:involve_app/features/stock/domain/uom/decimal_qty.dart';

enum ProductUomSyncState {
  /// Local only — Phase B cloud API not available / not yet pushed.
  pendingCloud,
  /// Reserved for future Phase B acknowledgement.
  synced,
  /// Local conflict / rejected (future).
  error,
}

class ProductSellingUnitDraft extends Equatable {
  final String? localId;
  final String unitId;
  final String unitCode;
  final String unitName;
  final String unitAbbreviation;
  final String dimensionCode;
  /// Product-specific: how many base units in 1 selling unit (TEXT decimal).
  final String conversionToBase;
  final bool allowsFractional;
  final int precision;
  final String? minSellQty;
  /// Optional price override for this selling unit (decimal string, 2 dp money).
  final String? unitPriceOverride;
  final int sortOrder;
  final bool isActive;

  const ProductSellingUnitDraft({
    this.localId,
    required this.unitId,
    required this.unitCode,
    required this.unitName,
    required this.unitAbbreviation,
    required this.dimensionCode,
    required this.conversionToBase,
    this.allowsFractional = false,
    this.precision = 0,
    this.minSellQty,
    this.unitPriceOverride,
    this.sortOrder = 0,
    this.isActive = true,
  });

  DecimalQty get conversionQty => DecimalQty.parse(conversionToBase);

  String conversionHint({required String baseAbbreviation}) =>
      '1 $unitAbbreviation = $conversionToBase $baseAbbreviation (this product)';

  ProductSellingUnitDraft copyWith({
    String? conversionToBase,
    bool? allowsFractional,
    int? precision,
    String? minSellQty,
    String? unitPriceOverride,
    bool clearPriceOverride = false,
    int? sortOrder,
    bool? isActive,
  }) {
    return ProductSellingUnitDraft(
      localId: localId,
      unitId: unitId,
      unitCode: unitCode,
      unitName: unitName,
      unitAbbreviation: unitAbbreviation,
      dimensionCode: dimensionCode,
      conversionToBase: conversionToBase ?? this.conversionToBase,
      allowsFractional: allowsFractional ?? this.allowsFractional,
      precision: precision ?? this.precision,
      minSellQty: minSellQty ?? this.minSellQty,
      unitPriceOverride: clearPriceOverride ? null : (unitPriceOverride ?? this.unitPriceOverride),
      sortOrder: sortOrder ?? this.sortOrder,
      isActive: isActive ?? this.isActive,
    );
  }

  @override
  List<Object?> get props => [
        unitId,
        conversionToBase,
        allowsFractional,
        precision,
        minSellQty,
        unitPriceOverride,
        isActive,
      ];
}

class ProductUomProfileDraft extends Equatable {
  final int? itemId;
  final String tenantId;
  final bool enabled;
  final String? categoryId;
  final String? categoryCode;
  final String? categoryName;
  final String? categoryDimensionFamily;
  final String? baseUnitId;
  final String? baseUnitCode;
  final String? baseUnitName;
  final String? baseUnitAbbreviation;
  final String? baseDimensionCode;
  /// Opening/current stock in base unit (exact decimal string). Null if unused.
  final String? stockQtyBase;
  final String? minStockQtyBase;
  final bool allowsFractionalSelling;
  final String? minSellQty;
  final int precision;
  final List<ProductSellingUnitDraft> sellingUnits;
  final int profileVersion;
  final ProductUomSyncState syncState;
  final DateTime? updatedAt;
  final String? note;

  const ProductUomProfileDraft({
    this.itemId,
    required this.tenantId,
    this.enabled = false,
    this.categoryId,
    this.categoryCode,
    this.categoryName,
    this.categoryDimensionFamily,
    this.baseUnitId,
    this.baseUnitCode,
    this.baseUnitName,
    this.baseUnitAbbreviation,
    this.baseDimensionCode,
    this.stockQtyBase,
    this.minStockQtyBase,
    this.allowsFractionalSelling = false,
    this.minSellQty,
    this.precision = 0,
    this.sellingUnits = const [],
    this.profileVersion = 1,
    this.syncState = ProductUomSyncState.pendingCloud,
    this.updatedAt,
    this.note,
  });

  bool get isPendingCloud => syncState == ProductUomSyncState.pendingCloud;

  /// True when fractional stock/selling is configured — legacy integer TX paths must not invent fractions.
  bool get blocksLegacyFractionalTransactions =>
      enabled && (allowsFractionalSelling || !_stockIsLegacyCompatible);

  bool get _stockIsLegacyCompatible {
    if (stockQtyBase == null || stockQtyBase!.isEmpty) return true;
    final q = DecimalQty.tryParse(stockQtyBase);
    return q != null && q.isWhole && !q.isNegative;
  }

  /// Integer stock for legacy `items.stock_qty` when safely whole; otherwise null (caller must not round).
  int? legacyIntegerStockOrNull() {
    if (!enabled || stockQtyBase == null) return null;
    final q = DecimalQty.tryParse(stockQtyBase!);
    return q?.toNonNegativeIntOrNull();
  }

  ProductUomProfileDraft copyWith({
    int? itemId,
    bool? enabled,
    String? categoryId,
    String? categoryCode,
    String? categoryName,
    String? categoryDimensionFamily,
    String? baseUnitId,
    String? baseUnitCode,
    String? baseUnitName,
    String? baseUnitAbbreviation,
    String? baseDimensionCode,
    String? stockQtyBase,
    String? minStockQtyBase,
    bool? allowsFractionalSelling,
    String? minSellQty,
    int? precision,
    List<ProductSellingUnitDraft>? sellingUnits,
    int? profileVersion,
    ProductUomSyncState? syncState,
    DateTime? updatedAt,
    String? note,
    bool clearCategory = false,
    bool clearBase = false,
  }) {
    return ProductUomProfileDraft(
      itemId: itemId ?? this.itemId,
      tenantId: tenantId,
      enabled: enabled ?? this.enabled,
      categoryId: clearCategory ? categoryId : (categoryId ?? this.categoryId),
      categoryCode: clearCategory ? categoryCode : (categoryCode ?? this.categoryCode),
      categoryName: clearCategory ? categoryName : (categoryName ?? this.categoryName),
      categoryDimensionFamily: clearCategory
          ? categoryDimensionFamily
          : (categoryDimensionFamily ?? this.categoryDimensionFamily),
      baseUnitId: clearBase || clearCategory ? baseUnitId : (baseUnitId ?? this.baseUnitId),
      baseUnitCode: clearBase || clearCategory ? baseUnitCode : (baseUnitCode ?? this.baseUnitCode),
      baseUnitName: clearBase || clearCategory ? baseUnitName : (baseUnitName ?? this.baseUnitName),
      baseUnitAbbreviation: clearBase || clearCategory
          ? baseUnitAbbreviation
          : (baseUnitAbbreviation ?? this.baseUnitAbbreviation),
      baseDimensionCode: clearBase || clearCategory
          ? baseDimensionCode
          : (baseDimensionCode ?? this.baseDimensionCode),
      stockQtyBase: stockQtyBase ?? this.stockQtyBase,
      minStockQtyBase: minStockQtyBase ?? this.minStockQtyBase,
      allowsFractionalSelling: allowsFractionalSelling ?? this.allowsFractionalSelling,
      minSellQty: minSellQty ?? this.minSellQty,
      precision: precision ?? this.precision,
      sellingUnits: clearCategory ? (sellingUnits ?? const []) : (sellingUnits ?? this.sellingUnits),
      profileVersion: profileVersion ?? this.profileVersion,
      syncState: syncState ?? this.syncState,
      updatedAt: updatedAt ?? this.updatedAt,
      note: note ?? this.note,
    );
  }

  @override
  List<Object?> get props => [
        itemId,
        tenantId,
        enabled,
        categoryId,
        baseUnitId,
        stockQtyBase,
        sellingUnits,
        syncState,
        allowsFractionalSelling,
        precision,
      ];
}
