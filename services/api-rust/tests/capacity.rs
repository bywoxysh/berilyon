//! Opt-in destructive capacity/fault test. The Python runner supplies disposable services.
use berilyon_api::{App, auth::digest, config::Config};
use futures_util::{SinkExt, StreamExt};
use serde_json::{Value, json};
use std::{
    sync::{
        Arc,
        atomic::{AtomicUsize, Ordering},
    },
    time::{Duration, Instant},
};
use tokio_tungstenite::{
    connect_async,
    tungstenite::{Message, client::IntoClientRequest},
};
use uuid::Uuid;

struct Child(std::process::Child);
impl Drop for Child {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}
#[derive(Default)]
struct Counters {
    received: AtomicUsize,
    closed: AtomicUsize,
    errors: AtomicUsize,
}
fn resource(pid: u32) -> Value {
    let status = std::fs::read_to_string(format!("/proc/{pid}/status")).unwrap_or_default();
    let rss = status
        .lines()
        .find(|s| s.starts_with("VmRSS:"))
        .unwrap_or("")
        .to_string();
    let fds = std::fs::read_dir(format!("/proc/{pid}/fd"))
        .map(|d| d.count())
        .unwrap_or(0);
    json!({"rss":rss,"fileDescriptors":fds})
}
async fn wait_count(value: &AtomicUsize, target: usize, seconds: u64) {
    tokio::time::timeout(Duration::from_secs(seconds), async {
        while value.load(Ordering::SeqCst) < target {
            tokio::time::sleep(Duration::from_millis(20)).await;
        }
    })
    .await
    .expect("expected all clients to observe event/close before deadline");
}
async fn open_clients(
    base: &str,
    tokens: &[String],
    counters: Arc<Counters>,
) -> Vec<tokio::task::JoinHandle<()>> {
    let mut clients = Vec::new();
    // Bounded ramp: 100 concurrent handshakes per 200ms; unique proxy addresses.
    for (batch, chunk) in tokens.chunks(100).enumerate() {
        let start = Instant::now();
        let mut pending = tokio::task::JoinSet::new();
        for (offset, token) in chunk.iter().enumerate() {
            let mut req = format!("{base}/v1/events").into_client_request().unwrap();
            req.headers_mut()
                .insert("origin", "https://qubezone.com".parse().unwrap());
            req.headers_mut().insert(
                "cookie",
                format!("berilyon_session={token}").parse().unwrap(),
            );
            req.headers_mut().insert(
                "x-forwarded-for",
                format!("10.{}.{}.{}", batch / 256, (batch % 256), offset + 1)
                    .parse()
                    .unwrap(),
            );
            let address = req.headers()["x-forwarded-for"].clone();
            req.headers_mut().insert("cf-connecting-ip", address);
            pending.spawn(async move {
                let (mut ws, _) = connect_async(req).await.expect("websocket handshake");
                let ready = tokio::time::timeout(Duration::from_secs(10), ws.next())
                    .await
                    .unwrap()
                    .unwrap()
                    .unwrap();
                assert!(ready.to_text().unwrap().contains("ready"));
                ws
            });
        }
        while let Some(result) = pending.join_next().await {
            let mut ws = result.unwrap();
            let stats = counters.clone();
            clients.push(tokio::spawn(async move {
                let mut seen = std::collections::HashSet::new();
                while let Some(msg) = ws.next().await {
                    match msg {
                        Ok(Message::Ping(p)) => {
                            if ws.send(Message::Pong(p)).await.is_err() {
                                stats.errors.fetch_add(1, Ordering::SeqCst);
                                break;
                            }
                        }
                        Ok(Message::Text(t)) => {
                            let v: Value = serde_json::from_str(&t).unwrap();
                            if v["type"] == "capacity.probe"
                                && seen.insert(v["id"].as_str().unwrap().to_string())
                            {
                                stats.received.fetch_add(1, Ordering::SeqCst);
                            }
                        }
                        Ok(Message::Close(Some(frame))) => {
                            if ![1013, 1001].contains(&u16::from(frame.code)) {
                                stats.errors.fetch_add(1, Ordering::SeqCst);
                            }
                            stats.closed.fetch_add(1, Ordering::SeqCst);
                            return;
                        }
                        Err(_) => {
                            stats.errors.fetch_add(1, Ordering::SeqCst);
                            break;
                        }
                        _ => {}
                    }
                }
                stats.closed.fetch_add(1, Ordering::SeqCst);
            }));
        }
        if batch % 10 == 9 {
            println!("connected {}", clients.len());
        }
        tokio::time::sleep(Duration::from_millis(200).saturating_sub(start.elapsed())).await;
    }
    clients
}
async fn probe(app: &App, people: &[Uuid], counters: &Counters) -> f64 {
    let target = counters.received.load(Ordering::SeqCst) + people.len();
    let start = Instant::now();
    let mut tx = app.db.begin().await.unwrap();
    berilyon_api::events::record(&mut tx, people, "capacity.probe", json!({"synthetic":true}))
        .await
        .unwrap();
    tx.commit().await.unwrap();
    wait_count(&counters.received, target, 30).await;
    start.elapsed().as_secs_f64()
}
async fn redis_clients(app: &App) -> usize {
    let info: String = redis::cmd("INFO")
        .arg("clients")
        .query_async(&mut app.cache.clone())
        .await
        .unwrap();
    info.lines()
        .find_map(|l| l.strip_prefix("connected_clients:"))
        .unwrap()
        .trim()
        .parse()
        .unwrap()
}

