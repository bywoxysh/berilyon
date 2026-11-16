use axum::{
    body::{Body, to_bytes},
    http::{Request, StatusCode},
};
use berilyon_api::{
    App,
    auth::digest,
    config::{Config, LiveKit},
};
use futures_util::{FutureExt, SinkExt, StreamExt};
use serde_json::{Value, json};
use sqlx::PgPool;
use tokio_tungstenite::{
    connect_async,
    tungstenite::{Message, client::IntoClientRequest},
};
use tower::ServiceExt;
use uuid::Uuid;

struct Fixture {
    admin: PgPool,
    app: App,
    schema: String,
    a: Uuid,
    b: Uuid,
    c: Uuid,
    ta: String,
    tb: String,
    tc: String,
}
impl Fixture {
    async fn new() -> Self {
        let path = std::env::var("BERILYON_ENV_FILE")
            .expect("BERILYON_ENV_FILE required for integration tests");
        let env: std::collections::HashMap<String, String> = dotenvy::from_path_iter(path)
            .unwrap()
            .map(|r| r.unwrap())
            .collect();
        let database = env.get("DATABASE_URL").unwrap().clone();
        let redis = env.get("VALKEY_URL").unwrap().clone();
        let admin = PgPool::connect(&database).await.unwrap();
        let schema = format!("berilyon_rust_test_{}", Uuid::new_v4().simple());
        sqlx::query(&format!("create schema {schema}"))
            .execute(&admin)
            .await
            .unwrap();
        let config = Config {
            bind: "127.0.0.1:0".parse().unwrap(),
            origin: "https://qubezone.com".into(),
            database,
            redis,
            session_hours: 1,
            password_auth: true,
            root: std::env::current_dir().unwrap(),
            schema: Some(schema.clone()),
            livekit: Some(LiveKit {
                endpoint: "wss://media.qubezone.com".into(),
                api: "http://127.0.0.1:9".into(),
                key: "synthetic-key".into(),
                secret: "synthetic-secret-at-least-32-bytes".into(),
            }),
        };
        let app = App::connect(config).await.unwrap();
        assert_eq!(berilyon_api::database::check(&app.db).await.unwrap(), 7);
        let (a, b, c) = (Uuid::new_v4(), Uuid::new_v4(), Uuid::new_v4());
        let hash = bcrypt::hash("test-password", 4).unwrap();
        sqlx::query("insert into berilyon_people(id,handle,name,password_hash) values($1,'synthetic_a','A',$4),($2,'synthetic_b','B',$4),($3,'synthetic_c','C',$4)").bind(a).bind(b).bind(c).bind(hash).execute(&app.db).await.unwrap();
        let mut tokens = vec![];
        for pid in [a, b, c] {
            let token = hex::encode(rand::random::<[u8; 32]>());
            sqlx::query("insert into berilyon_sessions(id,person_id,token_hash,expires_at) values($1,$2,$3,now()+interval '1 hour')").bind(Uuid::new_v4()).bind(pid).bind(digest(&token)).execute(&app.db).await.unwrap();
            tokens.push(token);
        }
        Self {
            admin,
            app,
            schema,
            a,
            b,
            c,
            ta: tokens[0].clone(),
            tb: tokens[1].clone(),
            tc: tokens[2].clone(),
        }
    }
    async fn call(
        &self,
        method: &str,
        path: &str,
        token: &str,
        payload: Option<Value>,
        expected: u16,
    ) -> Value {
        let bytes = payload.map(|v| v.to_string()).unwrap_or_default();
        self.raw(
            method,
            path,
            token,
            bytes.into_bytes(),
            "application/json",
            expected,
        )
        .await
    }
    async fn raw(
        &self,
        method: &str,
        path: &str,
        token: &str,
        bytes: Vec<u8>,
        mime: &str,
        expected: u16,
    ) -> Value {
        let req = Request::builder()
            .method(method)
            .uri(path)
            .header("origin", &self.app.config.origin)
            .header("cookie", format!("berilyon_session={token}"))
            .header("content-type", mime)
            .body(Body::from(bytes))
            .unwrap();
        let response = berilyon_api::router(self.app.clone())
            .oneshot(req)
            .await
            .unwrap();
        let status = response.status();
        let body = to_bytes(response.into_body(), 32 * 1024 * 1024)
            .await
            .unwrap();
        let value = serde_json::from_slice(&body)
            .unwrap_or_else(|_| json!({"nonJson":String::from_utf8_lossy(&body)}));
        assert_eq!(status.as_u16(), expected, "{method} {path}: {value}");
        value
    }
    async fn cleanup(self) {
        let mut cache = self.app.cache.clone();
        let keys: Vec<String> = redis::cmd("KEYS")
            .arg(format!("berilyon-rust:{}:*", self.schema))
            .query_async(&mut cache)
            .await
            .unwrap();
        if !keys.is_empty() {
            let _: () = redis::cmd("DEL")
                .arg(keys)
                .query_async(&mut cache)
                .await
                .unwrap();
        }
        self.app.db.close().await;
        sqlx::query(&format!("drop schema {} cascade", self.schema))
            .execute(&self.admin)
            .await
            .unwrap();
        self.admin.close().await;
    }
}

