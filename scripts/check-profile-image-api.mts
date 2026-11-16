// BERILYON_API_ROOT points to the independent API checkout (packages/ is host-only).
// Run with its Node, --env-file and tsx loader. Only synthetic accounts and an
// isolated PostgreSQL schema are used; all test records are removed afterwards.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { pathToFileURL } from 'node:url';

const root = process.env.BERILYON_API_ROOT;
if (!root) throw new Error('Set BERILYON_API_ROOT to the independent API checkout.');
const load = (name: string) => import(pathToFileURL(resolve(root, 'packages/api/src', name + '.ts')).href);
const { database } = await load('database');
const { readConfig } = await load('config');
const { newSession } = await load('identity');
const { createService } = await load('server');
const config = { ...readConfig(), livekit: null };
const schema = 'berilyon_image_test_' + randomUUID().replaceAll('-', '');
const admin = database(config.databaseUrl);
let sql: any, service: any;
// A valid single-frame 1x1 GIF. Large fixtures add valid comment extensions.
const gif = Buffer.from('R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==', 'base64');
const data = (bytes: Buffer, mime = 'gif') => `data:image/${mime};base64,${bytes.toString('base64')}`;
function sizedGif(size: number) {
  const extra = size - gif.length;
  const comment = Buffer.alloc(extra);
  comment[0] = 0x21; comment[1] = 0xfe;
  let offset = 2;
  while (offset < extra - 1) {
    const length = Math.min(255, extra - offset - 2);
    assert.ok(length > 0);
    comment[offset++] = length;
    comment.fill(65, offset, offset + length); offset += length;
  }
  return Buffer.concat([gif.subarray(0, -1), comment, Buffer.from([0x3b])]);
}
try {
  await admin.unsafe(`create schema "${schema}"`);
  sql = database(config.databaseUrl, schema);
  service = await createService(config, { sql, workers: false, logger: false, cachePrefix: schema + ':' });
  const a = randomUUID(), b = randomUUID();
  await sql`insert into berilyon_people(id,handle,name) values(${a},'image_tester_a','Synthetic A'),(${b},'image_tester_b','Synthetic B')`;
  const tokenA = await newSession(sql, a, 1), tokenB = await newSession(sql, b, 1);
  const request = async (path: string, payload?: object, token = tokenA, status = 200, code?: string) => {
    const response = await service.app.inject({ method: payload ? 'POST' : 'GET', url: path,
      headers: { origin: config.origin, cookie: `berilyon_session=${token}` }, ...(payload ? { payload } : {}) });
    assert.equal(response.statusCode, status, `${path}: HTTP ${response.statusCode} ${response.json().error?.code}`);
    if (code) assert.equal(response.json().error.code, code);
    return response.json();
  };
  const profile = { name: 'Synthetic A', bio: '', color: '#123456' };
  const animated = Buffer.concat([gif.subarray(0, -1), gif.subarray(19)]);
  const avatar = data(animated);
  const largeBanner = data(sizedGif(10_485_760));
  await request('/v1/me/profile', { ...profile, avatar });
  const saved = await request('/v1/me/profile', { ...profile, avatar, banner: largeBanner });
  assert.equal(saved.person.avatar, avatar);
  assert.equal(saved.person.banner, largeBanner);
  const me = await request('/v1/me');
  assert.equal(me.person.banner, largeBanner);
  console.log('PASS: animated avatar + 10 MiB GIF banner together; persisted bytes unchanged.');
  await request('/v1/me/profile', { ...profile, avatar: data(sizedGif(1_100_000)), banner: largeBanner });
  console.log('PASS: both fields at their byte limits fit the JSON body limit.');

  const group = await request('/v1/conversations', { kind: 'group', name: 'Images', memberIds: [b] });
  const path = `/v1/conversations/${group.conversation.id}/profile`;
  const payload = { name: 'Images', description: '', icon: avatar, banner: largeBanner };
  const updated = await request(path, payload);
  assert.equal(updated.conversation.icon, avatar);
  assert.equal(updated.conversation.banner, largeBanner);
  await request(path, payload, tokenB, 403, 'owner_required');
  console.log('PASS: group icon/banner and owner permission boundary.');

  const png = data(await readFile(resolve(root, 'apps/flutter/test/fixtures/sample.png')), 'png');
  await request('/v1/me/profile', { ...profile, avatar: png, banner: png });
  await request('/v1/me/profile', { ...profile, avatar: null, banner: null });
  const after = await request('/v1/me');
  assert.equal(after.person.avatar ?? null, null);
  assert.equal(after.person.banner ?? null, null);
  for (const mime of ['jpg', 'webp']) {
    const image = data(await readFile(resolve(root, `apps/flutter/test/fixtures/sample.${mime}`)), mime === 'jpg' ? 'jpeg' : mime);
    await request('/v1/me/profile', { ...profile, avatar: image, banner: image });
  }
  console.log('PASS: PNG/JPEG/WebP compatibility and removing images.');

  const invalid = [data(Buffer.from('GIF89a')), data(gif.subarray(0, -1)), data(Buffer.from('<svg/>')), data(gif, 'png'), 'data:image/gif;base64,AAAA='];
  const hugeCanvas = Buffer.from(gif); hugeCanvas.writeUInt16LE(5000, 6); invalid.push(data(hugeCanvas));
  const hiddenLargeFrame = Buffer.from(gif); hiddenLargeFrame.writeUInt16LE(5000, 24); invalid.push(data(hiddenLargeFrame));
  for (const image of invalid) {
    await request('/v1/me/profile', { ...profile, banner: image }, tokenA, 400, 'invalid_profile_image');
    await request(path, { name: 'Images', description: '', banner: image }, tokenA, 400, 'invalid_profile_image');
  }
  await request('/v1/me/profile', { ...profile, avatar: data(sizedGif(1_100_001)) }, tokenA, 413, 'profile_image_too_large');
  await request('/v1/me/profile', { ...profile, banner: data(sizedGif(10_485_761)) }, tokenA, 413, 'profile_image_too_large');
  console.log('PASS: malformed/truncated/spoofed images, invalid canvases/frames and byte limits rejected.');
} finally {
  if (service) {
    const keys = await service.cache.keys(schema + ':*');
    if (keys.length) await service.cache.del(...keys);
    await service.app.close();
  }
  if (sql) await sql.end({ timeout: 5 });
  await admin.unsafe(`drop schema if exists "${schema}" cascade`);
  await admin.end({ timeout: 5 });
}
