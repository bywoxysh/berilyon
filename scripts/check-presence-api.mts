import assert from 'node:assert/strict';
import {randomUUID} from 'node:crypto';
import {pathToFileURL} from 'node:url';
const root=process.env.BERILYON_API_ROOT!;
const load=(name:string)=>import(pathToFileURL(root+'/packages/api/src/'+name+'.ts').href);
const {database}=await load('database'),{readConfig}=await load('config'),{newSession,digest}=await load('identity'),{createService}=await load('server');
const config={...readConfig(),livekit:null},schema='berilyon_presence_test_'+randomUUID().replaceAll('-','');
const admin=database(config.databaseUrl);let sql:any,service:any;
try {
 await admin.unsafe(`create schema "${schema}"`);sql=database(config.databaseUrl,schema);
 service=await createService(config,{sql,workers:false,logger:false,cachePrefix:schema+':'});
 const a=randomUUID(),b=randomUUID(),c=randomUUID();
 await sql`insert into berilyon_people(id,handle,name) values(${a},'presence_a','A'),(${b},'presence_b','B'),(${c},'presence_c','C')`;
 await sql`insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state) values(${randomUUID()},${[a,b].sort().join(':')},${a},${b},'accepted')`;
 const ta=await newSession(sql,a,1),tb=await newSession(sql,b,1),tb2=await newSession(sql,b,1);
 const sessions=await sql`select id,person_id,token_hash from berilyon_sessions`;
 const sa=String(sessions.find((s:any)=>s.person_id===a).id),sb=String(sessions.find((s:any)=>s.token_hash===digest(tb)).id),sb2=String(sessions.find((s:any)=>s.token_hash===digest(tb2)).id);
 await service.cache.zadd('berilyon-next:sessions',Date.now(),sa,Date.now(),sb);
 const req=async(url:string,token:string,payload?:object,status=200)=>{const r=await service.app.inject({method:payload?'POST':'GET',url,headers:{origin:config.origin,cookie:'berilyon_session='+token},...(payload?{payload}:{})});assert.equal(r.statusCode,status);return r.json();};
 let p=await req('/v1/presence',ta);assert.equal(p.statuses[b],'online');assert.equal(p.statuses[c],undefined);
 await req('/v1/me/activity',tb,{inactiveForMs:300000});p=await req('/v1/presence',ta);assert.equal(p.statuses[b],'idle');
 await req('/v1/me/activity',tb,{inactiveForMs:0});p=await req('/v1/presence',ta);assert.equal(p.statuses[b],'online');
 await req('/v1/me/presence',tb,{status:'dnd'});p=await req('/v1/presence',ta);assert.equal(p.statuses[b],'dnd');
 await req('/v1/me/presence',tb,{status:'invisible'});p=await req('/v1/presence',ta);assert.ok(!p.online.includes(b));assert.equal(p.statuses[b],undefined);
 assert.equal((await req('/v1/presence',tb2)).ownStatus,'invisible');
 await req('/v1/me/presence',tb,{status:'online'});await req('/v1/me/activity',tb,{inactiveForMs:300000});
 await service.cache.zadd('berilyon-next:sessions',Date.now(),sb2);await req('/v1/me/activity',tb2,{inactiveForMs:0});assert.equal((await req('/v1/presence',ta)).statuses[b],'online');
 await service.cache.zrem('berilyon-next:sessions',sb2);await service.cache.zadd('berilyon-next:sessions',Date.now()-61000,sb);assert.equal((await req('/v1/presence',ta)).statuses[b],undefined);
 await req('/v1/me/presence',ta,{status:'bad'},400);await req('/v1/me/activity',ta,{inactiveForMs:-1},400);
 await service.cache.zrem('berilyon-next:sessions',sa,sb,sb2);await service.cache.del(...[sa,sb,sb2].map(s=>'berilyon-next:activity:'+s));
 console.log('PASS: accepted friends, idle/recovery, DND, server-side invisible, cross-session preference, active second session, offline expiry and invalid inputs.');
} finally {
 if(service){const keys=await service.cache.keys(schema+':*');if(keys.length)await service.cache.del(...keys);await service.app.close();}
 if(sql)await sql.end({timeout:5});await admin.unsafe(`drop schema if exists "${schema}" cascade`);await admin.end({timeout:5});
}
