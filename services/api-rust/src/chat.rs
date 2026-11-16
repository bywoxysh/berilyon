use crate::{
    App,
    auth::{Identity, person},
    error::{Error, Result},
    events::record,
};
use axum::{
    Extension, Json,
    body::Bytes,
    extract::{Path, Query, State},
};
use serde::Deserialize;
use serde_json::{Value, json};
use sqlx::{PgConnection, Row};
use uuid::Uuid;
pub async fn member(db: &mut PgConnection, conversation: Uuid, person: Uuid) -> Result<String> {
    sqlx::query_scalar(
        "select role from berilyon_members where conversation_id=$1 and person_id=$2",
    )
    .bind(conversation)
    .bind(person)
    .fetch_optional(db)
    .await?
    .ok_or(Error::new(404, "conversation_unavailable"))
}
pub async fn members(db: &mut PgConnection, conversation: Uuid) -> Result<Vec<Uuid>> {
    Ok(sqlx::query_scalar(
        "select person_id from berilyon_members where conversation_id=$1 order by person_id",
    )
    .bind(conversation)
    .fetch_all(db)
    .await?)
}
pub async fn view(db: &mut PgConnection, id: Uuid) -> Result<Value> {
    let row:Option<(Value,)>=sqlx::query_as("select jsonb_build_object('id',c.id,'kind',c.kind,'name',c.name,'description',c.description,'icon',c.icon,'banner',c.banner,'createdAt',to_char(c.created_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'),'ownerId',coalesce((select person_id::text from berilyon_members where conversation_id=c.id and role='owner' limit 1),''),'memberIds',(select coalesce(jsonb_agg(p.id order by p.id),'[]') from berilyon_members m join berilyon_people p on p.id=m.person_id where m.conversation_id=c.id),'members',(select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id',p.id,'handle',p.handle,'username',p.username,'discriminator',p.discriminator,'tag',p.username||'#'||p.discriminator,'name',p.name,'bio',p.bio,'avatar',p.avatar,'banner',p.banner,'color',p.color)) order by p.id),'[]') from berilyon_members m join berilyon_people p on p.id=m.person_id where m.conversation_id=c.id)) from berilyon_conversations c where c.id=$1").bind(id).fetch_optional(db).await?;
    row.map(|r| r.0)
        .ok_or(Error::new(404, "conversation_unavailable"))
}
const MESSAGE: &str = "jsonb_build_object('id',id,'conversationId',conversation_id,'authorId',author_id,'clientId',client_id,'text',text,'position',position::text,'createdAt',to_char(created_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'),'editedAt',case when edited_at is null then null else to_char(edited_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"') end,'attachments',attachments)";
pub async fn list(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
) -> Result<Json<Value>> {
    let mut db = app.db.acquire().await?;
    let ids:Vec<Uuid>=sqlx::query_scalar("select c.id from berilyon_conversations c join berilyon_members m on m.conversation_id=c.id where m.person_id=$1 order by c.created_at desc limit 100").bind(id.person).fetch_all(&mut *db).await?;
    let mut conversations = vec![];
    for cid in ids {
        conversations.push(view(&mut db, cid).await?);
    }
    Ok(Json(json!({"conversations":conversations})))
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Create {
    kind: String,
    name: Option<String>,
    member_ids: Vec<Uuid>,
}
pub async fn create(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    body: Bytes,
) -> Result<Json<Value>> {
    let input: Create = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    if !["direct", "group"].contains(&input.kind.as_str())
        || input.member_ids.len() > 99
        || input
            .name
            .as_ref()
            .is_some_and(|s| s.trim().is_empty() || s.trim().chars().count() > 80)
    {
        return Err(Error::invalid());
    }
    let mut ids = input.member_ids;
    ids.push(id.person);
    ids.sort();
    ids.dedup();
    if input.kind == "direct" && ids.len() != 2 {
        return Err(Error::new(400, "invalid_members"));
    }
    let mut tx = app.db.begin().await?;
    let count: i64 = sqlx::query_scalar("select count(*) from berilyon_people where id=any($1)")
        .bind(&ids)
        .fetch_one(&mut *tx)
        .await?;
    if count != ids.len() as i64 {
        return Err(Error::new(400, "unknown_member"));
    }
    let key = if input.kind == "direct" {
        Some(
            ids.iter()
                .map(ToString::to_string)
                .collect::<Vec<_>>()
                .join(":"),
        )
    } else {
        None
    };
    if let Some(key) = &key {
        sqlx::query("select pg_advisory_xact_lock(hashtext($1))")
            .bind(key)
            .execute(&mut *tx)
            .await?;
        let existing: Option<Uuid> =
            sqlx::query_scalar("select id from berilyon_conversations where direct_key=$1")
                .bind(key)
                .fetch_optional(&mut *tx)
                .await?;
        if let Some(existing) = existing {
            let v = view(&mut tx, existing).await?;
            tx.commit().await?;
            return Ok(Json(json!({"conversation":v})));
        }
    }
    let cid = Uuid::new_v4();
    let name = if input.kind == "group" {
        Some(input.name.unwrap_or("Berilyon".into()).trim().to_owned())
    } else {
        None
    };
    sqlx::query("insert into berilyon_conversations(id,kind,name,direct_key) values($1,$2,$3,$4)")
        .bind(cid)
        .bind(&input.kind)
        .bind(name)
        .bind(key)
        .execute(&mut *tx)
        .await?;
    for p in &ids {
        sqlx::query(
            "insert into berilyon_members(conversation_id,person_id,role) values($1,$2,$3)",
        )
        .bind(cid)
        .bind(p)
        .bind(if *p == id.person { "owner" } else { "member" })
        .execute(&mut *tx)
        .await?;
    }
    let value = view(&mut tx, cid).await?;
    record(
        &mut tx,
        &ids,
        "conversation.created",
        json!({"conversation":value}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"conversation":value})))
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct History {
    before: Option<String>,
}
pub async fn history(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
    Query(input): Query<History>,
) -> Result<Json<Value>> {
    let before = match input.before {
        Some(s) => Some(
            s.parse::<i64>()
                .ok()
                .filter(|n| *n > 0)
                .ok_or(Error::invalid())?,
        ),
        None => None,
    };
    let mut db = app.db.acquire().await?;
    member(&mut db, cid, id.person).await?;
    let query = format!(
        "select {MESSAGE} from berilyon_messages where conversation_id=$1 and ($2::bigint is null or position<$2) order by position desc limit 51"
    );
    let mut rows: Vec<(Value,)> = sqlx::query_as(&query)
        .bind(cid)
        .bind(before)
        .fetch_all(&mut *db)
        .await?;
    let more = rows.len() > 50;
    rows.truncate(50);
    let before = if more {
        rows.last()
            .map(|r| r.0["position"].clone())
            .unwrap_or(Value::Null)
    } else {
        Value::Null
    };
    Ok(Json(
        json!({"items":rows.into_iter().map(|r|r.0).collect::<Vec<_>>(),"before":before}),
    ))
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Send {
    client_id: Uuid,
    text: String,
    #[serde(default)]
    attachment_ids: Vec<Uuid>,
}
pub async fn send(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
    body: Bytes,
) -> Result<Json<Value>> {
    let input: Send = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    let text = input.text.trim();
    if text.chars().count() > 4000
        || input.attachment_ids.len() > 5
        || (text.is_empty() && input.attachment_ids.is_empty())
    {
        return Err(Error::invalid());
    }
    let mut tx = app.db.begin().await?;
    member(&mut tx, cid, id.person).await?;
    let files:Vec<(Value,)>=sqlx::query_as("select jsonb_build_object('id',id,'name',name,'mime',mime,'size',octet_length(bytes),'url','/v1/files/'||id) from berilyon_files where id=any($1) and conversation_id=$2 and owner_id=$3").bind(&input.attachment_ids).bind(cid).bind(id.person).fetch_all(&mut *tx).await?;
    let mut attachment_ids = input.attachment_ids;
    attachment_ids.sort();
    attachment_ids.dedup();
    if files.len() != attachment_ids.len() {
        return Err(Error::new(400, "invalid_attachment"));
    }
    let attachments = json!(files.into_iter().map(|r| r.0).collect::<Vec<_>>());
    let inserted:Option<Uuid>=sqlx::query_scalar("insert into berilyon_messages(id,conversation_id,author_id,client_id,text,attachments) values($1,$2,$3,$4,$5,$6) on conflict(conversation_id,author_id,client_id) do nothing returning id").bind(Uuid::new_v4()).bind(cid).bind(id.person).bind(input.client_id).bind(text).bind(&attachments).fetch_optional(&mut *tx).await?;
    let query = format!(
        "select {MESSAGE} from berilyon_messages where conversation_id=$1 and author_id=$2 and client_id=$3"
    );
    let (message,): (Value,) = sqlx::query_as(&query)
        .bind(cid)
        .bind(id.person)
        .bind(input.client_id)
        .fetch_one(&mut *tx)
        .await?;
    if inserted.is_none() {
        let mut previous: Vec<Uuid> = message["attachments"]
            .as_array()
            .unwrap_or(&vec![])
            .iter()
            .filter_map(|v| v["id"].as_str().and_then(|s| s.parse().ok()))
            .collect();
        previous.sort();
        if message["text"] != text || previous != attachment_ids {
            return Err(Error::new(409, "client_id_reused"));
        }
    } else {
        let ids = members(&mut tx, cid).await?;
        record(&mut tx, &ids, "message.created", json!({"message":message})).await?;
    }
    tx.commit().await?;
    Ok(Json(json!({"message":message})))
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Search {
    query: String,
}
pub async fn search(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
    Query(input): Query<Search>,
) -> Result<Json<Value>> {
    let q = input.query.trim();
    if !(2..=100).contains(&q.chars().count()) {
        return Err(Error::invalid());
    }
    let mut db = app.db.acquire().await?;
    member(&mut db, cid, id.person).await?;
    let pattern = format!(
        "%{}%",
        q.replace('!', "!!").replace('%', "!%").replace('_', "!_")
    );
    let query = format!(
        "select {MESSAGE} from berilyon_messages where conversation_id=$1 and text ilike $2 escape '!' order by position desc limit 50"
    );
    let items: Vec<(Value,)> = sqlx::query_as(&query)
        .bind(cid)
        .bind(pattern)
        .fetch_all(&mut *db)
        .await?;
    Ok(Json(
        json!({"items":items.into_iter().map(|r|r.0).collect::<Vec<_>>()}),
    ))
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Friend {
    person_id: Uuid,
}
pub async fn request_friend(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    body: Bytes,
) -> Result<Json<Value>> {
    let input: Friend = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    if input.person_id == id.person {
        return Err(Error::new(400, "self_request"));
    }
    let mut pair = vec![id.person, input.person_id];
    pair.sort();
    let key = pair
        .iter()
        .map(ToString::to_string)
        .collect::<Vec<_>>()
        .join(":");
    let mut tx = app.db.begin().await?;
    sqlx::query("select pg_advisory_xact_lock(hashtext($1))")
        .bind(&key)
        .execute(&mut *tx)
        .await?;
    let exists: bool =
        sqlx::query_scalar("select exists(select 1 from berilyon_people where id=$1)")
            .bind(input.person_id)
            .fetch_one(&mut *tx)
            .await?;
    if !exists {
        return Err(Error::new(404, "person_unavailable"));
    }
    let old = sqlx::query(
        "select id,sender_id,recipient_id,state from berilyon_relationships where pair_key=$1",
    )
    .bind(&key)
    .fetch_optional(&mut *tx)
    .await?;
    let (rid, from, to, state) = if let Some(old) = old {
        let rid: Uuid = old.get("id");
        let to: Uuid = old.get("recipient_id");
        let state = if to == id.person {
            "accepted".to_owned()
        } else {
            old.get("state")
        };
        sqlx::query("update berilyon_relationships set state=$1 where id=$2")
            .bind(&state)
            .bind(rid)
            .execute(&mut *tx)
            .await?;
        (rid, old.get("sender_id"), to, state)
    } else {
        let rid = Uuid::new_v4();
        sqlx::query("insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state) values($1,$2,$3,$4,'pending')").bind(rid).bind(key).bind(id.person).bind(input.person_id).execute(&mut *tx).await?;
        (rid, id.person, input.person_id, "pending".into())
    };
    let relationship =
        json!({"id":rid,"from":person(&app,from).await?,"to":person(&app,to).await?,"state":state});
    record(
        &mut tx,
        &pair,
        "relationship.updated",
        json!({"relationship":relationship}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"relationship":relationship})))
}
pub async fn accept_friend(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(rid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let r=sqlx::query("update berilyon_relationships set state='accepted' where id=$1 and recipient_id=$2 returning sender_id,recipient_id").bind(rid).bind(id.person).fetch_optional(&mut *tx).await?.ok_or(Error::new(404,"request_unavailable"))?;
    let from: Uuid = r.get("sender_id");
    let to: Uuid = r.get("recipient_id");
    let relationship = json!({"id":rid,"from":person(&app,from).await?,"to":person(&app,to).await?,"state":"accepted"});
    record(
        &mut tx,
        &[from, to],
        "relationship.updated",
        json!({"relationship":relationship}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"relationship":relationship})))
}
pub async fn block_person(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(target_id): Path<Uuid>,
) -> Result<Json<Value>> {
    if target_id == id.person {
        return Err(Error::new(400, "invalid_target"));
    }
    let mut tx = app.db.begin().await?;
    let exists = sqlx::query_scalar::<_, bool>("select exists(select 1 from berilyon_people where id=$1)")
        .bind(target_id)
        .fetch_one(&mut *tx)
        .await?;
    if !exists {
        return Err(Error::new(404, "person_unavailable"));
    }
    let pair = if id.person < target_id {
        format!("{}:{}", id.person, target_id)
    } else {
        format!("{}:{}", target_id, id.person)
    };
    let old = sqlx::query("select id from berilyon_relationships where pair_key=$1")
        .bind(&pair)
        .fetch_optional(&mut *tx)
        .await?;
    let rid = if let Some(row) = old {
        let rid: Uuid = row.get("id");
        sqlx::query("update berilyon_relationships set sender_id=$1, recipient_id=$2, state='blocked' where id=$3")
            .bind(id.person)
            .bind(target_id)
            .bind(rid)
            .execute(&mut *tx)
            .await?;
        rid
    } else {
        let rid = Uuid::new_v4();
        sqlx::query("insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state) values($1,$2,$3,$4,'blocked')")
            .bind(rid)
            .bind(&pair)
            .bind(id.person)
            .bind(target_id)
            .execute(&mut *tx)
            .await?;
        rid
    };
    let relationship = json!({
        "id": rid,
        "from": person(&app, id.person).await?,
        "to": person(&app, target_id).await?,
        "state": "blocked",
    });
    record(
        &mut tx,
        &[id.person, target_id],
        "relationship.updated",
        json!({"relationship": relationship}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"relationship": relationship})))
}
pub async fn block_friend(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(rid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let r = sqlx::query("select sender_id, recipient_id from berilyon_relationships where id=$1 and (sender_id=$2 or recipient_id=$2)")
        .bind(rid)
        .bind(id.person)
        .fetch_optional(&mut *tx)
        .await?
        .ok_or(Error::new(404, "relationship_unavailable"))?;
    let sender: Uuid = r.get("sender_id");
    let recipient: Uuid = r.get("recipient_id");
    let other = if sender == id.person { recipient } else { sender };
    sqlx::query("update berilyon_relationships set sender_id=$1, recipient_id=$2, state='blocked' where id=$3")
        .bind(id.person)
        .bind(other)
        .bind(rid)
        .execute(&mut *tx)
        .await?;
    let relationship = json!({
        "id": rid,
        "from": person(&app, id.person).await?,
        "to": person(&app, other).await?,
        "state": "blocked",
    });
    record(
        &mut tx,
        &[id.person, other],
        "relationship.updated",
        json!({"relationship": relationship}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"relationship": relationship})))
}
pub async fn remove_relationship(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(rid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let r = sqlx::query("delete from berilyon_relationships where id=$1 and (sender_id=$2 or recipient_id=$2) returning sender_id, recipient_id")
        .bind(rid)
        .bind(id.person)
        .fetch_optional(&mut *tx)
        .await?
        .ok_or(Error::new(404, "relationship_unavailable"))?;
    let sender: Uuid = r.get("sender_id");
    let recipient: Uuid = r.get("recipient_id");
    let other = if sender == id.person { recipient } else { sender };
    record(
        &mut tx,
        &[id.person, other],
        "relationship.deleted",
        json!({"id": rid}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"ok": true})))
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Edit {
    text: String,
    attachment_ids: Option<Vec<Uuid>>,
}
pub async fn edit(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(mid): Path<Uuid>,
    body: Bytes,
) -> Result<Json<Value>> {
    let v: Edit = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    let text = v.text.trim();
    if text.chars().count() > 4000 {
        return Err(Error::invalid());
    }
    let mut tx = app.db.begin().await?;
    let row = sqlx::query(
        "select conversation_id,author_id,attachments,text from berilyon_messages where id=$1 for update",
    )
    .bind(mid)
    .fetch_optional(&mut *tx)
    .await?
    .ok_or(Error::new(404, "message_unavailable"))?;
    let cid: Uuid = row.get("conversation_id");
    member(&mut tx, cid, id.person).await?;
    if row.get::<Uuid, _>("author_id") != id.person {
        return Err(Error::new(403, "author_required"));
    }
    let old: Value = row.get("attachments");
    let mut attachments = old.clone();
    if let Some(ids) = v.attachment_ids {
        let mut unique = ids.clone();
        unique.sort();
        unique.dedup();
        if ids.len() > 5 || ids.len() != unique.len() {
            return Err(Error::invalid());
        }
        let mut retained: std::collections::HashMap<Uuid, Value> = old
            .as_array()
            .unwrap_or(&vec![])
            .iter()
            .filter_map(|v| Some((v["id"].as_str()?.parse().ok()?, v.clone())))
            .collect();
        let added: Vec<Uuid> = ids
            .iter()
            .filter(|i| !retained.contains_key(i))
            .copied()
            .collect();
        let files:Vec<(Value,)>=sqlx::query_as("select jsonb_build_object('id',id,'name',name,'mime',mime,'size',octet_length(bytes),'url','/v1/files/'||id) from berilyon_files where id=any($1) and conversation_id=$2 and owner_id=$3").bind(&added).bind(cid).bind(id.person).fetch_all(&mut *tx).await?;
        if files.len() != added.len() {
            return Err(Error::new(400, "invalid_attachment"));
        }
        for (f,) in files {
            retained.insert(
                f["id"]
                    .as_str()
                    .and_then(|s| s.parse().ok())
                    .ok_or(Error::invalid())?,
                f,
            );
        }
        attachments = json!(
            ids.iter()
                .map(|i| retained.get(i).cloned().unwrap_or(Value::Null))
                .collect::<Vec<_>>()
        );
    }
    if text.is_empty() && attachments.as_array().is_none_or(|a| a.is_empty()) {
        return Err(Error::new(400, "empty_message"));
    }
    if row.get::<String, _>("text") != text || attachments != old {
        sqlx::query(
            "update berilyon_messages set text=$2,attachments=$3,edited_at=now() where id=$1",
        )
        .bind(mid)
        .bind(text)
        .bind(attachments)
        .execute(&mut *tx)
        .await?;
    }
    let q = format!("select {MESSAGE} from berilyon_messages where id=$1");
    let (message,): (Value,) = sqlx::query_as(&q).bind(mid).fetch_one(&mut *tx).await?;
    let peers = members(&mut tx, cid).await?;
    record(
        &mut tx,
        &peers,
        "message.updated",
        json!({"message":message}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"message":message})))
}
pub async fn delete(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(mid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let row = sqlx::query(
        "select conversation_id,author_id from berilyon_messages where id=$1 for update",
    )
    .bind(mid)
    .fetch_optional(&mut *tx)
    .await?
    .ok_or(Error::new(404, "message_unavailable"))?;
    let cid: Uuid = row.get("conversation_id");
    let role = member(&mut tx, cid, id.person).await?;
    if row.get::<Uuid, _>("author_id") != id.person {
        let kind: String =
            sqlx::query_scalar("select kind from berilyon_conversations where id=$1")
                .bind(cid)
                .fetch_one(&mut *tx)
                .await?;
        if role != "owner" || kind != "group" {
            return Err(Error::new(403, "author_required"));
        }
    }
    sqlx::query("delete from berilyon_messages where id=$1")
        .bind(mid)
        .execute(&mut *tx)
        .await?;
    let peers = members(&mut tx, cid).await?;
    record(
        &mut tx,
        &peers,
        "message.deleted",
        json!({"conversationId":cid,"messageId":mid}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"ok":true})))
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Remove {
    person_id: Uuid,
}
pub async fn remove_member(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
    body: Bytes,
) -> Result<Json<Value>> {
    let v: Remove = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    let mut tx = app.db.begin().await?;
    let kind: Option<String> =
        sqlx::query_scalar("select kind from berilyon_conversations where id=$1 for update")
            .bind(cid)
            .fetch_optional(&mut *tx)
            .await?;
    if kind.as_deref() != Some("group") {
        return Err(Error::new(400, "group_required"));
    }
    let role = member(&mut tx, cid, id.person).await?;
    let target = member(&mut tx, cid, v.person_id).await?;
    if target == "owner" {
        return Err(Error::new(403, "owner_cannot_leave"));
    }
    if id.person != v.person_id && role != "owner" {
        return Err(Error::new(403, "owner_required"));
    }
    sqlx::query("delete from berilyon_members where conversation_id=$1 and person_id=$2")
        .bind(cid)
        .bind(v.person_id)
        .execute(&mut *tx)
        .await?;
    sqlx::query("insert into berilyon_media_jobs(job_key,call_id,person_id) select id::text||':'||$2::text,id,$2 from berilyon_calls where conversation_id=$1 and state<>'ended' on conflict do nothing").bind(cid).bind(v.person_id).execute(&mut *tx).await?;
    sqlx::query("update berilyon_call_participants set state='left' where person_id=$2 and call_id in(select id from berilyon_calls where conversation_id=$1 and state<>'ended')").bind(cid).bind(v.person_id).execute(&mut *tx).await?;
    let conversation = view(&mut tx, cid).await?;
    let peers = members(&mut tx, cid).await?;
    record(
        &mut tx,
        &[v.person_id],
        "conversation.left",
        json!({"conversationId":cid}),
    )
    .await?;
    record(
        &mut tx,
        &peers,
        "conversation.updated",
        json!({"conversation":conversation}),
    )
    .await?;
    tx.commit().await?;
    crate::calls::flush(&app).await?;
    Ok(Json(json!({"conversation":conversation})))
}
