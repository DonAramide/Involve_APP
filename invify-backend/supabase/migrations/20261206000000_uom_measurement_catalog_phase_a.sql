-- 20261206000000_uom_measurement_catalog_phase_a.sql
-- Phase A: platform measurement catalog + tenant enablement/customization.
-- Does NOT alter items.stock_qty, invoice_items, POS deduction, or stock balances.
-- Rollback: DROP the four new tables (tenant settings first). Do not touch items/invoices.
-- Seed is generated from src/services/uom/uom-seed.ts (must stay identical).

CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

CREATE TABLE IF NOT EXISTS public.measurement_categories (
    id                UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    code              TEXT NOT NULL UNIQUE,
    name              TEXT NOT NULL,
    sort_order        INTEGER NOT NULL DEFAULT 0,
    dimension_family  TEXT NOT NULL,
    is_system         BOOLEAN NOT NULL DEFAULT true,
    created_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at        TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT measurement_categories_no_price_check
      CHECK (lower(code) NOT LIKE '%price%' AND lower(name) NOT LIKE '%price%')
);

CREATE TABLE IF NOT EXISTS public.measurement_units (
    id                         UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    category_id                UUID NOT NULL REFERENCES public.measurement_categories(id) ON DELETE CASCADE,
    code                       TEXT NOT NULL,
    name                       TEXT NOT NULL,
    abbreviation               TEXT NOT NULL,
    allows_fractional_default  BOOLEAN NOT NULL DEFAULT false,
    default_precision          INTEGER NOT NULL DEFAULT 0
                               CHECK (default_precision >= 0 AND default_precision <= 6),
    dimension_code             TEXT NOT NULL,
    unit_type                  TEXT NOT NULL DEFAULT 'discrete'
                               CHECK (unit_type IN ('discrete', 'continuous')),
    is_system                  BOOLEAN NOT NULL DEFAULT true,
    tenant_id                  UUID REFERENCES public.tenants(id) ON DELETE CASCADE,
    is_active                  BOOLEAN NOT NULL DEFAULT true,
    created_at                 TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at                 TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT measurement_units_system_tenant_chk
      CHECK ((is_system = true AND tenant_id IS NULL) OR (is_system = false AND tenant_id IS NOT NULL))
);

CREATE UNIQUE INDEX IF NOT EXISTS uq_measurement_units_system_code
  ON public.measurement_units (category_id, code)
  WHERE tenant_id IS NULL;

CREATE UNIQUE INDEX IF NOT EXISTS uq_measurement_units_tenant_code
  ON public.measurement_units (tenant_id, category_id, code)
  WHERE tenant_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_measurement_units_category ON public.measurement_units(category_id);
CREATE INDEX IF NOT EXISTS idx_measurement_units_tenant ON public.measurement_units(tenant_id)
  WHERE tenant_id IS NOT NULL;

CREATE TABLE IF NOT EXISTS public.tenant_measurement_category_settings (
    tenant_id    UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    category_id  UUID NOT NULL REFERENCES public.measurement_categories(id) ON DELETE CASCADE,
    enabled      BOOLEAN NOT NULL DEFAULT true,
    updated_at   TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_by   UUID,
    PRIMARY KEY (tenant_id, category_id)
);

CREATE TABLE IF NOT EXISTS public.tenant_measurement_unit_settings (
    tenant_id               UUID NOT NULL REFERENCES public.tenants(id) ON DELETE CASCADE,
    unit_id                 UUID NOT NULL REFERENCES public.measurement_units(id) ON DELETE CASCADE,
    enabled                 BOOLEAN NOT NULL DEFAULT true,
    display_name_override   TEXT,
    abbreviation_override   TEXT,
    allows_fractional       BOOLEAN,
    precision               INTEGER CHECK (precision IS NULL OR (precision >= 0 AND precision <= 6)),
    updated_at              TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_by              UUID,
    PRIMARY KEY (tenant_id, unit_id)
);

CREATE INDEX IF NOT EXISTS idx_tenant_uom_cat_settings_tenant
  ON public.tenant_measurement_category_settings(tenant_id);
