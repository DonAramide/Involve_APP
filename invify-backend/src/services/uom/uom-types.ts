export type MeasurementCategory = {
  id: string;
  code: string;
  name: string;
  sort_order: number;
  dimension_family: string;
  is_system: boolean;
};

export type MeasurementUnit = {
  id: string;
  category_id: string;
  code: string;
  name: string;
  abbreviation: string;
  allows_fractional_default: boolean;
  default_precision: number;
  dimension_code: string;
  unit_type: 'discrete' | 'continuous';
  is_system: boolean;
  tenant_id: string | null;
  is_active: boolean;
};

export type TenantCategorySetting = {
  tenant_id: string;
  category_id: string;
  enabled: boolean;
  updated_at: string;
  updated_by: string | null;
};

export type TenantUnitSetting = {
  tenant_id: string;
  unit_id: string;
  enabled: boolean;
  display_name_override: string | null;
  abbreviation_override: string | null;
  allows_fractional: boolean | null;
  precision: number | null;
  updated_at: string;
  updated_by: string | null;
};

export type ResolvedCategory = MeasurementCategory & {
  enabled: boolean;
};

export type ResolvedUnit = MeasurementUnit & {
  enabled: boolean;
  display_name: string;
  display_abbreviation: string;
  allows_fractional: boolean;
  precision: number;
  category_code: string;
  category_name: string;
};

export type CreateCustomUnitInput = {
  category_id: string;
  name: string;
  abbreviation: string;
  code?: string;
  allows_fractional_default?: boolean;
  default_precision?: number;
  dimension_code?: string;
  unit_type?: 'discrete' | 'continuous';
};

export type PatchCategorySettingInput = {
  enabled: boolean;
};

export type PatchUnitSettingInput = {
  enabled?: boolean;
  display_name_override?: string | null;
  abbreviation_override?: string | null;
  allows_fractional?: boolean | null;
  precision?: number | null;
};

export class UomPersistenceError extends Error {
  status = 503;
  code = 'UOM_PERSISTENCE_UNAVAILABLE';
  constructor(message = 'UOM persistence is unavailable') {
    super(message);
  }
}
