use crate::{
    App,
    auth::{Identity, person_conn},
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
const CONVERSATION: &str = "jsonb_build_object('id',c.id,'kind',c.kind,'name',c.name,'description',c.description,'icon',c.icon,'banner',c.banner,'createdAt',to_char(c.created_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'),'profileRevision',c.profile_revision::text,'ownerId',coalesce((select person_id::text from berilyon_members where conversation_id=c.id and role='owner' limit 1),''),'memberIds',(select coalesce(jsonb_agg(p.id order by p.id),'[]') from berilyon_members m join berilyon_people p on p.id=m.person_id where m.conversation_id=c.id),'members',(select coalesce(jsonb_agg(jsonb_strip_nulls(jsonb_build_object('id',p.id,'handle',p.handle,'username',p.username,'discriminator',p.discriminator,'tag',p.username||'#'||p.discriminator,'name',p.name,'bio',p.bio,'avatar',p.avatar,'banner',p.banner,'color',p.color,'profileRevision',p.profile_revision::text)) order by p.id),'[]') from berilyon_members m join berilyon_people p on p.id=m.person_id where m.conversation_id=c.id))";
fn conversation_projection(links: bool) -> String {
    if !links {
        return CONVERSATION.to_owned();
    }
    CONVERSATION.replace("'avatar',p.avatar", "'avatar',case when p.avatar is not null then '/v1/people/'||p.id||'/images/avatar?revision='||p.profile_revision end")
      .replace("'banner',p.banner", "'banner',case when p.banner is not null then '/v1/people/'||p.id||'/images/banner?revision='||p.profile_revision end")
      .replace("'icon',c.icon", "'icon',case when c.icon is not null then '/v1/conversations/'||c.id||'/images/icon?revision='||c.profile_revision end")
      .replace("'banner',c.banner", "'banner',case when c.banner is not null then '/v1/conversations/'||c.id||'/images/banner?revision='||c.profile_revision end")
}
pub async fn view(db: &mut PgConnection, id: Uuid) -> Result<Value> {
    let query = format!("select {CONVERSATION} from berilyon_conversations c where c.id=$1");
    let row: Option<(Value,)> = sqlx::query_as(&query).bind(id).fetch_optional(db).await?;
    row.map(|r| r.0)
        .ok_or(Error::new(404, "conversation_unavailable"))
}
const MESSAGE: &str = "jsonb_build_object('id',id,'conversationId',conversation_id,'authorId',author_id,'clientId',client_id,'text',text,'position',position::text,'createdAt',to_char(created_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'),'revision',revision::text,'editedAt',case when edited_at is null then null else to_char(edited_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"') end,'attachments',attachments,'mentions',mentions,'replyToId',reply_to_id,'reply',(select jsonb_build_object('id',r.id,'authorId',r.author_id,'text',left(r.text,240)) from berilyon_messages r where r.id=berilyon_messages.reply_to_id and r.conversation_id=berilyon_messages.conversation_id))";
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct ListQuery {
    pub before: Option<String>,
}
pub fn parse_cursor(value: Option<&str>) -> Result<Option<(chrono::DateTime<chrono::Utc>, Uuid)>> {
    value
        .map(|s| {
            let (micros, id) = s.split_once(':').ok_or(Error::invalid())?;
            let timestamp = micros
                .parse::<i64>()
                .ok()
                .and_then(chrono::DateTime::from_timestamp_micros)
                .ok_or(Error::invalid())?;
            let id = id.parse::<Uuid>().map_err(|_| Error::invalid())?;
            Ok((timestamp, id))
        })
        .transpose()
}
pub fn cursor(time: chrono::DateTime<chrono::Utc>, id: Uuid) -> String {
    format!("{}:{id}", time.timestamp_micros())
}
pub async fn list(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Query(q): Query<ListQuery>,
) -> Result<Json<Value>> {
    let boundary = parse_cursor(q.before.as_deref())?;
    // Bound member metadata as well as images: up to 100 members per room.
    // Older clients retain their original first-page size.
    let page_size = if id.image_links { 25 } else { 100 };
    let projection = conversation_projection(id.image_links);
    let query = format!(
        "select {projection},c.created_at,c.id from berilyon_conversations c where exists(select 1 from berilyon_members m where m.conversation_id=c.id and m.person_id=$1) and ($2::timestamptz is null or (c.created_at,c.id)<($2,$3)) order by c.created_at desc,c.id desc limit $4"
    );
    let mut rows: Vec<(Value, chrono::DateTime<chrono::Utc>, Uuid)> = sqlx::query_as(&query)
        .bind(id.person)
        .bind(boundary.map(|b| b.0))
        .bind(boundary.map(|b| b.1))
        .bind((page_size + 1) as i64)
        .fetch_all(&app.db)
        .await?;
    let more = rows.len() > page_size;
    rows.truncate(page_size);
    let before = if more {
        rows.last().map(|r| cursor(r.1, r.2))
    } else {
        None
    };
    Ok(Json(
        json!({"conversations":rows.into_iter().map(|r|r.0).collect::<Vec<_>>(),"before":before}),
    ))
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
    if input.kind == "direct" {
        ensure_unblocked(&mut tx, ids[0], ids[1]).await?;
    }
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
async fn lock_send(db: &mut PgConnection, cid: Uuid, author: Uuid, client: Uuid) -> Result<()> {
    sqlx::query("select pg_advisory_xact_lock(hashtextextended($1,0))")
        .bind(format!("message:{cid}:{author}:{client}"))
        .execute(db)
        .await?;
    Ok(())
}
#[derive(Deserialize)]
#[serde(rename_all = "camelCase", deny_unknown_fields)]
struct Send {
    client_id: Uuid,
    text: String,
    #[serde(default)]
    attachment_ids: Vec<Uuid>,
    reply_to_id: Option<Uuid>,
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
    ensure_direct_unblocked(&mut tx, cid, id.person).await?;
    let mut attachment_ids = input.attachment_ids.clone();
    attachment_ids.sort();
    attachment_ids.dedup();
    lock_send(&mut tx, cid, id.person, input.client_id).await?;
    let send_record: Option<(Uuid, bool, bool)> = sqlx::query_as(
        "select message_id, deleted, request_hash=berilyon_send_digest($4,$5,$6) from berilyon_message_sends where conversation_id=$1 and author_id=$2 and client_id=$3",
    ).bind(cid).bind(id.person).bind(input.client_id).bind(text).bind(&attachment_ids).bind(input.reply_to_id)
        .fetch_optional(&mut *tx).await?;
    if let Some((mid, deleted, same_request)) = send_record {
        if !same_request {
            return Err(Error::new(409, "client_id_reused"));
        }
        if deleted {
            return Err(Error::new(410, "message_deleted"));
        }
        let q = format!("select {MESSAGE} from berilyon_messages where id=$1");
        let row: Option<(Value,)> = sqlx::query_as(&q)
            .bind(mid)
            .fetch_optional(&mut *tx)
            .await?;
        let (message,) = row.ok_or(Error::new(410, "message_deleted"))?;
        tx.commit().await?;
        return Ok(Json(json!({"message":message})));
    }
    if let Some(reply) = input.reply_to_id {
        // The key-share lock serializes target deletion with this insert.
        let target: Option<Uuid> = sqlx::query_scalar(
            "select id from berilyon_messages where id=$1 and conversation_id=$2 for key share",
        )
        .bind(reply)
        .bind(cid)
        .fetch_optional(&mut *tx)
        .await?;
        if target.is_none() {
            return Err(Error::new(404, "reply_unavailable"));
        }
    }
    let mentions = message_mentions(&mut tx, cid, text).await?;
    let files:Vec<(Value,)>=sqlx::query_as("select jsonb_build_object('id',id,'name',name,'mime',mime,'size',octet_length(bytes),'url','/v1/files/'||id) from berilyon_files where id=any($1) and conversation_id=$2 and owner_id=$3").bind(&input.attachment_ids).bind(cid).bind(id.person).fetch_all(&mut *tx).await?;
    if files.len() != attachment_ids.len() {
        return Err(Error::new(400, "invalid_attachment"));
    }
    let attachments = json!(files.into_iter().map(|r| r.0).collect::<Vec<_>>());
    let inserted:Option<Uuid>=sqlx::query_scalar("insert into berilyon_messages(id,conversation_id,author_id,client_id,text,attachments,reply_to_id,mentions) values($1,$2,$3,$4,$5,$6,$7,$8) on conflict(conversation_id,author_id,client_id) do nothing returning id").bind(Uuid::new_v4()).bind(cid).bind(id.person).bind(input.client_id).bind(text).bind(&attachments).bind(input.reply_to_id).bind(&mentions).fetch_optional(&mut *tx).await?;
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
        if message["text"] != text
            || previous != attachment_ids
            || message["replyToId"] != json!(input.reply_to_id)
        {
            return Err(Error::new(409, "client_id_reused"));
        }
    } else {
        // The insert trigger stores the immutable request digest in this
        // transaction, also covering older binaries and direct DB writers.
        let ids = members(&mut tx, cid).await?;
        record(&mut tx, &ids, "message.created", json!({"message":message})).await?;
    }
    tx.commit().await?;
    Ok(Json(json!({"message":message})))
}

// Code spans/fences and escaped characters do not create mentions.
fn mention_text(text: &str) -> String {
    let mut rest = text;
    let mut result = String::with_capacity(text.len());
    while !rest.is_empty() {
        if let Some(escaped) = rest.strip_prefix('\\')
            && let Some(c) = escaped.chars().next()
        {
            result.push(' ');
            rest = &escaped[c.len_utf8()..];
            continue;
        }
        let marker = if rest.starts_with("```") { "```" } else { "`" };
        if let Some(after) = rest.strip_prefix(marker)
            && let Some(end) = after.find(marker)
        {
            result.push(' ');
            rest = &after[end + marker.len()..];
            continue;
        }
        let c = rest.chars().next().expect("nonempty text");
        result.push(c);
        rest = &rest[c.len_utf8()..];
    }
    result
}
fn contains_mention(text: &str, tag: &str) -> bool {
    let token = format!("@{tag}");
    text.match_indices(&token).any(|(i, _)| {
        let word = |c: char| c.is_alphanumeric() || c == '_' || c == '#' || c == '@';
        let before = text[..i].chars().next_back();
        let after = text[i + token.len()..].chars().next();
        before.is_none_or(|c| !word(c)) && after.is_none_or(|c| !word(c))
    })
}

// Mention identity is resolved on the server from exact, visible account tags.
// A display-name collision or an arbitrary person UUID cannot tag a non-member.
async fn message_mentions(db: &mut PgConnection, cid: Uuid, text: &str) -> Result<Value> {
    if !text.contains('@') {
        return Ok(json!([]));
    }
    let people: Vec<(Uuid, String)> = sqlx::query_as(
        "select p.id,p.username||'#'||p.discriminator from berilyon_members m join berilyon_people p on p.id=m.person_id where m.conversation_id=$1 order by p.id",
    ).bind(cid).fetch_all(db).await?;
    let visible = mention_text(text);
    Ok(json!(
        people
            .into_iter()
            .filter(|(_, tag)| contains_mention(&visible, tag))
            .map(|(id, tag)| json!({"personId":id,"tag":tag}))
            .collect::<Vec<_>>()
    ))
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
    ensure_unblocked(&mut tx, id.person, input.person_id).await?;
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
    let relationship = json!({"id":rid,"from":person_conn(&mut tx, from).await?,"to":person_conn(&mut tx, to).await?,"state":state});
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
    let other: Option<Uuid> = sqlx::query_scalar(
        "select sender_id from berilyon_relationships where id=$1 and recipient_id=$2",
    )
    .bind(rid)
    .bind(id.person)
    .fetch_optional(&mut *tx)
    .await?;
    if let Some(other) = other {
        ensure_unblocked(&mut tx, id.person, other).await?;
    }
    let r=sqlx::query("update berilyon_relationships set state='accepted' where id=$1 and recipient_id=$2 and state in ('pending','accepted') returning sender_id,recipient_id").bind(rid).bind(id.person).fetch_optional(&mut *tx).await?.ok_or(Error::new(404,"request_unavailable"))?;
    let from: Uuid = r.get("sender_id");
    let to: Uuid = r.get("recipient_id");
    let relationship = json!({"id":rid,"from":person_conn(&mut tx, from).await?,"to":person_conn(&mut tx, to).await?,"state":"accepted"});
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
fn pair_key(a: Uuid, b: Uuid) -> String {
    if a < b {
        format!("{a}:{b}")
    } else {
        format!("{b}:{a}")
    }
}
async fn lock_pair(db: &mut PgConnection, a: Uuid, b: Uuid) -> Result<()> {
    sqlx::query("select pg_advisory_xact_lock(hashtext($1))")
        .bind(pair_key(a, b))
        .execute(db)
        .await?;
    Ok(())
}
pub async fn ensure_unblocked(db: &mut PgConnection, a: Uuid, b: Uuid) -> Result<()> {
    lock_pair(db, a, b).await?;
    let blocked: bool = sqlx::query_scalar("select exists(select 1 from berilyon_blocks where (blocker_id=$1 and blocked_id=$2) or (blocker_id=$2 and blocked_id=$1))")
        .bind(a).bind(b).fetch_one(db).await?;
    if blocked {
        return Err(Error::new(403, "person_blocked"));
    }
    Ok(())
}
pub async fn ensure_direct_unblocked(db: &mut PgConnection, cid: Uuid, actor: Uuid) -> Result<()> {
    let other: Option<Uuid> = sqlx::query_scalar("select m.person_id from berilyon_members m join berilyon_conversations c on c.id=m.conversation_id where c.id=$1 and c.kind='direct' and m.person_id<>$2")
        .bind(cid).bind(actor).fetch_optional(&mut *db).await?;
    if let Some(other) = other {
        ensure_unblocked(db, actor, other).await?;
    }
    Ok(())
}
async fn block_value(
    db: &mut PgConnection,
    rid: Uuid,
    a: Uuid,
    b: Uuid,
    viewer: Uuid,
) -> Result<Value> {
    let own: bool = sqlx::query_scalar(
        "select exists(select 1 from berilyon_blocks where blocker_id=$1 and blocked_id=$2)",
    )
    .bind(viewer)
    .bind(if viewer == a { b } else { a })
    .fetch_one(&mut *db)
    .await?;
    let from = if own {
        viewer
    } else if viewer == a {
        b
    } else {
        a
    };
    let to = if from == a { b } else { a };
    Ok(
        json!({"id":rid,"from":person_conn(db,from).await?,"to":person_conn(db,to).await?,"state":"blocked"}),
    )
}
async fn block_inner(
    tx: &mut sqlx::Transaction<'_, sqlx::Postgres>,
    actor: Uuid,
    target: Uuid,
) -> Result<Value> {
    if actor == target {
        return Err(Error::new(400, "invalid_target"));
    }
    lock_pair(tx, actor, target).await?;
    let exists: bool =
        sqlx::query_scalar("select exists(select 1 from berilyon_people where id=$1)")
            .bind(target)
            .fetch_one(&mut **tx)
            .await?;
    if !exists {
        return Err(Error::new(404, "person_unavailable"));
    }
    sqlx::query(
        "insert into berilyon_blocks(blocker_id,blocked_id) values($1,$2) on conflict do nothing",
    )
    .bind(actor)
    .bind(target)
    .execute(&mut **tx)
    .await?;
    let rid: Uuid = sqlx::query_scalar("insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state) values($1,$2,$3,$4,'blocked') on conflict(pair_key) do update set state='blocked',sender_id=excluded.sender_id,recipient_id=excluded.recipient_id returning id")
        .bind(Uuid::new_v4()).bind(pair_key(actor,target)).bind(actor).bind(target).fetch_one(&mut **tx).await?;
    // End existing direct calls as part of the same block transaction. Group
    // rooms remain available to their members; blocking is a direct-contact rule.
    let ended: Vec<(Uuid,Value)> = sqlx::query_as("update berilyon_calls c set state='ended',reason='blocked',expires_at=null from berilyon_conversations v where c.conversation_id=v.id and v.kind='direct' and v.direct_key=$1 and c.state<>'ended' returning c.id,jsonb_build_object('id',c.id,'conversationId',c.conversation_id,'initiatorId',c.initiator_id,'state',c.state,'reason',c.reason,'createdAt',to_char(c.created_at at time zone 'UTC','YYYY-MM-DD\"T\"HH24:MI:SS.MS\"Z\"'))")
        .bind(pair_key(actor,target)).fetch_all(&mut **tx).await?;
    for (call, value) in ended {
        sqlx::query(
            "insert into berilyon_media_jobs(job_key,call_id) values($1,$2) on conflict do nothing",
        )
        .bind(format!("{call}:room"))
        .bind(call)
        .execute(&mut **tx)
        .await?;
        record(tx, &[actor, target], "call.updated", json!({"call":value})).await?;
    }
    let result = block_value(tx, rid, actor, target, actor).await?;
    for viewer in [actor, target] {
        let relationship = block_value(tx, rid, actor, target, viewer).await?;
        record(
            tx,
            &[viewer],
            "relationship.updated",
            json!({"relationship":relationship}),
        )
        .await?;
    }
    Ok(result)
}
pub async fn block_person(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(target): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let relationship = block_inner(&mut tx, id.person, target).await?;
    tx.commit().await?;
    app.media_jobs.notify_one();
    Ok(Json(json!({"relationship":relationship})))
}
pub async fn block_friend(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(rid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let other: Option<Uuid> = sqlx::query_scalar("select case when sender_id=$2 then recipient_id else sender_id end from berilyon_relationships where id=$1 and (sender_id=$2 or recipient_id=$2)").bind(rid).bind(id.person).fetch_optional(&mut *tx).await?;
    let relationship = block_inner(
        &mut tx,
        id.person,
        other.ok_or(Error::new(404, "relationship_unavailable"))?,
    )
    .await?;
    tx.commit().await?;
    app.media_jobs.notify_one();
    Ok(Json(json!({"relationship":relationship})))
}
pub async fn remove_relationship(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(rid): Path<Uuid>,
) -> Result<Json<Value>> {
    let mut tx = app.db.begin().await?;
    let other: Option<Uuid> = sqlx::query_scalar("select case when sender_id=$2 then recipient_id else sender_id end from berilyon_relationships where id=$1 and (sender_id=$2 or recipient_id=$2)").bind(rid).bind(id.person).fetch_optional(&mut *tx).await?;
    let other = other.ok_or(Error::new(404, "relationship_unavailable"))?;
    lock_pair(&mut tx, id.person, other).await?;
    let state: Option<String> =
        sqlx::query_scalar("select state from berilyon_relationships where id=$1 for update")
            .bind(rid)
            .fetch_optional(&mut *tx)
            .await?;
    if state.as_deref() == Some("blocked") {
        let deleted =
            sqlx::query("delete from berilyon_blocks where blocker_id=$1 and blocked_id=$2")
                .bind(id.person)
                .bind(other)
                .execute(&mut *tx)
                .await?;
        if deleted.rows_affected() == 0 {
            return Err(Error::new(403, "block_owner_required"));
        }
        let remaining: bool = sqlx::query_scalar(
            "select exists(select 1 from berilyon_blocks where blocker_id=$1 and blocked_id=$2)",
        )
        .bind(other)
        .bind(id.person)
        .fetch_one(&mut *tx)
        .await?;
        if remaining {
            sqlx::query(
                "update berilyon_relationships set sender_id=$2,recipient_id=$3 where id=$1",
            )
            .bind(rid)
            .bind(other)
            .bind(id.person)
            .execute(&mut *tx)
            .await?;
            for viewer in [id.person, other] {
                let relationship = block_value(&mut tx, rid, id.person, other, viewer).await?;
                record(
                    &mut tx,
                    &[viewer],
                    "relationship.updated",
                    json!({"relationship":relationship}),
                )
                .await?;
            }
            tx.commit().await?;
            return Ok(Json(json!({"ok":true})));
        }
    }
    sqlx::query("delete from berilyon_relationships where id=$1")
        .bind(rid)
        .execute(&mut *tx)
        .await?;
    record(
        &mut tx,
        &[id.person, other],
        "relationship.deleted",
        json!({"id":rid}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"ok":true})))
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
    // Keep the pair lock before message row locks, as send/reply does.
    let (conversation, author): (Uuid, Uuid) =
        sqlx::query_as("select conversation_id,author_id from berilyon_messages where id=$1")
            .bind(mid)
            .fetch_optional(&mut *tx)
            .await?
            .ok_or(Error::new(404, "message_unavailable"))?;
    member(&mut tx, conversation, id.person).await?;
    if author != id.person {
        return Err(Error::new(403, "author_required"));
    }
    ensure_direct_unblocked(&mut tx, conversation, id.person).await?;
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
        let mentions = message_mentions(&mut tx, cid, text).await?;
        sqlx::query(
            "update berilyon_messages set text=$2,attachments=$3,mentions=$4,edited_at=now(),revision=revision+1 where id=$1",
        )
        .bind(mid)
        .bind(text)
        .bind(attachments)
        .bind(mentions)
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
    let source: Option<(Uuid, Uuid, Uuid)> = sqlx::query_as(
        "select conversation_id,author_id,client_id from berilyon_messages where id=$1",
    )
    .bind(mid)
    .fetch_optional(&mut *tx)
    .await?;
    let (cid, author, client) = source.ok_or(Error::new(404, "message_unavailable"))?;
    lock_send(&mut tx, cid, author, client).await?;
    let row = sqlx::query(
        "select conversation_id,author_id,revision from berilyon_messages where id=$1 for update",
    )
    .bind(mid)
    .fetch_optional(&mut *tx)
    .await?
    .ok_or(Error::new(404, "message_unavailable"))?;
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
    // Mark the idempotency record so a retry returns 410 instead of re-creating.
    sqlx::query("update berilyon_message_sends set deleted=true where message_id=$1")
        .bind(mid)
        .execute(&mut *tx)
        .await?;
    let peers = members(&mut tx, cid).await?;
    record(
        &mut tx,
        &peers,
        "message.deleted",
        json!({"conversationId":cid,"messageId":mid,"revision":(row.get::<i64,_>("revision")+1).to_string()}),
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
    sqlx::query("insert into berilyon_media_jobs(job_key,call_id,person_id,media_identity) select c.id::text||':'||$2::text||':'||p.media_identity,c.id,$2,p.media_identity from berilyon_calls c join berilyon_call_participants p on p.call_id=c.id and p.person_id=$2 where c.conversation_id=$1 and c.state<>'ended' on conflict do nothing").bind(cid).bind(v.person_id).execute(&mut *tx).await?;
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
