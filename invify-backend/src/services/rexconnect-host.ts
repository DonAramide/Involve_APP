/**
 * RexConnect POS host foundation (Phase 1A–1C).
 * Option A + Option 2: dedicated hostCode `rexconnect` on ISO TCP path.
 * Owner Phase 1C: reuse NIBSS payment/key pattern with isolated host config.
 * Live host sockets / purchases remain blocked until sandbox authorization.
 */

export const REXCONNECT_HOST_CODE = 'rexconnect' as const;

/** Explicit TLS posture — never infer from port; unspecified fails closed for activation. */
export type RexConnectTlsMode = 'unspecified' | 'plain_tcp' | 'tls';

export const REXCONNECT_TLS_MODES: readonly RexConnectTlsMode[] = [
  'unspecified',
  'plain_tcp',
  'tls',
] as const;

/** Historical Phase 1A/1B gates — owner Phase 1C confirms NIBSS-pattern reuse for dialect/keys. */
export const BLK_RC_TLS = 'BLK-RC-TLS';
export const BLK_RC_ISO_DIALECT = 'BLK-RC-ISO-DIALECT';
export const BLK_RC_KEY_MGMT = 'BLK-RC-KEY-MGMT';
/** Live RexConnect host I/O blocked until separately authorized production connectivity (no sandbox exists). */
export const BLK_RC_SANDBOX = 'BLK-RC-SANDBOX';
export const BLK_RC_LIVE_IO = 'BLK-RC-LIVE-IO';

export interface RexConnectSecretRefs {
  /** Vault credential key name for component 1 — never the secret value. */
  keyComponent1SecretRef: string;
  keyComponent2SecretRef: string;
  kcvSecretRef: string;
}

export interface RexConnectHostProfile {
  terminalId: string;
  merchantId: string;
  acceptorLocation: string;
  currencyCode: string;
  tlsMode: RexConnectTlsMode;
  /** Explicit Quasar TLS verify flag when tlsMode=tls — never inherit NIBSS default silently. */
  tlsRejectUnauthorized: boolean | null;
  secrets: RexConnectSecretRefs;
}

export type RexConnectValidationIssue = {
  code: string;
  message: string;
};

export function isRexConnectHostCode(code: unknown): boolean {
  return String(code || '').trim().toLowerCase() === REXCONNECT_HOST_CODE;
}

export function normalizeRexConnectTlsMode(raw: unknown): RexConnectTlsMode {
  const v = String(raw || '')
    .trim()
    .toLowerCase();
  if (v === 'plain_tcp' || v === 'plain' || v === 'tcp') return 'plain_tcp';
  if (v === 'tls' || v === 'ssl' || v === 'tls_required') return 'tls';
  if (v === 'unspecified' || v === '' || v === 'unknown') return 'unspecified';
  return 'unspecified';
}

export function parseTlsRejectUnauthorized(raw: unknown): boolean | null {
  if (typeof raw === 'boolean') return raw;
  const v = String(raw ?? '')
    .trim()
    .toLowerCase();
  if (v === 'true' || v === '1' || v === 'yes') return true;
  if (v === 'false' || v === '0' || v === 'no') return false;
  return null;
}

export function parseRexConnectProfile(host: any): RexConnectHostProfile {
  const cfg = host?.rexconnectConfig || {};
  return {
    terminalId: String(cfg.terminalId || '').trim(),
    merchantId: String(cfg.merchantId || cfg.cardAcceptorId || '').trim(),
    acceptorLocation: String(cfg.acceptorLocation || cfg.cardAcceptorLocation || '').trim(),
    currencyCode: String(cfg.currencyCode || cfg.currency || '').trim(),
    tlsMode: normalizeRexConnectTlsMode(cfg.tlsMode ?? host?.tlsMode),
    tlsRejectUnauthorized: parseTlsRejectUnauthorized(
      cfg.tlsRejectUnauthorized ?? cfg.tls_reject_unauthorized,
    ),
    secrets: {
      keyComponent1SecretRef: String(cfg.keyComponent1SecretRef || cfg.secrets?.keyComponent1SecretRef || '').trim(),
      keyComponent2SecretRef: String(cfg.keyComponent2SecretRef || cfg.secrets?.keyComponent2SecretRef || '').trim(),
      kcvSecretRef: String(cfg.kcvSecretRef || cfg.secrets?.kcvSecretRef || '').trim(),
    },
  };
}

/** True when routing selects RexConnect as active, failover, or enabled host. */
export function isRexConnectSelectedInRouting(config: any, host?: any): boolean {
  if (host && isRexConnectHostCode(host.hostCode) && host.isActive) return true;
  if (String(config?.activeHost || '').toLowerCase() === REXCONNECT_HOST_CODE) return true;
  if (
    Array.isArray(config?.failoverOrder) &&
    config.failoverOrder.map((c: string) => String(c).toLowerCase()).includes(REXCONNECT_HOST_CODE)
  ) {
    return true;
  }
  return false;
}

