import * as fs from 'fs';
import * as path from 'path';
import { hasCatalogPermission } from '../src/catalog/catalog-permissions';
import { UomService } from '../src/services/uom/uom.service';
import { MemoryUomStore } from '../src/services/uom/uom-store';
import { assertSeedIntegrity, UOM_SEED_CATEGORIES, UOM_SEED_UNITS } from '../src/services/uom/uom-seed';
import { compareSeedToExpected, EXPECTED_UOM_CATALOG } from '../src/services/uom/uom-expected-catalog';
import { UomPersistenceError } from '../src/services/uom/uom-types';

const tenantA = '11111111-1111-1111-1111-111111111111';
const tenantB = '22222222-2222-2222-2222-222222222222';

const adminA = { tenantId: tenantA, role: 'tenant_admin', userId: 'user-a' };
const adminB = { tenantId: tenantB, role: 'owner', userId: 'user-b' };
const cashierA = { tenantId: tenantA, role: 'cashier', userId: 'cash-a' };
const invManagerA = { tenantId: tenantA, role: 'inventory_manager', userId: 'inv-a' };

function service(store?: MemoryUomStore) {
  const mem = store || new MemoryUomStore();
  const svc = new UomService(mem);
  UomService.useForTests(svc);
  return { store: mem, svc };
}

afterEach(() => UomService.useForTests(null));

describe('UOM Phase A — authoritative seed completeness', () => {
  test('seed matches every expected category/unit/abbreviation from the supplied list', () => {
    const stats = assertSeedIntegrity();
    expect(stats.categories).toBe(10);
    expect(Object.keys(EXPECTED_UOM_CATALOG)).toHaveLength(10);

    const report = compareSeedToExpected(UOM_SEED_UNITS);
    const missingAll = report.flatMap((r) => r.missing.map((m) => `${r.category_code}:${m.name}`));
    const abbrBad = report.flatMap((r) =>
      r.abbreviation_mismatches.map((m) => `${r.category_code}:${m.name} expected=${m.expected} got=${m.seeded}`),
    );
    expect(missingAll).toEqual([]);
    expect(abbrBad).toEqual([]);

    const expectedTotal = Object.values(EXPECTED_UOM_CATALOG).reduce((n, c) => n + c.units.length, 0);
    expect(stats.units).toBe(expectedTotal);
    expect(stats.units).toBe(149);

    // Duplicates in seed by category+code must not exist (assertSeedIntegrity already)
    // Spec duplicates (Bunch/Basket) normalized — food has single Bunch/Basket
    const food = UOM_SEED_UNITS.filter((u) => u.category_code === 'food_agricultural');
    expect(food.filter((u) => u.name === 'Bunch')).toHaveLength(1);
    expect(food.filter((u) => u.name === 'Basket')).toHaveLength(1);
    expect(food.some((u) => u.name === 'Tuber')).toBe(true);
    expect(food.some((u) => /tubber/i.test(u.name))).toBe(false);
    expect(UOM_SEED_CATEGORIES.some((c) => /price/i.test(c.name))).toBe(false);
  });

  test('SQL migration seed stays identical to TypeScript seed', () => {
    const mig = path.join(
      __dirname,
      '../supabase/migrations/20261206000000_uom_measurement_catalog_phase_a.sql',
    );
    const sql = fs.readFileSync(mig, 'utf8');
    expect(sql).toMatch(/categories=10 units=149/);
    for (const u of UOM_SEED_UNITS) {
      expect(sql).toContain(`'${u.category_code}', '${u.code}', '${u.name.replace(/'/g, "''")}'`);
      // abbreviation may contain unicode ² ³
      expect(sql).toContain(`'${u.abbreviation.replace(/'/g, "''")}'`);
    }
    for (const c of UOM_SEED_CATEGORIES) {
      expect(sql).toContain(`'${c.code}', '${c.name.replace(/'/g, "''")}'`);
    }
  });
});

describe('UOM Phase A — migration review', () => {
  test('has four tables, keys, indexes, RLS, system/custom protections, no items/invoice mutation', () => {
    const mig = path.join(
      __dirname,
      '../supabase/migrations/20261206000000_uom_measurement_catalog_phase_a.sql',
    );
    const sql = fs.readFileSync(mig, 'utf8');
    expect(sql).toMatch(/CREATE TABLE IF NOT EXISTS public\.measurement_categories/);
    expect(sql).toMatch(/CREATE TABLE IF NOT EXISTS public\.measurement_units/);
    expect(sql).toMatch(/CREATE TABLE IF NOT EXISTS public\.tenant_measurement_category_settings/);
    expect(sql).toMatch(/CREATE TABLE IF NOT EXISTS public\.tenant_measurement_unit_settings/);
    expect(sql).toMatch(/uq_measurement_units_system_code/);
    expect(sql).toMatch(/uq_measurement_units_tenant_code/);
    expect(sql).toMatch(/measurement_units_system_tenant_chk/);
    expect(sql).toMatch(/ENABLE ROW LEVEL SECURITY/);
    expect(sql).toMatch(/ON CONFLICT \(code\) DO UPDATE/);
    expect(sql).toMatch(/ON CONFLICT DO NOTHING/);
    expect(sql).toMatch(/unit_type/);
    expect(sql.includes('ALTER TABLE public.items')).toBe(false);
    expect(sql).not.toMatch(/\bUPDATE\b[\s\S]*\bstock_qty\b/i);
  });
});

