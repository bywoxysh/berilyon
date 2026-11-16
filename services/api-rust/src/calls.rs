use crate::{
    App,
    auth::Identity,
    chat::{ensure_direct_unblocked, member, members},
    error::{Error, Result},
    events::record,
};
use axum::{
    Extension, Json,
    extract::{Path, State},
};
use jsonwebtoken::{EncodingKey, Header, encode};
use serde_json::{Value, json};
use sqlx::{PgConnection, Row};
use uuid::Uuid;
const CALL: &str = "jsonb_build_object('id',id,'conversationId',conversation_id,'initiatorId',initiator_id,'state',state,'reason',reason,'createdAt',to_char(created_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'))";
async fn value(db: &mut PgConnection, id: Uuid) -> Result<Value> {
    let q = format!("select {CALL} from berilyon_calls where id=$1");
    let (v,): (Value,) = sqlx::query_as(&q).bind(id).fetch_one(db).await?;
    Ok(v)
}
async fn locked(db: &mut PgConnection, call: Uuid, person: Uuid) -> Result<sqlx::postgres::PgRow> {
    let cid: Uuid = sqlx::query_scalar("select conversation_id from berilyon_calls where id=$1")
        .bind(call)
        .fetch_optional(&mut *db)
        .await?
        .ok_or(Error::new(404, "call_unavailable"))?;
    // Lock the pair before the call row, consistently with relationship writes.
    // Terminal operations (reject/leave/end) must remain possible while blocked.
    member(db, cid, person).await?;
    let row = sqlx::query(
        "select *,expires_at<=now() as expired from berilyon_calls where id=$1 for update",
    )
    .bind(call)
    .fetch_optional(&mut *db)
    .await?
    .ok_or(Error::new(404, "call_unavailable"))?;
    member(db, row.get("conversation_id"), person).await?;
    Ok(row)
}
async fn updated(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    cid: Uuid,
    call: Uuid,
    kind: &str,
) -> Result<Value> {
    let v = value(tx, call).await?;
    let peers = members(tx, cid).await?;
    record(tx, &peers, kind, json!({"call":v})).await?;
    Ok(v)
}
pub async fn current(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut db = app.db.acquire().await?;
    member(&mut db, cid, id.person).await?;
    let call: Option<Uuid> = sqlx::query_scalar(
        "select id from berilyon_calls where conversation_id=$1 and state<>'ended'",
    )
    .bind(cid)
    .fetch_optional(&mut *db)
    .await?;
    let v = if let Some(c) = call {
        value(&mut db, c).await?
    } else {
        Value::Null
    };
    Ok(Json(json!({"call":v})))
}
pub async fn list(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
) -> Result<Json<Value>> {
    let q = format!(
        "select {CALL} from berilyon_calls where conversation_id in(select conversation_id from berilyon_members where person_id=$1) and state<>'ended' order by created_at desc limit 100"
    );
    let rows: Vec<(Value,)> = sqlx::query_as(&q)
        .bind(id.person)
        .fetch_all(&app.db)
        .await?;
    Ok(Json(
        json!({"calls":rows.into_iter().map(|r|r.0).collect::<Vec<_>>()}),
    ))
}
fn media_identity(id: &Identity) -> String {
    if id.media_generations {
        format!("{}:{}", id.person, Uuid::new_v4())
    } else {
        id.person.to_string()
    }
}
pub async fn create(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    member(&mut tx, cid, id.person).await?;
    ensure_direct_unblocked(&mut tx, cid, id.person).await?;
    sqlx::query("select pg_advisory_xact_lock(hashtext($1))")
        .bind(cid.to_string())
        .execute(&mut *tx)
        .await?;
    let old: Option<Uuid> = sqlx::query_scalar(
        "select id from berilyon_calls where conversation_id=$1 and state<>'ended'",
    )
    .bind(cid)
    .fetch_optional(&mut *tx)
    .await?;
    if let Some(c) = old {
        let v = value(&mut tx, c).await?;
        tx.commit().await?;
        return Ok(Json(json!({"call":v})));
    }
    let kind: String = sqlx::query_scalar("select kind from berilyon_conversations where id=$1")
        .bind(cid)
        .fetch_one(&mut *tx)
        .await?;
    let group = kind == "group";
    let call = Uuid::new_v4();
    sqlx::query("insert into berilyon_calls(id,conversation_id,initiator_id,state,expires_at) values($1,$2,$3,$4,case when $5 then null else now()+interval '60 seconds' end)").bind(call).bind(cid).bind(id.person).bind(if group{"active"}else{"ringing"}).bind(group).execute(&mut *tx).await?;
    sqlx::query(
        "insert into berilyon_call_participants(call_id,person_id,state,media_identity) values($1,$2,'accepted',$3)",
    )
    .bind(call)
    .bind(id.person)
    .bind(media_identity(&id))
    .execute(&mut *tx)
    .await?;
    let v = updated(
        &mut tx,
        cid,
        call,
        if group {
            "call.updated"
        } else {
            "call.ringing"
        },
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"call":v})))
}
pub async fn accept(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(call): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let cid: Uuid = sqlx::query_scalar("select conversation_id from berilyon_calls where id=$1")
        .bind(call)
        .fetch_optional(&mut *tx)
        .await?
        .ok_or(Error::new(404, "call_unavailable"))?;
    member(&mut tx, cid, id.person).await?;
    ensure_direct_unblocked(&mut tx, cid, id.person).await?;
    let row = locked(&mut tx, call, id.person).await?;
    if row.get::<String, _>("state") == "ended"
        || row.get::<Option<bool>, _>("expired") == Some(true)
    {
        return Err(Error::new(409, "call_ended"));
    }
    if row.get::<String, _>("state") == "ringing" && row.get::<Uuid, _>("initiator_id") == id.person
    {
        return Err(Error::new(409, "call_waiting_for_answer"));
    }
    sqlx::query("insert into berilyon_call_participants(call_id,person_id,state,media_identity) values($1,$2,'accepted',$3) on conflict(call_id,person_id) do update set media_identity=case when berilyon_call_participants.state='accepted' then berilyon_call_participants.media_identity else excluded.media_identity end,state='accepted',last_seen=now()").bind(call).bind(id.person).bind(media_identity(&id)).execute(&mut *tx).await?;
    sqlx::query("update berilyon_calls set state='active',expires_at=null where id=$1")
        .bind(call)
        .execute(&mut *tx)
        .await?;
    let v = updated(&mut tx, row.get("conversation_id"), call, "call.updated").await?;
    tx.commit().await?;
    Ok(Json(json!({"call":v})))
}
async fn end_inner(app: &App, person: Uuid, call: Uuid) -> Result<Value> {
    let mut tx = app.db.begin().await?;
    let row = locked(&mut tx, call, person).await?;
    let cid: Uuid = row.get("conversation_id");
    let role = member(&mut tx, cid, person).await?;
    let kind: String = sqlx::query_scalar("select kind from berilyon_conversations where id=$1")
        .bind(cid)
        .fetch_one(&mut *tx)
        .await?;
    if kind == "group" && row.get::<Uuid, _>("initiator_id") != person && role != "owner" {
        return Err(Error::new(403, "call_owner_required"));
    }
    if row.get::<String, _>("state") == "ended" {
        let v = value(&mut tx, call).await?;
        tx.commit().await?;
        return Ok(v);
    }
    sqlx::query(
        "update berilyon_calls set state='ended',reason='ended',expires_at=null where id=$1",
    )
    .bind(call)
    .execute(&mut *tx)
    .await?;
    sqlx::query(
        "insert into berilyon_media_jobs(job_key,call_id) values($1,$2) on conflict do nothing",
    )
    .bind(format!("{call}:room"))
    .bind(call)
    .execute(&mut *tx)
    .await?;
    let v = updated(&mut tx, cid, call, "call.updated").await?;
    tx.commit().await?;
    app.media_jobs.notify_one();
    Ok(v)
}
pub async fn end(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(call): Path<Uuid>,
) -> Result<Json<Value>> {
    Ok(Json(json!({"call":end_inner(&app,id.person,call).await?})))
}
pub async fn leave(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(call): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let row = locked(&mut tx, call, id.person).await?;
    let kind: String = sqlx::query_scalar("select kind from berilyon_conversations where id=$1")
        .bind(row.get::<Uuid, _>("conversation_id"))
        .fetch_one(&mut *tx)
        .await?;
    if kind == "direct" {
        tx.rollback().await?;
        end_inner(&app, id.person, call).await?;
    } else {
        let identity:Option<String>=sqlx::query_scalar("update berilyon_call_participants set state='left',last_seen=now() where call_id=$1 and person_id=$2 returning media_identity").bind(call).bind(id.person).fetch_optional(&mut *tx).await?;
        if let Some(identity) = identity {
            sqlx::query("insert into berilyon_media_jobs(job_key,call_id,person_id,media_identity) values($1,$2,$3,$4) on conflict do nothing")
                .bind(format!("{call}:{}:{identity}",id.person)).bind(call).bind(id.person).bind(identity).execute(&mut *tx).await?;
        }
        tx.commit().await?;
        app.media_jobs.notify_one();
    }
    Ok(Json(json!({"ok":true})))
}
pub async fn heartbeat(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(call): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    locked(&mut tx, call, id.person).await?;
    let n=sqlx::query("update berilyon_call_participants set last_seen=now() where call_id=$1 and person_id=$2 and state='accepted'").bind(call).bind(id.person).execute(&mut *tx).await?;
    if n.rows_affected() == 0 {
        return Err(Error::new(409, "call_not_joined"));
    }
    tx.commit().await?;
    Ok(Json(json!({"ok":true})))
}
pub async fn media(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(call): Path<Uuid>,
) -> Result<Json<Value>> {
    let Some(lk) = &app.config.livekit else {
        return Err(Error::new(503, "media_not_configured"));
    };
    let mut tx = app.db.begin().await?;
    let cid: Uuid = sqlx::query_scalar("select conversation_id from berilyon_calls where id=$1")
        .bind(call)
        .fetch_optional(&mut *tx)
        .await?
        .ok_or(Error::new(404, "call_unavailable"))?;
    member(&mut tx, cid, id.person).await?;
    ensure_direct_unblocked(&mut tx, cid, id.person).await?;
    let row = locked(&mut tx, call, id.person).await?;
    if row.get::<String, _>("state") == "ended"
        || row.get::<Option<bool>, _>("expired") == Some(true)
    {
        return Err(Error::new(409, "call_ended"));
    }
    let identity:Option<String>=sqlx::query_scalar("update berilyon_call_participants set last_seen=now() where call_id=$1 and person_id=$2 and state='accepted' returning media_identity")
        .bind(call).bind(id.person).fetch_optional(&mut *tx).await?;
    let identity = identity.ok_or(Error::new(403, "call_not_accepted"))?;
    if row.get::<String, _>("state") != "active" {
        return Err(Error::new(409, "call_waiting_for_answer"));
    }
    tx.commit().await?;
    let now = chrono::Utc::now().timestamp();
    let token=encode(&Header::default(),&json!({"iss":lk.key,"sub":identity,"nbf":now,"exp":now+300,"video":{"room":format!("berilyon_{call}"),"roomJoin":true,"canPublish":true,"canSubscribe":true,"canPublishData":true}}),&EncodingKey::from_secret(lk.secret.as_bytes())).map_err(|_|Error::new(500,"service_error"))?;
    Ok(Json(
        json!({"endpoint":lk.endpoint,"token":token,"expiresIn":300}),
    ))
}
pub async fn flush(app: &App) -> Result<()> {
    let Some(lk) = &app.config.livekit else {
        return Ok(());
    };
    let mut tx = app.db.begin().await?;
    // Lease work, then release the database connection before external I/O.
    // A process crash leaves jobs retryable after the lease, and attempt numbers
    // prevent a late response from deleting work reclaimed by another worker.
    let jobs=sqlx::query("update berilyon_media_jobs j set attempts=j.attempts+1,next_attempt=now()+interval '60 seconds' where job_key in (select job_key from berilyon_media_jobs where next_attempt<=now() order by next_attempt limit 10 for update skip locked) returning j.*").fetch_all(&mut *tx).await?;
    tx.commit().await?;
    for job in jobs {
        let call: Uuid = job.get("call_id");
        let person: Option<Uuid> = job.get("person_id");
        let key: String = job.get("job_key");
        let target_identity: Option<String> = job.get("media_identity");
        let now = chrono::Utc::now().timestamp();
        let grant = if person.is_some() {
            json!({"room":format!("berilyon_{call}"),"roomAdmin":true})
        } else {
            json!({"roomCreate":true})
        };
        let token = encode(
            &Header::default(),
            &json!({"iss":lk.key,"nbf":now,"exp":now+60,"video":grant}),
            &EncodingKey::from_secret(lk.secret.as_bytes()),
        )
        .map_err(|_| Error::new(500, "service_error"))?;
        // For leave-cleanup jobs, verify the participant has not rejoined before evicting.
        if let Some(p) = person {
            let still_left: bool = sqlx::query_scalar(
                "select not (state='accepted' and media_identity=$3) from berilyon_call_participants where call_id=$1 and person_id=$2",
            )
            .bind(call)
            .bind(p)
            .bind(target_identity.clone().unwrap_or_else(||p.to_string()))
            .fetch_optional(&app.db)
            .await?
            .unwrap_or(true);
            if !still_left {
                sqlx::query("delete from berilyon_media_jobs where job_key=$1 and attempts=$2")
                    .bind(&key)
                    .bind(job.get::<i32, _>("attempts"))
                    .execute(&app.db)
                    .await?;
                continue;
            }
        }
        let method = if person.is_some() {
            "RemoveParticipant"
        } else {
            "DeleteRoom"
        };
        let mut payload = json!({"room":format!("berilyon_{call}")});
        if let Some(p) = person {
            payload["identity"] = json!(target_identity.unwrap_or_else(|| p.to_string()));
        }
        let response = app
            .http
            .post(format!(
                "{}/twirp/livekit.RoomService/{method}",
                lk.api.trim_end_matches('/')
            ))
            .bearer_auth(token)
            .json(&payload)
            .timeout(std::time::Duration::from_secs(5))
            .send()
            .await;
        let done = match response {
            Ok(r) if r.status().is_success() => true,
            Ok(r) => r
                .json::<Value>()
                .await
                .ok()
                .is_some_and(|v| v["code"] == "not_found"),
            Err(_) => false,
        };
        if done {
            sqlx::query("delete from berilyon_media_jobs where job_key=$1 and attempts=$2")
                .bind(key)
                .bind(job.get::<i32, _>("attempts"))
                .execute(&app.db)
                .await?;
        } else {
            let attempts: i32 = job.get("attempts");
            let delay = (1i32 << (attempts - 1).clamp(0, 6)).min(60);
            sqlx::query("update berilyon_media_jobs set next_attempt=now()+$2*interval '1 second' where job_key=$1 and attempts=$3").bind(key).bind(delay as f64).bind(attempts).execute(&app.db).await?;
        }
    }
    Ok(())
}
pub async fn sweep(app: &App) -> Result<()> {
    let mut tx = app.db.begin().await?;
    sqlx::query("insert into berilyon_media_jobs(job_key,call_id,person_id,media_identity) select call_id::text||':'||person_id::text||':'||media_identity,call_id,person_id,media_identity from berilyon_call_participants where state='accepted' and last_seen<now()-interval '90 seconds' on conflict do nothing").execute(&mut *tx).await?;
    sqlx::query("update berilyon_call_participants set state='left' where state='accepted' and last_seen<now()-interval '90 seconds'").execute(&mut *tx).await?;
    let rows=sqlx::query("select id,conversation_id from berilyon_calls c where state<>'ended' and ((state='ringing' and expires_at<=now()) or (state='active' and ((not exists(select 1 from berilyon_call_participants p where p.call_id=c.id and p.state='accepted')) or (exists(select 1 from berilyon_conversations room where room.id=c.conversation_id and room.kind='direct') and (select count(*) from berilyon_call_participants p where p.call_id=c.id and p.state='accepted')<2)))) for update skip locked").fetch_all(&mut *tx).await?;
    for row in rows {
        let call: Uuid = row.get("id");
        sqlx::query(
            "update berilyon_calls set state='ended',reason='expired',expires_at=null where id=$1",
        )
        .bind(call)
        .execute(&mut *tx)
        .await?;
        updated(&mut tx, row.get("conversation_id"), call, "call.updated").await?;
        sqlx::query(
            "insert into berilyon_media_jobs(job_key,call_id) values($1,$2) on conflict do nothing",
        )
        .bind(format!("{call}:room"))
        .bind(call)
        .execute(&mut *tx)
        .await?;
    }
    sqlx::query("delete from berilyon_sessions where expires_at<=now()")
        .execute(&mut *tx)
        .await?;
    sqlx::query("delete from berilyon_events where created_at<now()-interval '7 days' and not exists(select 1 from berilyon_deliveries d where d.event_id=berilyon_events.id and d.delivered_at is null)").execute(&mut *tx).await?;
    tx.commit().await?;
    flush(app).await
}
