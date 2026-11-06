use crate::{App, auth::Identity, error::Result};
use axum::{
    Extension,
    extract::{
        State, WebSocketUpgrade,
        ws::{CloseFrame, Message, WebSocket},
    },
    response::Response,
};
use futures_util::{SinkExt, StreamExt};
use redis::AsyncCommands;
use serde_json::{Value, json};
use sqlx::{Postgres, Transaction};
use uuid::Uuid;
pub async fn record(
    tx: &mut Transaction<'_, Postgres>,
    recipients: &[Uuid],
    kind: &str,
    data: Value,
) -> Result<()> {
    let id = Uuid::new_v4();
    let event = json!({"version":1,"id":id,"type":kind,"at":chrono::Utc::now().to_rfc3339_opts(chrono::SecondsFormat::Millis,true),"data":data});
    sqlx::query("insert into qc_events(id,payload) values($1,$2)")
        .bind(id)
        .bind(event)
        .execute(&mut **tx)
        .await?;
    let mut ids = recipients.to_vec();
    ids.sort();
    ids.dedup();
    for pid in ids {
        sqlx::query("insert into qc_deliveries(event_id,person_id) values($1,$2)")
            .bind(id)
            .bind(pid)
            .execute(&mut **tx)
            .await?;
    }
    Ok(())
}
pub async fn upgrade(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    ws: WebSocketUpgrade,
) -> Response {
    ws.max_message_size(4096)
        .max_frame_size(4096)
        .on_upgrade(move |socket| serve(app, id, socket))
}
async fn serve(app: App, id: Identity, socket: WebSocket) {
    let Ok(mut sub) = app.redis.get_async_pubsub().await else {
        return;
    };
    if sub
        .subscribe(format!("qc-next:user:{}", id.person))
        .await
        .is_err()
    {
        return;
    }
    // One sorted-set member per connection; legacy session key remains compatible.
    let member = format!("{}:{}", id.session, Uuid::new_v4());
    let mut cache = app.cache.clone();
    let mut feed = sub.on_message();
    let mut shutdown = app.shutdown.subscribe();
    let (mut writer, mut reader) = socket.split();
    if writer
        .send(Message::Text(
            json!({"type":"ready","version":1,"recover":"reload"})
                .to_string()
                .into(),
        ))
        .await
        .is_err()
    {
        return;
    }
    let mut timer = tokio::time::interval(std::time::Duration::from_secs(20));
    let mut alive = true;
    loop {
        tokio::select! {
         _=shutdown.changed()=>{let _=writer.send(Message::Close(Some(CloseFrame{code:1001,reason:"Service restarting".into()}))).await;break;},
         msg=reader.next()=>match msg{
          Some(Ok(Message::Pong(_)))=>alive=true,
          Some(Ok(Message::Text(v))) if v=="{\"type\":\"ping\"}"=>{if writer.send(Message::Text("{\"type\":\"pong\"}".into())).await.is_err(){break;}}
          Some(Ok(Message::Close(_)))|None|Some(Err(_))=>break,
          _=>{},
         },
         msg=feed.next()=>{
          let Some(msg)=msg else{break};let Ok(text)=msg.get_payload::<String>()else{continue};
          if let Ok(v)=serde_json::from_str::<Value>(&text) && v["type"]=="session.revoked" && v["data"]["sessionId"]==id.session.to_string(){let _=writer.send(Message::Close(Some(CloseFrame{code:4001,reason:"Session ended".into()}))).await;break;}
          if !matches!(tokio::time::timeout(std::time::Duration::from_secs(5),writer.send(Message::Text(text.into()))).await,Ok(Ok(()))){break;}
         },
         _=timer.tick()=>{
          if !alive{break;}alive=false;
          let valid=sqlx::query_scalar::<_,bool>("select exists(select 1 from qc_sessions where id=$1 and person_id=$2 and expires_at>now())").bind(id.session).bind(id.person).fetch_one(&app.db).await.unwrap_or(false);
          if !valid{let _=writer.send(Message::Close(Some(CloseFrame{code:4001,reason:"Session ended".into()}))).await;break;}
          let now=chrono::Utc::now().timestamp_millis();
          let result:redis::RedisResult<()>=redis::pipe().zadd("qc-rust:connections",&member,now).zadd("qc-next:sessions",id.session.to_string(),now).zadd("qc-next:presence",id.person.to_string(),now).ignore().query_async(&mut cache).await;
          if result.is_err(){break;}
          if writer.send(Message::Ping(vec![].into())).await.is_err(){break;}
         }
        }
    }
    let _: redis::RedisResult<()> = cache.zrem("qc-rust:connections", &member).await;
    // Remove a session only when it has no other live Rust connection.
    let script = redis::Script::new(
        "redis.call('ZREMRANGEBYSCORE',KEYS[1],'-inf',ARGV[2]); local members=redis.call('ZRANGE',KEYS[1],0,-1); for _,m in ipairs(members) do if string.sub(m,1,string.len(ARGV[1])+1)==ARGV[1]..':' then return 0 end end; return redis.call('ZREM',KEYS[2],ARGV[1])",
    );
    let _: redis::RedisResult<i64> = script
        .key("qc-rust:connections")
        .key("qc-next:sessions")
        .arg(id.session.to_string())
        .arg(chrono::Utc::now().timestamp_millis() - 60000)
        .invoke_async(&mut cache)
        .await;
}

pub async fn deliver(app: &App) -> Result<()> {
    use sqlx::Row;
    let mut tx = app.db.begin().await?;
    let mut cache = app.cache.clone();
    let rows=sqlx::query("select d.event_id,d.person_id,e.payload from qc_deliveries d join qc_events e on e.id=d.event_id where d.delivered_at is null order by e.created_at,d.person_id limit 100 for update of d skip locked").fetch_all(&mut *tx).await?;
    for row in rows {
        let pid: Uuid = row.get("person_id");
        let eid: Uuid = row.get("event_id");
        let payload: Value = row.get("payload");
        let _: i64 = cache
            .publish(format!("qc-next:user:{pid}"), payload.to_string())
            .await?;
        sqlx::query(
            "update qc_deliveries set delivered_at=now() where event_id=$1 and person_id=$2",
        )
        .bind(eid)
        .bind(pid)
        .execute(&mut *tx)
        .await?;
    }
    tx.commit().await?;
    Ok(())
}
pub fn workers(app: App) -> Vec<tokio::task::JoinHandle<()>> {
    let delivery = app.clone();
    let a = tokio::spawn(async move {
        let mut ticks = tokio::time::interval(std::time::Duration::from_millis(200));
        loop {
            ticks.tick().await;
            if let Err(e) = deliver(&delivery).await {
                eprintln!("event delivery failed: {}", e.code);
            }
        }
    });
    let b = tokio::spawn(async move {
        let mut ticks = tokio::time::interval(std::time::Duration::from_secs(15));
        loop {
            ticks.tick().await;
            if let Err(e) = crate::calls::sweep(&app).await {
                eprintln!("call cleanup failed: {}", e.code);
            }
        }
    });
    vec![a, b]
}
