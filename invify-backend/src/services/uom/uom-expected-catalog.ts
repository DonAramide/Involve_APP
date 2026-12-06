/**
 * Authoritative expected catalog from the supplied Invify unit specification.
 * Used for seed completeness comparison (not a second runtime seed).
 */
export type ExpectedUnit = { name: string; abbreviation: string };

export const EXPECTED_UOM_CATALOG: Record<string, { name: string; units: ExpectedUnit[] }> = {
  general_retail: {
    name: 'General / Retail Units',
    units: [
      { name: 'Piece', abbreviation: 'pc' },
      { name: 'Each', abbreviation: 'ea' },
      { name: 'Unit', abbreviation: 'unit' },
      { name: 'Item', abbreviation: 'item' },
      { name: 'Pair', abbreviation: 'pair' },
      { name: 'Set', abbreviation: 'set' },
      { name: 'Pack', abbreviation: 'pack' },
      { name: 'Packet', abbreviation: 'pkt' },
      { name: 'Bundle', abbreviation: 'bdl' },
      { name: 'Lot', abbreviation: 'lot' },
      { name: 'Kit', abbreviation: 'kit' },
      { name: 'Roll', abbreviation: 'roll' },
      { name: 'Sheet', abbreviation: 'sht' },
      { name: 'Strip', abbreviation: 'strip' },
      { name: 'Box', abbreviation: 'box' },
      { name: 'Carton', abbreviation: 'ctn' },
      { name: 'Case', abbreviation: 'case' },
      { name: 'Crate', abbreviation: 'crate' },
      { name: 'Bag', abbreviation: 'bag' },
      { name: 'Sack', abbreviation: 'sack' },
      { name: 'Bale', abbreviation: 'bale' },
      { name: 'Dozen', abbreviation: 'doz' },
      { name: 'Half Dozen', abbreviation: 'half-doz' },
      { name: 'Gross', abbreviation: 'gr' },
      { name: 'Ream', abbreviation: 'ream' },
    ],
  },
  weight_mass: {
    name: 'Weight / Mass Units',
    units: [
      { name: 'Kilogram', abbreviation: 'kg' },
      { name: 'Gram', abbreviation: 'g' },
      { name: 'Milligram', abbreviation: 'mg' },
      { name: 'Metric Ton', abbreviation: 'tonne' },
      { name: 'Pound', abbreviation: 'lb' },
      { name: 'Ounce', abbreviation: 'oz' },
      { name: 'Quintal', abbreviation: 'qtl' },
    ],
  },
  liquid_volume: {
    name: 'Liquid / Volume Units',
    units: [
      { name: 'Litre', abbreviation: 'L' },
      { name: 'Millilitre', abbreviation: 'ml' },
      { name: 'Centilitre', abbreviation: 'cl' },
      { name: 'Gallon', abbreviation: 'gal' },
      { name: 'Imperial Gallon', abbreviation: 'imp gal' },
      { name: 'Pint', abbreviation: 'pt' },
      { name: 'Quart', abbreviation: 'qt' },
      { name: 'Fluid Ounce', abbreviation: 'fl oz' },
      { name: 'Barrel', abbreviation: 'bbl' },
      { name: 'Drum', abbreviation: 'drum' },
      { name: 'Jerrycan', abbreviation: 'jerrycan' },
      { name: 'Keg', abbreviation: 'keg' },
      { name: 'Bottle', abbreviation: 'btl' },
      { name: 'Can', abbreviation: 'can' },
      { name: 'Bucket', abbreviation: 'bucket' },
      { name: 'Tank', abbreviation: 'tank' },
    ],
  },
  length_distance: {
    name: 'Length / Distance Units',
    units: [
      { name: 'Millimetre', abbreviation: 'mm' },
      { name: 'Centimetre', abbreviation: 'cm' },
      { name: 'Metre', abbreviation: 'm' },
      { name: 'Kilometre', abbreviation: 'km' },
      { name: 'Inch', abbreviation: 'in' },
      { name: 'Foot', abbreviation: 'ft' },
      { name: 'Yard', abbreviation: 'yd' },
      { name: 'Mile', abbreviation: 'mi' },
      { name: 'Roll', abbreviation: 'roll' },
      { name: 'Coil', abbreviation: 'coil' },
    ],
  },
  area: {
    name: 'Area Units',
    units: [
      { name: 'Square Millimetre', abbreviation: 'mm²' },
      { name: 'Square Centimetre', abbreviation: 'cm²' },
      { name: 'Square Metre', abbreviation: 'm²' },
      { name: 'Square Kilometre', abbreviation: 'km²' },
      { name: 'Square Foot', abbreviation: 'sq ft' },
      { name: 'Square Yard', abbreviation: 'sq yd' },
      { name: 'Acre', abbreviation: 'acre' },
      { name: 'Hectare', abbreviation: 'ha' },
      { name: 'Plot', abbreviation: 'plot' },
    ],
  },
  construction: {
    name: 'Construction / Building Materials',
    units: [
      { name: 'Bag', abbreviation: 'bag' },
      { name: 'Cement Bag', abbreviation: 'bag' },
      { name: 'Block', abbreviation: 'block' },
      { name: 'Brick', abbreviation: 'brick' },
      { name: 'Tile', abbreviation: 'tile' },
      { name: 'Plank', abbreviation: 'plank' },
      { name: 'Board', abbreviation: 'board' },
      { name: 'Length', abbreviation: 'length' },
      { name: 'Sheet', abbreviation: 'sheet' },
      { name: 'Bundle', abbreviation: 'bundle' },
      { name: 'Roll', abbreviation: 'roll' },
      { name: 'Rod', abbreviation: 'rod' },
      { name: 'Bar', abbreviation: 'bar' },
      { name: 'Piece', abbreviation: 'pc' },
      { name: 'Trip', abbreviation: 'trip' },
      { name: 'Load', abbreviation: 'load' },
      { name: 'Truckload', abbreviation: 'truckload' },
      { name: 'Cubic Metre', abbreviation: 'm³' },
      { name: 'Cubic Foot', abbreviation: 'ft³' },
      { name: 'Tonne', abbreviation: 'tonne' },
    ],
  },
  food_agricultural: {
    name: 'Food / Agricultural Units',
    // Spec listed Bunch twice and Basket twice; Tubber normalized to Tuber.
    units: [
      { name: 'Cup', abbreviation: 'cup' },
      { name: 'Spoon', abbreviation: 'spoon' },
      { name: 'Tablespoon', abbreviation: 'tbsp' },
      { name: 'Teaspoon', abbreviation: 'tsp' },
      { name: 'Bowl', abbreviation: 'bowl' },
      { name: 'Plate', abbreviation: 'plate' },
      { name: 'Basket', abbreviation: 'basket' },
      { name: 'Crate', abbreviation: 'crate' },
      { name: 'Bunch', abbreviation: 'bunch' },
      { name: 'Head', abbreviation: 'head' },
      { name: 'Cob', abbreviation: 'cob' },
      { name: 'Bunch/Cluster', abbreviation: 'cluster' },
      { name: 'Tray', abbreviation: 'tray' },
      { name: 'Tin', abbreviation: 'tin' },
      { name: 'Sack', abbreviation: 'sack' },
      { name: 'Bag', abbreviation: 'bag' },
      { name: 'Heap', abbreviation: 'heap' },
      { name: 'Tub', abbreviation: 'tub' },
      { name: 'Tuber', abbreviation: 'tuber' },
    ],
  },
  packaging_wholesale: {
    name: 'Packaging / Wholesale Units',
    units: [
      { name: 'Sachet', abbreviation: 'sachet' },
      { name: 'Carton', abbreviation: 'ctn' },
      { name: 'Pack', abbreviation: 'pack' },
      { name: 'Packet', abbreviation: 'pkt' },
      { name: 'Box', abbreviation: 'box' },
      { name: 'Case', abbreviation: 'case' },
      { name: 'Pallet', abbreviation: 'pallet' },
      { name: 'Crate', abbreviation: 'crate' },
      { name: 'Bundle', abbreviation: 'bdl' },
      { name: 'Dozen', abbreviation: 'doz' },
      { name: 'Gross', abbreviation: 'gr' },
      { name: 'Shrink Pack', abbreviation: 'shrink' },
      { name: 'Multipack', abbreviation: 'multipack' },
      { name: 'Envelope', abbreviation: 'env' },
      { name: 'Sleeve', abbreviation: 'sleeve' },
      { name: 'Roll', abbreviation: 'roll' },
      { name: 'Tube', abbreviation: 'tube' },
      { name: 'Blister Pack', abbreviation: 'blister' },
    ],
  },
  automotive: {
    name: 'Automotive / Spare Parts Units',
    units: [
      { name: 'Piece', abbreviation: 'pc' },
      { name: 'Pair', abbreviation: 'pair' },
      { name: 'Set', abbreviation: 'set' },
      { name: 'Kit', abbreviation: 'kit' },
      { name: 'Litre', abbreviation: 'L' },
      { name: 'Gallon', abbreviation: 'gal' },
      { name: 'Tyre', abbreviation: 'tyre' },
      { name: 'Battery', abbreviation: 'battery' },
      { name: 'Roll', abbreviation: 'roll' },
      { name: 'Length', abbreviation: 'length' },
      { name: 'Pack', abbreviation: 'pack' },
      { name: 'Box', abbreviation: 'box' },
    ],
  },
  services_time: {
    name: 'Services / Time-Based Units',
    units: [
      { name: 'Hour', abbreviation: 'hr' },
      { name: 'Minute', abbreviation: 'min' },
      { name: 'Day', abbreviation: 'day' },
      { name: 'Week', abbreviation: 'wk' },
      { name: 'Month', abbreviation: 'month' },
      { name: 'Year', abbreviation: 'yr' },
      { name: 'Session', abbreviation: 'session' },
      { name: 'Visit', abbreviation: 'visit' },
      { name: 'Trip', abbreviation: 'trip' },
      { name: 'Job', abbreviation: 'job' },
      { name: 'Project', abbreviation: 'project' },
      { name: 'Subscription', abbreviation: 'sub' },
      { name: 'Appointment', abbreviation: 'appt' },
    ],
  },
};

