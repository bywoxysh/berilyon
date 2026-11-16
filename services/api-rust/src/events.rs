use crate::{App, auth::Identity, error::Result};
use axum::{
    Extension,
    extract::{
        Query, State, WebSocketUpgrade,
        ws::{CloseFrame, Message, WebSocket},
    },
    response::Response,
};
use futures_util::{SinkExt, StreamExt};
use serde_json::{Value, json};
use sqlx::{Postgres, Transaction};
use uuid::Uuid;
// One subscription per API process, with bounded per-person queues. A slow
// client must reload authoritative state rather than silently lose events.
#[derive(Clone, Debug)]
pub enum Notification {
    Event(std::sync::Arc<str>),
    Reload,
}
pub struct Hub {
    users: std::sync::Mutex<
        std::collections::HashMap<Uuid, tokio::sync::broadcast::Sender<Notification>>,
    >,
    online: std::sync::atomic::AtomicBool,
    task: std::sync::Mutex<Option<tokio::task::AbortHandle>>,
}
impl Hub {
    pub async fn drain(&self) {
        // Axum's HTTP graceful shutdown does not wait for upgraded sockets.
        // Keep the runtime alive until their close frames and cleanup finish.
        let _ = tokio::time::timeout(std::time::Duration::from_secs(10), async {
            loop {
                if self.users.lock().expect("hub lock").is_empty() {
                    break;
                }
                tokio::time::sleep(std::time::Duration::from_millis(10)).await;
            }
        })
        .await;
    }
    /// Last observed connection state of this process's pub/sub subscription.
    pub fn is_online(&self) -> bool {
        self.online.load(std::sync::atomic::Ordering::SeqCst)
    }
}
impl Drop for Hub {
    fn drop(&mut self) {
        if let Some(task) = self.task.get_mut().expect("hub lock").take() {
            task.abort();
        }
    }
}
pub struct Subscription {
    hub: std::sync::Arc<Hub>,
    person: Uuid,
    receiver: tokio::sync::broadcast::Receiver<Notification>,
}
impl Drop for Subscription {
    fn drop(&mut self) {
        let mut users = self.hub.users.lock().expect("hub lock");
        if users
            .get(&self.person)
            .is_some_and(|s| s.receiver_count() == 1)
        {
            users.remove(&self.person);
        }
    }
}
impl Hub {
    pub async fn connect(client: redis::Client) -> redis::RedisResult<std::sync::Arc<Self>> {
        let mut sub = client.get_async_pubsub().await?;
        sub.psubscribe("berilyon-next:user:*").await?;
        let hub = std::sync::Arc::new(Self {
            users: Default::default(),
            online: true.into(),
            task: Default::default(),
        });
        let weak = std::sync::Arc::downgrade(&hub);
        let task = tokio::spawn(async move {
            loop {
                {
                    let mut feed = sub.on_message();
                    while let Some(msg) = feed.next().await {
                        let Some(hub) = weak.upgrade() else { return };
                        let Some(person) = msg
                            .get_channel_name()
                            .strip_prefix("berilyon-next:user:")
                            .and_then(|s| s.parse::<Uuid>().ok())
                        else {
                            continue;
                        };
                        let Ok(payload) = msg.get_payload::<String>() else {
                            continue;
                        };
                        let users = hub.users.lock().expect("hub lock");
                        if let Some(sender) = users.get(&person) {
                            let _ = sender.send(Notification::Event(payload.into()));
                        }
                    }
                }
                if let Some(hub) = weak.upgrade() {
                    hub.online.store(false, std::sync::atomic::Ordering::SeqCst);
                    for sender in hub.users.lock().expect("hub lock").values() {
                        let _ = sender.send(Notification::Reload);
                    }
                } else {
                    return;
                }
                loop {
                    tokio::time::sleep(std::time::Duration::from_secs(1)).await;
                    if weak.strong_count() == 0 {
                        return;
                    }
                    if let Ok(mut next) = client.get_async_pubsub().await
                        && next.psubscribe("berilyon-next:user:*").await.is_ok()
                    {
                        sub = next;
                        if let Some(hub) = weak.upgrade() {
                            hub.online.store(true, std::sync::atomic::Ordering::SeqCst);
                        }
                        break;
                    }
                }
            }
        });
        *hub.task.lock().expect("hub lock") = Some(task.abort_handle());
        Ok(hub)
    }
    fn subscribe(self: &std::sync::Arc<Self>, person: Uuid) -> Option<Subscription> {
        let mut users = self.users.lock().expect("hub lock");
        if !self.online.load(std::sync::atomic::Ordering::SeqCst) {
            return None;
        }
        let receiver = users
            .entry(person)
            .or_insert_with(|| tokio::sync::broadcast::channel(32).0)
            .subscribe();
        Some(Subscription {
            hub: self.clone(),
            person,
            receiver,
        })
    }
}
pub async fn record(
    tx: &mut Transaction<'_, Postgres>,
    recipients: &[Uuid],
    kind: &str,
    data: Value,
) -> Result<()> {
    let id = Uuid::new_v4();
    let event = json!({"version":1,"id":id,"type":kind,"at":chrono::Utc::now().to_rfc3339_opts(chrono::SecondsFormat::Millis,true),"data":data});
    sqlx::query("insert into berilyon_events(id,payload) values($1,$2)")
        .bind(id)
        .bind(event)
        .execute(&mut **tx)
        .await?;
    let mut ids = recipients.to_vec();
    ids.sort();
    ids.dedup();
    sqlx::query("insert into berilyon_deliveries(event_id,person_id) select $1,unnest($2::uuid[])")
        .bind(id)
        .bind(ids)
        .execute(&mut **tx)
        .await?;
    Ok(())
}
pub async fn upgrade(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    ws: WebSocketUpgrade,
    Query(query): Query<std::collections::HashMap<String, String>>,
) -> Response {
    let links = query.get("images").is_some_and(|v| v == "links");
    ws.max_message_size(4096)
        .max_frame_size(4096)
        .on_upgrade(move |socket| serve(app, id, socket, links))
}
async fn serve(app: App, id: Identity, socket: WebSocket, links: bool) {
    let Some(mut subscription) = app.realtime.subscribe(id.person) else {
        return;
    };
    let member = Uuid::new_v4().to_string();
    let session_key = format!("berilyon-rust:session-connections:{}", id.session);
    let mut cache = app.cache.clone();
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
         msg=subscription.receiver.recv()=>{
          let Ok(Notification::Event(text))=msg else {
            let _=writer.send(Message::Close(Some(CloseFrame{code:1013,reason:"Reload required".into()}))).await;
            break;
          };
          if let Ok(v)=serde_json::from_str::<Value>(&text) && v["type"]=="session.revoked" && v["data"]["sessionId"]==id.session.to_string(){let _=writer.send(Message::Close(Some(CloseFrame{code:4001,reason:"Session ended".into()}))).await;break;}
          if !matches!(tokio::time::timeout(std::time::Duration::from_secs(5),writer.send(Message::Text(if links {crate::images::linked_event(&text).into()} else {text.to_string().into()}))).await,Ok(Ok(()))){break;}
         },
         _=timer.tick()=>{
          if !alive{break;}alive=false;
          let valid=sqlx::query_scalar::<_,bool>("select exists(select 1 from berilyon_sessions where id=$1 and person_id=$2 and expires_at>now())").bind(id.session).bind(id.person).fetch_one(&app.db).await.unwrap_or(false);
          if !valid{let _=writer.send(Message::Close(Some(CloseFrame{code:4001,reason:"Session ended".into()}))).await;break;}
          let now=chrono::Utc::now().timestamp_millis();
          let result:redis::RedisResult<()>=redis::pipe().zadd(&session_key,&member,now).expire(&session_key,120).zadd("berilyon-next:sessions",id.session.to_string(),now).zadd("berilyon-next:presence",id.person.to_string(),now).ignore().query_async(&mut cache).await;
          if result.is_err(){break;}
          if writer.send(Message::Ping(vec![].into())).await.is_err(){break;}
         }
        }
    }
    // Inspect only this session's sockets, never every connection in the system.
    let script = redis::Script::new(
        "redis.call('ZREM',KEYS[1],ARGV[1]); redis.call('ZREMRANGEBYSCORE',KEYS[1],'-inf',ARGV[2]); if redis.call('ZCARD',KEYS[1])==0 then redis.call('DEL',KEYS[1]); return redis.call('ZREM',KEYS[2],ARGV[3]) end; return 0",
    );
    let _: redis::RedisResult<i64> = script
        .key(&session_key)
        .key("berilyon-next:sessions")
        .arg(&member)
        .arg(chrono::Utc::now().timestamp_millis() - 60000)
        .arg(id.session.to_string())
        .invoke_async(&mut cache)
        .await;
}

