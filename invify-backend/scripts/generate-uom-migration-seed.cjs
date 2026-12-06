/**
 * Generates SQL seed from uom-seed.ts (keeps SQL identical to TypeScript seed).
 */
const fs = require('fs');
const path = require('path');
const ts = require('typescript');

const seedPath = path.join(__dirname, '../src/services/uom/uom-seed.ts');
const src = fs.readFileSync(seedPath, 'utf8');

// Compile the seed module in-memory and evaluate exports
const compiled = ts.transpileModule(src, {
  compilerOptions: { module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2019 },
}).outputText;

const mod = { exports: {} };
const fn = new Function('exports', 'module', 'require', compiled);
fn(mod.exports, mod, require);
const { UOM_SEED_CATEGORIES, UOM_SEED_UNITS, assertSeedIntegrity } = mod.exports;
const stats = assertSeedIntegrity();

const esc = (s) => String(s).replace(/'/g, "''");

const lines = [];
lines.push('-- Seed generated from src/services/uom/uom-seed.ts — do not edit by hand');
lines.push(`-- categories=${stats.categories} units=${stats.units}`);
lines.push('INSERT INTO public.measurement_categories (id, code, name, sort_order, dimension_family, is_system)');
lines.push('VALUES');
UOM_SEED_CATEGORIES.forEach((c, i) => {
  const comma = i === UOM_SEED_CATEGORIES.length - 1 ? '' : ',';
  lines.push(
    `  (uuid_generate_v5(uuid_ns_oid(), 'invify.uom.category.${c.code}'), '${c.code}', '${esc(c.name)}', ${c.sort_order}, '${c.dimension_family}', true)${comma}`,
  );
});
lines.push('ON CONFLICT (code) DO UPDATE SET');
lines.push('  name = EXCLUDED.name,');
lines.push('  sort_order = EXCLUDED.sort_order,');
lines.push('  dimension_family = EXCLUDED.dimension_family;');
lines.push('');
lines.push('INSERT INTO public.measurement_units (');
lines.push('  id, category_id, code, name, abbreviation, allows_fractional_default, default_precision,');
lines.push('  dimension_code, unit_type, is_system, tenant_id, is_active');
lines.push(')');
lines.push('SELECT');
lines.push("  uuid_generate_v5(uuid_ns_oid(), 'invify.uom.unit.' || v.category_code || '.' || v.code),");
lines.push('  c.id, v.code, v.name, v.abbreviation, v.allows_fractional_default::boolean,');
lines.push('  v.default_precision::integer, v.dimension_code, v.unit_type, true, NULL, true');
lines.push('FROM (VALUES');
UOM_SEED_UNITS.forEach((u, i) => {
  const comma = i === UOM_SEED_UNITS.length - 1 ? '' : ',';
  lines.push(
    `  ('${u.category_code}', '${u.code}', '${esc(u.name)}', '${esc(u.abbreviation)}', ${u.allows_fractional_default}, ${u.default_precision}, '${u.dimension_code}', '${u.unit_type}')${comma}`,
  );
});
lines.push(
  ') AS v(category_code, code, name, abbreviation, allows_fractional_default, default_precision, dimension_code, unit_type)',
);
lines.push('JOIN public.measurement_categories c ON c.code = v.category_code');
lines.push('ON CONFLICT DO NOTHING;');

const out = path.join(__dirname, '../supabase/migrations/_uom_seed_fragment.sql');
fs.writeFileSync(out, lines.join('\n') + '\n', 'utf8');
console.log(JSON.stringify(stats));
console.log('wrote', out);