#[tokio::test]
#[ignore = "requires BERILYON_ENV_FILE and local PostgreSQL/Valkey"]
async fn api_contract_and_realtime() {
    let f = Fixture::new().await;
    let result=std::panic::AssertUnwindSafe(async {
 let req=Request::builder().uri("/v1/me").body(Body::empty()).unwrap();let r=berilyon_api::router(f.app.clone()).oneshot(req).await.unwrap();assert_eq!(r.status(),StatusCode::UNAUTHORIZED);
 let req=Request::builder().method("POST").uri("/v1/me/presence").header("origin","https://attacker.invalid").body(Body::from("{}" )).unwrap();let r=berilyon_api::router(f.app.clone()).oneshot(req).await.unwrap();assert_eq!(r.status(),StatusCode::FORBIDDEN);
 f.call("GET","/health/ready","",None,200).await;
 let login=f.call("POST","/v1/auth/login","",Some(json!({"handle":" SYNTHETIC_A ","password":"test-password"})),200).await;assert_eq!(login["person"]["id"],f.a.to_string());
 f.call("POST","/v1/auth/login","",Some(json!({"handle":"synthetic_a","password":"bad"})),401).await;
 let r=f.call("POST","/v1/relationships",&f.ta,Some(json!({"personId":f.b})),200).await;assert_eq!(r["relationship"]["state"],"pending");let rid=r["relationship"]["id"].as_str().unwrap();
 f.call("POST",&format!("/v1/relationships/{rid}/accept"),&f.tc,Some(json!({})),404).await;
 let r=f.call("POST",&format!("/v1/relationships/{rid}/accept"),&f.tb,Some(json!({})),200).await;assert_eq!(r["relationship"]["state"],"accepted");
 let r=f.call("GET","/v1/relationships",&f.ta,None,200).await;assert_eq!(r["relationships"].as_array().unwrap().len(),1);
 f.call("POST","/v1/relationships",&f.ta,Some(json!({"personId":f.a})),400).await;
 let group=f.call("POST","/v1/conversations",&f.ta,Some(json!({"kind":"group","name":"Group","memberIds":[f.b]})),200).await;let cid=group["conversation"]["id"].as_str().unwrap();
 let direct=f.call("POST","/v1/conversations",&f.ta,Some(json!({"kind":"direct","memberIds":[f.b]})),200).await;let dcid=direct["conversation"]["id"].as_str().unwrap();
 let again=f.call("POST","/v1/conversations",&f.tb,Some(json!({"kind":"direct","memberIds":[f.a]})),200).await;assert_eq!(direct,again);
 f.call("GET","/v1/conversations",&f.ta,None,200).await;
 let result=f.raw("POST",&format!("/v1/conversations/{cid}/files?name=sample.png"),&f.ta,include_bytes!("../../../apps/flutter/test/fixtures/sample.png").to_vec(),"application/octet-stream",200).await;
 let fid=result["attachment"]["id"].as_str().unwrap();assert_eq!(result["attachment"]["mime"],"image/png");
 f.call("GET",&format!("/v1/files/{fid}/preview"),&f.tc,None,404).await;
 let client=Uuid::new_v4();let msg=json!({"clientId":client,"text":"Merhaba Rust","attachmentIds":[fid]});
 let sent=f.call("POST",&format!("/v1/conversations/{cid}/messages"),&f.ta,Some(msg.clone()),200).await;let mid=sent["message"]["id"].as_str().unwrap();
 let repeated=f.call("POST",&format!("/v1/conversations/{cid}/messages"),&f.ta,Some(msg),200).await;assert_eq!(sent,repeated);
 f.call("POST",&format!("/v1/conversations/{cid}/messages"),&f.ta,Some(json!({"clientId":client,"text":"different"})),409).await;
 f.call("GET",&format!("/v1/conversations/{cid}/messages"),&f.tc,None,404).await;
 let history=f.call("GET",&format!("/v1/conversations/{cid}/messages"),&f.tb,None,200).await;assert_eq!(history["items"][0]["id"],mid);
 f.call("POST",&format!("/v1/messages/{mid}/edit"),&f.tb,Some(json!({"text":"bad"})),403).await;
 let edited=f.call("POST",&format!("/v1/messages/{mid}/edit"),&f.ta,Some(json!({"text":"Rust edited"})),200).await;assert_eq!(edited["message"]["text"],"Rust edited");
 let found=f.call("GET",&format!("/v1/conversations/{cid}/search?query=Rust"),&f.tb,None,200).await;assert_eq!(found["items"].as_array().unwrap().len(),1);
 f.call("POST",&format!("/v1/messages/{mid}/delete"),&f.tb,Some(json!({})),403).await;
 f.call("POST",&format!("/v1/messages/{mid}/delete"),&f.ta,Some(json!({})),200).await;
 let gif="data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==";
 // Validate maximum encoded banner through Axum's route-specific body limit.
 let mut gif_bytes=base64::Engine::decode(&base64::engine::general_purpose::STANDARD,gif.split_once(',').unwrap().1).unwrap();
 let mut remaining=10_485_760-gif_bytes.len();gif_bytes.pop();gif_bytes.extend([0x21,0xfe]);remaining-=3;
 while remaining>0{let length=(remaining-1).min(255);assert!(length>0);gif_bytes.push(length as u8);gif_bytes.extend(vec![65;length]);remaining-=length+1;}
 gif_bytes.extend([0,0x3b]);
 let large=format!("data:image/gif;base64,{}",base64::Engine::encode(&base64::engine::general_purpose::STANDARD,&gif_bytes));
 let max_profile=json!({"name":"A","bio":"","color":"#123456","avatar":gif,"banner":large});
 let max_result=f.call("POST","/v1/me/profile",&f.ta,Some(max_profile),200).await;assert_eq!(max_result["person"]["banner"],large);
 let profile=json!({"name":"A updated","bio":"Rust profile","color":"#123456","avatar":gif,"banner":gif});
 let p=f.call("POST","/v1/me/profile",&f.ta,Some(profile),200).await;assert_eq!(p["person"]["banner"],gif);
 let p=f.call("GET","/v1/me",&f.ta,None,200).await;assert_eq!(p["person"]["name"],"A updated");
 let p=f.call("GET",&format!("/v1/people?query={}",f.a),&f.tb,None,200).await;assert_eq!(p["people"][0]["id"],f.a.to_string());
 f.call("POST","/v1/me/profile",&f.ta,Some(json!({"name":"A","bio":"","color":"#123456","banner":gif.replace("image/gif","image/png")})),400).await;
 f.call("POST",&format!("/v1/conversations/{cid}/profile"),&f.tb,Some(json!({"name":"no","description":""})),403).await;
 f.call("POST",&format!("/v1/conversations/{cid}/profile"),&f.ta,Some(json!({"name":"New Group","description":"Rust group","banner":gif})),200).await;
 let invite=f.call("POST",&format!("/v1/conversations/{cid}/invites"),&f.ta,Some(json!({})),200).await;
 f.call("POST","/v1/invites/join",&f.tc,Some(json!({"token":invite["token"]})),200).await;
 let call=f.call("POST",&format!("/v1/conversations/{dcid}/calls"),&f.ta,Some(json!({})),200).await;let callid=call["call"]["id"].as_str().unwrap();assert_eq!(call["call"]["state"],"ringing");
 f.call("POST",&format!("/v1/calls/{callid}/media"),&f.tb,Some(json!({})),403).await;
 let denied=f.call("POST",&format!("/v1/calls/{callid}/media"),&f.ta,Some(json!({})),409).await;assert_eq!(denied["error"]["code"],"call_waiting_for_answer");
 let denied=f.call("POST",&format!("/v1/calls/{callid}/accept"),&f.ta,Some(json!({})),409).await;assert_eq!(denied["error"]["code"],"call_waiting_for_answer");
 let pending=f.call("GET",&format!("/v1/conversations/{dcid}/call"),&f.ta,None,200).await;assert_eq!(pending["call"]["state"],"ringing");
 f.call("POST",&format!("/v1/calls/{callid}/accept"),&f.tc,Some(json!({})),404).await;
 f.call("POST",&format!("/v1/calls/{callid}/accept"),&f.tb,Some(json!({})),200).await;
 f.call("POST",&format!("/v1/calls/{callid}/media"),&f.ta,Some(json!({})),200).await;
 f.call("POST",&format!("/v1/calls/{callid}/heartbeat"),&f.tb,Some(json!({})),200).await;
 let media=f.call("POST",&format!("/v1/calls/{callid}/media"),&f.tb,Some(json!({})),200).await;
 let jwt=media["token"].as_str().unwrap();let mut validation=jsonwebtoken::Validation::default();validation.set_audience(&["unused"]);validation.validate_aud=false;
 let decoded=jsonwebtoken::decode::<Value>(jwt,&jsonwebtoken::DecodingKey::from_secret(b"synthetic-secret-at-least-32-bytes"),&validation).unwrap();assert_eq!(decoded.claims["sub"],f.b.to_string());assert_eq!(decoded.claims["video"]["room"],format!("berilyon_{callid}"));
 f.call("POST",&format!("/v1/calls/{callid}/leave"),&f.tb,Some(json!({})),200).await;
 f.call("POST",&format!("/v1/calls/{callid}/media"),&f.ta,Some(json!({})),409).await;
 let gc=f.call("POST",&format!("/v1/conversations/{cid}/calls"),&f.ta,Some(json!({})),200).await;let gcid=gc["call"]["id"].as_str().unwrap();
 f.call("POST",&format!("/v1/calls/{gcid}/accept"),&f.tb,Some(json!({})),200).await;
 f.call("POST",&format!("/v1/calls/{gcid}/end"),&f.tb,Some(json!({})),403).await;
 f.call("POST",&format!("/v1/calls/{gcid}/leave"),&f.tb,Some(json!({})),200).await;
 f.call("POST",&format!("/v1/conversations/{cid}/members/remove"),&f.tc,Some(json!({"personId":f.b})),403).await;
 f.call("POST",&format!("/v1/conversations/{cid}/members/remove"),&f.ta,Some(json!({"personId":f.c})),200).await;
 // Native websocket: subscribe, write outbox, deliver, observe, revoke session.
 let listener=tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();let addr=listener.local_addr().unwrap();let app=f.app.clone();
 let server=tokio::spawn(async move{axum::serve(listener,berilyon_api::router(app).into_make_service_with_connect_info::<std::net::SocketAddr>()).await.unwrap();});
 let mut request=format!("ws://{addr}/v1/events").into_client_request().unwrap();request.headers_mut().insert("origin","https://qubezone.com".parse().unwrap());request.headers_mut().insert("cookie",format!("berilyon_session={}",f.ta).parse().unwrap());
 let(mut ws,_)=connect_async(request).await.unwrap();let ready=ws.next().await.unwrap().unwrap();assert!(ready.to_text().unwrap().contains("ready"));
 let new_msg=f.call("POST",&format!("/v1/conversations/{cid}/messages"),&f.tb,Some(json!({"clientId":Uuid::new_v4(),"text":"Realtime Rust"})),200).await;
 berilyon_api::events::deliver(&f.app).await.unwrap();
 let mid=new_msg["message"]["id"].clone();
 tokio::time::timeout(std::time::Duration::from_secs(5),async{loop{let msg=ws.next().await.unwrap().unwrap();match msg{Message::Ping(p)=>{ws.send(Message::Pong(p)).await.unwrap();},Message::Text(t)=>{let v:Value=serde_json::from_str(&t).unwrap();if v["type"]=="message.created"&&v["data"]["message"]["id"]==mid{break;}},_=>{}}}}).await.unwrap();
 let sid:Uuid=sqlx::query_scalar("select id from berilyon_sessions where token_hash=$1").bind(digest(&f.ta)).fetch_one(&f.app.db).await.unwrap();
 let mut cache=f.app.cache.clone();let _:()=redis::cmd("ZADD").arg("berilyon-next:sessions").arg(chrono::Utc::now().timestamp_millis()).arg(sid.to_string()).query_async(&mut cache).await.unwrap();
 f.call("POST","/v1/me/presence",&f.ta,Some(json!({"status":"invisible"})),200).await;
 let p=f.call("GET","/v1/presence",&f.tb,None,200).await;assert!(p["statuses"].get(f.a.to_string()).is_none());
 assert_eq!(f.call("GET","/v1/presence",&f.ta,None,200).await["ownStatus"],"invisible");
 f.call("POST","/v1/me/presence",&f.ta,Some(json!({"status":"online"})),200).await;
 f.call("POST","/v1/me/activity",&f.ta,Some(json!({"inactiveForMs":300000})),200).await;
 assert_eq!(f.call("GET","/v1/presence",&f.tb,None,200).await["statuses"][f.a.to_string()],"idle");
 f.call("POST","/v1/me/activity",&f.ta,Some(json!({"inactiveForMs":0})),200).await;
 assert_eq!(f.call("GET","/v1/presence",&f.tb,None,200).await["statuses"][f.a.to_string()],"online");
 f.call("POST","/v1/me/presence",&f.ta,Some(json!({"status":"dnd"})),200).await;
 assert_eq!(f.call("GET","/v1/presence",&f.tb,None,200).await["statuses"][f.a.to_string()],"dnd");
 f.call("POST","/v1/auth/logout",&f.ta,Some(json!({})),200).await;
 f.call("GET","/v1/me",&f.ta,None,401).await;
 berilyon_api::events::deliver(&f.app).await.unwrap();
 tokio::time::timeout(std::time::Duration::from_secs(5),async{loop{match ws.next().await{Some(Ok(Message::Close(Some(c))))=>{assert_eq!(u16::from(c.code),4001);break;},Some(Ok(Message::Ping(p)))=>{ws.send(Message::Pong(p)).await.unwrap();},Some(_)=>{},None=>panic!("closed without revocation")}}}).await.unwrap();
 server.abort();
 let _:()=redis::cmd("ZREM").arg("berilyon-next:sessions").arg(sid.to_string()).query_async(&mut cache).await.unwrap();let _:()=redis::cmd("DEL").arg(format!("berilyon-next:activity:{sid}")).query_async(&mut cache).await.unwrap();
 let mut tx=f.app.db.begin().await.unwrap();sqlx::query("update berilyon_call_participants set last_seen=now()-interval '2 minutes'").execute(&mut *tx).await.unwrap();tx.commit().await.unwrap();
 berilyon_api::calls::sweep(&f.app).await.unwrap();
 let state:String=sqlx::query_scalar("select state from berilyon_calls where id=$1").bind(gcid.parse::<Uuid>().unwrap()).fetch_one(&f.app.db).await.unwrap();assert_eq!(state,"ended");
 }).catch_unwind().await;
    f.cleanup().await;
    if let Err(panic) = result {
        std::panic::resume_unwind(panic);
    }
    println!(
        "PASS: native Rust auth, relationships, conversations, message idempotency/permissions, files, GIF profiles, invites, call lifecycle/JWT, presence, realtime delivery/revocation, cleanup workers and fresh schema migration"
    );
}

