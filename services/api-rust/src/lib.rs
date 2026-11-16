pub mod auth;
pub mod calls;
pub mod chat;
pub mod config;
pub mod database;
pub mod error;
pub mod events;
pub mod images;
pub mod people;
pub mod presence;
pub mod product;
pub mod reference;
use axum::{
    Json, Router,
    extract::{ConnectInfo, DefaultBodyLimit, Request, State},
    http::{HeaderValue, Method},
    middleware,
    response::{IntoResponse, Response},
    routing::{get, post},
};
use redis::aio::ConnectionManager;
use serde_json::json;
use sqlx::{PgPool, postgres::PgPoolOptions};
use std::{net::SocketAddr, sync::Arc};
use tower_http::cors::CorsLayer;
#[derive(Clone)]
pub struct App {
    pub config: Arc<config::Config>,
    pub db: PgPool,
    pub redis: redis::Client,
    pub cache: ConnectionManager,
    pub realtime: Arc<events::Hub>,
    pub password_work: Arc<tokio::sync::Semaphore>,
    pub media_jobs: Arc<tokio::sync::Notify>,
    pub http: reqwest::Client,
    pub shutdown: tokio::sync::watch::Sender<bool>,
}
impl App {
    pub async fn connect(config: config::Config) -> Result<Self, Box<dyn std::error::Error>> {
        let schema = config.schema.clone();
        let db = PgPoolOptions::new()
            .max_connections(12)
            .acquire_timeout(std::time::Duration::from_secs(8))
            .after_connect(move |conn, _| {
                let schema = schema.clone();
                Box::pin(async move {
                    if let Some(schema) = schema {
                        sqlx::query(&format!("SET search_path TO {schema}"))
                            .execute(conn)
                            .await?;
                    }
                    Ok(())
                })
            })
            .connect(&config.database)
            .await?;
        database::migrate(&db).await?;
        let redis = redis::Client::open(config.redis.as_str())?;
        let cache = redis.get_connection_manager().await?;
        let http = reqwest::Client::builder()
            .redirect(reqwest::redirect::Policy::none())
            .timeout(std::time::Duration::from_secs(65))
            .build()?;
        let realtime = events::Hub::connect(redis.clone()).await?;
        let app = Self {
            config: Arc::new(config),
            db,
            redis,
            cache,
            realtime,
            password_work: Arc::new(tokio::sync::Semaphore::new(4)),
            media_jobs: Arc::new(tokio::sync::Notify::new()),
            http,
            shutdown: tokio::sync::watch::channel(false).0,
        };
        presence::migrate(&app).await?;
        Ok(app)
    }
}
async fn boundary(State(app): State<App>, req: Request, next: middleware::Next) -> Response {
    let path = req.uri().path();
    let method = req.method();
    if (!matches!(*method, Method::GET | Method::HEAD | Method::OPTIONS) || path == "/v1/events")
        && req.headers().get("origin").and_then(|v| v.to_str().ok())
            != Some(app.config.origin.as_str())
    {
        return error::Error::new(403, "origin_rejected").into_response();
    }
    if path.starts_with("/v1/") && *method != Method::OPTIONS {
        let remote = req
            .extensions()
            .get::<ConnectInfo<SocketAddr>>()
            .map(|v| v.0.ip().to_string())
            .unwrap_or_else(|| "unknown".into());
        let ip = if remote == "127.0.0.1" {
            req.headers()
                .get("x-forwarded-for")
                .and_then(|v| v.to_str().ok())
                .and_then(|v| v.split(',').next())
                .map(str::trim)
                .unwrap_or(&remote)
                .to_string()
        } else {
            remote
        };
        let (limit, prefix) = if path == "/v1/auth/login" {
            (10, "login")
        } else {
            (600, "api")
        };
        let namespace = app.config.schema.as_deref().unwrap_or("live");
        let key = format!("berilyon-rust:{namespace}:rate:{prefix}:{ip}");
        let mut cache = app.cache.clone();
        let result:redis::RedisResult<i64>=redis::Script::new("local n=redis.call('INCR',KEYS[1]); if n==1 then redis.call('EXPIRE',KEYS[1],60) end; return n").key(key).invoke_async(&mut cache).await;
        match result {
            Ok(n) if n > limit => return error::Error::new(429, "rate_limited").into_response(),
            Err(_) => return error::Error::new(503, "service_error").into_response(),
            _ => {}
        }
    }
    let image_links = req
        .headers()
        .get("x-berilyon-images")
        .and_then(|h| h.to_str().ok())
        == Some("links");
    let mut response = next.run(req).await;
    if image_links
        && response
            .headers()
            .get("content-type")
            .and_then(|h| h.to_str().ok())
            .is_some_and(|h| h.starts_with("application/json"))
    {
        let (mut parts, body) = response.into_parts();
        match axum::body::to_bytes(body, usize::MAX).await {
            Ok(bytes) => {
                if let Ok(mut value) = serde_json::from_slice::<serde_json::Value>(&bytes) {
                    images::link_profiles(&mut value);
                    parts.headers.remove("content-length");
                    response =
                        Response::from_parts(parts, axum::body::Body::from(value.to_string()));
                } else {
                    response = Response::from_parts(parts, axum::body::Body::from(bytes));
                }
            }
            Err(_) => return error::Error::new(503, "service_error").into_response(),
        }
    }
    if response.status().is_client_error()
        && !response
            .headers()
            .get("content-type")
            .and_then(|h| h.to_str().ok())
            .is_some_and(|v| v.starts_with("application/json"))
    {
        response = error::Error::new(response.status().as_u16(), "invalid_request").into_response();
    }
    response.headers_mut().insert(
        "x-content-type-options",
        HeaderValue::from_static("nosniff"),
    );
    response
        .headers_mut()
        .insert("referrer-policy", HeaderValue::from_static("same-origin"));
    if !response.headers().contains_key("content-security-policy") {
        response.headers_mut().insert("content-security-policy",HeaderValue::from_static("default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; media-src 'self' blob:; connect-src 'self' https: wss:; worker-src 'self' blob:; object-src 'none'; frame-ancestors 'none'; base-uri 'none'"));
    }
    response
        .headers_mut()
        .insert("x-berilyon-runtime", HeaderValue::from_static("rust"));
    response
}
async fn ready(
    State(app): State<App>,
) -> error::Result<(axum::http::StatusCode, Json<serde_json::Value>)> {
    sqlx::query("select 1").execute(&app.db).await?;
    let mut cache = app.cache.clone();
    let _: String = redis::cmd("PING").query_async(&mut cache).await?;
    // Report the actual pub/sub subscription state rather than assuming it
    // matches the cache ping. Hub goes offline when the subscription drops
    // and self-heals with a fixed reconnect; callers can distinguish between
    // "API ready" and "event delivery ready" via the realtime field.
    let online = app.realtime.is_online();
    let pubsub_status = if online { "ready" } else { "reconnecting" };
    Ok((
        if online {
            axum::http::StatusCode::OK
        } else {
            axum::http::StatusCode::SERVICE_UNAVAILABLE
        },
        Json(
            json!({"status":if online {"ok"} else {"degraded"},"database":"ready","cache":"ready","realtime":pubsub_status,"runtime":"rust","media":if app.config.livekit.is_some(){"configured"}else{"not_configured"}}),
        ),
    ))
}
pub fn router(app: App) -> Router {
    let cors = CorsLayer::new()
        .allow_origin(
            app.config
                .origin
                .parse::<HeaderValue>()
                .expect("validated origin"),
        )
        .allow_credentials(true)
        .allow_methods([Method::GET, Method::POST, Method::OPTIONS])
        .allow_headers([
            axum::http::header::CONTENT_TYPE,
            axum::http::HeaderName::from_static("x-berilyon-images"),
            axum::http::HeaderName::from_static("x-berilyon-media"),
        ]);
    Router::new()
 .route("/health/live",get(||async{Json(json!({"service":"berilyon-next","status":"ok","apiVersion":1,"runtime":"rust"}))}))
 .route("/health/ready",get(ready))
 .route("/v1/auth/login",post(auth::login))
 .route("/v1/auth/logout",post(auth::logout))
 .route("/v1/me",get(auth::me))
 .route("/v1/me/profile",post(product::profile).layer(DefaultBodyLimit::max(images::BODY)))
 .route("/v1/conversations/{id}/profile",post(product::group_profile).layer(DefaultBodyLimit::max(images::BODY)))
 .route("/v1/conversations/{id}/files",post(product::upload).layer(DefaultBodyLimit::max(10_485_760)))
 .route("/v1/files/{id}",get(product::download))
 .route("/v1/files/{id}/preview",get(product::preview))
 .route("/v1/conversations/{id}/invites",post(product::invite))
 .route("/v1/invites/join",post(product::join))
 .route("/v1/people",get(people::search))
 .route("/v1/people/{id}/images/{kind}",get(images::person_image))
 .route("/v1/conversations/{id}/images/{kind}",get(images::conversation_image))
 .route("/v1/conversations/{id}/members/remove",post(chat::remove_member))
 .route("/v1/messages/{id}/edit",post(chat::edit))
 .route("/v1/messages/{id}/delete",post(chat::delete))
 .route("/v1/calls",get(calls::list))
 .route("/v1/conversations/{id}/call",get(calls::current))
 .route("/v1/conversations/{id}/calls",post(calls::create))
 .route("/v1/calls/{id}/accept",post(calls::accept))
 .route("/v1/calls/{id}/end",post(calls::end))
 .route("/v1/calls/{id}/leave",post(calls::leave))
 .route("/v1/calls/{id}/heartbeat",post(calls::heartbeat))
 .route("/v1/calls/{id}/media",post(calls::media))
 .route("/v1/relationships",get(people::relationships).post(chat::request_friend))
 .route("/v1/relationships/{id}/accept",post(chat::accept_friend))
 .route("/v1/relationships/{id}/block",post(chat::block_friend))
 .route("/v1/relationships/{id}/remove",post(chat::remove_relationship))
 .route("/v1/people/{id}/block",post(chat::block_person))
 .route("/v1/conversations",get(chat::list).post(chat::create))
 .route("/v1/conversations/{id}/messages",get(chat::history).post(chat::send))
 .route("/v1/conversations/{id}/search",get(chat::search))
 .route("/v1/presence",get(presence::get))
 .route("/v1/me/presence",post(presence::set))
 .route("/v1/me/activity",post(presence::activity))
 .route("/v1/events",get(events::upgrade))
 .route("/",get(reference::index))
 .route("/ui/assets/{file}",get(reference::asset))
 .fallback(||async{error::Error::new(404,"not_found")})
 .method_not_allowed_fallback(||async{error::Error::new(405,"invalid_request")})
 .layer(DefaultBodyLimit::max(32*1024))
 .layer(middleware::from_fn_with_state(app.clone(),auth::guard))
 .layer(middleware::from_fn_with_state(app.clone(),boundary))
 .layer(cors).with_state(app)
}