#[tokio::test(flavor = "multi_thread", worker_threads = 2)]
#[ignore = "destructive fault/load test; use scripts/test-rust-capacity.py"]
async fn isolated_capacity_and_recovery() {
    if std::env::var("BERILYON_CAPACITY_ISOLATED").as_deref() != Ok("1") {
        println!("SKIP capacity: disposable runner is required");
        return;
    }
    let envpath = std::env::var("BERILYON_ENV_FILE").unwrap();
    let env: std::collections::HashMap<String, String> = dotenvy::from_path_iter(&envpath)
        .unwrap()
        .map(|r| r.unwrap())
        .collect();
    // Refuse the known production endpoints, even if the opt-in flag is set.
    for key in ["DATABASE_URL", "VALKEY_URL"] {
        let u = url::Url::parse(&env[key]).unwrap();
        assert_eq!(u.host_str(), Some("127.0.0.1"));
        assert!(![15432, 16379, 5432, 6379].contains(&u.port().unwrap()));
    }
    let users: usize = std::env::var("CAPACITY_USERS").unwrap().parse().unwrap();
    let seconds: u64 = std::env::var("CAPACITY_SECONDS").unwrap().parse().unwrap();
    let admin = sqlx::PgPool::connect(&env["DATABASE_URL"]).await.unwrap();
    let schema = format!("berilyon_capacity_{}", Uuid::new_v4().simple());
    sqlx::query(&format!("create schema {schema}"))
        .execute(&admin)
        .await
        .unwrap();
    let app = App::connect(Config {
        bind: "127.0.0.1:0".parse().unwrap(),
        origin: "https://qubezone.com".into(),
        database: env["DATABASE_URL"].clone(),
        redis: env["VALKEY_URL"].clone(),
        session_hours: 1,
        password_auth: true,
        root: std::env::current_dir().unwrap(),
        schema: Some(schema.clone()),
        livekit: None,
    })
    .await
    .unwrap();
    let people: Vec<Uuid> = (0..users).map(|_| Uuid::new_v4()).collect();
    let sessions: Vec<Uuid> = (0..users).map(|_| Uuid::new_v4()).collect();
    let tokens: Vec<String> = (0..users)
        .map(|_| hex::encode(rand::random::<[u8; 32]>()))
        .collect();
    let handles: Vec<String> = (0..users).map(|i| format!("capacity_{i}")).collect();
    let hashes: Vec<String> = tokens.iter().map(|t| digest(t)).collect();
    // Public-tag assignment takes one transaction-scoped advisory lock per name.
    // Commit bounded batches so fixture creation does not exhaust PostgreSQL's
    // lock table before the actual concurrent-client workload starts.
    for (ids, names) in people.chunks(100).zip(handles.chunks(100)) {
        sqlx::query("insert into berilyon_people(id,handle,name,username,discriminator) select id,handle,handle,handle,'0001' from unnest($1::uuid[],$2::text[]) t(id,handle)").bind(ids).bind(names).execute(&app.db).await.unwrap();
    }
    sqlx::query("insert into berilyon_sessions(id,person_id,token_hash,expires_at) select id,pid,hash,now()+interval '1 hour' from unnest($1::uuid[],$2::uuid[],$3::text[]) t(id,pid,hash)").bind(&sessions).bind(&people).bind(hashes).execute(&app.db).await.unwrap();
    // Full-size groups (100), ten historical messages per group, accepted friends.
    let groups: Vec<Uuid> = people.chunks(100).map(|_| Uuid::new_v4()).collect();
    for (group, members) in groups.iter().zip(people.chunks(100)) {
        sqlx::query("insert into berilyon_conversations(id,kind,name) values($1,'group','Synthetic capacity group')").bind(group).execute(&app.db).await.unwrap();
        sqlx::query("insert into berilyon_members(conversation_id,person_id,role) select $1,unnest($2::uuid[]),'member'").bind(group).bind(members).execute(&app.db).await.unwrap();
        for _ in 0..10 {
            sqlx::query("insert into berilyon_messages(id,conversation_id,author_id,client_id,text) values($1,$2,$3,$4,'Synthetic history')").bind(Uuid::new_v4()).bind(group).bind(members[0]).bind(Uuid::new_v4()).execute(&app.db).await.unwrap();
        }
    }
    let mut senders = Vec::new();
    let mut recipients = Vec::new();
    let mut relationship_ids = Vec::new();
    let mut pairs = Vec::new();
    let mut seen_pairs = std::collections::HashSet::new();
    for i in 0..users {
        for offset in 1..=5.min(users.saturating_sub(1)) {
            let a = people[i];
            let b = people[(i + offset) % users];
            let pair = if a < b {
                format!("{a}:{b}")
            } else {
                format!("{b}:{a}")
            };
            if seen_pairs.insert(pair.clone()) {
                senders.push(a);
                recipients.push(b);
                pairs.push(pair);
                relationship_ids.push(Uuid::new_v4());
            }
        }
    }
    sqlx::query("insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state) select id,pair,a,b,'accepted' from unnest($1::uuid[],$2::text[],$3::uuid[],$4::uuid[]) t(id,pair,a,b)")
        .bind(relationship_ids).bind(pairs).bind(senders).bind(recipients).execute(&app.db).await.unwrap();
    let listener = std::net::TcpListener::bind("127.0.0.1:0").unwrap();
    let port = std::env::var("CAPACITY_API_PORT")
        .ok()
        .map(|s| s.parse::<u16>().unwrap())
        .unwrap_or(listener.local_addr().unwrap().port());
    drop(listener);
    let mut cmd = std::process::Command::new(std::env::var("CAPACITY_API_BINARY").unwrap());
    cmd.env("BERILYON_ENV_FILE", envpath)
        .env("DATABASE_SCHEMA", &schema)
        .env("RUST_PORT", port.to_string())
        .env("RUST_WORKERS", "1")
        .env("TOKIO_WORKER_THREADS", "2");
    for key in [
        "LIVEKIT_URL",
        "LIVEKIT_API_URL",
        "LIVEKIT_API_KEY",
        "LIVEKIT_API_SECRET",
    ] {
        cmd.env_remove(key);
    }
    let mut server = Child(cmd.spawn().unwrap());
    let pid = server.0.id();
    let front_port = std::env::var("CAPACITY_PROXY_PORT")
        .ok()
        .map(|s| s.parse::<u16>().unwrap())
        .unwrap_or(port);
    let base = format!("http://127.0.0.1:{front_port}");
    let wsbase = format!("ws://127.0.0.1:{front_port}");
    let http = reqwest::Client::builder()
        .timeout(Duration::from_secs(10))
        .build()
        .unwrap();
    for i in 0..100 {
        if http
            .get(format!("{base}/health/ready"))
            .send()
            .await
            .is_ok_and(|r| r.status().is_success())
        {
            break;
        }
        assert!(i < 99, "server readiness");
        tokio::time::sleep(Duration::from_millis(100)).await;
    }
    // Distributed bad-password burst: global hashing admission must reject work
    // rather than spawn hundreds of 16 MiB scrypt allocations.
    let mut login_tasks = tokio::task::JoinSet::new();
    for i in 0..64 {
        let h = http.clone();
        let b = base.clone();
        login_tasks.spawn(async move {
            h.post(format!("{b}/v1/auth/login"))
                .header("origin", "https://qubezone.com")
                .header("x-forwarded-for", format!("10.250.0.{}", i + 1))
                .header("cf-connecting-ip", format!("10.250.0.{}", i + 1))
                .json(&json!({"handle":"unknown_capacity","password":"synthetic wrong password"}))
                .send()
                .await
                .unwrap()
                .status()
                .as_u16()
        });
    }
    let mut login_statuses = std::collections::BTreeMap::new();
    while let Some(result) = login_tasks.join_next().await {
        *login_statuses.entry(result.unwrap()).or_insert(0usize) += 1;
    }
    assert!(login_statuses.keys().all(|s| [401, 429].contains(s)));
    assert!(
        login_statuses.contains_key(&429),
        "hash work must have bounded admission"
    );
    let before = redis_clients(&app).await;
    let counters = Arc::new(Counters::default());
    let clients = open_clients(&wsbase, &tokens, counters.clone()).await;
    let connected_resources = resource(pid);
    let connected_redis = redis_clients(&app).await;
    assert!(
        connected_redis <= before + 2,
        "Valkey clients must remain constant with socket count"
    );
    assert_eq!(
        counters.closed.load(Ordering::SeqCst),
        0,
        "premature socket closure"
    );
    let fanout = probe(&app, &people, &counters).await;
    println!(
        "{users} sockets: broadcast drained in {fanout:.3}s; Valkey clients {connected_redis}; {connected_resources}"
    );
    let started = Instant::now();
    let mut latencies = vec![];
    let mut statuses = std::collections::BTreeMap::new();
    let mut rounds = 0;
    let mut writes = 0;
    // 100 HTTP requests/s, at most 20 in flight, alongside every socket heartbeat.
    while started.elapsed() < Duration::from_secs(seconds) {
        let tick = Instant::now();
        let mut pending = tokio::task::JoinSet::new();
        for i in 0..20 {
            let user = (rounds * 20 + i) % users;
            let h = http.clone();
            let b = base.clone();
            let token = tokens[user].clone();
            let group = groups[user / 100];
            let write = (rounds * 20 + i) % 10 == 0;
            let path = match (rounds + i) % 6 {
                0 => "/v1/me".to_owned(),
                1 => "/v1/presence".to_owned(),
                2 => "/v1/conversations".to_owned(),
                3 => format!("/v1/conversations/{group}/messages"),
                4 => "/v1/relationships".to_owned(),
                _ => format!("/v1/conversations/{group}/search?query=Synthetic"),
            };
            pending.spawn(async move {
                let start = Instant::now();
                let request = if write {
                    h.post(format!("{b}/v1/conversations/{group}/messages"))
                        .header("origin", "https://qubezone.com")
                        .json(&json!({"clientId":Uuid::new_v4(),"text":"Synthetic mixed workload"}))
                } else {
                    h.get(format!("{b}{path}"))
                };
                let r = request
                    .header("cookie", format!("berilyon_session={token}"))
                    .header(
                        "x-forwarded-for",
                        format!("10.200.{}.{}", user / 250, user % 250 + 1),
                    )
                    .header(
                        "cf-connecting-ip",
                        format!("10.200.{}.{}", user / 250, user % 250 + 1),
                    )
                    .send()
                    .await;
                match r {
                    Ok(r) => {
                        let s = r.status().as_u16();
                        let _ = r.bytes().await.unwrap();
                        (s, start.elapsed().as_secs_f64() * 1000., write)
                    }
                    Err(_) => (0, start.elapsed().as_secs_f64() * 1000., write),
                }
            });
        }
        while let Some(result) = pending.join_next().await {
            let (status, ms, write) = result.unwrap();
            if write && status == 200 {
                writes += 1;
            }
            *statuses.entry(status).or_insert(0usize) += 1;
            latencies.push(ms);
        }
        rounds += 1;
        if rounds % 100 == 0 {
            println!(
                "soak {}s; {} HTTP; closed {}",
                started.elapsed().as_secs(),
                latencies.len(),
                counters.closed.load(Ordering::SeqCst)
            );
        }
        tokio::time::sleep(Duration::from_millis(200).saturating_sub(tick.elapsed())).await;
    }
    assert_eq!(
        counters.closed.load(Ordering::SeqCst),
        0,
        "sockets must survive multiple heartbeat cycles"
    );
    assert_eq!(counters.errors.load(Ordering::SeqCst), 0);
    assert!(
        statuses.keys().all(|s| *s == 200),
        "HTTP failures: {statuses:?}"
    );
    let soak_elapsed = started.elapsed().as_secs_f64();
    let stored_messages: i64 = sqlx::query_scalar("select count(*) from berilyon_messages")
        .fetch_one(&app.db)
        .await
        .unwrap();
    assert_eq!(
        stored_messages as usize,
        groups.len() * 10 + writes,
        "all acknowledged messages must persist exactly once"
    );
    let fanout_after = probe(&app, &people, &counters).await;
    let after_soak = resource(pid);
    // Kill every PubSub connection in this isolated Valkey. Clients must reload,
    // and the shared subscriber must recover without restarting the API.
    let killed: i64 = redis::cmd("CLIENT")
        .arg("KILL")
        .arg("TYPE")
        .arg("pubsub")
        .query_async(&mut app.cache.clone())
        .await
        .unwrap();
    wait_count(&counters.closed, users, 15).await;
    for client in clients {
        client.await.unwrap();
    }
    assert_eq!(counters.errors.load(Ordering::SeqCst), 0);
    tokio::time::sleep(Duration::from_secs(2)).await;
    let recover_count = users.min(1000);
    let recovered = Arc::new(Counters::default());
    let clients = open_clients(&wsbase, &tokens[..recover_count], recovered.clone()).await;
    let recovery_fanout = probe(&app, &people[..recover_count], &recovered).await;
    // Graceful shutdown must send 1001 and exit without hanging on open sockets.
    let shutdown_started = Instant::now();
    assert!(
        std::process::Command::new("kill")
            .args(["-TERM", &pid.to_string()])
            .status()
            .unwrap()
            .success()
    );
    wait_count(&recovered.closed, recover_count, 15).await;
    for client in clients {
        client.await.unwrap();
    }
    for i in 0..100 {
        if server.0.try_wait().unwrap().is_some() {
            break;
        }
        assert!(i < 99, "server shutdown hung");
        tokio::time::sleep(Duration::from_millis(100)).await;
    }
    assert_eq!(recovered.errors.load(Ordering::SeqCst), 0);
    latencies.sort_by(f64::total_cmp);
    let report = json!({"proxyIncluded":front_port!=port,"users":users,"soakSeconds":soak_elapsed,"messageWrites":writes,"loginBurstStatuses":login_statuses,"httpRequests":latencies.len(),"httpStatuses":statuses,"httpP50Ms":latencies[latencies.len()/2],"httpP95Ms":latencies[latencies.len()*95/100],"httpP99Ms":latencies[latencies.len()*99/100],"fanoutSecondsBefore":fanout,"fanoutSecondsAfter":fanout_after,"redisClientsBefore":before,"redisClientsConnected":connected_redis,"resourcesConnected":connected_resources,"resourcesAfterSoak":after_soak,"killedPubsubClients":killed,"reconnectedClients":recover_count,"recoveryFanoutSeconds":recovery_fanout,"shutdownSeconds":shutdown_started.elapsed().as_secs_f64(),"unexpectedSocketErrors":counters.errors.load(Ordering::SeqCst)+recovered.errors.load(Ordering::SeqCst),"scope":"loopback nginx+API+PostgreSQL+Valkey; no TLS/tunnel/media traffic; synthetic 100-member groups; resource-constrained shared host"});
    std::fs::write(
        std::env::var("CAPACITY_REPORT").unwrap(),
        serde_json::to_string_pretty(&report).unwrap(),
    )
    .unwrap();
    println!("{report}");
    assert!(
        latencies[latencies.len() * 95 / 100] < 1000.,
        "p95 HTTP exceeded 1 second"
    );
    app.db.close().await;
    sqlx::query(&format!("drop schema {schema} cascade"))
        .execute(&admin)
        .await
        .unwrap();
}