/** Configuration required before RexConnect may be selected/active in routing. */
export function validateRexConnectHostConfig(host: any): RexConnectValidationIssue[] {
  const issues: RexConnectValidationIssue[] = [];
  if (!isRexConnectHostCode(host?.hostCode)) {
    issues.push({ code: 'HOST_CODE', message: 'hostCode must be rexconnect' });
    return issues;
  }

  const ip = String(host?.ip || host?.ipAddress || '').trim();
  const port = Number(host?.port);
  if (!ip) issues.push({ code: 'HOST_IP', message: 'Host IP is required' });
  if (!Number.isFinite(port) || port <= 0) {
    issues.push({ code: 'HOST_PORT', message: 'TCP port must be a positive number' });
  }

  const profile = parseRexConnectProfile(host);
  if (profile.tlsMode === 'unspecified') {
    issues.push({
      code: BLK_RC_TLS,
      message: 'TLS mode must be explicitly set to plain_tcp or tls (not inferred from port)',
    });
  }
  if (profile.tlsMode === 'tls' && profile.tlsRejectUnauthorized === null) {
    issues.push({
      code: 'TLS_VERIFY_POLICY',
      message:
        'tlsRejectUnauthorized must be explicitly true or false when tlsMode=tls (no silent NIBSS inherit)',
    });
  }
  if (!profile.terminalId) issues.push({ code: 'TERMINAL_ID', message: 'Terminal ID is required' });
  if (!profile.merchantId) issues.push({ code: 'MERCHANT_ID', message: 'Merchant / card acceptor ID is required' });
  if (!profile.acceptorLocation) {
    issues.push({ code: 'ACCEPTOR_LOCATION', message: 'Acceptor location is required' });
  }
  if (!profile.currencyCode) issues.push({ code: 'CURRENCY', message: 'Currency code is required' });
  if (!profile.secrets.keyComponent1SecretRef) {
    issues.push({ code: 'SECRET_REF_K1', message: 'keyComponent1SecretRef is required' });
  }
  if (!profile.secrets.keyComponent2SecretRef) {
    issues.push({ code: 'SECRET_REF_K2', message: 'keyComponent2SecretRef is required' });
  }
  if (!profile.secrets.kcvSecretRef) {
    issues.push({ code: 'SECRET_REF_KCV', message: 'kcvSecretRef is required' });
  }

  if (profile.tlsMode === 'tls' && host?.sslEnabled === false) {
    issues.push({
      code: 'TLS_CONFLICT',
      message: 'tlsMode=tls conflicts with sslEnabled=false (no insecure TLS→plaintext fallback)',
    });
  }
  if (profile.tlsMode === 'plain_tcp' && host?.sslEnabled === true) {
    issues.push({
      code: 'TLS_CONFLICT',
      message: 'tlsMode=plain_tcp conflicts with sslEnabled=true',
    });
  }

  return issues;
}

export function assertRexConnectHostConfigOrThrow(host: any): void {
  const issues = validateRexConnectHostConfig(host);
  if (issues.length) {
    throw new Error(
      `[RexConnect] fail-closed configuration: ${issues.map((i) => `${i.code}:${i.message}`).join('; ')}`,
    );
  }
}

/**
 * SEC-RC-01: validate post-merge routing snapshot whenever RexConnect is selected.
 */
export function assertRexConnectRoutingSelectionOrThrow(routingConfig: any): void {
  const hosts = Array.isArray(routingConfig?.hosts) ? routingConfig.hosts : [];
  const rcHost =
    hosts.find((h: any) => isRexConnectHostCode(h?.hostCode)) ||
    null;
  if (!isRexConnectSelectedInRouting(routingConfig, rcHost || undefined)) return;
  if (!rcHost) {
    throw new Error('[RexConnect] fail-closed: rexconnect selected but host row missing');
  }
  assertRexConnectHostConfigOrThrow(rcHost);
}

/**
 * Live purchase / TCP / key-exchange to RexConnect host blocked until explicit production connectivity auth.
 * Transport success must never imply Approved. (No RexConnect sandbox exists.)
 */
export function assertRexConnectLivePurchaseAllowed(): never {
  throw new Error(
    `[RexConnect] live host I/O blocked (${BLK_RC_LIVE_IO}): await explicit production connectivity authorization`,
  );
}

/** Server-controlled transport endpoint — ignore device-supplied IP/port (SEC-RC-02). */
export function resolveRexConnectTransportEndpoint(routeConfig: any): { host: string; port: number } {
  const host = String(routeConfig?.ip || routeConfig?.host || routeConfig?.ipAddress || '').trim();
  const port = Number(routeConfig?.port || 0);
  if (!host || !Number.isFinite(port) || port <= 0) {
    throw new Error('[RexConnect] server-controlled host IP/port required (device override forbidden)');
  }
  return { host, port };
}

/** Integration vault service identifier for RexConnect secret refs. */
export const REXCONNECT_VAULT_SERVICE_ID = 'rexconnect';

export function redactRexConnectConfigForClient<T extends Record<string, any>>(host: T): T {
  const cloned = JSON.parse(JSON.stringify(host));
  if (cloned.rexconnectConfig) {
    delete cloned.rexconnectConfig.keyComponent1;
    delete cloned.rexconnectConfig.keyComponent2;
    delete cloned.rexconnectConfig.kcv;
    delete cloned.rexconnectConfig.ctmk;
    delete cloned.rexconnectConfig.combinedKey;
    delete cloned.rexconnectConfig.zmk;
    if (cloned.rexconnectConfig.secrets) {
      delete cloned.rexconnectConfig.secrets.keyComponent1;
      delete cloned.rexconnectConfig.secrets.keyComponent2;
      delete cloned.rexconnectConfig.secrets.kcv;
    }
  }
  return cloned;
}