CREATE INDEX IF NOT EXISTS idx_tenant_uom_unit_settings_tenant
  ON public.tenant_measurement_unit_settings(tenant_id);

ALTER TABLE public.measurement_categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.measurement_units ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_measurement_category_settings ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.tenant_measurement_unit_settings ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS measurement_categories_select ON public.measurement_categories;
CREATE POLICY measurement_categories_select ON public.measurement_categories FOR SELECT USING (true);
DROP POLICY IF EXISTS measurement_units_select ON public.measurement_units;
CREATE POLICY measurement_units_select ON public.measurement_units FOR SELECT USING (true);
DROP POLICY IF EXISTS tenant_uom_cat_settings_select ON public.tenant_measurement_category_settings;
CREATE POLICY tenant_uom_cat_settings_select ON public.tenant_measurement_category_settings FOR SELECT USING (true);
DROP POLICY IF EXISTS tenant_uom_unit_settings_select ON public.tenant_measurement_unit_settings;
CREATE POLICY tenant_uom_unit_settings_select ON public.tenant_measurement_unit_settings FOR SELECT USING (true);

-- Seed (generated from uom-seed.ts)
-- Seed generated from src/services/uom/uom-seed.ts — do not edit by hand
-- categories=10 units=149
INSERT INTO public.measurement_categories (id, code, name, sort_order, dimension_family, is_system)
VALUES
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.general_retail'), 'general_retail', 'General / Retail Units', 1, 'count', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.weight_mass'), 'weight_mass', 'Weight / Mass Units', 2, 'mass', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.liquid_volume'), 'liquid_volume', 'Liquid / Volume Units', 3, 'volume', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.length_distance'), 'length_distance', 'Length / Distance Units', 4, 'length', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.area'), 'area', 'Area Units', 5, 'area', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.construction'), 'construction', 'Construction / Building Materials', 6, 'construction', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.food_agricultural'), 'food_agricultural', 'Food / Agricultural Units', 7, 'food', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.packaging_wholesale'), 'packaging_wholesale', 'Packaging / Wholesale Units', 8, 'packaging', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.automotive'), 'automotive', 'Automotive / Spare Parts Units', 9, 'automotive', true),
  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.services_time'), 'services_time', 'Services / Time-Based Units', 10, 'time', true)
ON CONFLICT (code) DO UPDATE SET
  name = EXCLUDED.name,
  sort_order = EXCLUDED.sort_order,
  dimension_family = EXCLUDED.dimension_family;

INSERT INTO public.measurement_units (
  id, category_id, code, name, abbreviation, allows_fractional_default, default_precision,
  dimension_code, unit_type, is_system, tenant_id, is_active
)
SELECT
  uuid_generate_v5(uuid_ns_oid(), 'invify.uom.unit.' || v.category_code || '.' || v.code),
  c.id, v.code, v.name, v.abbreviation, v.allows_fractional_default::boolean,
  v.default_precision::integer, v.dimension_code, v.unit_type, true, NULL, true