export function compareSeedToExpected(seedUnits: { category_code: string; name: string; abbreviation: string }[]) {
  const report: Array<{
    category_code: string;
    category_name: string;
    expected: number;
    seeded: number;
    missing: ExpectedUnit[];
    abbreviation_mismatches: Array<{ name: string; expected: string; seeded: string }>;
    extras: Array<{ name: string; abbreviation: string }>;
  }> = [];

  for (const [code, cat] of Object.entries(EXPECTED_UOM_CATALOG)) {
    const seeded = seedUnits.filter((u) => u.category_code === code);
    const byName = new Map(seeded.map((u) => [u.name.toLowerCase(), u]));
    const missing: ExpectedUnit[] = [];
    const abbreviation_mismatches: Array<{ name: string; expected: string; seeded: string }> = [];
    for (const exp of cat.units) {
      const hit = byName.get(exp.name.toLowerCase());
      if (!hit) missing.push(exp);
      else if (hit.abbreviation !== exp.abbreviation) {
        abbreviation_mismatches.push({
          name: exp.name,
          expected: exp.abbreviation,
          seeded: hit.abbreviation,
        });
      }
    }
    const expectedNames = new Set(cat.units.map((u) => u.name.toLowerCase()));
    const extras = seeded
      .filter((u) => !expectedNames.has(u.name.toLowerCase()))
      .map((u) => ({ name: u.name, abbreviation: u.abbreviation }));
    report.push({
      category_code: code,
      category_name: cat.name,
      expected: cat.units.length,
      seeded: seeded.length,
      missing,
      abbreviation_mismatches,
      extras,
    });
  }
  return report;
}
