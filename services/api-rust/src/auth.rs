use crate::{
    App,
    error::{Error, Result},
};
use axum::{
    Extension, Json,
    extract::{Request, State},
    http::{HeaderMap, HeaderValue},
    middleware::Next,
    response::{IntoResponse, Response},
};
use rand::RngCore;
use serde::Deserialize;
use serde_json::{Value, json};
use sha2::{Digest, Sha256};
use sqlx::{PgConnection, Row};
use subtle::ConstantTimeEq;
use uuid::Uuid;
#[derive(Clone, Debug)]
pub struct Identity {
    pub person: Uuid,
    pub session: Uuid,
    pub image_links: bool,
    pub media_generations: bool,
}
pub fn digest(token: &str) -> String {
    hex::encode(Sha256::digest(token.as_bytes()))
}
pub fn session_token(headers: &HeaderMap) -> Result<String> {
    let cookies = headers
        .get("cookie")
        .and_then(|h| h.to_str().ok())
        .unwrap_or("");
    let token = cookies
        .split(';')
        .map(str::trim)
        .find_map(|v| v.strip_prefix("berilyon_session="))
        .unwrap_or("");
    if token.len() != 64
        || !token
            .bytes()
            .all(|b| b.is_ascii_digit() || (b'a'..=b'f').contains(&b))
    {
        return Err(Error::new(401, "authentication_required"));
    }
    Ok(token.into())
}
pub async fn identify(app: &App, headers: &HeaderMap) -> Result<Identity> {
    let token = session_token(headers)?;
    let row = sqlx::query(
        "select id,person_id from berilyon_sessions where token_hash=$1 and expires_at>now()",
    )
    .bind(digest(&token))
    .fetch_optional(&app.db)
    .await?
    .ok_or(Error::new(401, "authentication_required"))?;
    Ok(Identity {
        person: row.get("person_id"),
        session: row.get("id"),
        media_generations: headers
            .get("x-berilyon-media")
            .and_then(|h| h.to_str().ok())
            == Some("generations"),
        image_links: headers
            .get("x-berilyon-images")
            .and_then(|h| h.to_str().ok())
            == Some("links"),
    })
}
pub async fn guard(State(app): State<App>, mut req: Request, next: Next) -> Response {
    let path = req.uri().path();
    if path.starts_with("/v1/")
        && path != "/v1/auth/login"
        && req.method() != axum::http::Method::OPTIONS
    {
        match identify(&app, req.headers()).await {
            Ok(id) => {
                req.extensions_mut().insert(id);
            }
            Err(e) => return e.into_response(),
        }
    }
    next.run(req).await
}
pub async fn persons(app: &App, ids: &[Uuid]) -> Result<std::collections::HashMap<Uuid, Value>> {
    persons_mode(app, ids, false).await
}
pub async fn persons_mode(
    app: &App,
    ids: &[Uuid],
    links: bool,
) -> Result<std::collections::HashMap<Uuid, Value>> {
    let mut query = "select id,jsonb_strip_nulls(jsonb_build_object('id',id,'handle',handle,'username',username,'discriminator',discriminator,'tag',username||'#'||discriminator,'name',name,'bio',bio,'avatar',avatar,'banner',banner,'color',color,'profileRevision',profile_revision::text)) from berilyon_people where id=any($1)".to_owned();
    if links {
        query = query.replace("'avatar',avatar", "'avatar',case when avatar is not null then '/v1/people/'||id||'/images/avatar?revision='||profile_revision end")
                     .replace("'banner',banner", "'banner',case when banner is not null then '/v1/people/'||id||'/images/banner?revision='||profile_revision end");
    }
    let rows: Vec<(Uuid, Value)> = sqlx::query_as(&query).bind(ids).fetch_all(&app.db).await?;
    Ok(rows.into_iter().collect())
}
pub async fn person(app: &App, id: Uuid) -> Result<Value> {
    persons(app, &[id])
        .await?
        .remove(&id)
        .ok_or(Error::new(401, "authentication_required"))
}
pub async fn person_conn(db: &mut PgConnection, id: Uuid) -> Result<Value> {
    let (v,): (Value,) = sqlx::query_as("select jsonb_strip_nulls(jsonb_build_object('id',id,'handle',handle,'username',username,'discriminator',discriminator,'tag',username||'#'||discriminator,'name',name,'bio',bio,'avatar',avatar,'banner',banner,'color',color,'profileRevision',profile_revision::text)) from berilyon_people where id=$1")
        .bind(id)
        .fetch_optional(db)
        .await?
        .ok_or(Error::new(401, "authentication_required"))?;
    Ok(v)
}
pub async fn me(State(app): State<App>, Extension(id): Extension<Identity>) -> Result<Json<Value>> {
    Ok(Json(json!({"person":person(&app,id.person).await?})))
}
#[derive(Deserialize)]
#[serde(deny_unknown_fields)]
struct Login {
    handle: String,
    password: String,
}
pub fn verify_password(password: &str, encoded: &str) -> bool {
    if encoded.starts_with("$2") {
        return bcrypt::verify(password, encoded).unwrap_or(false);
    }
    let parts: Vec<_> = encoded.split('$').collect();
    if parts.len() != 3 || parts[0] != "scrypt" {
        return false;
    }
    let Ok(expected) = hex::decode(parts[2]) else {
        return false;
    };
    if expected.len() != 64 {
        return false;
    }
    let mut actual = [0u8; 64];
    let Ok(params) = scrypt::Params::new(14, 8, 1, 64) else {
        return false;
    };
    if scrypt::scrypt(
        password.as_bytes(),
        parts[1].as_bytes(),
        &params,
        &mut actual,
    )
    .is_err()
    {
        return false;
    }
    bool::from(actual.ct_eq(&expected))
}
pub async fn login(State(app): State<App>, body: axum::body::Bytes) -> Result<Response> {
    if !app.config.password_auth {
        return Err(Error::new(503, "identity_provider_pending"));
    }
    let input: Login = serde_json::from_slice(&body).map_err(|_| Error::invalid())?;
    let handle = input.handle.trim().to_ascii_lowercase();
    if !(3..=32).contains(&handle.len())
        || !handle
            .bytes()
            .next()
            .is_some_and(|b| b.is_ascii_lowercase())
        || !handle
            .bytes()
            .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_')
        || input.password.is_empty()
        || input.password.chars().count() > 256
    {
        return Err(Error::invalid());
    }
    // Scrypt allocates ~16 MiB per check. Bound work across all IP addresses,
    // including queued/cancelled requests, to prevent login bursts exhausting RAM.
    let permit = app
        .password_work
        .clone()
        .try_acquire_owned()
        .map_err(|_| Error::new(429, "rate_limited"))?;
    let row = sqlx::query("select id,password_hash from berilyon_people where handle=$1")
        .bind(handle)
        .fetch_optional(&app.db)
        .await?;
    let hash = row
        .as_ref()
        .and_then(|r| r.get::<Option<String>, _>("password_hash"))
        .unwrap_or_else(|| format!("scrypt$invalid${}", "00".repeat(64)));
    let valid = tokio::task::spawn_blocking(move || {
        let _permit = permit;
        verify_password(&input.password, &hash)
    })
    .await
    .unwrap_or(false);
    if !valid || row.is_none() {
        return Err(Error::new(401, "invalid_credentials"));
    }
    let person_id: Uuid = row.unwrap().get("id");
    let mut bytes = [0u8; 32];
    rand::thread_rng().fill_bytes(&mut bytes);
    let token = hex::encode(bytes);
    sqlx::query("insert into berilyon_sessions(id,person_id,token_hash,expires_at) values($1,$2,$3,now()+$4*interval '1 hour')")
 .bind(Uuid::new_v4()).bind(person_id).bind(digest(&token)).bind(app.config.session_hours as f64).execute(&app.db).await?;
    let cookie = format!(
        "berilyon_session={token}; HttpOnly; SameSite=Lax; Path=/; Max-Age={}{}",
        app.config.session_hours * 3600,
        if app.config.origin.starts_with("https:") {
            "; Secure"
        } else {
            ""
        }
    );
    let mut response = Json(json!({"person":person(&app,person_id).await?})).into_response();
    response.headers_mut().insert(
        "set-cookie",
        HeaderValue::from_str(&cookie).map_err(|_| Error::new(500, "service_error"))?,
    );
    Ok(response)
}
pub async fn logout(
    State(app): State<App>,
    Extension(id): Extension<Identity>,
) -> Result<Response> {
    let mut tx = app.db.begin().await?;
    sqlx::query("delete from berilyon_sessions where id=$1")
        .bind(id.session)
        .execute(&mut *tx)
        .await?;
    crate::events::record(
        &mut tx,
        &[id.person],
        "session.revoked",
        json!({"sessionId":id.session}),
    )
    .await?;
    tx.commit().await?;
    let mut response = Json(json!({"ok":true})).into_response();
    response.headers_mut().insert(
        "set-cookie",
        HeaderValue::from_static("berilyon_session=; HttpOnly; SameSite=Lax; Path=/; Max-Age=0"),
    );
    Ok(response)
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn cookies_are_strict() {
        let mut h = HeaderMap::new();
        assert!(session_token(&h).is_err());
        h.insert(
            "cookie",
            HeaderValue::from_str(&format!("other=1; berilyon_session={}", "ab".repeat(32)))
                .unwrap(),
        );
        assert_eq!(session_token(&h).unwrap(), "ab".repeat(32));
    }
    #[test]
    fn node_scrypt_compatible() {
        // Generated with Node crypto.scryptSync, not this Rust implementation.
        let encoded = "scrypt$node-compatibility-salt$69c4c24f09f55cd5690aed85ca962fc2ac7aa68f1b9292ce75321d2a501f34208183b75dca484155befe10caa3dd6f9559189fa9059989d7e0bf1c00307826a0";
        assert!(verify_password("synthetic-rust-migration", encoded));
        assert!(!verify_password("wrong", encoded));
        assert!(!verify_password("x", "bad"));
    }
}
