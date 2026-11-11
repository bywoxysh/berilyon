use std::{env, net::SocketAddr};
#[derive(Clone)]
pub struct LiveKit {
    pub endpoint: String,
    pub api: String,
    pub key: String,
    pub secret: String,
}
#[derive(Clone)]
pub struct Config {
    pub bind: SocketAddr,
    pub origin: String,
    pub database: String,
    pub redis: String,
    pub session_hours: i64,
    pub password_auth: bool,
    pub root: std::path::PathBuf,
    pub schema: Option<String>,
    pub livekit: Option<LiveKit>,
}
impl Config {
    pub fn from_env() -> Result<Self, Box<dyn std::error::Error>> {
        let raw = env::var("PUBLIC_ORIGIN").unwrap_or("http://127.0.0.1:3106".into());
        let u = url::Url::parse(&raw)?;
        if !["http", "https"].contains(&u.scheme())
            || u.host_str().is_none()
            || !u.username().is_empty()
            || u.password().is_some()
        {
            return Err("Invalid PUBLIC_ORIGIN".into());
        }
        let origin = u.origin().ascii_serialization();
        let session_hours = env::var("SESSION_HOURS").unwrap_or("12".into()).parse()?;
        if !(1..=168).contains(&session_hours) {
            return Err("Invalid session lifetime".into());
        }
        let auth = env::var("AUTH_MODE").unwrap_or_default();
        if auth == "local-test" && env::var("NODE_ENV").unwrap_or_default() == "production" {
            return Err("Local test auth disabled in production".into());
        }
        let root = env::var("BERILYON_ROOT")
            .map(std::path::PathBuf::from)
            .unwrap_or(env::current_dir()?);
        let schema = env::var("DATABASE_SCHEMA").ok();
        if schema.as_ref().is_some_and(|s| {
            s.is_empty()
                || !s
                    .bytes()
                    .all(|b| b.is_ascii_lowercase() || b.is_ascii_digit() || b == b'_')
                || !s.bytes().next().is_some_and(|b| b.is_ascii_lowercase())
        }) {
            return Err("Invalid database namespace".into());
        }
        let bind = format!(
            "{}:{}",
            env::var("RUST_HOST").unwrap_or("127.0.0.1".into()),
            env::var("RUST_PORT").unwrap_or("3108".into())
        )
        .parse()?;
        let media: Vec<Option<String>> = [
            "LIVEKIT_URL",
            "LIVEKIT_API_URL",
            "LIVEKIT_API_KEY",
            "LIVEKIT_API_SECRET",
        ]
        .iter()
        .map(|k| env::var(k).ok().filter(|s| !s.is_empty()))
        .collect();
        let count = media.iter().filter(|v| v.is_some()).count();
        if count != 0 && count != 4 {
            return Err("Incomplete media configuration".into());
        }
        let livekit = if count == 4 {
            Some(LiveKit {
                endpoint: media[0].clone().unwrap(),
                api: media[1].clone().unwrap(),
                key: media[2].clone().unwrap(),
                secret: media[3].clone().unwrap(),
            })
        } else {
            None
        };
        Ok(Self {
            bind,
            origin,
            livekit,
            database: env::var("DATABASE_URL")?,
            redis: env::var("VALKEY_URL")?,
            session_hours,
            password_auth: auth == "password" || auth == "local-test",
            root,
            schema,
        })
    }
}
