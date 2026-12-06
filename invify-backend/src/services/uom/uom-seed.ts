/**
 * Authoritative Phase A measurement seed — exact unit names/abbreviations
 * supplied for Invify UOM (10 categories). Price is not a measurement category.
 *
 * Normalization (duplicates / spelling, without discarding valid concepts):
 * - Food "Bunch" listed twice → single Bunch
 * - Food "Basket" listed twice → single Basket
 * - Food "Tubber" → Tuber (obvious spelling correction; abbr remains tub-compatible as "tuber")
 */

export type SeedCategory = {
  code: string;
  name: string;
  sort_order: number;
  dimension_family: string;
};

export type SeedUnit = {
  category_code: string;
  code: string;
  name: string;
  abbreviation: string;
  allows_fractional_default: boolean;
  default_precision: number;
  dimension_code: string;
  /** Discrete = count/packaging-like; continuous = measurable continuum */
  unit_type: 'discrete' | 'continuous';
};

export const UOM_SEED_CATEGORIES: SeedCategory[] = [
  { code: 'general_retail', name: 'General / Retail Units', sort_order: 1, dimension_family: 'count' },
  { code: 'weight_mass', name: 'Weight / Mass Units', sort_order: 2, dimension_family: 'mass' },
  { code: 'liquid_volume', name: 'Liquid / Volume Units', sort_order: 3, dimension_family: 'volume' },
  { code: 'length_distance', name: 'Length / Distance Units', sort_order: 4, dimension_family: 'length' },
  { code: 'area', name: 'Area Units', sort_order: 5, dimension_family: 'area' },
  { code: 'construction', name: 'Construction / Building Materials', sort_order: 6, dimension_family: 'construction' },
  { code: 'food_agricultural', name: 'Food / Agricultural Units', sort_order: 7, dimension_family: 'food' },
  { code: 'packaging_wholesale', name: 'Packaging / Wholesale Units', sort_order: 8, dimension_family: 'packaging' },
  { code: 'automotive', name: 'Automotive / Spare Parts Units', sort_order: 9, dimension_family: 'automotive' },
  { code: 'services_time', name: 'Services / Time-Based Units', sort_order: 10, dimension_family: 'time' },
];

function d(
  category_code: string,
  code: string,
  name: string,
  abbreviation: string,
  opts?: Partial<Pick<SeedUnit, 'allows_fractional_default' | 'default_precision' | 'dimension_code' | 'unit_type'>>,
): SeedUnit {
  const unit_type = opts?.unit_type ?? 'discrete';
  const allows = opts?.allows_fractional_default ?? unit_type === 'continuous';
  return {
    category_code,
    code,
    name,
    abbreviation,
    allows_fractional_default: allows,
    default_precision: opts?.default_precision ?? (allows ? 3 : 0),
    dimension_code: opts?.dimension_code ?? category_code,
    unit_type,
  };
}

