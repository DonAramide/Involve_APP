import {
  calculateCombinedKcv6,
  REXCONNECT_KCV_HEX_LENGTH,
  REXCONNECT_KEY_HEX_LENGTH,
  verifyRexConnectKeyComponents,
  xorKeyComponents,
} from '../src/services/rexconnect-key-crypto';

/** Synthetic non-production vectors — not vendor secrets. */
const SYN_K1 = '0123456789ABCDEFFEDCBA9876543210';
const SYN_K2 = 'FEDCBA98765432100123456789ABCDEF';

describe('RexConnect NIBSS-pattern key crypto', () => {
  it('XORs two 32-char hex components (ISOUtil.hexor / buildZmk pattern)', () => {
    const combined = xorKeyComponents(SYN_K1, SYN_K2);
    expect(combined).toHaveLength(REXCONNECT_KEY_HEX_LENGTH);
    expect(combined).toMatch(/^[0-9A-F]{32}$/);
    expect(xorKeyComponents(SYN_K1, SYN_K1)).toBe('00000000000000000000000000000000');
  });

  it('calculates 6-character KCV via 3DES-ECB encrypt of zero block', () => {
    const combined = xorKeyComponents(SYN_K1, SYN_K2);
    const kcv = calculateCombinedKcv6(combined);
    expect(kcv).toHaveLength(REXCONNECT_KCV_HEX_LENGTH);
    expect(kcv).toBe('CAAAAF');
  });

  it('verifies matching expected KCV and rejects mismatch', () => {
    const expected = calculateCombinedKcv6(xorKeyComponents(SYN_K1, SYN_K2));
    expect(
      verifyRexConnectKeyComponents({
        keyComponent1: SYN_K1,
        keyComponent2: SYN_K2,
        expectedKcv: expected,
      }).ok,
    ).toBe(true);

    expect(() =>
      verifyRexConnectKeyComponents({
        keyComponent1: SYN_K1,
        keyComponent2: SYN_K2,
        expectedKcv: '000000',
      }),
    ).toThrow(/KCV_MISMATCH/);
  });

  it('rejects invalid key length / KCV length', () => {
    expect(() => xorKeyComponents('ABCD', SYN_K2)).toThrow(/32 hex/);
    expect(() =>
      verifyRexConnectKeyComponents({
        keyComponent1: SYN_K1,
        keyComponent2: SYN_K2,
        expectedKcv: 'ABC',
      }),
    ).toThrow(/6 hex/);
  });
});
