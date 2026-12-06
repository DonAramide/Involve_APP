import * as fs from 'fs';
import * as path from 'path';

describe('UOM Phase A — admin Units of Measurement surface', () => {
  const root = path.join(__dirname, '..');

  test('route and page exist under Inventory Settings', () => {
    const routes = fs.readFileSync(path.join(root, 'src/router/routes.js'), 'utf8');
    expect(routes).toMatch(/settings\/units-of-measurement/);
    expect(routes).toMatch(/UnitsOfMeasurementPage/);
    expect(fs.existsSync(path.join(root, 'src/pages/inventory/UnitsOfMeasurementPage.vue'))).toBe(true);
    expect(fs.existsSync(path.join(root, 'src/adapters/inventory/UnitsOfMeasurementAdapter.vue'))).toBe(true);
  });

  test('inventoryApi exposes UOM settings endpoints', () => {
    const api = fs.readFileSync(path.join(root, 'src/api/index.js'), 'utf8');
    expect(api).toMatch(/getUomSettings/);
    expect(api).toMatch(/setUomCategory/);
    expect(api).toMatch(/setUomCategoriesEnabled/);
    expect(api).toMatch(/patchUomUnit/);
    expect(api).toMatch(/createUomCustomUnit/);
    expect(api).toMatch(/\/api\/inventory\/uom\/settings/);
  });

  test('adapter documents Price is not a measurement category and supports enable/disable', () => {
    const adapter = fs.readFileSync(
      path.join(root, 'src/adapters/inventory/UnitsOfMeasurementAdapter.vue'),
      'utf8',
    );
    expect(adapter).toMatch(/Price is configured on products/);
    expect(adapter).toMatch(/Enable all/);
    expect(adapter).toMatch(/Disable all/);
    expect(adapter).toMatch(/allows_fractional/);
    expect(adapter).toMatch(/Custom unit/);
  });
});