#[tokio::test]
#[ignore = "requires BERILYON_ENV_FILE and local PostgreSQL/Valkey"]
async fn concurrent_retries_commit_once() {
    let f = Fixture::new().await;
    let result=std::panic::AssertUnwindSafe(async {
        let create=json!({"kind":"direct","memberIds":[f.b]});
        let results=futures_util::future::join_all((0..32).map(|_|f.call("POST","/v1/conversations",&f.ta,Some(create.clone()),200))).await;
        assert!(results.iter().all(|v|v==&results[0]));
        let cid=results[0]["conversation"]["id"].as_str().unwrap();
        let path=format!("/v1/conversations/{cid}/messages");
        let payload=json!({"clientId":Uuid::new_v4(),"text":"concurrent network retry"});
        let results=futures_util::future::join_all((0..64).map(|_|f.call("POST",&path,&f.ta,Some(payload.clone()),200))).await;
        assert!(results.iter().all(|v|v==&results[0]));
        let count:i64=sqlx::query_scalar("select count(*) from berilyon_messages").fetch_one(&f.app.db).await.unwrap();
        assert_eq!(count,1);
        let events:i64=sqlx::query_scalar("select count(*) from berilyon_events where payload->>'type'='message.created'").fetch_one(&f.app.db).await.unwrap();
        assert_eq!(events,1,"retry must not duplicate delivery events");
        let deliveries:i64=sqlx::query_scalar("select count(*) from berilyon_deliveries d join berilyon_events e on e.id=d.event_id where e.payload->>'type'='message.created'").fetch_one(&f.app.db).await.unwrap();
        assert_eq!(deliveries,2);
        // Rolling back an unfinished write must also discard its event/outbox.
        let mut tx=f.app.db.begin().await.unwrap();
        berilyon_api::events::record(&mut tx,&[f.a],"synthetic.rollback",json!({})).await.unwrap();
        tx.rollback().await.unwrap();
        let count:i64=sqlx::query_scalar("select count(*) from berilyon_events where payload->>'type'='synthetic.rollback'").fetch_one(&f.app.db).await.unwrap();
        assert_eq!(count,0);
    }).catch_unwind().await;
    f.cleanup().await;
    if let Err(panic) = result {
        std::panic::resume_unwind(panic);
    }
}

