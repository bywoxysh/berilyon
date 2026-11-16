use crate::{
    App,
    auth::{Identity, persons},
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
    let mut found = persons(&app, &ids).await?;
    let people: Vec<Value> = ids.into_iter().filter_map(|id| found.remove(&id)).collect();
    Ok(Json(json!({"people":people})))
}
pub async fn relationships(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
) -> Result<Json<Value>> {
    use sqlx::Row;
    let rows=sqlx::query("select id,sender_id,recipient_id,state from berilyon_relationships where sender_id=$1 or recipient_id=$1 order by created_at desc limit 500").bind(id.person).fetch_all(&app.db).await?;
    let ids: Vec<Uuid> = rows
        .iter()
        .flat_map(|r| [r.get("sender_id"), r.get("recipient_id")])
        .collect();
    let people = persons(&app, &ids).await?;
    let mut relationships = vec![];
    for r in rows {
        relationships.push(json!({"id":r.get::<Uuid,_>("id"),"state":r.get::<String,_>("state"),"from":&people[&r.get::<Uuid,_>("sender_id")],"to":&people[&r.get::<Uuid,_>("recipient_id")]}));
    }
    Ok(Json(json!({"relationships":relationships})))
}
