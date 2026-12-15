import {
  decryptAtRest,
  encryptAtRest,
  hashPassword,
  validatePasswordStrength,
  verifyPassword,
} from './password.util';
import {
  buildOtpAuthUri,
  generateRecoveryCodes,
  generateTotpCode,
  generateTotpSecret,
  verifyTotpCode,
} from './totp.util';

describe('Crypto & TOTP Security Utilities', () => {
  it('enforces password policy (8-128 chars, upper, lower, digit, special)', () => {
    expect(validatePasswordStrength('Short1!')).not.toBeNull();
    expect(validatePasswordStrength('alllowercase1!')).not.toBeNull();
    expect(validatePasswordStrength('ALLUPPERCASE1!')).not.toBeNull();
    expect(validatePasswordStrength('NoDigitsHere!')).not.toBeNull();
    expect(validatePasswordStrength('NoSpecial1234')).not.toBeNull();
    expect(validatePasswordStrength('Ulvenik#2026')).toBeNull();
  });

  it('hashes and verifies passwords with Argon2id', async () => {
    const hash = await hashPassword('Ulvenik#2026');
    expect(hash.startsWith('$argon2id$')).toBe(true);
    await expect(verifyPassword('Ulvenik#2026', hash)).resolves.toBe(true);
    await expect(verifyPassword('WrongPass#2026', hash)).resolves.toBe(false);
  });

  it('encrypts and decrypts secrets at rest with AES-256-GCM', () => {
    const key =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
    const secret = 'JBSWY3DPEHPK3PXP';
    const encrypted = encryptAtRest(secret, key);
    expect(encrypted).not.toContain(secret);
    expect(decryptAtRest(encrypted, key)).toBe(secret);
  });

  it('generates and verifies RFC 6238 6-digit TOTP codes and 10 recovery codes', () => {
    const secret = generateTotpSecret();
    const uri = buildOtpAuthUri('handler@ulvenik.com', secret);
    expect(uri).toContain('otpauth://totp/');
    expect(uri).toContain(`secret=${secret}`);

    const now = Date.now();
    const code = generateTotpCode(secret, now);
    expect(code).toMatch(/^\d{6}$/);
    expect(verifyTotpCode(secret, code, 1, now)).toBe(true);
    expect(verifyTotpCode(secret, '000000', 0, now + 90_000)).toBe(false);

    const recovery = generateRecoveryCodes(10);
    expect(recovery).toHaveLength(10);
    expect(new Set(recovery).size).toBe(10);
  });
});
