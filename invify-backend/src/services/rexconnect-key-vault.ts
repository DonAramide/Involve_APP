/**
 * Resolve RexConnect key components + expected KCV from IntegrationVault.
 * Values stay inside this secure boundary; callers must not log or return them.
 */

import { IntegrationVaultService } from './integration-vault.service';
import {
  REXCONNECT_VAULT_SERVICE_ID,
  parseRexConnectProfile,
} from './rexconnect-host';
import { verifyRexConnectKeyComponents, scrubSecret } from './rexconnect-key-crypto';

export const REXCONNECT_VAULT_KEY_COMPONENT_1 = 'keyComponent1';
export const REXCONNECT_VAULT_KEY_COMPONENT_2 = 'keyComponent2';
export const REXCONNECT_VAULT_KCV_EXPECTED = 'kcvExpected';

export type RexConnectVaultEnvironment = 'STAGING' | 'PRODUCTION';

export function resolveRexConnectVaultEnvironment(
  explicit?: string | null,
): RexConnectVaultEnvironment {
  const raw = String(explicit || process.env.REXCONNECT_VAULT_ENV || process.env.NODE_ENV || '')
    .trim()
    .toUpperCase();
  if (raw === 'PRODUCTION' || raw === 'PROD') return 'PRODUCTION';
  // Default non-prod to STAGING — production injection requires separate authorization.
  return 'STAGING';
}

export async function resolveRexConnectVaultSecrets(params: {
  environment?: RexConnectVaultEnvironment;
  serviceId?: string;
}): Promise<{ keyComponent1: string; keyComponent2: string; expectedKcv: string }> {
  const environment = params.environment || resolveRexConnectVaultEnvironment();
  const serviceId = params.serviceId || REXCONNECT_VAULT_SERVICE_ID;

  if (environment === 'PRODUCTION' && String(process.env.REXCONNECT_ALLOW_PRODUCTION_KEYS || '') !== 'true') {
    throw new Error(
      '[RexConnect] PRODUCTION vault resolve blocked (REXCONNECT_ALLOW_PRODUCTION_KEYS not set)',
    );
  }

  const keyComponent1 = await IntegrationVaultService.getDecryptedCredential(
    serviceId,
    environment,
    undefined,
    REXCONNECT_VAULT_KEY_COMPONENT_1,
  );
  const keyComponent2 = await IntegrationVaultService.getDecryptedCredential(
    serviceId,
    environment,
    undefined,
    REXCONNECT_VAULT_KEY_COMPONENT_2,
  );
  const expectedKcv = await IntegrationVaultService.getDecryptedCredential(
    serviceId,
    environment,
    undefined,
    REXCONNECT_VAULT_KCV_EXPECTED,
  );

  if (!keyComponent1) throw new Error('[RexConnect] SECRET_MISSING: keyComponent1');
  if (!keyComponent2) throw new Error('[RexConnect] SECRET_MISSING: keyComponent2');
  if (!expectedKcv) throw new Error('[RexConnect] SECRET_MISSING: kcvExpected');

  return { keyComponent1, keyComponent2, expectedKcv };
}

/**
 * Resolve vault refs for a host profile and verify XOR+KCV (NIBSS pattern).
 * Does not return key material.
 */
export async function assertRexConnectVaultKeysVerifiedOrThrow(
  host: any,
  options?: { environment?: RexConnectVaultEnvironment },
): Promise<{ verified: true; environment: RexConnectVaultEnvironment }> {
  const profile = parseRexConnectProfile(host);
  if (!profile.secrets.keyComponent1SecretRef) {
    throw new Error('[RexConnect] SECRET_REF_K1 missing');
  }
  if (!profile.secrets.keyComponent2SecretRef) {
    throw new Error('[RexConnect] SECRET_REF_K2 missing');
  }
  if (!profile.secrets.kcvSecretRef) {
    throw new Error('[RexConnect] SECRET_REF_KCV missing');
  }

  const environment = options?.environment || resolveRexConnectVaultEnvironment();
  let material: { keyComponent1: string; keyComponent2: string; expectedKcv: string } | null = null;
  try {
    material = await resolveRexConnectVaultSecrets({ environment });
    verifyRexConnectKeyComponents(material);
    return { verified: true, environment };
  } finally {
    if (material) {
      scrubSecret(material.keyComponent1);
      scrubSecret(material.keyComponent2);
      scrubSecret(material.expectedKcv);
    }
  }
}
