use crate::{
    App,
    error::{Error, Result},
};
use axum::{
    extract::{Path, State},
    http::HeaderValue,
    response::{IntoResponse, Response},
};
pub async fn index(State(app): State<App>) -> Result<Response> {
    match tokio::fs::read(app.config.root.join("packages/web/dist/index.html")).await{
  Ok(bytes)=>{let mut r=bytes.into_response();r.headers_mut().insert("content-type",HeaderValue::from_static("text/html; charset=utf-8"));r.headers_mut().insert("cache-control",HeaderValue::from_static("no-store"));Ok(r)},
  Err(_)=>Ok(axum::Json(serde_json::json!({"service":"Berilyon","apiVersion":1,"runtime":"rust","independentImplementation":true})).into_response())
 }
}
pub async fn asset(State(app): State<App>, Path(file): Path<String>) -> Result<Response> {
    if file.is_empty()
        || !file
            .bytes()
            .all(|b| b.is_ascii_alphanumeric() || b == b'_' || b == b'-' || b == b'.')
        || file.matches('.').count() != 1
    {
        return Err(Error::new(404, "asset_unavailable"));
    }
    let mime = match file.rsplit('.').next() {
        Some("js") => "application/javascript",
        Some("css") => "text/css",
        Some("woff2") => "font/woff2",
        Some("png") => "image/png",
        Some("svg") => "image/svg+xml",
        Some("ico") => "image/x-icon",
        _ => return Err(Error::new(404, "asset_unavailable")),
    };
    let bytes = match tokio::fs::read(app.config.root.join(".runtime/web-assets").join(&file)).await
    {
        Ok(b) => b,
        Err(_) => tokio::fs::read(app.config.root.join("packages/web/dist/assets").join(file))
            .await
            .map_err(|_| Error::new(404, "asset_unavailable"))?,
    };
    let mut r = bytes.into_response();
    r.headers_mut()
        .insert("content-type", HeaderValue::from_static(mime));
    r.headers_mut().insert(
        "cache-control",
        HeaderValue::from_static("public, max-age=31536000, immutable"),
    );
    Ok(r)
}
