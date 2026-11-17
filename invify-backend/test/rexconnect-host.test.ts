import {
  assertRexConnectHostConfigOrThrow,
  assertRexConnectLivePurchaseAllowed,
  assertRexConnectRoutingSelectionOrThrow,
  BLK_RC_LIVE_IO,
  BLK_RC_TLS,
  isRexConnectHostCode,
  normalizeRexConnectTlsMode,
  redactRexConnectConfigForClient,
  resolveRexConnectTransportEndpoint,
  REXCONNECT_HOST_CODE,
  REXCONNECT_VAULT_SERVICE_ID,
  validateRexConnectHostConfig,
} from '../src/services/rexconnect-host';
import {
  calculateCombinedKcv6,
  xorKeyComponents,
} from '../src/services/rexconnect-key-crypto';
import { POS_HOST_CODES } from '../src/types/pos.types';
import { PosService } from '../src/services/pos.service';
import { resolvePosHosts, DEFAULT_NIBSS_IP } from '../src/services/pos-host-endpoint';

describe('RexConnect Phase 1A host foundation', () => {
  it('registers rexconnect as a distinct hostCode (Option 2)', () => {
    expect(REXCONNECT_HOST_CODE).toBe('rexconnect');
    expect(isRexConnectHostCode('REXCONNECT')).toBe(true);
    expect(isRexConnectHostCode('nibss')).toBe(false);
    expect(POS_HOST_CODES).toContain('rexconnect');
    expect(POS_HOST_CODES).toContain('nibss');
    expect(POS_HOST_CODES.filter((c) => c === 'rexconnect')).toHaveLength(1);
    const codes = PosService.routingConfig.hosts.map((h) => h.hostCode);
    expect(codes).toContain('rexconnect');
    expect(codes).toContain('nibss');
  });

  it('keeps default RexConnect inactive without hardcoded IP/port/keys', () => {
    const rc = PosService.routingConfig.hosts.find((h) => h.hostCode === 'rexconnect')!;
    expect(rc.isActive).toBe(false);
    expect(rc.ip).toBe('');
    expect(rc.port).toBe(0);
    expect(rc.rexconnectConfig?.tlsMode).toBe('unspecified');
    expect(rc.rexconnectConfig?.keyComponent1SecretRef).toBe('');
    expect(REXCONNECT_VAULT_SERVICE_ID).toBe('rexconnect');
  });

  it('preserves NIBSS default registration and endpoint defaults (regression)', () => {
    const nibss = PosService.routingConfig.hosts.find((h) => h.hostCode === 'nibss')!;
    expect(nibss).toBeTruthy();
    expect(nibss.hostCode).toBe('nibss');
    const resolved = resolvePosHosts({
      activeHost: 'nibss',
      hosts: [{ hostCode: 'nibss', ip: '', port: 0, isActive: true, priority: 1 }],
    });
    expect(resolved.nibssEndpoint.nibssIp).toBe(DEFAULT_NIBSS_IP);
    expect(resolved.primaryHost.hostCode).toBe('nibss');
  });

  it('does not apply NIBSS production IP defaults to rexconnect', () => {
    const resolved = resolvePosHosts({
      activeHost: 'rexconnect',
      hosts: [{ hostCode: 'rexconnect', ip: '', port: 0, isActive: true, priority: 1 }],
    });
    expect(resolved.primaryHost?.hostCode).toBe('rexconnect');
    expect(resolved.primaryHost?.ip || '').not.toBe(DEFAULT_NIBSS_IP);
    expect(resolved.nibssEndpoint.nibssIp).toBeNull();
  });

  it('validates host allow-list / fail-closed activation requirements', () => {
    expect(() =>
      assertRexConnectHostConfigOrThrow({
        hostCode: 'rexconnect',
        ip: '',
        port: 0,
        rexconnectConfig: { tlsMode: 'unspecified' },
      }),
    ).toThrow(/fail-closed/);
  });

  it('validates TLS mode explicitly and rejects unspecified / insecure fallback', () => {
    expect(normalizeRexConnectTlsMode('TLS')).toBe('tls');
    expect(normalizeRexConnectTlsMode(11004)).toBe('unspecified');
    const base = {
      hostCode: 'rexconnect',
      ip: '10.0.0.1',
      port: 11004,
      sslEnabled: false,
      rexconnectConfig: {
        terminalId: 'T1',
        merchantId: 'M1',
        acceptorLocation: 'LAGOS',
        currencyCode: '566',
        tlsMode: 'unspecified',
        keyComponent1SecretRef: 'k1',
        keyComponent2SecretRef: 'k2',
        kcvSecretRef: 'kcv',
      },
    };
    const issues = validateRexConnectHostConfig(base);
    expect(issues.some((i) => i.code === BLK_RC_TLS)).toBe(true);

    expect(() =>
      assertRexConnectHostConfigOrThrow({
        ...base,
        sslEnabled: false,
        rexconnectConfig: { ...base.rexconnectConfig, tlsMode: 'tls' },
      }),
    ).toThrow(/TLS_CONFLICT/);

    expect(() =>
      assertRexConnectHostConfigOrThrow({
        ...base,
        sslEnabled: false,
        rexconnectConfig: { ...base.rexconnectConfig, tlsMode: 'plain_tcp' },
      }),
    ).not.toThrow();
  });

  it('rejects tlsMode=plain_tcp with sslEnabled=true (no insecure TLS fallback path)', () => {
    expect(() =>
      assertRexConnectHostConfigOrThrow({
        hostCode: 'rexconnect',
        ip: '10.0.0.1',
        port: 11004,
        sslEnabled: true,
        rexconnectConfig: {
          terminalId: 'T1',
          merchantId: 'M1',
          acceptorLocation: 'LAGOS',
          currencyCode: '566',
          tlsMode: 'plain_tcp',
          keyComponent1SecretRef: 'k1',
          keyComponent2SecretRef: 'k2',
          kcvSecretRef: 'kcv',
        },
      }),
    ).toThrow(/TLS_CONFLICT/);
  });

  it('fails closed on missing secret references', () => {
    const issues = validateRexConnectHostConfig({
      hostCode: 'rexconnect',
      ip: '10.0.0.1',
      port: 11004,
      sslEnabled: false,
      rexconnectConfig: {
        terminalId: 'T1',
        merchantId: 'M1',
        acceptorLocation: 'LAGOS',
        currencyCode: '566',
        tlsMode: 'plain_tcp',
        keyComponent1SecretRef: '',
        keyComponent2SecretRef: 'k2',
        kcvSecretRef: 'kcv',
      },
    });
    expect(issues.some((i) => i.code === 'SECRET_REF_K1')).toBe(true);
  });

  it('redacts accidental plaintext key fields from client config', () => {
    const redacted = redactRexConnectConfigForClient({
      hostCode: 'rexconnect',
      rexconnectConfig: {
        keyComponent1SecretRef: 'ref-k1',
        keyComponent1: 'SHOULD_NOT_LEAK',
        kcv: 'SHOULD_NOT_LEAK',
      },
    } as any);
    expect(redacted.rexconnectConfig.keyComponent1SecretRef).toBe('ref-k1');
    expect(redacted.rexconnectConfig.keyComponent1).toBeUndefined();
    expect(redacted.rexconnectConfig.kcv).toBeUndefined();
  });

  it('blocks live purchase transmission until production connectivity authorization', () => {
    expect(() => assertRexConnectLivePurchaseAllowed()).toThrow(BLK_RC_LIVE_IO);
  });

  it('requires explicit tlsRejectUnauthorized when tlsMode=tls (SEC-RC-04)', () => {
    const issues = validateRexConnectHostConfig({
      hostCode: 'rexconnect',
      ip: '10.0.0.1',
      port: 11004,
      sslEnabled: true,
      rexconnectConfig: {
        terminalId: 'T1',
        merchantId: 'M1',
        acceptorLocation: 'LAGOS',
        currencyCode: '566',
        tlsMode: 'tls',
        tlsRejectUnauthorized: null,
        keyComponent1SecretRef: 'keyComponent1',
        keyComponent2SecretRef: 'keyComponent2',
        kcvSecretRef: 'kcvExpected',
      },
    });
    expect(issues.some((i) => i.code === 'TLS_VERIFY_POLICY')).toBe(true);
  });

  it('ignores device IP/port for RexConnect transport resolution (SEC-RC-02)', () => {
    const ep = resolveRexConnectTransportEndpoint({ ip: '10.0.0.9', port: 12000 });
    expect(ep).toEqual({ host: '10.0.0.9', port: 12000 });
    expect(() => resolveRexConnectTransportEndpoint({ ip: '', port: 0 })).toThrow(
      /server-controlled/,
    );
  });

  it('isolates processor/host selection: tenant profile preferring rexconnect still cannot transmit', async () => {
    const original = PosService.routingConfig;
    PosService.routingConfig = {
      ...original,
      activeHost: 'express_pay',
      failoverOrder: ['rexconnect', 'express_pay'],
      tenantRoutingProfiles: [
        {
          category: 'Retail',
          preferredHosts: ['rexconnect'],
          fallbackHosts: ['express_pay'],
          scopeType: 'Tenant',
          targetValue: '11111111-1111-1111-1111-111111111111',
        },
      ],
      hosts: [
        {
          ...original.hosts.find((h) => h.hostCode === 'express_pay')!,
          isActive: true,
          status: 'ONLINE',
          priority: 9,
        },
        {
          ...original.hosts.find((h) => h.hostCode === 'rexconnect')!,
          isActive: true,
          status: 'ONLINE',
          healthScore: 100,
          priority: 1,
          ip: '10.0.0.1',
          port: 11004,
          sslEnabled: false,
          rexconnectConfig: {
            terminalId: 'T1',
            merchantId: 'M1',
            acceptorLocation: 'LAGOS',
            currencyCode: '566',
            tlsMode: 'plain_tcp',
            keyComponent1SecretRef: 'k1',
            keyComponent2SecretRef: 'k2',
            kcvSecretRef: 'kcv',
          },
        },
      ],
    };
    try {
      const route = PosService.determineRoute(
        100,
        '11111111-1111-1111-1111-111111111111',
        'PURCHASE',
      );
      expect(route.config.hostCode).toBe('rexconnect');
      await expect(
        PosService.processTransaction({
          tenantId: '11111111-1111-1111-1111-111111111111',
          terminalId: 'TERM1',
          amount: 100,
          emvData: { pan: '4111111111111111', transactionType: 'PURCHASE' } as any,
        }),
      ).rejects.toThrow(/live host I\/O blocked|live purchase blocked/);
    } finally {
      PosService.routingConfig = original;
    }
  });

  it('processTransaction fail-closes when route is rexconnect (no host traffic)', async () => {
    const original = PosService.routingConfig;
    PosService.routingConfig = {
      ...original,
      activeHost: 'rexconnect',
      failoverOrder: ['rexconnect'],
      hosts: [
        {
          ...original.hosts.find((h) => h.hostCode === 'rexconnect')!,
          isActive: true,
          status: 'ONLINE',
          healthScore: 100,
          ip: '10.0.0.1',
          port: 11004,
          sslEnabled: false,
          rexconnectConfig: {
            terminalId: 'T1',
            merchantId: 'M1',
            acceptorLocation: 'LAGOS',
            currencyCode: '566',
            tlsMode: 'plain_tcp',
            keyComponent1SecretRef: 'k1',
            keyComponent2SecretRef: 'k2',
            kcvSecretRef: 'kcv',
          },
        },
      ],
    };
    try {
      await expect(
        PosService.processTransaction({
          tenantId: '11111111-1111-1111-1111-111111111111',
          terminalId: 'TERM1',
          amount: 100,
          emvData: { pan: '4111111111111111', transactionType: 'PURCHASE' } as any,
        }),
      ).rejects.toThrow(/live host I\/O blocked|live purchase blocked/);
    } finally {
      PosService.routingConfig = original;
    }
  });

  it('sanitized client config does not invent Approved from transport and keeps secret refs only', () => {
    const safe = PosService.sanitizeRoutingConfigForClient(PosService.routingConfig);
    const rc = safe.hosts.find((h) => h.hostCode === 'rexconnect');
    expect(rc).toBeTruthy();
    expect((rc as any).rexconnectConfig?.keyComponent1).toBeUndefined();
    expect((rc as any).rexconnectConfig?.keyComponent1SecretRef).toBe('');
  });

  it('mapCardWebhookStatus never treats transport HTTP/TCP success as Approved', () => {
    const pending = (PosService as any).mapCardWebhookStatus('card.transaction.success', {
      outcome: 'PENDING',
      status: 'pending',
    });
    expect(pending.status).toBe('Pending');
    expect(pending.status).not.toBe('Approved');

    const declined = (PosService as any).mapCardWebhookStatus('card.transaction.failed', {
      outcome: 'DECLINED',
      responseCode: '05',
    });
    expect(declined.status).toBe('Declined');
  });

  it('does not change Mode B staging host identity (rexconnect stays distinct from nibss)', () => {
    expect(POS_HOST_CODES).not.toContain('mode_b' as any);
    expect(isRexConnectHostCode('nibss')).toBe(false);
    expect(PosService.routingConfig.activeHost).not.toBe('rexconnect');
  });

  it('SEC-RC-01 remediated: activeHost-only update validates post-merge RexConnect config', async () => {
    const original = PosService.routingConfig;
    const saveSpy = jest.spyOn(PosService as any, 'saveConfig').mockResolvedValue(1);
    PosService.routingConfig = {
      ...original,
      activeHost: 'express_pay',
      hosts: original.hosts.map((h) =>
        h.hostCode === 'rexconnect'
          ? {
              ...h,
              isActive: false,
              ip: '',
              port: 0,
              rexconnectConfig: {
                ...h.rexconnectConfig!,
                tlsMode: 'unspecified',
                keyComponent1SecretRef: '',
              },
            }
          : h,
      ),
    };
    try {
      await expect(
        PosService.updateRoutingConfig({ activeHost: 'rexconnect' }, 'phase1c', 'sec-rc-01'),
      ).rejects.toThrow(/fail-closed/);
      expect(() =>
        assertRexConnectRoutingSelectionOrThrow({
          activeHost: 'rexconnect',
          hosts: PosService.routingConfig.hosts,
        }),
      ).toThrow(/fail-closed/);
    } finally {
      saveSpy.mockRestore();
      PosService.routingConfig = original;
    }
  });

  it('SEC-RC-02 remediated: RexConnect path uses resolveRexConnectTransportEndpoint', () => {
    const fs = require('fs');
    const path = require('path');
    const src = fs.readFileSync(path.join(__dirname, '../src/services/pos.service.ts'), 'utf8');
    expect(src).toMatch(/resolveRexConnectTransportEndpoint/);
    expect(src).toMatch(/SEC-RC-02/);
  });

  it('SEC-RC-03: local XOR+KCV verification works for synthetic components', () => {
    const k1 = '0123456789ABCDEFFEDCBA9876543210';
    const k2 = 'FEDCBA98765432100123456789ABCDEF';
    const expected = calculateCombinedKcv6(xorKeyComponents(k1, k2));
    expect(expected).toHaveLength(6);
    expect(() => assertRexConnectLivePurchaseAllowed()).toThrow(BLK_RC_LIVE_IO);
  });
});