#[tokio::test]
#[ignore = "requires BERILYON_ENV_FILE and local PostgreSQL/Valkey"]
async fn media_cleanup_releases_database_and_survives_cancellation() {
    let mut f = Fixture::new().await;
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    std::sync::Arc::make_mut(&mut f.app.config)
        .livekit
        .as_mut()
        .unwrap()
        .api = format!("http://{addr}");
    let fake = tokio::spawn(async move {
        let (_socket, _) = listener.accept().await.unwrap();
        tokio::time::sleep(std::time::Duration::from_secs(30)).await;
    });
    let result = std::panic::AssertUnwindSafe(async {
        let c = f
            .call(
                "POST",
                "/v1/conversations",
                &f.ta,
                Some(json!({"kind":"direct","memberIds":[f.b]})),
                200,
            )
            .await;
        let cid = c["conversation"]["id"].as_str().unwrap();
        let c = f
            .call(
                "POST",
                &format!("/v1/conversations/{cid}/calls"),
                &f.ta,
                Some(json!({})),
                200,
            )
            .await;
        let call = c["call"]["id"].as_str().unwrap();
        tokio::time::timeout(
            std::time::Duration::from_secs(1),
            f.call(
                "POST",
                &format!("/v1/calls/{call}/end"),
                &f.ta,
                Some(json!({})),
                200,
            ),
        )
        .await
        .expect("call end must not wait for media API");
        let app = f.app.clone();
        let cleanup = tokio::spawn(async move { berilyon_api::calls::flush(&app).await });
        tokio::time::timeout(std::time::Duration::from_secs(3), async {
            loop {
                let count: i64 = sqlx::query_scalar(
                    "select count(*) from berilyon_media_jobs where attempts=1 and next_attempt>now()",
                )
                .fetch_one(&f.app.db)
                .await
                .unwrap();
                if count == 1 {
                    break;
                }
                tokio::time::sleep(std::time::Duration::from_millis(10)).await;
            }
        })
        .await
        .expect("lease must commit before slow external I/O");
        cleanup.abort();
        let _ = cleanup.await;
        let count: i64 = sqlx::query_scalar(
            "select count(*) from berilyon_media_jobs where attempts=1 and next_attempt>now()",
        )
        .fetch_one(&f.app.db)
        .await
        .unwrap();
        assert_eq!(
            count, 1,
            "cancelled worker must leave retryable durable work"
        );
    })
    .catch_unwind()
    .await;
    fake.abort();
    let _ = fake.await;
    f.cleanup().await;
    if let Err(panic) = result {
        std::panic::resume_unwind(panic);
    }
}

// Security regression: DM creation must not grant moderation over the peer.
#[tokio::test]
#[ignore = "requires BERILYON_ENV_FILE and local PostgreSQL/Valkey"]
async fn dm_owner_cannot_delete_peer_message() {
    let f = Fixture::new().await;
    let result = std::panic::AssertUnwindSafe(async {
        let direct = f
            .call(
                "POST",
                "/v1/conversations",
                &f.ta,
                Some(json!({"kind":"direct","memberIds":[f.b]})),
                200,
            )
            .await;
        let cid = direct["conversation"]["id"].as_str().unwrap();
        assert_eq!(direct["conversation"]["ownerId"], f.a.to_string());
        let sent = f
            .call(
                "POST",
                &format!("/v1/conversations/{cid}/messages"),
                &f.tb,
                Some(json!({"clientId":Uuid::new_v4(),"text":"Peer message must survive"})),
                200,
            )
            .await;
        let mid = sent["message"]["id"].as_str().unwrap();
        let before: i64 = sqlx::query_scalar("select count(*) from berilyon_events")
            .fetch_one(&f.app.db)
            .await
            .unwrap();
        f.call(
            "POST",
            &format!("/v1/messages/{mid}/delete"),
            &f.ta,
            Some(json!({})),
            403,
        )
        .await;
        let after: i64 = sqlx::query_scalar("select count(*) from berilyon_events")
            .fetch_one(&f.app.db)
            .await
            .unwrap();
        assert_eq!(before, after, "Rejected deletion must not create an event");
        let history = f
            .call(
                "GET",
                &format!("/v1/conversations/{cid}/messages"),
                &f.tb,
                None,
                200,
            )
            .await;
        assert_eq!(history["items"][0]["id"], mid);
        assert_eq!(history["items"][0]["text"], "Peer message must survive");
    })
    .catch_unwind()
    .await;
    f.cleanup().await;
    if let Err(e) = result {
        std::panic::resume_unwind(e);
    }
}

