use crate::{
    App,
    auth::Identity,
    error::{Error, Result},
};
use axum::{Extension, Json, body::Bytes, extract::State};
use redis::AsyncCommands;
use serde::Deserialize;
use serde_json::{Map, Value, json};
use sqlx::Row;
use uuid::Uuid;
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Preference {
    status: String,
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Activity {
    inactive_for_ms: i64,
}
pub async fn set(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    body: Bytes,
) -> Result<Json<Value>> {
    let value: Preference = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    if !["online", "idle", "dnd", "invisible"].contains(&value.status.as_str()) {
        return Err(Error::invalid());
    }
    sqlx::query("insert into berilyon_presence_preferences(person_id,status) values($1,$2) on conflict(person_id) do update set status=excluded.status").bind(id.person).bind(&value.status).execute(&app.db).await?;
    Ok(Json(json!({"status":value.status})))
}
pub async fn activity(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    body: Bytes,
) -> Result<Json<Value>> {
    let v: Activity = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    if !(0..=300000).contains(&v.inactive_for_ms) {
        return Err(Error::invalid());
    }
    let mut cache = app.cache.clone();
    let _: () = cache
        .set_ex(
            format!("berilyon-next:activity:{}", id.session),
            chrono::Utc::now().timestamp_millis() - v.inactive_for_ms,
            (app.config.session_hours * 3600) as u64,
        )
        .await?;
    Ok(Json(json!({"ok":true})))
}
pub async fn get(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
) -> Result<Json<Value>> {
    let ids:Vec<Uuid>=sqlx::query_scalar("select $1::uuid union select person_id from berilyon_members where conversation_id in (select conversation_id from berilyon_members where person_id=$1) union select sender_id from berilyon_relationships where recipient_id=$1 and state='accepted' union select recipient_id from berilyon_relationships where sender_id=$1 and state='accepted'").bind(id.person).fetch_all(&app.db).await?;
    let people=sqlx::query("select p.id,coalesce(v.status,'online') as status from berilyon_people p left join berilyon_presence_preferences v on v.person_id=p.id where p.id=any($1) and (p.id=$2 or not exists(select 1 from berilyon_blocks b where (b.blocker_id=$2 and b.blocked_id=p.id) or (b.blocker_id=p.id and b.blocked_id=$2)))").bind(&ids).bind(id.person).fetch_all(&app.db).await?;
    let sessions = sqlx::query(
        "select id,person_id from berilyon_sessions where person_id=any($1) and expires_at>now()",
    )
    .bind(&ids)
    .fetch_all(&app.db)
    .await?;
    let keys: Vec<String> = sessions
        .iter()
        .map(|s| s.get::<Uuid, _>("id").to_string())
        .collect();
    let mut cache = app.cache.clone();
    let live: Vec<Option<f64>> = if keys.is_empty() {
        vec![]
    } else {
        redis::cmd("ZMSCORE")
            .arg("berilyon-next:sessions")
            .arg(&keys)
            .query_async(&mut cache)
            .await?
    };
    let activity: Vec<Option<i64>> = if keys.is_empty() {
        vec![]
    } else {
        cache
            .mget(
                keys.iter()
                    .map(|s| format!("berilyon-next:activity:{s}"))
                    .collect::<Vec<_>>(),
            )
            .await?
    };
    let now = chrono::Utc::now().timestamp_millis();
    let mut connected = std::collections::HashMap::<Uuid, bool>::new();
    for (i, session) in sessions.iter().enumerate() {
        if live[i].unwrap_or(0.) > (now - 60000) as f64 {
            let awake = activity[i].is_none_or(|a| a > now - 300000);
            *connected.entry(session.get("person_id")).or_default() |= awake;
        }
    }
    let mut statuses = Map::new();
    let mut own = "online".to_owned();
    for p in people {
        let pid: Uuid = p.get("id");
        let preference: String = p.get("status");
        if pid == id.person {
            own = preference.clone();
        }
        if preference == "invisible" {
            continue;
        }
        let Some(&awake) = connected.get(&pid) else {
            continue;
        };
        let status = if preference == "online" {
            if awake { "online" } else { "idle" }
        } else {
            &preference
        };
        statuses.insert(pid.to_string(), json!(status));
    }
    Ok(Json(
        json!({"online":statuses.keys().collect::<Vec<_>>(),"statuses":statuses,"ownStatus":own}),
    ))
}
pub async fn migrate(app: &App) -> Result<()> {
    sqlx::query("create table if not exists berilyon_presence_preferences(person_id uuid primary key references berilyon_people(id) on delete cascade,status text not null check(status in ('online','idle','dnd','invisible')))").execute(&app.db).await?;
    Ok(())
}
