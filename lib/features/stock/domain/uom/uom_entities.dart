import 'package:equatable/equatable.dart';

class UomCategory extends Equatable {
  final String id;
  final String code;
  final String name;
  final int sortOrder;
  final String dimensionFamily;
  final bool isSystem;
  final bool enabled;

  const UomCategory({
    required this.id,
    required this.code,
    required this.name,
    required this.sortOrder,
    required this.dimensionFamily,
    required this.isSystem,
    required this.enabled,
  });

  factory UomCategory.fromJson(Map<String, dynamic> json) {
    return UomCategory(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      sortOrder: (json['sort_order'] as num?)?.toInt() ?? 0,
      dimensionFamily: json['dimension_family']?.toString() ?? '',
      isSystem: json['is_system'] == true,
      enabled: json['enabled'] != false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'code': code,
        'name': name,
        'sort_order': sortOrder,
        'dimension_family': dimensionFamily,
        'is_system': isSystem,
        'enabled': enabled,
      };

  UomCategory copyWith({bool? enabled}) => UomCategory(
        id: id,
        code: code,
        name: name,
        sortOrder: sortOrder,
        dimensionFamily: dimensionFamily,
        isSystem: isSystem,
        enabled: enabled ?? this.enabled,
      );

  @override
  List<Object?> get props => [id, code, name, sortOrder, enabled];
}

class UomUnit extends Equatable {
  final String id;
  final String categoryId;
  final String code;
  final String name;
  final String abbreviation;
  final String displayName;
  final String displayAbbreviation;
  final bool enabled;
  final bool allowsFractional;
  final int precision;
  final String dimensionCode;
  final String unitType;
  final bool isSystem;
  final String? tenantId;
  final bool isActive;
  final String categoryCode;
  final String categoryName;

  const UomUnit({
    required this.id,
    required this.categoryId,
    required this.code,
    required this.name,
    required this.abbreviation,
    required this.displayName,
    required this.displayAbbreviation,
    required this.enabled,
    required this.allowsFractional,
    required this.precision,
    required this.dimensionCode,
    required this.unitType,
    required this.isSystem,
    required this.tenantId,
    required this.isActive,
    required this.categoryCode,
    required this.categoryName,
  });

  factory UomUnit.fromJson(Map<String, dynamic> json) {
    return UomUnit(
      id: json['id']?.toString() ?? '',
      categoryId: json['category_id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      abbreviation: json['abbreviation']?.toString() ?? '',
      displayName: json['display_name']?.toString() ?? json['name']?.toString() ?? '',
      displayAbbreviation:
          json['display_abbreviation']?.toString() ?? json['abbreviation']?.toString() ?? '',
      enabled: json['enabled'] != false,
      allowsFractional: json['allows_fractional'] == true,
      precision: (json['precision'] as num?)?.toInt() ?? 0,
      dimensionCode: json['dimension_code']?.toString() ?? '',
      unitType: json['unit_type']?.toString() ?? 'discrete',
      isSystem: json['is_system'] == true,
      tenantId: json['tenant_id']?.toString(),
      isActive: json['is_active'] != false,
      categoryCode: json['category_code']?.toString() ?? '',
      categoryName: json['category_name']?.toString() ?? '',
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'category_id': categoryId,
        'code': code,
        'name': name,
        'abbreviation': abbreviation,
        'display_name': displayName,
        'display_abbreviation': displayAbbreviation,
        'enabled': enabled,
        'allows_fractional': allowsFractional,
        'precision': precision,
        'dimension_code': dimensionCode,
        'unit_type': unitType,
        'is_system': isSystem,
        'tenant_id': tenantId,
        'is_active': isActive,
        'category_code': categoryCode,
        'category_name': categoryName,
      };

  @override
  List<Object?> get props => [id, code, enabled, allowsFractional, precision, displayName];
}

class UomSettingsSnapshot extends Equatable {
  final String tenantId;
  final List<UomCategory> categories;
  final List<UomUnit> units;
  final DateTime? fetchedAt;
  final bool fromCache;
  final bool isOffline;
  final int seedCategoryCount;
  final int seedUnitCount;

  const UomSettingsSnapshot({
    required this.tenantId,
    required this.categories,
    required this.units,
    required this.fetchedAt,
    required this.fromCache,
    required this.isOffline,
    this.seedCategoryCount = 0,
    this.seedUnitCount = 0,
  });

  bool get isEmpty => categories.isEmpty && units.isEmpty;

  List<UomUnit> unitsForCategory(String categoryId) =>
      units.where((u) => u.categoryId == categoryId).toList();

  @override
  List<Object?> get props => [tenantId, categories, units, fetchedAt, fromCache, isOffline];
}

class UomAccessPolicy {
  /// Mutate settings: ADMIN (and FINANCE treated as privileged inventory admin).
  static bool canManage({required String? staffRole, required bool systemPasswordVerified}) {
    if (!systemPasswordVerified) return false;
    final role = (staffRole ?? '').toUpperCase();
    if (role.isEmpty) {
      // Password gate alone (same pattern as Manage Categories) when staff role unknown.
      return true;
    }
    return role == 'ADMIN' || role == 'FINANCE';
  }

  static bool canView({required bool systemPasswordVerified}) => systemPasswordVerified;
}
