import { supabaseAdmin } from '../../db/supabase';
import type { AsyncUomStore } from './uom-store';
import type {
  CreateCustomUnitInput,
  MeasurementCategory,
  MeasurementUnit,
  TenantCategorySetting,
  TenantUnitSetting,
} from './uom-types';
import { UomPersistenceError } from './uom-types';

function slugify(input: string): string {
  return String(input || '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 64);
}

function mapDbError(error: any): never {
  const msg = String(error?.message || error || 'unknown persistence error');
  const code = String(error?.code || '');
  // Missing relation / schema not migrated / network / auth
  if (
    code === '42P01' ||
    code === 'PGRST205' ||
    /relation .* does not exist/i.test(msg) ||
    /could not find the table/i.test(msg) ||
    /Failed to fetch/i.test(msg) ||
    /fetch failed/i.test(msg) ||
    /ECONNREFUSED/i.test(msg) ||
    /JWT/i.test(msg)
  ) {
    throw new UomPersistenceError(`UOM persistence is unavailable: ${msg}`);
  }
  throw Object.assign(new Error(msg), { status: 500, code: 'UOM_DB_ERROR', cause: error });
}

/** Live Postgres-backed UOM store. Never silently falls back to memory. */
export class SupabaseUomStore implements AsyncUomStore {
  async assertHealthy(): Promise<void> {
    try {
      const { error } = await supabaseAdmin.from('measurement_categories').select('id').limit(1);
      if (error) mapDbError(error);
    } catch (e: any) {
      if (e instanceof UomPersistenceError) throw e;
      throw new UomPersistenceError(`UOM persistence is unavailable: ${e?.message || e}`);
    }
  }

  async listCategories(): Promise<MeasurementCategory[]> {
    const { data, error } = await supabaseAdmin
      .from('measurement_categories')
      .select('*')
      .order('sort_order', { ascending: true });
    if (error) mapDbError(error);
    return (data || []) as MeasurementCategory[];
  }

  async listUnits(opts?: { includeInactive?: boolean; tenantId?: string }): Promise<MeasurementUnit[]> {
    let q = supabaseAdmin.from('measurement_units').select('*');
    if (!opts?.includeInactive) q = q.eq('is_active', true);
    const { data, error } = await q;
    if (error) mapDbError(error);
    const tenantId = opts?.tenantId;
    return ((data || []) as MeasurementUnit[])
      .filter((u) => {
        if (u.tenant_id == null) return true;
        return tenantId != null && u.tenant_id === tenantId;
      })
      .sort((a, b) => a.name.localeCompare(b.name));
  }

  async getCategory(id: string) {
    const { data, error } = await supabaseAdmin.from('measurement_categories').select('*').eq('id', id).maybeSingle();
    if (error) mapDbError(error);
    return (data || undefined) as MeasurementCategory | undefined;
  }

  async getUnit(id: string) {
    const { data, error } = await supabaseAdmin.from('measurement_units').select('*').eq('id', id).maybeSingle();
    if (error) mapDbError(error);
    return (data || undefined) as MeasurementUnit | undefined;
  }

  async getCategorySettings(tenantId: string) {
    const { data, error } = await supabaseAdmin
      .from('tenant_measurement_category_settings')
      .select('*')
      .eq('tenant_id', tenantId);
    if (error) mapDbError(error);
    return (data || []) as TenantCategorySetting[];
  }

  async getUnitSettings(tenantId: string) {
    const { data, error } = await supabaseAdmin
      .from('tenant_measurement_unit_settings')
      .select('*')
      .eq('tenant_id', tenantId);
    if (error) mapDbError(error);
    return (data || []) as TenantUnitSetting[];
  }

  async upsertCategorySetting(row: TenantCategorySetting) {
    const { data, error } = await supabaseAdmin
      .from('tenant_measurement_category_settings')
      .upsert(row, { onConflict: 'tenant_id,category_id' })
      .select()
      .single();
    if (error) mapDbError(error);
    return data as TenantCategorySetting;
  }

  async upsertUnitSetting(row: TenantUnitSetting) {
    const { data, error } = await supabaseAdmin
      .from('tenant_measurement_unit_settings')
      .upsert(row, { onConflict: 'tenant_id,unit_id' })
      .select()
      .single();
    if (error) mapDbError(error);
    return data as TenantUnitSetting;
  }

  async createCustomUnit(tenantId: string, input: CreateCustomUnitInput): Promise<MeasurementUnit> {
    const category = await this.getCategory(input.category_id);
    if (!category) throw Object.assign(new Error('Category not found'), { status: 404, code: 'UOM_CATEGORY_NOT_FOUND' });
    const code = slugify(input.code || input.name);
    const name = String(input.name || '').trim();
    const abbreviation = String(input.abbreviation || '').trim();
    if (!name || !abbreviation || !code) {
      throw Object.assign(new Error('name and abbreviation are required'), { status: 422, code: 'UOM_VALIDATION' });
    }
    const precision = input.default_precision ?? 0;
    if (!Number.isInteger(precision) || precision < 0 || precision > 6) {
      throw Object.assign(new Error('default_precision must be an integer 0..6'), {
        status: 422,
        code: 'UOM_VALIDATION',
      });
    }
    const row = {
      category_id: input.category_id,
      code,
      name,
      abbreviation,
      allows_fractional_default: input.allows_fractional_default === true,
      default_precision: precision,
      dimension_code: input.dimension_code || category.dimension_family,
      unit_type: input.unit_type || (input.allows_fractional_default ? 'continuous' : 'discrete'),
      is_system: false,
      tenant_id: tenantId,
      is_active: true,
    };
    const { data, error } = await supabaseAdmin.from('measurement_units').insert(row).select().single();
    if (error) {
      if (String(error.message || '').toLowerCase().includes('duplicate') || error.code === '23505') {
        throw Object.assign(new Error('Unit code already exists in this category'), {
          status: 409,
          code: 'UOM_UNIT_CODE_CONFLICT',
        });
      }
      mapDbError(error);
    }
    return data as MeasurementUnit;
  }

  async deactivateCustomUnit(tenantId: string, unitId: string): Promise<MeasurementUnit> {
    const unit = await this.getUnit(unitId);
    if (!unit || unit.tenant_id !== tenantId || unit.is_system) {
      throw Object.assign(new Error('Custom unit not found for tenant'), {
        status: 404,
        code: 'UOM_CUSTOM_UNIT_NOT_FOUND',
      });
    }
    const { data, error } = await supabaseAdmin
      .from('measurement_units')
      .update({ is_active: false, updated_at: new Date().toISOString() })
      .eq('id', unitId)
      .eq('tenant_id', tenantId)
      .eq('is_system', false)
      .select()
      .single();
    if (error) mapDbError(error);
    return data as MeasurementUnit;
  }
}
