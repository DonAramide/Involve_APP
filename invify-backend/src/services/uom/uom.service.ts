import {
  assertCatalogPermission,
  CatalogActor,
  CatalogForbiddenError,
  hasCatalogPermission,
} from '../../catalog/catalog-permissions';
import { AsyncUomStore, MemoryUomStore } from './uom-store';
import { SupabaseUomStore } from './supabase-uom-store';
import { assertSeedIntegrity } from './uom-seed';
import type {
  CreateCustomUnitInput,
  PatchCategorySettingInput,
  PatchUnitSettingInput,
  ResolvedCategory,
  ResolvedUnit,
} from './uom-types';
import { UomPersistenceError } from './uom-types';

/**
 * Phase A — measurement catalog + tenant settings only.
 * Live runtime must use SupabaseUomStore (no silent memory fallback).
 */
export class UomService {
  private static live: UomService | null = null;
  private static testOverride: UomService | null = null;

  constructor(private readonly store: AsyncUomStore) {}

  /** Live controller entry — Supabase only. */
  static getLive(): UomService {
    if (this.testOverride) return this.testOverride;
    if (!this.live) this.live = new UomService(new SupabaseUomStore());
    return this.live;
  }

  /** Tests only — inject memory or mock store. */
  static useForTests(svc: UomService | null) {
    this.testOverride = svc;
  }

  static createMemoryForTests() {
    return new UomService(new MemoryUomStore());
  }

  seedStats() {
    return assertSeedIntegrity();
  }

  private assertTenant(actor: CatalogActor | undefined, tenantId: string) {
    if (!actor?.tenantId || actor.tenantId !== tenantId) {
      throw new CatalogForbiddenError('tenant_scope');
    }
  }

  private assertManage(actor: CatalogActor | undefined) {
    assertCatalogPermission(actor, 'catalog.uom.manage');
  }

  private requireView(actor: CatalogActor | undefined) {
    if (!hasCatalogPermission(actor, 'catalog.view') && !hasCatalogPermission(actor, 'catalog.uom.manage')) {
      throw new CatalogForbiddenError('catalog.view');
    }
  }

  async getSettings(actor: CatalogActor | undefined, tenantId: string) {
    this.assertTenant(actor, tenantId);
    this.requireView(actor);
    await this.store.assertHealthy();

    const categories = await this.store.listCategories();
    const units = await this.store.listUnits({ includeInactive: true, tenantId });
    const catSettings = new Map((await this.store.getCategorySettings(tenantId)).map((s) => [s.category_id, s]));
    const unitSettings = new Map((await this.store.getUnitSettings(tenantId)).map((s) => [s.unit_id, s]));

    const resolvedCategories: ResolvedCategory[] = categories.map((c) => ({
      ...c,
      enabled: catSettings.get(c.id)?.enabled ?? true,
    }));

    const catById = new Map(categories.map((c) => [c.id, c]));
    const resolvedUnits: ResolvedUnit[] = units.map((u) => {
      const setting = unitSettings.get(u.id);
      const cat = catById.get(u.category_id)!;
      return {
        ...u,
        enabled: setting?.enabled ?? u.is_active,
        display_name: setting?.display_name_override || u.name,
        display_abbreviation: setting?.abbreviation_override || u.abbreviation,
        allows_fractional:
          setting?.allows_fractional == null ? u.allows_fractional_default : setting.allows_fractional,
        precision: setting?.precision == null ? u.default_precision : setting.precision,
        category_code: cat.code,
        category_name: cat.name,
      };
    });

    return {
      categories: resolvedCategories,
      units: resolvedUnits,
      seed: assertSeedIntegrity(),
      persistence: this.store instanceof SupabaseUomStore ? 'supabase' : 'test-memory',
    };
  }

  async listEnabledCategories(actor: CatalogActor | undefined, tenantId: string) {
    const { categories } = await this.getSettings(actor, tenantId);
    return categories.filter((c) => c.enabled);
  }

