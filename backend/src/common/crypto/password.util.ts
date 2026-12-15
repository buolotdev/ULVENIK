import * as crypto from 'crypto';

// Node 24+ ships native OpenSSL Argon2id support via crypto.argon2
type Argon2Callback = (err: Error | null, derivedKey: Buffer) => void;
interface NodeCryptoWithArgon2 {
  argon2?: (
    algorithm: 'argon2id',
    params: {
      message: string | Buffer;
      nonce: Buffer;
      parallelism: number;
      tagLength: number;
      memory: number;
      passes: number;
    },
    callback: Argon2Callback,
  ) => void;
}

const cryptoExt = crypto as unknown as NodeCryptoWithArgon2;

const ARGON2_MEMORY_KIB = 65536; // 64 MiB
const ARGON2_PASSES = 3;
const ARGON2_PARALLELISM = 4;
const ARGON2_TAG_LENGTH = 32;

/**
 * Password complexity rule (Backend Part 4):
 * 8-128 chars, must include uppercase, lowercase, number, and special character.
 */
export function validatePasswordStrength(password: string): string | null {
  if (password.length < 8 || password.length > 128) {
    return 'Password must be between 8 and 128 characters long.';
  }
  if (!/[A-Z]/.test(password)) {
    return 'Password must contain at least one uppercase letter.';
  }
  if (!/[a-z]/.test(password)) {
    return 'Password must contain at least one lowercase letter.';
  }
  if (!/[0-9]/.test(password)) {
    return 'Password must contain at least one number.';
  }
  if (!/[^A-Za-z0-9]/.test(password)) {
    return 'Password must contain at least one special character.';
  }
  return null;
}

/**
 * Adaptive password hashing using Argon2id (with scrypt fallback if runtime lacks OpenSSL Argon2).
 */
export async function hashPassword(password: string): Promise<string> {
  const salt = crypto.randomBytes(16);

  if (typeof cryptoExt.argon2 === 'function') {
    const derived = await new Promise<Buffer>((resolve, reject) => {
      cryptoExt.argon2!(
        'argon2id',
        {
          message: password,
          nonce: salt,
          memory: ARGON2_MEMORY_KIB,
          passes: ARGON2_PASSES,
          parallelism: ARGON2_PARALLELISM,
          tagLength: ARGON2_TAG_LENGTH,
        },
        (err, key) => (err ? reject(err) : resolve(key)),
      );
    });

    return `$argon2id$v=19$m=${ARGON2_MEMORY_KIB},t=${ARGON2_PASSES},p=${ARGON2_PARALLELISM}$${salt.toString('base64')}$${derived.toString('base64')}`;
  }

  const scryptKey = await new Promise<Buffer>((resolve, reject) => {
    crypto.scrypt(password, salt, 32, { N: 16384, r: 8, p: 1 }, (err, key) =>
      err ? reject(err) : resolve(key),
    );
  });

  return `$scrypt$N=16384,r=8,p=1$${salt.toString('base64')}$${scryptKey.toString('base64')}`;
}

export async function verifyPassword(
  password: string,
  storedHash: string,
): Promise<boolean> {
  if (storedHash.startsWith('$argon2id$') && typeof cryptoExt.argon2 === 'function') {
    const parts = storedHash.split('$');
    // ['', 'argon2id', 'v=19', 'm=...,t=...,p=...', saltB64, hashB64]
    if (parts.length !== 6) return false;
    const paramMap = Object.fromEntries(
      parts[3].split(',').map((kv) => {
        const [k, v] = kv.split('=');
        return [k, Number(v)];
      }),
    );
    const salt = Buffer.from(parts[4], 'base64');
    const expected = Buffer.from(parts[5], 'base64');

    const derived = await new Promise<Buffer>((resolve, reject) => {
      cryptoExt.argon2!(
        'argon2id',
        {
          message: password,
          nonce: salt,
          memory: paramMap.m || ARGON2_MEMORY_KIB,
          passes: paramMap.t || ARGON2_PASSES,
          parallelism: paramMap.p || ARGON2_PARALLELISM,
          tagLength: expected.length,
        },
        (err, key) => (err ? reject(err) : resolve(key)),
      );
    });

    return (
      derived.length === expected.length &&
      crypto.timingSafeEqual(derived, expected)
    );
  }

  if (storedHash.startsWith('$scrypt$')) {
    const parts = storedHash.split('$');
    if (parts.length !== 5) return false;
    const salt = Buffer.from(parts[3], 'base64');
    const expected = Buffer.from(parts[4], 'base64');
    const derived = await new Promise<Buffer>((resolve, reject) => {
      crypto.scrypt(password, salt, expected.length, { N: 16384, r: 8, p: 1 }, (err, key) =>
        err ? reject(err) : resolve(key),
      );
    });
    return (
      derived.length === expected.length &&
      crypto.timingSafeEqual(derived, expected)
    );
  }

  return false;
}

export function sha256Hex(value: string): string {
  return crypto.createHash('sha256').update(value).digest('hex');
}

export function generateOpaqueToken(bytes = 32): string {
  return crypto.randomBytes(bytes).toString('base64url');
}

/**
 * AES-256-GCM symmetric encryption for sensitive secrets at rest (e.g., 2FA TOTP seeds).
 */
export function encryptAtRest(plaintext: string, hexKey: string): string {
  const key = deriveAesKey(hexKey);
  const iv = crypto.randomBytes(12);
  const cipher = crypto.createCipheriv('aes-256-gcm', key, iv);
  const encrypted = Buffer.concat([
    cipher.update(plaintext, 'utf8'),
    cipher.final(),
  ]);
  const tag = cipher.getAuthTag();
  return `${iv.toString('base64')}.${tag.toString('base64')}.${encrypted.toString('base64')}`;
}

export function decryptAtRest(ciphertext: string, hexKey: string): string {
  const [ivB64, tagB64, dataB64] = ciphertext.split('.');
  if (!ivB64 || !tagB64 || !dataB64) {
    throw new Error('Invalid encrypted payload format');
  }
  const key = deriveAesKey(hexKey);
  const decipher = crypto.createDecipheriv(
    'aes-256-gcm',
    key,
    Buffer.from(ivB64, 'base64'),
  );
  decipher.setAuthTag(Buffer.from(tagB64, 'base64'));
  const decrypted = Buffer.concat([
    decipher.update(Buffer.from(dataB64, 'base64')),
    decipher.final(),
  ]);
  return decrypted.toString('utf8');
}

function deriveAesKey(secret: string): Buffer {
  if (/^[0-9a-fA-F]{64}$/.test(secret)) {
    return Buffer.from(secret, 'hex');
  }
  return crypto.createHash('sha256').update(secret).digest();
}
