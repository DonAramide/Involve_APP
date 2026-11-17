/**
 * Phase 1D preflight: report IntegrationVault presence metadata only.
 * Never prints secret values.
 */
import * as path from 'path';
import * as fs from 'fs';

function loadEnvFile(filePath: string) {
  if (!fs.existsSync(filePath)) return;
  const raw = fs.readFileSync(filePath, 'utf8');
  for (const line of raw.split(/\r?\n/)) {
    const trimmed = line.trim();
    if (!trimmed || trimmed.startsWith('#')) continue;
    const eq = trimmed.indexOf('=');
    if (eq <= 0) continue;
    const key = trimmed.slice(0, eq).trim();
    let val = trimmed.slice(eq + 1).trim();
    if (
      (val.startsWith('"') && val.endsWith('"')) ||
      (val.startsWith("'") && val.endsWith("'"))
    ) {
      val = val.slice(1, -1);
    }
    if (!process.env[key]) process.env[key] = val;
  }
}

async function main() {
  loadEnvFile(path.resolve('C:/dev/Involve_APP/invify-backend/.env'));
  // Prefer staging URL if present for sandbox preflight — still presence-only.
  if (process.env.STAGING_SUPABASE_URL && !process.env.FORCE_PROD_SUPABASE) {
    process.env.SUPABASE_URL = process.env.STAGING_SUPABASE_URL;
  }

  const result: any = {
    vaultReachable: false,
    serviceFound: false,
    supabaseHost: process.env.SUPABASE_URL
      ? String(process.env.SUPABASE_URL).replace(/^https?:\/\//, '').split('/')[0]
      : null,
    keys: {
      keyComponent1: { stagingPresent: false, productionPresent: false },
      keyComponent2: { stagingPresent: false, productionPresent: false },
      kcvExpected: { stagingPresent: false, productionPresent: false },
    },
    error: null as string | null,
  };

  try {
    const { IntegrationVaultService } = require('../src/services/integration-vault.service');
    const list = await IntegrationVaultService.listIntegrations('GLOBAL');
    result.vaultReachable = true;
    const rc = (list || []).find((i: any) => String(i.service_identifier || '') === 'rexconnect');
    result.serviceFound = !!rc;
    const creds = (rc && rc.integration_credentials) || [];
    for (const c of creds) {
      const name = String(c.key_name || '');
      const env = String(c.environment || '').toUpperCase();
      const active = String(c.status || '').toUpperCase() === 'ACTIVE';
      if (!(name in result.keys) || !active) continue;
      if (env === 'STAGING') result.keys[name].stagingPresent = true;
      if (env === 'PRODUCTION') result.keys[name].productionPresent = true;
    }
  } catch (e: any) {
    result.error = String(e?.message || e).slice(0, 240);
  }

  // eslint-disable-next-line no-console
  console.log(JSON.stringify(result));
}

main();