  async setCategoryEnabled(
    actor: CatalogActor | undefined,
    tenantId: string,
    categoryId: string,
    input: PatchCategorySettingInput,
  ) {
    this.assertTenant(actor, tenantId);
    this.assertManage(actor);
    await this.store.assertHealthy();
    const category = await this.store.getCategory(categoryId);
    if (!category) {
      throw Object.assign(new Error('Category not found'), { status: 404, code: 'UOM_CATEGORY_NOT_FOUND' });
    }
    if (typeof input.enabled !== 'boolean') {
      throw Object.assign(new Error('enabled must be boolean'), { status: 422, code: 'UOM_VALIDATION' });
    }
    return this.store.upsertCategorySetting({
      tenant_id: tenantId,
      category_id: categoryId,
      enabled: input.enabled,
      updated_at: new Date().toISOString(),
      updated_by: actor?.userId || null,
    });
  }

  async setAllCategoriesEnabled(actor: CatalogActor | undefined, tenantId: string, enabled: boolean) {
    this.assertTenant(actor, tenantId);
    this.assertManage(actor);
    await this.store.assertHealthy();
    const now = new Date().toISOString();
    const categories = await this.store.listCategories();
    const rows = [];
    for (const c of categories) {
      rows.push(
        await this.store.upsertCategorySetting({
          tenant_id: tenantId,
          category_id: c.id,
          enabled,
          updated_at: now,
          updated_by: actor?.userId || null,
        }),
      );
    }
    return rows;
  }

  async patchUnitSetting(
    actor: CatalogActor | undefined,
    tenantId: string,
    unitId: string,
    input: PatchUnitSettingInput,
  ) {
    this.assertTenant(actor, tenantId);
    this.assertManage(actor);
    await this.store.assertHealthy();
    const unit = await this.store.getUnit(unitId);
    if (!unit) {
      throw Object.assign(new Error('Unit not found'), { status: 404, code: 'UOM_UNIT_NOT_FOUND' });
    }
    if (unit.tenant_id && unit.tenant_id !== tenantId) {
      throw new CatalogForbiddenError('tenant_scope');
    }
    // Platform system unit definitions are not rewritten; only tenant overrides.
    if (input.precision != null) {
      if (!Number.isInteger(input.precision) || input.precision < 0 || input.precision > 6) {
        throw Object.assign(new Error('precision must be an integer 0..6'), {
          status: 422,
          code: 'UOM_VALIDATION',
        });
      }
    }
    const existing = (await this.store.getUnitSettings(tenantId)).find((s) => s.unit_id === unitId);
    return this.store.upsertUnitSetting({
      tenant_id: tenantId,
      unit_id: unitId,
      enabled: input.enabled ?? existing?.enabled ?? unit.is_active,
      display_name_override:
        input.display_name_override !== undefined
          ? input.display_name_override
          : existing?.display_name_override ?? null,
      abbreviation_override:
        input.abbreviation_override !== undefined
          ? input.abbreviation_override
          : existing?.abbreviation_override ?? null,
      allows_fractional:
        input.allows_fractional !== undefined ? input.allows_fractional : existing?.allows_fractional ?? null,
      precision: input.precision !== undefined ? input.precision : existing?.precision ?? null,
      updated_at: new Date().toISOString(),
      updated_by: actor?.userId || null,
    });
  }

  async createCustomUnit(actor: CatalogActor | undefined, tenantId: string, input: CreateCustomUnitInput) {
    this.assertTenant(actor, tenantId);
    this.assertManage(actor);
    await this.store.assertHealthy();
    return this.store.createCustomUnit(tenantId, input);
  }

  async deactivateCustomUnit(actor: CatalogActor | undefined, tenantId: string, unitId: string) {
    this.assertTenant(actor, tenantId);
    this.assertManage(actor);
    await this.store.assertHealthy();
    return this.store.deactivateCustomUnit(tenantId, unitId);
  }
}

export { UomPersistenceError };