FROM (VALUES
  ('general_retail', 'piece', 'Piece', 'pc', false, 0, 'count', 'discrete'),
  ('general_retail', 'each', 'Each', 'ea', false, 0, 'count', 'discrete'),
  ('general_retail', 'unit', 'Unit', 'unit', false, 0, 'count', 'discrete'),
  ('general_retail', 'item', 'Item', 'item', false, 0, 'count', 'discrete'),
  ('general_retail', 'pair', 'Pair', 'pair', false, 0, 'count', 'discrete'),
  ('general_retail', 'set', 'Set', 'set', false, 0, 'count', 'discrete'),
  ('general_retail', 'pack', 'Pack', 'pack', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'packet', 'Packet', 'pkt', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'bundle', 'Bundle', 'bdl', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'lot', 'Lot', 'lot', false, 0, 'count', 'discrete'),
  ('general_retail', 'kit', 'Kit', 'kit', false, 0, 'count', 'discrete'),
  ('general_retail', 'roll', 'Roll', 'roll', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'sheet', 'Sheet', 'sht', false, 0, 'count', 'discrete'),
  ('general_retail', 'strip', 'Strip', 'strip', false, 0, 'count', 'discrete'),
  ('general_retail', 'box', 'Box', 'box', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'carton', 'Carton', 'ctn', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'case', 'Case', 'case', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'crate', 'Crate', 'crate', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'bag', 'Bag', 'bag', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'sack', 'Sack', 'sack', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'bale', 'Bale', 'bale', false, 0, 'packaging', 'discrete'),
  ('general_retail', 'dozen', 'Dozen', 'doz', false, 0, 'count', 'discrete'),
  ('general_retail', 'half_dozen', 'Half Dozen', 'half-doz', false, 0, 'count', 'discrete'),
  ('general_retail', 'gross', 'Gross', 'gr', false, 0, 'count', 'discrete'),
  ('general_retail', 'ream', 'Ream', 'ream', false, 0, 'packaging', 'discrete'),
  ('weight_mass', 'kilogram', 'Kilogram', 'kg', true, 3, 'mass', 'continuous'),
  ('weight_mass', 'gram', 'Gram', 'g', true, 3, 'mass', 'continuous'),
  ('weight_mass', 'milligram', 'Milligram', 'mg', true, 3, 'mass', 'continuous'),
  ('weight_mass', 'metric_ton', 'Metric Ton', 'tonne', true, 3, 'mass', 'continuous'),
  ('weight_mass', 'pound', 'Pound', 'lb', true, 3, 'mass', 'continuous'),
  ('weight_mass', 'ounce', 'Ounce', 'oz', true, 3, 'mass', 'continuous'),
  ('weight_mass', 'quintal', 'Quintal', 'qtl', true, 3, 'mass', 'continuous'),
  ('liquid_volume', 'litre', 'Litre', 'L', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'millilitre', 'Millilitre', 'ml', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'centilitre', 'Centilitre', 'cl', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'gallon', 'Gallon', 'gal', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'imperial_gallon', 'Imperial Gallon', 'imp gal', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'pint', 'Pint', 'pt', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'quart', 'Quart', 'qt', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'fluid_ounce', 'Fluid Ounce', 'fl oz', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'barrel', 'Barrel', 'bbl', true, 3, 'volume', 'continuous'),
  ('liquid_volume', 'drum', 'Drum', 'drum', false, 0, 'packaging', 'discrete'),
  ('liquid_volume', 'jerrycan', 'Jerrycan', 'jerrycan', false, 0, 'packaging', 'discrete'),
  ('liquid_volume', 'keg', 'Keg', 'keg', false, 0, 'packaging', 'discrete'),
  ('liquid_volume', 'bottle', 'Bottle', 'btl', false, 0, 'packaging', 'discrete'),
  ('liquid_volume', 'can', 'Can', 'can', false, 0, 'packaging', 'discrete'),
  ('liquid_volume', 'bucket', 'Bucket', 'bucket', false, 0, 'packaging', 'discrete'),
  ('liquid_volume', 'tank', 'Tank', 'tank', false, 0, 'packaging', 'discrete'),
  ('length_distance', 'millimetre', 'Millimetre', 'mm', true, 2, 'length', 'continuous'),
  ('length_distance', 'centimetre', 'Centimetre', 'cm', true, 2, 'length', 'continuous'),
  ('length_distance', 'metre', 'Metre', 'm', true, 3, 'length', 'continuous'),
  ('length_distance', 'kilometre', 'Kilometre', 'km', true, 3, 'length', 'continuous'),
  ('length_distance', 'inch', 'Inch', 'in', true, 2, 'length', 'continuous'),
  ('length_distance', 'foot', 'Foot', 'ft', true, 2, 'length', 'continuous'),
  ('length_distance', 'yard', 'Yard', 'yd', true, 2, 'length', 'continuous'),
  ('length_distance', 'mile', 'Mile', 'mi', true, 3, 'length', 'continuous'),
  ('length_distance', 'roll', 'Roll', 'roll', false, 0, 'packaging', 'discrete'),
  ('length_distance', 'coil', 'Coil', 'coil', false, 0, 'packaging', 'discrete'),
  ('area', 'square_millimetre', 'Square Millimetre', 'mm²', true, 2, 'area', 'continuous'),
  ('area', 'square_centimetre', 'Square Centimetre', 'cm²', true, 2, 'area', 'continuous'),
  ('area', 'square_metre', 'Square Metre', 'm²', true, 3, 'area', 'continuous'),
  ('area', 'square_kilometre', 'Square Kilometre', 'km²', true, 4, 'area', 'continuous'),
  ('area', 'square_foot', 'Square Foot', 'sq ft', true, 2, 'area', 'continuous'),
  ('area', 'square_yard', 'Square Yard', 'sq yd', true, 2, 'area', 'continuous'),
  ('area', 'acre', 'Acre', 'acre', true, 4, 'area', 'continuous'),
  ('area', 'hectare', 'Hectare', 'ha', true, 4, 'area', 'continuous'),
  ('area', 'plot', 'Plot', 'plot', false, 0, 'area', 'discrete'),
  ('construction', 'bag', 'Bag', 'bag', false, 0, 'packaging', 'discrete'),
  ('construction', 'cement_bag', 'Cement Bag', 'bag', false, 0, 'packaging', 'discrete'),
  ('construction', 'block', 'Block', 'block', false, 0, 'count', 'discrete'),
  ('construction', 'brick', 'Brick', 'brick', false, 0, 'count', 'discrete'),
  ('construction', 'tile', 'Tile', 'tile', false, 0, 'count', 'discrete'),
  ('construction', 'plank', 'Plank', 'plank', false, 0, 'count', 'discrete'),
  ('construction', 'board', 'Board', 'board', false, 0, 'count', 'discrete'),
  ('construction', 'length', 'Length', 'length', true, 2, 'length', 'continuous'),
  ('construction', 'sheet', 'Sheet', 'sheet', false, 0, 'count', 'discrete'),
  ('construction', 'bundle', 'Bundle', 'bundle', false, 0, 'packaging', 'discrete'),
  ('construction', 'roll', 'Roll', 'roll', false, 0, 'packaging', 'discrete'),
  ('construction', 'rod', 'Rod', 'rod', false, 0, 'count', 'discrete'),
  ('construction', 'bar', 'Bar', 'bar', false, 0, 'count', 'discrete'),
  ('construction', 'piece', 'Piece', 'pc', false, 0, 'count', 'discrete'),
  ('construction', 'trip', 'Trip', 'trip', false, 0, 'count', 'discrete'),
  ('construction', 'load', 'Load', 'load', false, 0, 'packaging', 'discrete'),
  ('construction', 'truckload', 'Truckload', 'truckload', false, 0, 'packaging', 'discrete'),
  ('construction', 'cubic_metre', 'Cubic Metre', 'm³', true, 3, 'volume_solid', 'continuous'),
  ('construction', 'cubic_foot', 'Cubic Foot', 'ft³', true, 3, 'volume_solid', 'continuous'),
  ('construction', 'tonne', 'Tonne', 'tonne', true, 3, 'mass', 'continuous'),
  ('food_agricultural', 'cup', 'Cup', 'cup', true, 2, 'volume', 'continuous'),
  ('food_agricultural', 'spoon', 'Spoon', 'spoon', false, 0, 'volume', 'discrete'),
  ('food_agricultural', 'tablespoon', 'Tablespoon', 'tbsp', true, 2, 'volume', 'continuous'),
  ('food_agricultural', 'teaspoon', 'Teaspoon', 'tsp', true, 2, 'volume', 'continuous'),
  ('food_agricultural', 'bowl', 'Bowl', 'bowl', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'plate', 'Plate', 'plate', false, 0, 'count', 'discrete'),
  ('food_agricultural', 'basket', 'Basket', 'basket', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'crate', 'Crate', 'crate', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'bunch', 'Bunch', 'bunch', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'head', 'Head', 'head', false, 0, 'count', 'discrete'),
  ('food_agricultural', 'cob', 'Cob', 'cob', false, 0, 'count', 'discrete'),
  ('food_agricultural', 'cluster', 'Bunch/Cluster', 'cluster', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'tray', 'Tray', 'tray', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'tin', 'Tin', 'tin', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'sack', 'Sack', 'sack', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'bag', 'Bag', 'bag', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'heap', 'Heap', 'heap', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'tub', 'Tub', 'tub', false, 0, 'packaging', 'discrete'),
  ('food_agricultural', 'tuber', 'Tuber', 'tuber', false, 0, 'count', 'discrete'),
  ('packaging_wholesale', 'sachet', 'Sachet', 'sachet', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'carton', 'Carton', 'ctn', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'pack', 'Pack', 'pack', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'packet', 'Packet', 'pkt', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'box', 'Box', 'box', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'case', 'Case', 'case', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'pallet', 'Pallet', 'pallet', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'crate', 'Crate', 'crate', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'bundle', 'Bundle', 'bdl', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'dozen', 'Dozen', 'doz', false, 0, 'count', 'discrete'),
  ('packaging_wholesale', 'gross', 'Gross', 'gr', false, 0, 'count', 'discrete'),
  ('packaging_wholesale', 'shrink_pack', 'Shrink Pack', 'shrink', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'multipack', 'Multipack', 'multipack', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'envelope', 'Envelope', 'env', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'sleeve', 'Sleeve', 'sleeve', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'roll', 'Roll', 'roll', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'tube', 'Tube', 'tube', false, 0, 'packaging', 'discrete'),
  ('packaging_wholesale', 'blister_pack', 'Blister Pack', 'blister', false, 0, 'packaging', 'discrete'),
  ('automotive', 'piece', 'Piece', 'pc', false, 0, 'count', 'discrete'),
  ('automotive', 'pair', 'Pair', 'pair', false, 0, 'count', 'discrete'),
  ('automotive', 'set', 'Set', 'set', false, 0, 'count', 'discrete'),
  ('automotive', 'kit', 'Kit', 'kit', false, 0, 'count', 'discrete'),
  ('automotive', 'litre', 'Litre', 'L', true, 3, 'volume', 'continuous'),
  ('automotive', 'gallon', 'Gallon', 'gal', true, 3, 'volume', 'continuous'),
  ('automotive', 'tyre', 'Tyre', 'tyre', false, 0, 'count', 'discrete'),
  ('automotive', 'battery', 'Battery', 'battery', false, 0, 'count', 'discrete'),
  ('automotive', 'roll', 'Roll', 'roll', false, 0, 'packaging', 'discrete'),
  ('automotive', 'length', 'Length', 'length', true, 2, 'length', 'continuous'),
  ('automotive', 'pack', 'Pack', 'pack', false, 0, 'packaging', 'discrete'),
  ('automotive', 'box', 'Box', 'box', false, 0, 'packaging', 'discrete'),
  ('services_time', 'hour', 'Hour', 'hr', true, 2, 'time', 'continuous'),
  ('services_time', 'minute', 'Minute', 'min', true, 0, 'time', 'continuous'),
  ('services_time', 'day', 'Day', 'day', true, 2, 'time', 'continuous'),
  ('services_time', 'week', 'Week', 'wk', false, 0, 'time', 'discrete'),
  ('services_time', 'month', 'Month', 'month', false, 0, 'time', 'discrete'),
  ('services_time', 'year', 'Year', 'yr', false, 0, 'time', 'discrete'),
  ('services_time', 'session', 'Session', 'session', false, 0, 'time', 'discrete'),
  ('services_time', 'visit', 'Visit', 'visit', false, 0, 'time', 'discrete'),
  ('services_time', 'trip', 'Trip', 'trip', false, 0, 'time', 'discrete'),
  ('services_time', 'job', 'Job', 'job', false, 0, 'time', 'discrete'),
  ('services_time', 'project', 'Project', 'project', false, 0, 'time', 'discrete'),
  ('services_time', 'subscription', 'Subscription', 'sub', false, 0, 'time', 'discrete'),
  ('services_time', 'appointment', 'Appointment', 'appt', false, 0, 'time', 'discrete')
) AS v(category_code, code, name, abbreviation, allows_fractional_default, default_precision, dimension_code, unit_type)
JOIN public.measurement_categories c ON c.code = v.category_code
ON CONFLICT DO NOTHING;

-- Phase A complete: catalog + tenant settings only.