pub async fn deliver(app: &App) -> Result<usize> {
    use sqlx::Row;
    let mut tx = app.db.begin().await?;
    let mut cache = app.cache.clone();
    let mut count = 0;
    let mut pipeline = redis::pipe();
    loop {
        // Stage each person's oldest committed delivery. A locked older row
        // blocks newer ones. Transaction-local marks let this worker gather
        // subsequent heads into one Redis pipeline without exposing them to
        // another worker before publication succeeds and the transaction commits.
        let rows=sqlx::query("select d.event_id,d.person_id,e.payload from berilyon_deliveries d join berilyon_events e on e.id=d.event_id where d.delivered_at is null and not exists(select 1 from berilyon_deliveries older join berilyon_events oe on oe.id=older.event_id where older.person_id=d.person_id and older.delivered_at is null and oe.sequence<e.sequence) order by e.sequence,d.person_id limit $1 for update of d skip locked")
            .bind((1000-count) as i64).fetch_all(&mut *tx).await?;
        if rows.is_empty() {
            break;
        }
        count += rows.len();
        let mut people = Vec::new();
        let mut events = Vec::new();
        for row in rows {
            let pid: Uuid = row.get("person_id");
            let eid: Uuid = row.get("event_id");
            let payload: Value = row.get("payload");
            pipeline
                .publish(format!("berilyon-next:user:{pid}"), payload.to_string())
                .ignore();
            people.push(pid);
            events.push(eid);
        }
        sqlx::query("update berilyon_deliveries d set delivered_at=now() from unnest($1::uuid[],$2::uuid[]) as batch(event_id,person_id) where d.event_id=batch.event_id and d.person_id=batch.person_id")
            .bind(events).bind(people).execute(&mut *tx).await?;
        if count >= 1000 {
            break;
        }
    }
    if count > 0 {
        let _: () = pipeline.query_async(&mut cache).await?;
    }
    tx.commit().await?;
    Ok(count)
}
pub fn workers(app: App) -> Vec<tokio::task::JoinHandle<()>> {
    let delivery = app.clone();
    let a = tokio::spawn(async move {
        let mut ticks = tokio::time::interval(std::time::Duration::from_millis(200));
        loop {
            ticks.tick().await;
            loop {
                match deliver(&delivery).await {
                    Ok(n) if n > 0 => tokio::task::yield_now().await,
                    Ok(_) => break,
                    Err(e) => {
                        eprintln!("event delivery failed: {}", e.code);
                        break;
                    }
                }
            }
        }
    });
    let media = app.clone();
    let c = tokio::spawn(async move {
        let mut ticks = tokio::time::interval(std::time::Duration::from_secs(1));
        loop {
            tokio::select! { _=ticks.tick()=>{}, _=media.media_jobs.notified()=>{} }
            if let Err(e) = crate::calls::flush(&media).await {
                eprintln!("media cleanup failed: {}", e.code);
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
    vec![a, b, c]
}

#[cfg(test)]
mod tests {
    use super::*;
    #[tokio::test]
    async fn bounded_per_person_feed_and_subscription_cleanup() {
        let hub = std::sync::Arc::new(Hub {
            users: Default::default(),
            online: true.into(),
            task: Default::default(),
        });
        let person = Uuid::new_v4();
        let first = hub.subscribe(person).unwrap();
        let mut second = hub.subscribe(person).unwrap();
        drop(first);
        assert_eq!(hub.users.lock().unwrap().len(), 1);
        for _ in 0..33 {
            hub.users.lock().unwrap()[&person]
                .send(Notification::Reload)
                .unwrap();
        }
        assert!(matches!(
            second.receiver.recv().await,
            Err(tokio::sync::broadcast::error::RecvError::Lagged(_))
        ));
        drop(second);
        assert!(hub.users.lock().unwrap().is_empty());
        hub.online.store(false, std::sync::atomic::Ordering::SeqCst);
        assert!(hub.subscribe(person).is_none());
    }
}