#[tokio::test]
#[ignore = "requires BERILYON_ENV_FILE and local PostgreSQL/Valkey"]
async fn message_edit_delete_authorization_regression() {
    let f = Fixture::new().await;
    let result = std::panic::AssertUnwindSafe(async {
        for kind in ["direct", "group"] {
            let conversation = f
                .call(
                    "POST",
                    "/v1/conversations",
                    &f.ta,
                    Some(json!({"kind":kind,"name":"Authorization regression","memberIds":[f.b]})),
                    200,
                )
                .await;
            let cid = conversation["conversation"]["id"].as_str().unwrap();
            // Both participants can edit/delete their own messages; neither can edit a peer.
            for (author, peer) in [(&f.ta, &f.tb), (&f.tb, &f.ta)] {
                let sent = f
                    .call(
                        "POST",
                        &format!("/v1/conversations/{cid}/messages"),
                        author,
                        Some(json!({"clientId":Uuid::new_v4(),"text":"Original"})),
                        200,
                    )
                    .await;
                let mid = sent["message"]["id"].as_str().unwrap();
                f.call(
                    "POST",
                    &format!("/v1/messages/{mid}/edit"),
                    peer,
                    Some(json!({"text":"Unauthorized edit"})),
                    403,
                )
                .await;
                f.call(
                    "POST",
                    &format!("/v1/messages/{mid}/edit"),
                    &f.tc,
                    Some(json!({"text":"Outsider edit"})),
                    404,
                )
                .await;
                let edited = f
                    .call(
                        "POST",
                        &format!("/v1/messages/{mid}/edit"),
                        author,
                        Some(json!({"text":"Author edit"})),
                        200,
                    )
                    .await;
                assert_eq!(edited["message"]["text"], "Author edit");
                let before: i64 = sqlx::query_scalar("select count(*) from berilyon_events")
                    .fetch_one(&f.app.db)
                    .await
                    .unwrap();
                f.call(
                    "POST",
                    &format!("/v1/messages/{mid}/delete"),
                    &f.tc,
                    Some(json!({})),
                    404,
                )
                .await;
                // A normal member cannot delete the owner's message, in either conversation kind.
                if author == &f.ta {
                    f.call(
                        "POST",
                        &format!("/v1/messages/{mid}/delete"),
                        peer,
                        Some(json!({})),
                        403,
                    )
                    .await;
                }
                let after: i64 = sqlx::query_scalar("select count(*) from berilyon_events")
                    .fetch_one(&f.app.db)
                    .await
                    .unwrap();
                assert_eq!(before, after);
                f.call(
                    "POST",
                    &format!("/v1/messages/{mid}/delete"),
                    author,
                    Some(json!({})),
                    200,
                )
                .await;
                let history = f
                    .call(
                        "GET",
                        &format!("/v1/conversations/{cid}/messages"),
                        author,
                        None,
                        200,
                    )
                    .await;
                assert!(
                    history["items"]
                        .as_array()
                        .unwrap()
                        .iter()
                        .all(|m| m["id"] != mid)
                );
            }
            if kind == "group" {
                let sent = f
                    .call(
                        "POST",
                        &format!("/v1/conversations/{cid}/messages"),
                        &f.tb,
                        Some(json!({"clientId":Uuid::new_v4(),"text":"Group moderation"})),
                        200,
                    )
                    .await;
                let mid = sent["message"]["id"].as_str().unwrap();
                f.call(
                    "POST",
                    &format!("/v1/messages/{mid}/delete"),
                    &f.ta,
                    Some(json!({})),
                    200,
                )
                .await;
                let history = f
                    .call(
                        "GET",
                        &format!("/v1/conversations/{cid}/messages"),
                        &f.tb,
                        None,
                        200,
                    )
                    .await;
                assert!(
                    history["items"]
                        .as_array()
                        .unwrap()
                        .iter()
                        .all(|m| m["id"] != mid)
                );
            }
        }
    })
    .catch_unwind()
    .await;
    f.cleanup().await;
    if let Err(e) = result {
        std::panic::resume_unwind(e);
    }
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_retry_identity_survives_edit_and_delete() {
    let f = Fixture::new().await;
    let group = f
        .call(
            "POST",
            "/v1/conversations",
            &f.ta,
            Some(json!({"kind":"group","memberIds":[f.b]})),
            200,
        )
        .await;
    let cid = group["conversation"]["id"].as_str().unwrap();
    let path = format!("/v1/conversations/{cid}/messages");
    let payload = json!({"clientId":Uuid::new_v4(),"text":"original"});
    let first = f
        .call("POST", &path, &f.ta, Some(payload.clone()), 200)
        .await;
    let mid = first["message"]["id"].as_str().unwrap();
    f.call(
        "POST",
        &path,
        &f.ta,
        Some(json!({"clientId":payload["clientId"],"text":"different"})),
        409,
    )
    .await;
    let edit = f
        .call(
            "POST",
            &format!("/v1/messages/{mid}/edit"),
            &f.ta,
            Some(json!({"text":"edited"})),
            200,
        )
        .await;
    assert_eq!(edit["message"]["revision"], "2");
    let retry = f
        .call("POST", &path, &f.ta, Some(payload.clone()), 200)
        .await;
    assert_eq!(retry["message"], edit["message"]);
    f.call(
        "POST",
        &format!("/v1/messages/{mid}/delete"),
        &f.ta,
        Some(json!({})),
        200,
    )
    .await;
    f.call("POST", &path, &f.ta, Some(payload), 410).await;
    let count: i64 = sqlx::query_scalar("select count(*) from berilyon_messages")
        .fetch_one(&f.app.db)
        .await
        .unwrap();
    assert_eq!(count, 0);
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_friend_projection_with_one_free_connection() {
    let f = Fixture::new().await;
    let mut held = Vec::new();
    for _ in 0..11 {
        held.push(f.app.db.acquire().await.unwrap());
    }
    tokio::time::timeout(
        std::time::Duration::from_secs(2),
        f.call(
            "POST",
            "/v1/relationships",
            &f.ta,
            Some(json!({"personId":f.b})),
            200,
        ),
    )
    .await
    .expect("must reuse its transaction connection");
    drop(held);
    f.cleanup().await;
}

// Modern clients explicitly negotiate compact images and media generations;
// the pre-existing v1 calls above continue exercising legacy compatibility.
async fn modern(
    f: &Fixture,
    method: &str,
    path: &str,
    token: &str,
    payload: Option<Value>,
) -> axum::response::Response {
    berilyon_api::router(f.app.clone())
        .oneshot(
            Request::builder()
                .method(method)
                .uri(path)
                .header("origin", &f.app.config.origin)
                .header("cookie", format!("berilyon_session={token}"))
                .header("content-type", "application/json")
                .header("x-berilyon-images", "links")
                .header("x-berilyon-media", "generations")
                .body(Body::from(
                    payload.map(|v| v.to_string()).unwrap_or_default(),
                ))
                .unwrap(),
        )
        .await
        .unwrap()
}
async fn modern_json(
    f: &Fixture,
    method: &str,
    path: &str,
    token: &str,
    payload: Option<Value>,
) -> Value {
    let response = modern(f, method, path, token, payload).await;
    assert_eq!(response.status(), StatusCode::OK);
    serde_json::from_slice(
        &to_bytes(response.into_body(), 64 * 1024 * 1024)
            .await
            .unwrap(),
    )
    .unwrap()
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_pagination_keeps_timestamp_ties_and_legacy_fields() {
    let f = Fixture::new().await;
    sqlx::query("with rooms as(insert into berilyon_conversations(id,kind,name,created_at) select gen_random_uuid(),'group','Synthetic', '2026-01-01 00:00:00.123456+00'::timestamptz from generate_series(1,205) returning id) insert into berilyon_members(conversation_id,person_id,role) select id,$1,'owner' from rooms").bind(f.a).execute(&f.app.db).await.unwrap();
    let mut seen = std::collections::HashSet::new();
    let mut path = "/v1/conversations".to_owned();
    loop {
        let page = f.call("GET", &path, &f.ta, None, 200).await;
        for c in page["conversations"].as_array().unwrap() {
            assert!(
                seen.insert(c["id"].as_str().unwrap().to_owned()),
                "cursor repeated a timestamp tie"
            );
        }
        if let Some(before) = page["before"].as_str() {
            path = format!("/v1/conversations?before={before}");
        } else {
            break;
        }
    }
    assert_eq!(seen.len(), 205);
    f.call("GET", "/v1/conversations?before=invalid", &f.ta, None, 400)
        .await;
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_relationship_pagination_exceeds_500() {
    let f = Fixture::new().await;
    sqlx::query("with contacts as(insert into berilyon_people(id,handle,name) select gen_random_uuid(),'synthetic_'||n,'Contact' from generate_series(1,503) n returning id) insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state,created_at) select gen_random_uuid(),id::text,$1,id,'accepted','2026-01-01 00:00:00.123456+00'::timestamptz from contacts").bind(f.a).execute(&f.app.db).await.unwrap();
    let first = modern_json(&f, "GET", "/v1/relationships", &f.ta, None).await;
    assert_eq!(first["relationships"].as_array().unwrap().len(), 500);
    let next = first["before"].as_str().unwrap();
    let second = modern_json(
        &f,
        "GET",
        &format!("/v1/relationships?before={next}"),
        &f.ta,
        None,
    )
    .await;
    assert_eq!(second["relationships"].as_array().unwrap().len(), 3);
    assert!(second["before"].is_null());
    let ids: std::collections::HashSet<_> = first["relationships"]
        .as_array()
        .unwrap()
        .iter()
        .chain(second["relationships"].as_array().unwrap())
        .map(|r| r["id"].as_str().unwrap())
        .collect();
    assert_eq!(ids.len(), 503);
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_large_images_are_linked_and_downloads_stay_authorized() {
    use base64::{Engine, engine::general_purpose::STANDARD};
    let f = Fixture::new().await;
    let group = f
        .call(
            "POST",
            "/v1/conversations",
            &f.ta,
            Some(json!({"kind":"group","memberIds":[f.b,f.c]})),
            200,
        )
        .await;
    let cid = group["conversation"]["id"].as_str().unwrap();
    let mut bytes = STANDARD
        .decode("R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==")
        .unwrap();
    bytes.pop();
    while bytes.len() < 9_000_000 {
        bytes.extend([0x21, 0xfe, 255]);
        bytes.extend([65u8; 255]);
        bytes.push(0);
    }
    bytes.push(0x3b);
    let data = format!("data:image/gif;base64,{}", STANDARD.encode(&bytes));
    berilyon_api::images::validate(&data, berilyon_api::images::BANNER, 1200).unwrap();
    sqlx::query("update berilyon_people set banner=$1")
        .bind(&data)
        .execute(&f.app.db)
        .await
        .unwrap();
    sqlx::query("update berilyon_conversations set banner=$1")
        .bind(&data)
        .execute(&f.app.db)
        .await
        .unwrap();
    let response = modern(&f, "GET", "/v1/conversations", &f.ta, None).await;
    let body = to_bytes(response.into_body(), 32768)
        .await
        .expect("large profiles must not inflate the workspace JSON");
    let value: Value = serde_json::from_slice(&body).unwrap();
    assert!(
        value["conversations"][0]["members"][0]["banner"]
            .as_str()
            .unwrap()
            .starts_with("/v1/people/")
    );
    assert!(
        value["conversations"][0]["banner"]
            .as_str()
            .unwrap()
            .starts_with("/v1/conversations/")
    );
    let person = f.call("GET", "/v1/me", &f.ta, None, 200).await;
    assert_eq!(
        person["person"]["banner"].as_str().unwrap(),
        data,
        "inline v1 contract is preserved"
    );
    let response = modern(
        &f,
        "GET",
        &format!("/v1/conversations/{cid}/images/banner?revision=1"),
        &f.ta,
        None,
    )
    .await;
    assert_eq!(response.status(), StatusCode::OK);
    assert_eq!(response.headers()["content-type"], "image/gif");
    assert_eq!(
        to_bytes(response.into_body(), 11 * 1024 * 1024)
            .await
            .unwrap()
            .as_ref(),
        bytes
    );
    let private = modern_json(
        &f,
        "POST",
        "/v1/conversations",
        &f.ta,
        Some(json!({"kind":"group","memberIds":[]})),
    )
    .await;
    let pid = private["conversation"]["id"].as_str().unwrap();
    assert_eq!(
        modern(
            &f,
            "GET",
            &format!("/v1/conversations/{pid}/images/banner?revision=1"),
            &f.tc,
            None
        )
        .await
        .status(),
        StatusCode::NOT_FOUND
    );
    assert_eq!(
        modern(
            &f,
            "GET",
            &format!("/v1/people/{}/images/banner?revision=1", f.a),
            "",
            None
        )
        .await
        .status(),
        StatusCode::UNAUTHORIZED
    );
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_locked_outbox_delivery_cannot_be_overtaken() {
    let f = Fixture::new().await;
    let mut pubsub = f.app.redis.get_async_pubsub().await.unwrap();
    pubsub
        .subscribe(format!("berilyon-next:user:{}", f.a))
        .await
        .unwrap();
    for kind in ["regression.old", "regression.new"] {
        let mut tx = f.app.db.begin().await.unwrap();
        berilyon_api::events::record(&mut tx, &[f.a], kind, json!({}))
            .await
            .unwrap();
        tx.commit().await.unwrap();
    }
    let mut older = f.app.db.begin().await.unwrap();
    sqlx::query("select d.event_id from berilyon_deliveries d join berilyon_events e on e.id=d.event_id where e.payload->>'type'='regression.old' for update of d").fetch_all(&mut *older).await.unwrap();
    assert_eq!(berilyon_api::events::deliver(&f.app).await.unwrap(), 0);
    older.rollback().await.unwrap();
    assert_eq!(berilyon_api::events::deliver(&f.app).await.unwrap(), 2);
    assert_eq!(berilyon_api::events::deliver(&f.app).await.unwrap(), 0);
    let mut stream = pubsub.on_message();
    for expected in ["regression.old", "regression.new"] {
        let message = tokio::time::timeout(std::time::Duration::from_secs(2), stream.next())
            .await
            .unwrap()
            .unwrap();
        let value: Value = serde_json::from_str(&message.get_payload::<String>().unwrap()).unwrap();
        assert_eq!(value["type"], expected);
    }
    drop(stream);
    drop(pubsub);
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_readiness_detects_disconnected_pubsub_while_cache_pings() {
    let f = Fixture::new().await;
    let mut cache = f.app.cache.clone();
    let _: i64 = redis::cmd("CLIENT")
        .arg("KILL")
        .arg("TYPE")
        .arg("PUBSUB")
        .query_async(&mut cache)
        .await
        .unwrap();
    let mut found = false;
    for _ in 0..30 {
        let result = modern(&f, "GET", "/health/ready", &f.ta, None).await;
        if result.status() == StatusCode::SERVICE_UNAVAILABLE {
            let body: Value =
                serde_json::from_slice(&to_bytes(result.into_body(), 16384).await.unwrap())
                    .unwrap();
            assert_eq!(body["cache"], "ready");
            assert_eq!(body["realtime"], "reconnecting");
            found = true;
            break;
        }
        tokio::time::sleep(std::time::Duration::from_millis(10)).await;
    }
    assert!(
        found,
        "cache PING must not hide the disconnected subscription"
    );
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_inflight_cleanup_targets_old_media_generation_only() {
    use std::sync::Arc;
    let mut f = Fixture::new().await;
    let entered = Arc::new(tokio::sync::Notify::new());
    let finish = Arc::new(tokio::sync::Notify::new());
    let targets = Arc::new(std::sync::Mutex::new(Vec::<String>::new()));
    let (enter, done, seen) = (entered.clone(), finish.clone(), targets.clone());
    let listener = tokio::net::TcpListener::bind("127.0.0.1:0").await.unwrap();
    let addr = listener.local_addr().unwrap();
    Arc::make_mut(&mut f.app.config)
        .livekit
        .as_mut()
        .unwrap()
        .api = format!("http://{addr}");
    let mock = axum::Router::new().route(
        "/twirp/livekit.RoomService/RemoveParticipant",
        axum::routing::post(move |axum::Json(v): axum::Json<Value>| {
            let (enter, done, seen) = (enter.clone(), done.clone(), seen.clone());
            async move {
                seen.lock()
                    .unwrap()
                    .push(v["identity"].as_str().unwrap().to_owned());
                enter.notify_one();
                done.notified().await;
                axum::Json(json!({}))
            }
        }),
    );
    let server = tokio::spawn(async move {
        axum::serve(listener, mock).await.unwrap();
    });
    let group = modern_json(
        &f,
        "POST",
        "/v1/conversations",
        &f.ta,
        Some(json!({"kind":"group","memberIds":[f.b]})),
    )
    .await;
    let cid = group["conversation"]["id"].as_str().unwrap();
    let call = modern_json(
        &f,
        "POST",
        &format!("/v1/conversations/{cid}/calls"),
        &f.ta,
        Some(json!({})),
    )
    .await;
    let callid = call["call"]["id"].as_str().unwrap();
    let call_uuid = callid.parse::<Uuid>().unwrap();
    modern_json(
        &f,
        "POST",
        &format!("/v1/calls/{callid}/accept"),
        &f.tb,
        Some(json!({})),
    )
    .await;
    let old: String = sqlx::query_scalar(
        "select media_identity from berilyon_call_participants where call_id=$1 and person_id=$2",
    )
    .bind(call_uuid)
    .bind(f.b)
    .fetch_one(&f.app.db)
    .await
    .unwrap();
    modern_json(
        &f,
        "POST",
        &format!("/v1/calls/{callid}/leave"),
        &f.tb,
        Some(json!({})),
    )
    .await;
    let app = f.app.clone();
    let flushing = tokio::spawn(async move {
        berilyon_api::calls::flush(&app).await.unwrap();
    });
    tokio::time::timeout(std::time::Duration::from_secs(2), entered.notified())
        .await
        .unwrap();
    modern_json(
        &f,
        "POST",
        &format!("/v1/calls/{callid}/accept"),
        &f.tb,
        Some(json!({})),
    )
    .await;
    let current: String = sqlx::query_scalar(
        "select media_identity from berilyon_call_participants where call_id=$1 and person_id=$2",
    )
    .bind(call_uuid)
    .bind(f.b)
    .fetch_one(&f.app.db)
    .await
    .unwrap();
    assert_ne!(old, current);
    finish.notify_one();
    flushing.await.unwrap();
    assert_eq!(*targets.lock().unwrap(), vec![old]);
    let state: String = sqlx::query_scalar(
        "select state from berilyon_call_participants where call_id=$1 and person_id=$2",
    )
    .bind(call_uuid)
    .bind(f.b)
    .fetch_one(&f.app.db)
    .await
    .unwrap();
    assert_eq!(state, "accepted");
    server.abort();
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires isolated PostgreSQL/Valkey"]
async fn remediation_database_receipts_cover_legacy_insert_and_delete() {
    let f = Fixture::new().await;
    let group = f
        .call(
            "POST",
            "/v1/conversations",
            &f.ta,
            Some(json!({"kind":"group","memberIds":[f.b]})),
            200,
        )
        .await;
    let cid = group["conversation"]["id"]
        .as_str()
        .unwrap()
        .parse::<Uuid>()
        .unwrap();
    let mid = Uuid::new_v4();
    let client = Uuid::new_v4();
    sqlx::query("insert into berilyon_messages(id,conversation_id,author_id,client_id,text) values($1,$2,$3,$4,'legacy write')").bind(mid).bind(cid).bind(f.a).bind(client).execute(&f.app.db).await.unwrap();
    sqlx::query("delete from berilyon_messages where id=$1")
        .bind(mid)
        .execute(&f.app.db)
        .await
        .unwrap();
    f.call(
        "POST",
        &format!("/v1/conversations/{cid}/messages"),
        &f.ta,
        Some(json!({"clientId":client,"text":"legacy write"})),
        410,
    )
    .await;
    let rejected=sqlx::query("insert into berilyon_messages(id,conversation_id,author_id,client_id,text) values($1,$2,$3,$4,'legacy write')").bind(Uuid::new_v4()).bind(cid).bind(f.a).bind(client).execute(&f.app.db).await;
    assert!(
        rejected.is_err(),
        "database writers cannot bypass the deleted receipt guard"
    );
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "requires BERILYON_ENV_FILE and local PostgreSQL/Valkey"]
async fn replies_mentions_and_retry_integrity() {
    let f = Fixture::new().await;
    let result = std::panic::AssertUnwindSafe(async {
        sqlx::query("update berilyon_people set username='beta',discriminator='1234' where id=$1").bind(f.b).execute(&f.app.db).await.unwrap();
        sqlx::query("update berilyon_people set username='outsider',discriminator='5678' where id=$1").bind(f.c).execute(&f.app.db).await.unwrap();
        let group = f.call("POST", "/v1/conversations", &f.ta, Some(json!({"kind":"group","name":"Replies","memberIds":[f.b]})), 200).await;
        let cid = group["conversation"]["id"].as_str().unwrap();
        let other = f.call("POST", "/v1/conversations", &f.ta, Some(json!({"kind":"direct","memberIds":[f.c]})), 200).await;
        let other_cid = other["conversation"]["id"].as_str().unwrap();
        let root = f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.tb, Some(json!({"clientId":Uuid::new_v4(),"text":"Original"})), 200).await;
        let root_id = root["message"]["id"].as_str().unwrap();
        let foreign = f.call("POST", &format!("/v1/conversations/{other_cid}/messages"), &f.ta, Some(json!({"clientId":Uuid::new_v4(),"text":"Private other conversation"})), 200).await;
        f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(json!({"clientId":Uuid::new_v4(),"text":"No cross-chat quotes","replyToId":foreign["message"]["id"]})), 404).await;
        f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.tc, Some(json!({"clientId":Uuid::new_v4(),"text":"Non-member","replyToId":root_id})), 404).await;
        let client = Uuid::new_v4();
        let request = json!({"clientId":client,"text":"**Merhaba** @beta#1234 @outsider#5678 `@beta#1234`","replyToId":root_id});
        let reply = f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(request.clone()), 200).await;
        let rid = reply["message"]["id"].as_str().unwrap();
        assert_eq!(reply["message"]["replyToId"],root_id);
        assert_eq!(reply["message"]["reply"]["text"],"Original");
        assert_eq!(reply["message"]["mentions"],json!([{"personId":f.b,"tag":"beta#1234"}]));
        let duplicate = f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(request.clone()), 200).await;
        assert_eq!(duplicate,reply);
        let mut changed = request.clone(); changed["replyToId"] = Value::Null;
        f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(changed), 409).await;
        let code = f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(json!({"clientId":Uuid::new_v4(),"text":"`@beta#1234` ```text\n@beta#1234\n``` \\@beta#1234 email@beta#1234 @beta#12345"})), 200).await;
        assert_eq!(code["message"]["mentions"],json!([]));
        f.call("POST", &format!("/v1/messages/{rid}/edit"), &f.ta, Some(json!({"text":"Updated without mentions"})), 200).await;
        let edited = f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(request.clone()), 200).await;
        assert_eq!(edited["message"]["mentions"],json!([]));
        assert_eq!(edited["message"]["replyToId"],root_id);
        f.call("POST", &format!("/v1/messages/{root_id}/delete"), &f.tb, Some(json!({})), 200).await;
        let history = f.call("GET", &format!("/v1/conversations/{cid}/messages"), &f.ta, None, 200).await;
        let recovered = history["items"].as_array().unwrap().iter().find(|m| m["id"]==rid).unwrap();
        assert_eq!(recovered["replyToId"],root_id);
        assert!(recovered["reply"].is_null());
        let retry_after_target_delete = f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(request.clone()), 200).await;
        assert!(retry_after_target_delete["message"]["reply"].is_null());
        f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(json!({"clientId":Uuid::new_v4(),"text":"New reply","replyToId":root_id})), 404).await;
        f.call("POST", &format!("/v1/messages/{rid}/delete"), &f.ta, Some(json!({})), 200).await;
        f.call("POST", &format!("/v1/conversations/{cid}/messages"), &f.ta, Some(request), 410).await;
    }).catch_unwind().await;
    f.cleanup().await;
    result.unwrap();
}

