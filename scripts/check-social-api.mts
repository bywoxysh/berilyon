// Run with the independent API's Node/tsx and its environment file.
// Uses an owned, unique PostgreSQL schema and synthetic people only.
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import { database } from '../packages/api/src/database.js';
import { readConfig } from '../packages/api/src/config.js';
import { newSession } from '../packages/api/src/identity.js';
import { createService } from '../packages/api/src/server.js';

const config = { ...readConfig(), livekit: null };
const schema = 'berilyon_social_test_' + randomUUID().replaceAll('-', '');
const admin = database(config.databaseUrl);
let sql: ReturnType<typeof database> | undefined;
let service: Awaited<ReturnType<typeof createService>> | undefined;
try {
  await admin.unsafe(`create schema "${schema}"`);
  sql = database(config.databaseUrl, schema);
  service = await createService(config, {sql, workers: false, logger: false, cachePrefix: schema + ':'});
  const a = randomUUID(), b = randomUUID();
  await sql`insert into berilyon_people(id,handle,name) values(${a},'social_tester_a','Synthetic A'),(${b},'social_tester_b','Synthetic B')`;
  const tokenA = await newSession(sql, a, 1), tokenB = await newSession(sql, b, 1);
  const request = async (path: string, payload: object, token = tokenA) => {
    const response = await service!.app.inject({method:'POST',url:path,headers:{origin:config.origin,cookie:`berilyon_session=${token}`},payload});
    assert.equal(response.statusCode, 200, `HTTP ${response.statusCode}: ${response.json().error?.code}`);
    return response.json();
  };
  const solo = await request('/v1/conversations', {kind:'group',name:'Synthetic solo',memberIds:[]});
  assert.deepEqual(solo.conversation.memberIds, [a]);
  assert.equal(solo.conversation.ownerId, a);
  const group = await request('/v1/conversations', {kind:'group',name:'Synthetic team',memberIds:[b]});
  assert.equal(group.conversation.members.length, 2);
  const pending = await request('/v1/relationships', {personId:b});
  assert.equal(pending.relationship.state, 'pending');
  const accepted = await request(`/v1/relationships/${pending.relationship.id}/accept`, {}, tokenB);
  assert.equal(accepted.relationship.state, 'accepted');
  const repeated = await request('/v1/relationships', {personId:b});
  assert.equal(repeated.relationship.state, 'accepted');
  console.log('PASS: singleton/group creation, owner and members, friend request/accept/idempotency (isolated HTTP + database).');
} finally {
  if (service) {
    const keys = await service.cache.keys(schema + ':*');
    if (keys.length) await service.cache.del(...keys);
    await service.app.close();
  }
  if (sql) await sql.end({timeout:5});
  await admin.unsafe(`drop schema if exists "${schema}" cascade`);
  await admin.end({timeout:5});
}
