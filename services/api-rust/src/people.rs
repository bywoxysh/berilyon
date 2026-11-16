use crate::{
    App,
    auth::{Identity, persons_mode},
    chat::{ListQuery, cursor, parse_cursor},
    error::{Error, Result},
};
use axum::{
    Extension, Json,
    extract::{Query, State},
};
use serde::Deserialize;
use serde_json::{Value, json};
use uuid::Uuid;
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Search {
    query: String,
}
pub async fn search(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Query(input): Query<Search>,
) -> Result<Json<Value>> {
    let q = input.query.trim();
    if !(2..=37).contains(&q.chars().count()) {
        return Err(Error::invalid());
    }
    let ids: Vec<Uuid> = if let Ok(pid) = q.parse::<Uuid>() {
        sqlx::query_scalar("select id from berilyon_people where id=$1 and id<>$2")
            .bind(pid)
            .bind(id.person)
            .fetch_all(&app.db)
            .await?
    } else if let Some((name, tag)) = q.split_once('#') {
        if tag.len() != 4 || !tag.bytes().all(|b| b.is_ascii_digit()) {
            return Err(Error::new(400, "invalid_user_tag"));
        }
        sqlx::query_scalar("select id from berilyon_people where lower(username)=lower($1) and discriminator=$2 and id<>$3").bind(name).bind(tag).bind(id.person).fetch_all(&app.db).await?
    } else {
        let prefix = format!(
            "{}%",
            q.to_lowercase()
                .replace('!', "!!")
                .replace('%', "!%")
                .replace('_', "!_")
        );
        sqlx::query_scalar("select id from berilyon_people where (handle like $1 escape '!' or lower(username) like $1 escape '!') and id<>$2 order by lower(username),discriminator limit 20").bind(prefix).bind(id.person).fetch_all(&app.db).await?
    };
    let mut found = persons_mode(&app, &ids, id.image_links).await?;
    let people: Vec<Value> = ids.into_iter().filter_map(|id| found.remove(&id)).collect();
    Ok(Json(json!({"people":people})))
}
pub async fn relationships(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Query(q): Query<ListQuery>,
) -> Result<Json<Value>> {
    use sqlx::Row;
    let boundary = parse_cursor(q.before.as_deref())?;
    let mut rows=sqlx::query("select r.id,case when r.state='blocked' and b.blocker_id is not null then $1 else r.sender_id end as sender_id,case when r.state='blocked' and b.blocker_id is not null then b.blocked_id else r.recipient_id end as recipient_id,r.state,r.created_at from berilyon_relationships r left join berilyon_blocks b on b.blocker_id=$1 and (b.blocked_id=r.sender_id or b.blocked_id=r.recipient_id) where (r.sender_id=$1 or r.recipient_id=$1) and ($2::timestamptz is null or (r.created_at,r.id)<($2,$3)) order by r.created_at desc,r.id desc limit 501")
        .bind(id.person).bind(boundary.map(|b|b.0)).bind(boundary.map(|b|b.1)).fetch_all(&app.db).await?;
    let more = rows.len() > 500;
    rows.truncate(500);
    let before = if more {
        rows.last()
            .map(|r| cursor(r.get("created_at"), r.get("id")))
    } else {
        None
    };
    let ids: Vec<Uuid> = rows
        .iter()
        .flat_map(|r| [r.get("sender_id"), r.get("recipient_id")])
        .collect();
    let people = persons_mode(&app, &ids, id.image_links).await?;
    let mut relationships = vec![];
    for r in rows {
        relationships.push(json!({"id":r.get::<Uuid,_>("id"),"state":r.get::<String,_>("state"),"from":&people[&r.get::<Uuid,_>("sender_id")],"to":&people[&r.get::<Uuid,_>("recipient_id")]}));
    }
    Ok(Json(json!({"relationships":relationships,"before":before})))
}
