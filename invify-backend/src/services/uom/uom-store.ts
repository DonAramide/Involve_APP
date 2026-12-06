import { randomUUID } from 'crypto';
import { assertSeedIntegrity, UOM_SEED_CATEGORIES, UOM_SEED_UNITS } from './uom-seed';
import type {
  CreateCustomUnitInput,
  MeasurementCategory,
  MeasurementUnit,
  TenantCategorySetting,
  TenantUnitSetting,
} from './uom-types';

export interface AsyncUomStore {
  listCategories(): Promise<MeasurementCategory[]>;
  listUnits(opts?: { includeInactive?: boolean; tenantId?: string }): Promise<MeasurementUnit[]>;
  getCategory(id: string): Promise<MeasurementCategory | undefined>;
  getUnit(id: string): Promise<MeasurementUnit | undefined>;
  getCategorySettings(tenantId: string): Promise<TenantCategorySetting[]>;
  getUnitSettings(tenantId: string): Promise<TenantUnitSetting[]>;
  upsertCategorySetting(row: TenantCategorySetting): Promise<TenantCategorySetting>;
  upsertUnitSetting(row: TenantUnitSetting): Promise<TenantUnitSetting>;
  createCustomUnit(tenantId: string, input: CreateCustomUnitInput): Promise<MeasurementUnit>;
  deactivateCustomUnit(tenantId: string, unitId: string): Promise<MeasurementUnit>;
  /** Health probe — must throw UomPersistenceError / Error if persistence is down */
  assertHealthy(): Promise<void>;
}

function slugify(input: string): string {
  return String(input || '')
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '_')
    .replace(/^_+|_+$/g, '')
    .slice(0, 64);
}

/** In-memory store for unit tests only — not used by live controller. */
export class MemoryUomStore implements AsyncUomStore {
  categories = new Map<string, MeasurementCategory>();
  units = new Map<string, MeasurementUnit>();
  categorySettings = new Map<string, TenantCategorySetting>();
  unitSettings = new Map<string, TenantUnitSetting>();
  private healthy = true;

  constructor() {
    assertSeedIntegrity();
    const catIds = new Map<string, string>();
    for (const c of UOM_SEED_CATEGORIES) {
      const id = randomUUID();
      catIds.set(c.code, id);
      this.categories.set(id, {
        id,
        code: c.code,
        name: c.name,
        sort_order: c.sort_order,
        dimension_family: c.dimension_family,
        is_system: true,
      });
    }
    for (const u of UOM_SEED_UNITS) {
      const category_id = catIds.get(u.category_code)!;
      const id = randomUUID();
      this.units.set(id, {
        id,
        category_id,
        code: u.code,
        name: u.name,
        abbreviation: u.abbreviation,
        allows_fractional_default: u.allows_fractional_default,
        default_precision: u.default_precision,
        dimension_code: u.dimension_code,
        unit_type: u.unit_type,
        is_system: true,
        tenant_id: null,
        is_active: true,
      });
    }
  }

  setHealthy(value: boolean) {
    this.healthy = value;
  }

  async assertHealthy(): Promise<void> {
    if (!this.healthy) {
      const { UomPersistenceError } = await import('./uom-types');
      throw new UomPersistenceError('UOM persistence is unavailable');
    }
  }

  async listCategories() {
    await this.assertHealthy();
    return [...this.categories.values()].sort((a, b) => a.sort_order - b.sort_order);
  }

  async listUnits(opts?: { includeInactive?: boolean; tenantId?: string }) {
    await this.assertHealthy();
    const includeInactive = opts?.includeInactive === true;
    const tenantId = opts?.tenantId;
    return [...this.units.values()]
      .filter((u) => {
        if (!includeInactive && !u.is_active) return false;
        if (u.tenant_id == null) return true;
        return tenantId != null && u.tenant_id === tenantId;
      })
      .sort((a, b) => a.name.localeCompare(b.name));
  }

  async getCategory(id: string) {
    await this.assertHealthy();
    return this.categories.get(id);
  }

  async getUnit(id: string) {
    await this.assertHealthy();
    return this.units.get(id);
  }

  async getCategorySettings(tenantId: string) {
    await this.assertHealthy();
    return [...this.categorySettings.values()].filter((r) => r.tenant_id === tenantId);
  }

  async getUnitSettings(tenantId: string) {
    await this.assertHealthy();
    return [...this.unitSettings.values()].filter((r) => r.tenant_id === tenantId);
  }

  async upsertCategorySetting(row: TenantCategorySetting) {
    await this.assertHealthy();
    this.categorySettings.set(`${row.tenant_id}:${row.category_id}`, row);
    return row;
  }

  async upsertUnitSetting(row: TenantUnitSetting) {
    await this.assertHealthy();
    this.unitSettings.set(`${row.tenant_id}:${row.unit_id}`, row);
    return row;
  }

  async createCustomUnit(tenantId: string, input: CreateCustomUnitInput) {
    await this.assertHealthy();
    const category = this.categories.get(input.category_id);
    if (!category) throw Object.assign(new Error('Category not found'), { status: 404, code: 'UOM_CATEGORY_NOT_FOUND' });
    const code = slugify(input.code || input.name);
    if (!code) throw Object.assign(new Error('Invalid unit code'), { status: 422, code: 'UOM_INVALID_CODE' });
    const clash = [...this.units.values()].find(
      (u) =>
        u.category_id === input.category_id &&
        u.code === code &&
        (u.tenant_id == null || u.tenant_id === tenantId),
    );
    if (clash) {
      throw Object.assign(new Error('Unit code already exists in this category'), {
        status: 409,
        code: 'UOM_UNIT_CODE_CONFLICT',
      });
    }
    const name = String(input.name || '').trim();
    const abbreviation = String(input.abbreviation || '').trim();
    if (!name || !abbreviation) {
      throw Object.assign(new Error('name and abbreviation are required'), { status: 422, code: 'UOM_VALIDATION' });
    }
    const precision = input.default_precision ?? 0;
    if (!Number.isInteger(precision) || precision < 0 || precision > 6) {
      throw Object.assign(new Error('default_precision must be an integer 0..6'), {
        status: 422,
        code: 'UOM_VALIDATION',
      });
    }
    const unit: MeasurementUnit = {
      id: randomUUID(),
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
    this.units.set(unit.id, unit);
    return unit;
  }

  async deactivateCustomUnit(tenantId: string, unitId: string) {
    await this.assertHealthy();
    const unit = this.units.get(unitId);
    if (!unit || unit.tenant_id !== tenantId || unit.is_system) {
      throw Object.assign(new Error('Custom unit not found for tenant'), {
        status: 404,
        code: 'UOM_CUSTOM_UNIT_NOT_FOUND',
      });
    }
    const next = { ...unit, is_active: false };
    this.units.set(unitId, next);
    return next;
  }
}
