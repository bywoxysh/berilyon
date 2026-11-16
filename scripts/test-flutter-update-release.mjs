import { test } from 'node:test';
import assert from 'node:assert/strict';
import { generateKeyPairSync, createPublicKey, verify } from 'node:crypto';
import { mkdtemp, writeFile, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import path from 'node:path';
import { publicKeyBase64, releaseManifest, signManifest } from './flutter-update-release.mjs';

test('release signer binds the exact installer, identity and key', async () => {
  const directory = await mkdtemp(path.join(tmpdir(), 'berilyon-update-sign-'));
  try {
    const key = generateKeyPairSync('ed25519').privateKey.export({ type: 'pkcs8', format: 'pem' });
    const privateKey = path.join(directory, 'private.pem');
    const installer = path.join(directory, 'Berilyon-Flutter-Preview-0.1.1.2-win-x64-Setup.exe');
    await writeFile(privateKey, key, { mode: 0o600 });
    // Synthetic bytes exercise signing only; never published or run as an installer.
    await writeFile(installer, Buffer.from('MZtest-only'));
    const options = {
      installer, privateKey, expectedPublicKey: publicKeyBase64(key), keyId: 'test-key',
      channel: 'preview', version: '0.1.1', build: 2,
      baseUrl: 'https://qubezone.com/berilyon-client/flutter-updates/preview/windows-x64/',
      now: new Date('2026-10-29T12:00:00Z'),
    };
    const envelope = await releaseManifest(options);
    const payload = Buffer.from(envelope.payload, 'base64');
    assert(verify(null, payload, createPublicKey(key), Buffer.from(envelope.signature, 'base64')));
    const fields = JSON.parse(payload);
    assert.equal(fields.bytes, 11);
    assert.equal(fields.build, 2);
    assert.equal(fields.expiresAt, '2026-11-05T12:00:00.000Z');
    assert.match(fields.sha256, /^[a-f0-9]{64}$/);
    await assert.rejects(releaseManifest({ ...options, expectedPublicKey: 'wrong' }), /does not match/);
    await assert.rejects(releaseManifest({ ...options, baseUrl: 'https://attacker.example/' }), /Invalid release/);
    await assert.rejects(releaseManifest({ ...options, build: 0 }), /Invalid release/);
    const ipEnvelope = await releaseManifest({ ...options, baseUrl: 'https://78.186.241.146/berilyon-client/flutter-updates/preview/windows-x64/' });
    assert.equal(new URL(JSON.parse(Buffer.from(ipEnvelope.payload, 'base64')).url).hostname, '78.186.241.146');
    await assert.rejects(releaseManifest({ ...options, baseUrl: 'https://78.186.241.147/berilyon-client/flutter-updates/preview/windows-x64/' }), /Invalid release/);
    const changed = Buffer.from(JSON.stringify({ ...fields, build: 99 }));
    assert.equal(verify(null, changed, createPublicKey(key), Buffer.from(envelope.signature, 'base64')), false);
  } finally { await rm(directory, { recursive: true, force: true }); }
});

test('signer rejects non-Ed25519 keys and invalid key identifiers', () => {
  const key = generateKeyPairSync('ec', { namedCurve: 'prime256v1' }).privateKey.export({ type: 'pkcs8', format: 'pem' });
  assert.throws(() => signManifest({}, key, 'test-key'), /Ed25519/);
  assert.throws(() => signManifest({}, key, '../key'), /Invalid key ID/);
});