#[tokio::test]
#[ignore = "Requires isolated PostgreSQL/Valkey"]
async fn blocks_cannot_be_removed_by_target_or_bypassed_by_friend_dm_and_calls() {
    let f = Fixture::new().await;
    let request = f
        .call(
            "POST",
            "/v1/relationships",
            &f.ta,
            Some(json!({"personId":f.b})),
            200,
        )
        .await;
    let rid = request["relationship"]["id"].as_str().unwrap();
    let direct = f
        .call(
            "POST",
            "/v1/conversations",
            &f.ta,
            Some(json!({"kind":"direct","memberIds":[f.b]})),
            200,
        )
        .await;
    let cid = direct["conversation"]["id"].as_str().unwrap();
    let existing = f
        .call(
            "POST",
            &format!("/v1/conversations/{cid}/messages"),
            &f.ta,
            Some(json!({"clientId":Uuid::new_v4(),"text":"before block"})),
            200,
        )
        .await;
    let mid = existing["message"]["id"].as_str().unwrap();
    let call = f
        .call(
            "POST",
            &format!("/v1/conversations/{cid}/calls"),
            &f.ta,
            None,
            200,
        )
        .await;
    let call_id = call["call"]["id"].as_str().unwrap();
    f.call(
        "POST",
        &format!("/v1/people/{}/block", f.a),
        &f.tb,
        None,
        200,
    )
    .await;
    f.call(
        "POST",
        &format!("/v1/messages/{mid}/edit"),
        &f.ta,
        Some(json!({"text":"bypass via edit"})),
        403,
    )
    .await;
    f.raw(
        "POST",
        &format!("/v1/conversations/{cid}/files?name=blocked.txt"),
        &f.ta,
        b"blocked".to_vec(),
        "application/octet-stream",
        403,
    )
    .await;
    let created_at:String=sqlx::query_scalar("select payload->'data'->'call'->>'createdAt' from berilyon_events where payload->>'type'='call.updated' and payload->'data'->'call'->>'reason'='blocked' limit 1").fetch_one(&f.app.db).await.unwrap();
    chrono::DateTime::parse_from_rfc3339(&created_at).unwrap();
    for token in [&f.ta, &f.tb] {
        f.call(
            "POST",
            &format!("/v1/conversations/{cid}/messages"),
            token,
            Some(json!({"clientId":Uuid::new_v4(),"text":"blocked"})),
            403,
        )
        .await;
        f.call(
            "POST",
            &format!("/v1/conversations/{cid}/calls"),
            token,
            None,
            403,
        )
        .await;
        f.call(
            "POST",
            &format!("/v1/calls/{call_id}/media"),
            token,
            None,
            403,
        )
        .await;
    }
    f.call(
        "POST",
        "/v1/relationships",
        &f.ta,
        Some(json!({"personId":f.b})),
        403,
    )
    .await;
    f.call(
        "POST",
        &format!("/v1/relationships/{rid}/accept"),
        &f.ta,
        None,
        403,
    )
    .await;
    f.call(
        "POST",
        &format!("/v1/relationships/{rid}/remove"),
        &f.ta,
        None,
        403,
    )
    .await;
    f.call(
        "POST",
        "/v1/conversations",
        &f.ta,
        Some(json!({"kind":"direct","memberIds":[f.b]})),
        403,
    )
    .await;
    let state: String = sqlx::query_scalar("select state from berilyon_calls where id=$1")
        .bind(call_id.parse::<Uuid>().unwrap())
        .fetch_one(&f.app.db)
        .await
        .unwrap();
    assert_eq!(state, "ended");
    let jobs: i64 = sqlx::query_scalar("select count(*) from berilyon_media_jobs where call_id=$1")
        .bind(call_id.parse::<Uuid>().unwrap())
        .fetch_one(&f.app.db)
        .await
        .unwrap();
    assert_eq!(jobs, 1);
    f.call(
        "POST",
        &format!("/v1/relationships/{rid}/remove"),
        &f.tb,
        None,
        200,
    )
    .await;
    f.call(
        "POST",
        &format!("/v1/conversations/{cid}/messages"),
        &f.ta,
        Some(json!({"clientId":Uuid::new_v4(),"text":"unblocked"})),
        200,
    )
    .await;
    f.cleanup().await;
}

