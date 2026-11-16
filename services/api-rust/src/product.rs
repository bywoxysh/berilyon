use crate::{
    App,
    auth::{Identity, digest},
    chat::{ensure_direct_unblocked, member, members, view},
    error::{Error, Result},
    events::record,
    images,
};
use axum::{
    Extension, Json,
    body::Bytes,
    extract::{Path, Query, State},
    http::HeaderValue,
    response::{IntoResponse, Response},
};
use serde::Deserialize;
use serde_json::{Value, json};
use sqlx::Row;
use uuid::Uuid;
fn object(body: &[u8], allowed: &[&str]) -> Result<Value> {
    let v: Value = serde_json::from_slice(body).map_err(|_| Error::invalid())?;
    if !v.is_object()
        || v.as_object()
            .unwrap()
            .keys()
            .any(|s| !allowed.contains(&s.as_str()))
    {
        return Err(Error::invalid());
    }
    Ok(v)
}
fn text<'a>(v: &'a Value, key: &str, max: usize, required: bool) -> Result<&'a str> {
    let s = v[key].as_str().ok_or(Error::invalid())?.trim();
    if s.chars().count() > max || (required && s.is_empty()) {
        return Err(Error::invalid());
    }
    Ok(s)
}
fn image(v: &Value, key: &str, max: usize, side: u16) -> Result<Option<String>> {
    match v.get(key) {
        None | Some(Value::Null) => Ok(None),
        Some(Value::String(s)) => {
            images::validate(s, max, side)?;
            Ok(Some(s.clone()))
        }
        _ => Err(Error::new(400, "invalid_profile_image")),
    }
}
pub async fn profile(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    body: Bytes,
) -> Result<Json<Value>> {
    let v = object(
        &body,
        &[
            "name",
            "bio",
            "color",
            "avatar",
            "banner",
            "username",
            "discriminator",
        ],
    )?;
    let name = text(&v, "name", 60, true)?;
    let bio = text(&v, "bio", 500, false)?;
    let color = text(&v, "color", 7, true)?;
    if color.len() != 7
        || !color.starts_with('#')
        || !color[1..].bytes().all(|b| b.is_ascii_hexdigit())
    {
        return Err(Error::invalid());
    }
    let username = v
        .get("username")
        .map(|_| text(&v, "username", 32, true))
        .transpose()?;
    if username.is_some_and(|s| {
        s.len() < 3
            || !s.bytes().next().is_some_and(|b| b.is_ascii_alphabetic())
            || !s.bytes().all(|b| b.is_ascii_alphanumeric() || b == b'_')
    }) {
        return Err(Error::invalid());
    }
    let tag = v
        .get("discriminator")
        .map(|_| text(&v, "discriminator", 4, true))
        .transpose()?;
    if tag.is_some_and(|s| s.len() != 4 || !s.bytes().all(|b| b.is_ascii_digit())) {
        return Err(Error::invalid());
    }
    let avatar = image(&v, "avatar", images::AVATAR, 1024)?;
    let banner = image(&v, "banner", images::BANNER, 1200)?;
    let mut tx = app.db.begin().await?;
    let result=sqlx::query("update berilyon_people set profile_revision=profile_revision+1,name=$2,bio=$3,color=$4,avatar=case when $5 then $6 else avatar end,banner=case when $7 then $8 else banner end,username=coalesce($9,username),discriminator=coalesce($10,discriminator) where id=$1")
 .bind(id.person).bind(name).bind(bio).bind(color).bind(v.get("avatar").is_some()).bind(avatar).bind(v.get("banner").is_some()).bind(banner).bind(username).bind(tag).execute(&mut *tx).await;
    if let Err(e) = result {
        if e.as_database_error().is_some_and(|e| {
            e.code().as_deref() == Some("23505")
                && e.constraint() == Some("berilyon_people_public_tag")
        }) {
            return Err(Error::new(409, "user_tag_taken"));
        }
        return Err(e.into());
    }
    let (value,):(Value,)=sqlx::query_as("select jsonb_strip_nulls(jsonb_build_object('id',id,'handle',handle,'username',username,'discriminator',discriminator,'tag',username||'#'||discriminator,'name',name,'bio',bio,'avatar',avatar,'banner',banner,'color',color,'profileRevision',profile_revision::text)) from berilyon_people where id=$1").bind(id.person).fetch_one(&mut *tx).await?;
    let peers:Vec<Uuid>=sqlx::query_scalar("select $1::uuid union select person_id from berilyon_members where conversation_id in(select conversation_id from berilyon_members where person_id=$1) union select sender_id from berilyon_relationships where recipient_id=$1 union select recipient_id from berilyon_relationships where sender_id=$1").bind(id.person).fetch_all(&mut *tx).await?;
    record(&mut tx, &peers, "person.updated", json!({"person":value})).await?;
    tx.commit().await?;
    Ok(Json(json!({"person":value})))
}
pub async fn group_profile(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
    body: Bytes,
) -> Result<Json<Value>> {
    let v = object(&body, &["name", "description", "icon", "banner"])?;
    let name = text(&v, "name", 80, true)?;
    let description = text(&v, "description", 500, false)?;
    let icon = image(&v, "icon", images::AVATAR, 1024)?;
    let banner = image(&v, "banner", images::BANNER, 1200)?;
    let mut tx = app.db.begin().await?;
    if member(&mut tx, cid, id.person).await? != "owner" {
        return Err(Error::new(403, "owner_required"));
    }
    let changed=sqlx::query("update berilyon_conversations set profile_revision=profile_revision+1,name=$2,description=$3,icon=case when $4 then $5 else icon end,banner=case when $6 then $7 else banner end where id=$1 and kind='group'").bind(cid).bind(name).bind(description).bind(v.get("icon").is_some()).bind(icon).bind(v.get("banner").is_some()).bind(banner).execute(&mut *tx).await?;
    if changed.rows_affected() == 0 {
        return Err(Error::new(400, "group_required"));
    }
    let value = view(&mut tx, cid).await?;
    let peers = members(&mut tx, cid).await?;
    record(
        &mut tx,
        &peers,
        "conversation.updated",
        json!({"conversation":value}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"conversation":value})))
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
pub struct FileName {
    name: String,
}
pub async fn upload(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
    Query(q): Query<FileName>,
    body: Bytes,
) -> Result<Json<Value>> {
    let name = q.name.trim();
    if name.is_empty()
        || name.chars().count() > 180
        || name
            .chars()
            .any(|c| c.is_control() || c == '/' || c == '\\')
    {
        return Err(Error::invalid());
    }
    let mut db = app.db.begin().await?;
    member(&mut db, cid, id.person).await?;
    ensure_direct_unblocked(&mut db, cid, id.person).await?;
    if body.is_empty() {
        return Err(Error::new(400, "empty_file"));
    }
    if body.len() > 10_485_760 {
        return Err(Error::new(413, "file_too_large"));
    }
    let fid = Uuid::new_v4();
    let mime = images::mime(&body).unwrap_or("application/octet-stream");
    sqlx::query("insert into berilyon_files(id,conversation_id,owner_id,name,mime,bytes) values($1,$2,$3,$4,$5,$6)").bind(fid).bind(cid).bind(id.person).bind(name).bind(mime).bind(body.as_ref()).execute(&mut *db).await?;
    db.commit().await?;
    Ok(Json(
        json!({"attachment":{"id":fid,"name":name,"size":body.len(),"mime":mime,"url":format!("/v1/files/{fid}")}}),
    ))
}
async fn file(app: App, id: Identity, fid: Uuid, preview: bool) -> Result<Response> {
    let mut db = app.db.acquire().await?;
    let r = sqlx::query("select conversation_id,name,bytes from berilyon_files where id=$1")
        .bind(fid)
        .fetch_optional(&mut *db)
        .await?
        .ok_or(Error::new(404, "file_unavailable"))?;
    member(&mut db, r.get("conversation_id"), id.person).await?;
    let bytes: Vec<u8> = r.get("bytes");
    let name: String = r.get("name");
    let mime = if preview {
        images::mime(&bytes).ok_or(Error::new(415, "image_preview_unavailable"))?
    } else {
        "application/octet-stream"
    };
    let mut response = bytes.into_response();
    let h = response.headers_mut();
    h.insert("content-type", HeaderValue::from_static(mime));
    h.insert(
        "cache-control",
        HeaderValue::from_static("private, no-store"),
    );
    let disposition = format!(
        "{}; filename*=UTF-8''{}",
        if preview { "inline" } else { "attachment" },
        percent_encoding::utf8_percent_encode(&name, percent_encoding::NON_ALPHANUMERIC)
    );
    h.insert(
        "content-disposition",
        HeaderValue::from_str(&disposition).map_err(|_| Error::invalid())?,
    );
    h.insert("content-security-policy",HeaderValue::from_static("sandbox; default-src 'none'; script-src 'none'; style-src 'unsafe-inline'; img-src data:; frame-ancestors 'none'; base-uri 'none'; form-action 'none'"));
    Ok(response)
}
pub async fn download(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(fid): Path<Uuid>,
) -> Result<Response> {
    file(app, id, fid, false).await
}
pub async fn preview(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(fid): Path<Uuid>,
) -> Result<Response> {
    file(app, id, fid, true).await
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Invite {
    token: String,
}
pub async fn invite(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    Path(cid): Path<Uuid>,
) -> Result<Json<Value>> {
    use rand::RngCore;
    let mut db = app.db.acquire().await?;
    member(&mut db, cid, id.person).await?;
    let kind: String = sqlx::query_scalar("select kind from berilyon_conversations where id=$1")
        .bind(cid)
        .fetch_one(&mut *db)
        .await?;
    if kind != "group" {
        return Err(Error::new(400, "group_required"));
    }
    let mut bytes = [0; 24];
    rand::thread_rng().fill_bytes(&mut bytes);
    let token = hex::encode(bytes);
    sqlx::query("insert into berilyon_invites(token_hash,conversation_id,expires_at) values($1,$2,now()+interval '7 days')").bind(digest(&token)).bind(cid).execute(&mut *db).await?;
    Ok(Json(json!({"token":token,"expiresIn":604800})))
}
pub async fn join(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
    body: Bytes,
) -> Result<Json<Value>> {
    let v: Invite = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    if v.token.len() != 48
        || !v
            .token
            .bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
    {
        return Err(Error::invalid());
    }
    let mut tx = app.db.begin().await?;
    let cid: Uuid = sqlx::query_scalar(
        "select conversation_id from berilyon_invites where token_hash=$1 and expires_at>now()",
    )
    .bind(digest(&v.token))
    .fetch_optional(&mut *tx)
    .await?
    .ok_or(Error::new(404, "invite_unavailable"))?;
    sqlx::query("select id from berilyon_conversations where id=$1 for update")
        .bind(cid)
        .execute(&mut *tx)
        .await?;
    let peers = members(&mut tx, cid).await?;
    if peers.len() >= 100 && !peers.contains(&id.person) {
        return Err(Error::new(409, "group_full"));
    }
    sqlx::query("insert into berilyon_members(conversation_id,person_id,role) values($1,$2,'member') on conflict do nothing").bind(cid).bind(id.person).execute(&mut *tx).await?;
    let value = view(&mut tx, cid).await?;
    let peers = members(&mut tx, cid).await?;
    record(
        &mut tx,
        &peers,
        "conversation.updated",
        json!({"conversation":value}),
    )
    .await?;
    tx.commit().await?;
    Ok(Json(json!({"conversation":value})))
}
