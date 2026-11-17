/**
 * RexConnect key-component crypto — mirrors verified NIBSS/mPOS Direct pattern:
 * - Components: 32-char hex (16 bytes)
 * - Combine: byte-wise XOR (ISOUtil.hexor / MposKeyExchangeService.buildZmk)
 * - KCV: first 6 hex chars of 3DES-ECB encrypt of 8 zero bytes under combined key
 *   (PinBlockEncryptionUtil.EncryptKey(clearKey, padleft("0",16,'0')) truncated to 6 —
 *    owner confirms RexConnect combined KCV length is 6)
 *
 * Never log component values, combined keys, or KCV secrets.
 */

import * as crypto from 'crypto';

export const REXCONNECT_KEY_HEX_LENGTH = 32;
export const REXCONNECT_KCV_HEX_LENGTH = 6;

export type RexConnectKeyMaterialIssue = { code: string; message: string };

function normalizeHex(raw: unknown): string {
  return String(raw || '')
    .replace(/\s+/g, '')
    .toUpperCase();
}

export function assertRexConnectComponentFormat(raw: unknown, label: string): string {
  const hex = normalizeHex(raw);
  if (!/^[0-9A-F]+$/.test(hex)) {
    throw new Error(`[RexConnect] ${label} must be hexadecimal`);
  }
  if (hex.length !== REXCONNECT_KEY_HEX_LENGTH) {
    throw new Error(
      `[RexConnect] ${label} must be ${REXCONNECT_KEY_HEX_LENGTH} hex characters (NIBSS-pattern key length)`,
    );
  }
  return hex;
}

export function assertRexConnectExpectedKcvFormat(raw: unknown): string {
  const hex = normalizeHex(raw);
  if (!/^[0-9A-F]+$/.test(hex)) {
    throw new Error('[RexConnect] expected KCV must be hexadecimal');
  }
  if (hex.length !== REXCONNECT_KCV_HEX_LENGTH) {
    throw new Error(
      `[RexConnect] expected KCV must be ${REXCONNECT_KCV_HEX_LENGTH} hex characters`,
    );
  }
  return hex;
}

/** Same semantics as org.jpos.iso.ISOUtil.hexor / MposKeyExchangeService.buildZmk. */
export function xorKeyComponents(component1: string, component2: string): string {
  const a = assertRexConnectComponentFormat(component1, 'keyComponent1');
  const b = assertRexConnectComponentFormat(component2, 'keyComponent2');
  const A = Buffer.from(a, 'hex');
  const B = Buffer.from(b, 'hex');
  const out = Buffer.alloc(A.length);
  for (let i = 0; i < A.length; i++) out[i] = A[i] ^ B[i];
  return out.toString('hex').toUpperCase();
}

/**
 * 2-key 3DES (K1||K2||K1) ECB encrypt of 8 zero bytes; return first 6 hex chars.
 * Matches Java DESede SecretKeySpec(16-byte key) + EncryptKey(..., 16 zero nibbles).
 */
export function calculateCombinedKcv6(combinedKey32Hex: string): string {
  const key16 = Buffer.from(assertRexConnectComponentFormat(combinedKey32Hex, 'combinedKey'), 'hex');
  const key24 = Buffer.concat([key16, key16.subarray(0, 8)]);
  const cipher = crypto.createCipheriv('des-ede3-ecb', key24, null);
  cipher.setAutoPadding(false);
  const encrypted = Buffer.concat([cipher.update(Buffer.alloc(8, 0)), cipher.final()]);
  return encrypted.toString('hex').toUpperCase().slice(0, REXCONNECT_KCV_HEX_LENGTH);
}

export function verifyRexConnectKeyComponents(params: {
  keyComponent1: string;
  keyComponent2: string;
  expectedKcv: string;
}): { ok: true; combinedKeyLength: number; kcvLength: number } {
  const expected = assertRexConnectExpectedKcvFormat(params.expectedKcv);
  const combined = xorKeyComponents(params.keyComponent1, params.keyComponent2);
  const calculated = calculateCombinedKcv6(combined);
  if (calculated !== expected) {
    throw new Error('[RexConnect] KCV_MISMATCH: calculated KCV does not match expected KCV');
  }
  return {
    ok: true,
    combinedKeyLength: combined.length,
    kcvLength: calculated.length,
  };
}

/** Zeroize string references where possible (best-effort in JS). */
export function scrubSecret(value: string | null | undefined): void {
  // Intentionally no-op beyond discouraging reuse — JS strings are immutable.
  void value;
}