describe('UOM Phase A — RBAC + tenant isolation + persistence behaviour', () => {
  test('catalog.uom.manage grants and cashier denial', async () => {
    expect(hasCatalogPermission(adminA, 'catalog.uom.manage')).toBe(true);
    expect(hasCatalogPermission(invManagerA, 'catalog.uom.manage')).toBe(true);
    expect(hasCatalogPermission(cashierA, 'catalog.uom.manage')).toBe(false);
    const { svc } = service();
    const settings = await svc.getSettings(cashierA, tenantA);
    expect(settings.categories).toHaveLength(10);
    await expect(
      svc.setCategoryEnabled(cashierA, tenantA, settings.categories[0].id, { enabled: false }),
    ).rejects.toThrow(/catalog\.uom\.manage/);
  });

  test('tenant A settings do not leak to tenant B; custom units stay owned', async () => {
    const { svc } = service();
    await expect(svc.getSettings(adminA, tenantB)).rejects.toThrow(/Forbidden/);
    const a = await svc.getSettings(adminA, tenantA);
    const weight = a.categories.find((c) => c.code === 'weight_mass')!;
    await svc.setCategoryEnabled(adminA, tenantA, weight.id, { enabled: false });
    expect((await svc.getSettings(adminA, tenantA)).categories.find((c) => c.code === 'weight_mass')!.enabled).toBe(
      false,
    );
    expect((await svc.getSettings(adminB, tenantB)).categories.find((c) => c.code === 'weight_mass')!.enabled).toBe(
      true,
    );

    const general = a.categories.find((c) => c.code === 'general_retail')!;
    const custom = await svc.createCustomUnit(adminA, tenantA, {
      category_id: general.id,
      name: 'Market Measure',
      abbreviation: 'mmkt',
    });
    expect(custom.tenant_id).toBe(tenantA);
    await expect(svc.deactivateCustomUnit(adminB, tenantB, custom.id)).rejects.toThrow();
    const systemUnit = a.units.find((u) => u.is_system)!;
    await expect(svc.deactivateCustomUnit(adminA, tenantA, systemUnit.id)).rejects.toThrow(/Custom unit not found/);
  });

  test('enable/disable category and unit, rename override, fractional/precision', async () => {
    const { svc } = service();
    const settings = await svc.getSettings(adminA, tenantA);
    await svc.setAllCategoriesEnabled(adminA, tenantA, false);
    expect(await svc.listEnabledCategories(adminA, tenantA)).toHaveLength(0);
    await svc.setAllCategoriesEnabled(adminA, tenantA, true);
    expect(await svc.listEnabledCategories(adminA, tenantA)).toHaveLength(10);

    const kg = settings.units.find((u) => u.code === 'kilogram')!;
    await svc.patchUnitSetting(adminA, tenantA, kg.id, {
      enabled: false,
      allows_fractional: false,
      precision: 1,
      display_name_override: 'Kilogramme',
      abbreviation_override: 'kg',
    });
    const updated = (await svc.getSettings(adminA, tenantA)).units.find((u) => u.id === kg.id)!;
    expect(updated.enabled).toBe(false);
    expect(updated.allows_fractional).toBe(false);
    expect(updated.precision).toBe(1);
    expect(updated.display_name).toBe('Kilogramme');
  });

  test('settings survive store reload (restart simulation) when using persistent-like memory map reuse', async () => {
    const store = new MemoryUomStore();
    const svc1 = new UomService(store);
    UomService.useForTests(svc1);
    const settings = await svc1.getSettings(adminA, tenantA);
    const cat = settings.categories.find((c) => c.code === 'area')!;
    await svc1.setCategoryEnabled(adminA, tenantA, cat.id, { enabled: false });
    // Simulate new process reusing same persisted store (Supabase); new service instance, same store.
    const svc2 = new UomService(store);
    const reloaded = await svc2.getSettings(adminA, tenantA);
    expect(reloaded.categories.find((c) => c.code === 'area')!.enabled).toBe(false);
  });

  test('persistence failure returns UOM_PERSISTENCE_UNAVAILABLE (no silent memory fallback)', async () => {
    const store = new MemoryUomStore();
    store.setHealthy(false);
    const svc = new UomService(store);
    await expect(svc.getSettings(adminA, tenantA)).rejects.toBeInstanceOf(UomPersistenceError);
    await expect(svc.getSettings(adminA, tenantA)).rejects.toMatchObject({
      code: 'UOM_PERSISTENCE_UNAVAILABLE',
      status: 503,
    });
  });

  test('live factory uses Supabase store class (not MemoryUomStore)', () => {
    UomService.useForTests(null);
    const live = UomService.getLive();
    // introspection: persistence marker after healthy would be supabase; without DB, assertHealthy fails
    expect((live as any).store.constructor.name).toBe('SupabaseUomStore');
  });
});

describe('UOM Phase A — no stock deduction coupling', () => {
  test('UOM package does not reference deduction paths', () => {
    const uomDir = path.join(__dirname, '../src/services/uom');
    for (const f of fs.readdirSync(uomDir)) {
      const src = fs.readFileSync(path.join(uomDir, f), 'utf8');
      expect(src).not.toMatch(/INVENTORY_DEDUCTED/);
      expect(src).not.toMatch(/saveInvoice/);
    }
    const controller = fs.readFileSync(path.join(__dirname, '../src/controllers/uom.controller.ts'), 'utf8');
    expect(controller).toMatch(/getLive\(\)/);
    expect(controller).not.toMatch(/MemoryUomStore/);
  });
});