#[tokio::test]
#[ignore = "Requires isolated PostgreSQL/Valkey"]
async fn mutual_blocks_are_independent_and_group_messages_remain_usable() {
    let f = Fixture::new().await;
    let first = f
        .call(
            "POST",
            &format!("/v1/people/{}/block", f.b),
            &f.ta,
            None,
            200,
        )
        .await;
    let rid = first["relationship"]["id"].as_str().unwrap();
    f.call(
        "POST",
        &format!("/v1/people/{}/block", f.a),
        &f.tb,
        None,
        200,
    )
    .await;
    for (token, actor) in [(&f.ta, f.a), (&f.tb, f.b)] {
        let list = f.call("GET", "/v1/relationships", token, None, 200).await;
        assert_eq!(list["relationships"][0]["from"]["id"], actor.to_string());
        assert_eq!(list["relationships"][0]["state"], "blocked");
    }
    f.call(
        "POST",
        &format!("/v1/relationships/{rid}/remove"),
        &f.ta,
        None,
        200,
    )
    .await;
    f.call(
        "POST",
        "/v1/conversations",
        &f.ta,
        Some(json!({"kind":"direct","memberIds":[f.b]})),
        403,
    )
    .await;
    f.call(
        "POST",
        &format!("/v1/relationships/{rid}/remove"),
        &f.ta,
        None,
        403,
    )
    .await;
    let group = f
        .call(
            "POST",
            "/v1/conversations",
            &f.ta,
            Some(json!({"kind":"group","memberIds":[f.b,f.c],"name":"Group"})),
            200,
        )
        .await;
    let cid = group["conversation"]["id"].as_str().unwrap();
    f.call(
        "POST",
        &format!("/v1/conversations/{cid}/messages"),
        &f.ta,
        Some(json!({"clientId":Uuid::new_v4(),"text":"group"})),
        200,
    )
    .await;
    f.call(
        "POST",
        &format!("/v1/relationships/{rid}/remove"),
        &f.tb,
        None,
        200,
    )
    .await;
    f.call(
        "POST",
        "/v1/conversations",
        &f.ta,
        Some(json!({"kind":"direct","memberIds":[f.b]})),
        200,
    )
    .await;
    f.cleanup().await;
}