/** Complete authoritative unit catalog. */
export const UOM_SEED_UNITS: SeedUnit[] = [
  // 1. General / Retail
  d('general_retail', 'piece', 'Piece', 'pc', { dimension_code: 'count' }),
  d('general_retail', 'each', 'Each', 'ea', { dimension_code: 'count' }),
  d('general_retail', 'unit', 'Unit', 'unit', { dimension_code: 'count' }),
  d('general_retail', 'item', 'Item', 'item', { dimension_code: 'count' }),
  d('general_retail', 'pair', 'Pair', 'pair', { dimension_code: 'count' }),
  d('general_retail', 'set', 'Set', 'set', { dimension_code: 'count' }),
  d('general_retail', 'pack', 'Pack', 'pack', { dimension_code: 'packaging' }),
  d('general_retail', 'packet', 'Packet', 'pkt', { dimension_code: 'packaging' }),
  d('general_retail', 'bundle', 'Bundle', 'bdl', { dimension_code: 'packaging' }),
  d('general_retail', 'lot', 'Lot', 'lot', { dimension_code: 'count' }),
  d('general_retail', 'kit', 'Kit', 'kit', { dimension_code: 'count' }),
  d('general_retail', 'roll', 'Roll', 'roll', { dimension_code: 'packaging' }),
  d('general_retail', 'sheet', 'Sheet', 'sht', { dimension_code: 'count' }),
  d('general_retail', 'strip', 'Strip', 'strip', { dimension_code: 'count' }),
  d('general_retail', 'box', 'Box', 'box', { dimension_code: 'packaging' }),
  d('general_retail', 'carton', 'Carton', 'ctn', { dimension_code: 'packaging' }),
  d('general_retail', 'case', 'Case', 'case', { dimension_code: 'packaging' }),
  d('general_retail', 'crate', 'Crate', 'crate', { dimension_code: 'packaging' }),
  d('general_retail', 'bag', 'Bag', 'bag', { dimension_code: 'packaging' }),
  d('general_retail', 'sack', 'Sack', 'sack', { dimension_code: 'packaging' }),
  d('general_retail', 'bale', 'Bale', 'bale', { dimension_code: 'packaging' }),
  d('general_retail', 'dozen', 'Dozen', 'doz', { dimension_code: 'count' }),
  d('general_retail', 'half_dozen', 'Half Dozen', 'half-doz', { dimension_code: 'count' }),
  d('general_retail', 'gross', 'Gross', 'gr', { dimension_code: 'count' }),
  d('general_retail', 'ream', 'Ream', 'ream', { dimension_code: 'packaging' }),

  // 2. Weight / Mass
  d('weight_mass', 'kilogram', 'Kilogram', 'kg', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),
  d('weight_mass', 'gram', 'Gram', 'g', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),
  d('weight_mass', 'milligram', 'Milligram', 'mg', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),
  d('weight_mass', 'metric_ton', 'Metric Ton', 'tonne', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),
  d('weight_mass', 'pound', 'Pound', 'lb', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),
  d('weight_mass', 'ounce', 'Ounce', 'oz', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),
  d('weight_mass', 'quintal', 'Quintal', 'qtl', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),

  // 3. Liquid / Volume
  d('liquid_volume', 'litre', 'Litre', 'L', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'millilitre', 'Millilitre', 'ml', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'centilitre', 'Centilitre', 'cl', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'gallon', 'Gallon', 'gal', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'imperial_gallon', 'Imperial Gallon', 'imp gal', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'pint', 'Pint', 'pt', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'quart', 'Quart', 'qt', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'fluid_ounce', 'Fluid Ounce', 'fl oz', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'barrel', 'Barrel', 'bbl', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('liquid_volume', 'drum', 'Drum', 'drum', { dimension_code: 'packaging' }),
  d('liquid_volume', 'jerrycan', 'Jerrycan', 'jerrycan', { dimension_code: 'packaging' }),
  d('liquid_volume', 'keg', 'Keg', 'keg', { dimension_code: 'packaging' }),
  d('liquid_volume', 'bottle', 'Bottle', 'btl', { dimension_code: 'packaging' }),
  d('liquid_volume', 'can', 'Can', 'can', { dimension_code: 'packaging' }),
  d('liquid_volume', 'bucket', 'Bucket', 'bucket', { dimension_code: 'packaging' }),
  d('liquid_volume', 'tank', 'Tank', 'tank', { dimension_code: 'packaging' }),

  // 4. Length / Distance
  d('length_distance', 'millimetre', 'Millimetre', 'mm', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('length_distance', 'centimetre', 'Centimetre', 'cm', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('length_distance', 'metre', 'Metre', 'm', { unit_type: 'continuous', dimension_code: 'length', default_precision: 3 }),
  d('length_distance', 'kilometre', 'Kilometre', 'km', { unit_type: 'continuous', dimension_code: 'length', default_precision: 3 }),
  d('length_distance', 'inch', 'Inch', 'in', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('length_distance', 'foot', 'Foot', 'ft', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('length_distance', 'yard', 'Yard', 'yd', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('length_distance', 'mile', 'Mile', 'mi', { unit_type: 'continuous', dimension_code: 'length', default_precision: 3 }),
  d('length_distance', 'roll', 'Roll', 'roll', { dimension_code: 'packaging' }),
  d('length_distance', 'coil', 'Coil', 'coil', { dimension_code: 'packaging' }),

  // 5. Area
  d('area', 'square_millimetre', 'Square Millimetre', 'mm²', { unit_type: 'continuous', dimension_code: 'area', default_precision: 2 }),
  d('area', 'square_centimetre', 'Square Centimetre', 'cm²', { unit_type: 'continuous', dimension_code: 'area', default_precision: 2 }),
  d('area', 'square_metre', 'Square Metre', 'm²', { unit_type: 'continuous', dimension_code: 'area', default_precision: 3 }),
  d('area', 'square_kilometre', 'Square Kilometre', 'km²', { unit_type: 'continuous', dimension_code: 'area', default_precision: 4 }),
  d('area', 'square_foot', 'Square Foot', 'sq ft', { unit_type: 'continuous', dimension_code: 'area', default_precision: 2 }),
  d('area', 'square_yard', 'Square Yard', 'sq yd', { unit_type: 'continuous', dimension_code: 'area', default_precision: 2 }),
  d('area', 'acre', 'Acre', 'acre', { unit_type: 'continuous', dimension_code: 'area', default_precision: 4 }),
  d('area', 'hectare', 'Hectare', 'ha', { unit_type: 'continuous', dimension_code: 'area', default_precision: 4 }),
  d('area', 'plot', 'Plot', 'plot', { dimension_code: 'area' }),

  // 6. Construction / Building Materials
  d('construction', 'bag', 'Bag', 'bag', { dimension_code: 'packaging' }),
  d('construction', 'cement_bag', 'Cement Bag', 'bag', { dimension_code: 'packaging' }),
  d('construction', 'block', 'Block', 'block', { dimension_code: 'count' }),
  d('construction', 'brick', 'Brick', 'brick', { dimension_code: 'count' }),
  d('construction', 'tile', 'Tile', 'tile', { dimension_code: 'count' }),
  d('construction', 'plank', 'Plank', 'plank', { dimension_code: 'count' }),
  d('construction', 'board', 'Board', 'board', { dimension_code: 'count' }),
  d('construction', 'length', 'Length', 'length', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('construction', 'sheet', 'Sheet', 'sheet', { dimension_code: 'count' }),
  d('construction', 'bundle', 'Bundle', 'bundle', { dimension_code: 'packaging' }),
  d('construction', 'roll', 'Roll', 'roll', { dimension_code: 'packaging' }),
  d('construction', 'rod', 'Rod', 'rod', { dimension_code: 'count' }),
  d('construction', 'bar', 'Bar', 'bar', { dimension_code: 'count' }),
  d('construction', 'piece', 'Piece', 'pc', { dimension_code: 'count' }),
  d('construction', 'trip', 'Trip', 'trip', { dimension_code: 'count' }),
  d('construction', 'load', 'Load', 'load', { dimension_code: 'packaging' }),
  d('construction', 'truckload', 'Truckload', 'truckload', { dimension_code: 'packaging' }),
  d('construction', 'cubic_metre', 'Cubic Metre', 'm³', { unit_type: 'continuous', dimension_code: 'volume_solid', default_precision: 3 }),
  d('construction', 'cubic_foot', 'Cubic Foot', 'ft³', { unit_type: 'continuous', dimension_code: 'volume_solid', default_precision: 3 }),
  d('construction', 'tonne', 'Tonne', 'tonne', { unit_type: 'continuous', dimension_code: 'mass', default_precision: 3 }),

  // 7. Food / Agricultural (Bunch/Basket deduped; Tubber→Tuber)
  d('food_agricultural', 'cup', 'Cup', 'cup', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 2 }),
  d('food_agricultural', 'spoon', 'Spoon', 'spoon', { dimension_code: 'volume' }),
  d('food_agricultural', 'tablespoon', 'Tablespoon', 'tbsp', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 2 }),
  d('food_agricultural', 'teaspoon', 'Teaspoon', 'tsp', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 2 }),
  d('food_agricultural', 'bowl', 'Bowl', 'bowl', { dimension_code: 'packaging' }),
  d('food_agricultural', 'plate', 'Plate', 'plate', { dimension_code: 'count' }),
  d('food_agricultural', 'basket', 'Basket', 'basket', { dimension_code: 'packaging' }),
  d('food_agricultural', 'crate', 'Crate', 'crate', { dimension_code: 'packaging' }),
  d('food_agricultural', 'bunch', 'Bunch', 'bunch', { dimension_code: 'packaging' }),
  d('food_agricultural', 'head', 'Head', 'head', { dimension_code: 'count' }),
  d('food_agricultural', 'cob', 'Cob', 'cob', { dimension_code: 'count' }),
  d('food_agricultural', 'cluster', 'Bunch/Cluster', 'cluster', { dimension_code: 'packaging' }),
  d('food_agricultural', 'tray', 'Tray', 'tray', { dimension_code: 'packaging' }),
  d('food_agricultural', 'tin', 'Tin', 'tin', { dimension_code: 'packaging' }),
  d('food_agricultural', 'sack', 'Sack', 'sack', { dimension_code: 'packaging' }),
  d('food_agricultural', 'bag', 'Bag', 'bag', { dimension_code: 'packaging' }),
  d('food_agricultural', 'heap', 'Heap', 'heap', { dimension_code: 'packaging' }),
  d('food_agricultural', 'tub', 'Tub', 'tub', { dimension_code: 'packaging' }),
  d('food_agricultural', 'tuber', 'Tuber', 'tuber', { dimension_code: 'count' }),

  // 8. Packaging / Wholesale
  d('packaging_wholesale', 'sachet', 'Sachet', 'sachet', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'carton', 'Carton', 'ctn', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'pack', 'Pack', 'pack', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'packet', 'Packet', 'pkt', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'box', 'Box', 'box', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'case', 'Case', 'case', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'pallet', 'Pallet', 'pallet', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'crate', 'Crate', 'crate', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'bundle', 'Bundle', 'bdl', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'dozen', 'Dozen', 'doz', { dimension_code: 'count' }),
  d('packaging_wholesale', 'gross', 'Gross', 'gr', { dimension_code: 'count' }),
  d('packaging_wholesale', 'shrink_pack', 'Shrink Pack', 'shrink', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'multipack', 'Multipack', 'multipack', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'envelope', 'Envelope', 'env', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'sleeve', 'Sleeve', 'sleeve', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'roll', 'Roll', 'roll', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'tube', 'Tube', 'tube', { dimension_code: 'packaging' }),
  d('packaging_wholesale', 'blister_pack', 'Blister Pack', 'blister', { dimension_code: 'packaging' }),

  // 9. Automotive / Spare Parts
  d('automotive', 'piece', 'Piece', 'pc', { dimension_code: 'count' }),
  d('automotive', 'pair', 'Pair', 'pair', { dimension_code: 'count' }),
  d('automotive', 'set', 'Set', 'set', { dimension_code: 'count' }),
  d('automotive', 'kit', 'Kit', 'kit', { dimension_code: 'count' }),
  d('automotive', 'litre', 'Litre', 'L', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('automotive', 'gallon', 'Gallon', 'gal', { unit_type: 'continuous', dimension_code: 'volume', default_precision: 3 }),
  d('automotive', 'tyre', 'Tyre', 'tyre', { dimension_code: 'count' }),
  d('automotive', 'battery', 'Battery', 'battery', { dimension_code: 'count' }),
  d('automotive', 'roll', 'Roll', 'roll', { dimension_code: 'packaging' }),
  d('automotive', 'length', 'Length', 'length', { unit_type: 'continuous', dimension_code: 'length', default_precision: 2 }),
  d('automotive', 'pack', 'Pack', 'pack', { dimension_code: 'packaging' }),
  d('automotive', 'box', 'Box', 'box', { dimension_code: 'packaging' }),

  // 10. Services / Time-Based
  d('services_time', 'hour', 'Hour', 'hr', { unit_type: 'continuous', dimension_code: 'time', default_precision: 2 }),
  d('services_time', 'minute', 'Minute', 'min', { unit_type: 'continuous', dimension_code: 'time', default_precision: 0 }),
  d('services_time', 'day', 'Day', 'day', { unit_type: 'continuous', dimension_code: 'time', default_precision: 2 }),
  d('services_time', 'week', 'Week', 'wk', { dimension_code: 'time' }),
  d('services_time', 'month', 'Month', 'month', { dimension_code: 'time' }),
  d('services_time', 'year', 'Year', 'yr', { dimension_code: 'time' }),
  d('services_time', 'session', 'Session', 'session', { dimension_code: 'time' }),
  d('services_time', 'visit', 'Visit', 'visit', { dimension_code: 'time' }),
  d('services_time', 'trip', 'Trip', 'trip', { dimension_code: 'time' }),
  d('services_time', 'job', 'Job', 'job', { dimension_code: 'time' }),
  d('services_time', 'project', 'Project', 'project', { dimension_code: 'time' }),
  d('services_time', 'subscription', 'Subscription', 'sub', { dimension_code: 'time' }),
  d('services_time', 'appointment', 'Appointment', 'appt', { dimension_code: 'time' }),
];

export function assertSeedIntegrity(): { categories: number; units: number } {
  if (UOM_SEED_CATEGORIES.length !== 10) {
    throw new Error(`Expected 10 measurement categories, got ${UOM_SEED_CATEGORIES.length}`);
  }
  const codes = new Set(UOM_SEED_CATEGORIES.map((c) => c.code));
  for (const u of UOM_SEED_UNITS) {
    if (!codes.has(u.category_code)) {
      throw new Error(`Unit ${u.code} references unknown category ${u.category_code}`);
    }
  }
  const unitKeys = new Set<string>();
  for (const u of UOM_SEED_UNITS) {
    const key = `${u.category_code}:${u.code}`;
    if (unitKeys.has(key)) throw new Error(`Duplicate seed unit ${key}`);
    unitKeys.add(key);
  }
  for (const c of UOM_SEED_CATEGORIES) {
    if (/price/i.test(c.code) || /price/i.test(c.name)) {
      throw new Error('Price must not be a measurement category');
    }
  }
  return { categories: UOM_SEED_CATEGORIES.length, units: UOM_SEED_UNITS.length };
}
