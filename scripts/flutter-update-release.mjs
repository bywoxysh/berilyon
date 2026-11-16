/** Offline Ed25519 manifest signing. This tool never publishes or runs installers. */
import { createHash, createPrivateKey, createPublicKey, generateKeyPairSync, sign } from 'node:crypto';
import { createReadStream } from 'node:fs';
import { mkdir, open, readFile, writeFile } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { parseArgs } from 'node:util';

const root = fileURLToPath(new URL('../', import.meta.url));
const channels = new Set(['preview', 'beta', 'stable']);

export function publicKeyBase64(key) {
  const jwk = createPublicKey(key).export({ format: 'jwk' });
  if (jwk.crv !== 'Ed25519') throw Error('An Ed25519 signing key is required.');
  return Buffer.from(jwk.x, 'base64url').toString('base64');
}

export function signManifest(payload, privateKey, keyId) {
  if (!/^[a-zA-Z0-9_-]{1,64}$/.test(keyId)) throw Error('Invalid key ID.');
  const key = createPrivateKey(privateKey);
  if (key.asymmetricKeyType !== 'ed25519') throw Error('An Ed25519 signing key is required.');
  const bytes = Buffer.from(JSON.stringify(payload));
  return { keyId, payload: bytes.toString('base64'), signature: sign(null, bytes, key).toString('base64') };
}

export async function releaseManifest({ installer, privateKey, expectedPublicKey, keyId, channel, version, build, baseUrl, now = new Date() }) {
  const base = new URL(baseUrl);
  if (!channels.has(channel) || !/^\d+\.\d+\.\d+$/.test(version) ||
      !Number.isInteger(build) || build < 1 || build > 65535 ||
      base.protocol !== 'https:' || base.username || base.password || base.search || base.hash ||
      !(base.hostname === 'qubezone.com' || base.hostname.endsWith('.qubezone.com') || base.hostname === '78.186.241.146') ||
      base.pathname !== `/berilyon-client/flutter-updates/${channel}/windows-x64/`) {
    throw Error('Invalid release identity or owned HTTPS channel.');
  }
  const name = path.basename(installer);
  if (!/^(Berilyon-Flutter-[a-zA-Z0-9._-]+-Setup\.exe|Berilyon-P[a-zA-Z0-9._-]+\.exe)$/.test(name)) throw Error('Unexpected installer name.');
  const key = await readFile(privateKey);
  if (publicKeyBase64(key) !== expectedPublicKey) throw Error('Signing key does not match the installed trust key.');
  const handle = await open(installer, 'r');
  let bytes;
  try {
    const stat = await handle.stat();
    bytes = stat.size;
    const magic = Buffer.alloc(2);
    await handle.read(magic, 0, 2, 0);
    if (!magic.equals(Buffer.from('MZ')) || bytes > 512 * 1024 * 1024) throw Error('Invalid or oversized installer.');
  } finally { await handle.close(); }
  const hash = createHash('sha256');
  let hashedBytes = 0;
  for await (const chunk of createReadStream(installer)) { hash.update(chunk); hashedBytes += chunk.length; }
  if (hashedBytes !== bytes) throw Error('Installer changed while hashing.');
  const payload = {
    schemaVersion: 1, channel, platform: 'windows-x64', version, build,
    issuedAt: now.toISOString(),
    expiresAt: new Date(now.getTime() + 7 * 86400_000).toISOString(),
    url: new URL(name, base).href,
    bytes, sha256: hash.digest('hex'),
  };
  return signManifest(payload, key, keyId);
}

async function main() {
  const { values, positionals } = parseArgs({
    allowPositionals: true,
    options: Object.fromEntries(['private-key', 'public-key', 'key-id', 'installer', 'channel', 'version', 'build', 'base-url', 'output'].map(name => [name, { type: 'string' }])),
  });
  const command = positionals[0];
  if (!values['private-key']) throw Error('--private-key is required; keep it outside the repository.');
  const privatePath = path.resolve(values['private-key']);
  const relative = path.relative(root, privatePath);
  if (!relative.startsWith(`..${path.sep}`) && !path.isAbsolute(relative)) {
    throw Error('The private signing key must be outside the repository.');
  }
  if (command === 'init-key') {
    const { privateKey } = generateKeyPairSync('ed25519');
    const pem = privateKey.export({ format: 'pem', type: 'pkcs8' });
    await mkdir(path.dirname(privatePath), { recursive: true, mode: 0o700 });
    await writeFile(privatePath, pem, { mode: 0o600, flag: 'wx' });
    // Only the public key is printed; private bytes never reach logs.
    process.stdout.write(JSON.stringify({ publicKey: publicKeyBase64(pem) }) + '\n');
  } else if (command === 'sign') {
    if (!values.output || !values.installer || !values['public-key']) throw Error('--output, --installer and --public-key are required.');
    const envelope = await releaseManifest({
      installer: values.installer, privateKey: privatePath,
      expectedPublicKey: values['public-key'], keyId: values['key-id'],
      channel: values.channel, version: values.version, build: Number(values.build), baseUrl: values['base-url'],
    });
    await writeFile(values.output, JSON.stringify(envelope) + '\n', { flag: 'wx', mode: 0o644 });
    process.stdout.write('Signed manifest created. Nothing was published.\n');
  } else {
    throw Error('Usage: flutter-update-release.mjs init-key|sign [options]');
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  main().catch(error => { console.error(error.message); process.exitCode = 1; });
}
