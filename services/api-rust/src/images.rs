use crate::error::{Error, Result};
use base64::{Engine, engine::general_purpose::STANDARD};
pub const AVATAR: usize = 1_100_000;
pub const BANNER: usize = 10_485_760;
pub const BODY: usize = 4 * (AVATAR.div_ceil(3) + BANNER.div_ceil(3)) + 16384;
pub fn mime(b: &[u8]) -> Option<&'static str> {
    if b.starts_with(b"\x89PNG\r\n\x1a\n") {
        Some("image/png")
    } else if b.starts_with(&[255, 216, 255]) {
        Some("image/jpeg")
    } else if b.starts_with(b"GIF87a") || b.starts_with(b"GIF89a") {
        Some("image/gif")
    } else if b.len() >= 12 && b.starts_with(b"RIFF") && &b[8..12] == b"WEBP" {
        Some("image/webp")
    } else if b.len() >= 26 && b.starts_with(b"BM") {
        Some("image/bmp")
    } else if b.len() >= 6 && b[0..4] == [0, 0, 1, 0] && b[4..6] != [0, 0] {
        Some("image/x-icon")
    } else if b.len() >= 16 && &b[4..8] == b"ftyp" {
        let n = (u32::from_be_bytes(b[..4].try_into().ok()?) as usize)
            .min(b.len())
            .min(256);
        (8..n.saturating_sub(3))
            .step_by(4)
            .any(|i| i != 12 && (&b[i..i + 4] == b"avif" || &b[i..i + 4] == b"avis"))
            .then_some("image/avif")
    } else {
        let Ok(head) = std::str::from_utf8(&b[..b.len().min(65536)]) else {
            return None;
        };
        let mut head = head.trim_start_matches('\u{feff}').trim_start();
        for _ in 0..12 {
            let end = if head.starts_with("<?xml") {
                head.find("?>").map(|i| i + 2)
            } else if head.starts_with("<!--") {
                head.find("-->").map(|i| i + 3)
            } else if head.starts_with("<!DOCTYPE") {
                head.find('>').map(|i| i + 1)
            } else {
                None
            };
            if let Some(end) = end {
                head = head[end..].trim_start();
            } else {
                break;
            }
        }
        head.strip_prefix("<svg")
            .filter(|rest| rest.starts_with('>') || rest.starts_with(char::is_whitespace))
            .map(|_| "image/svg+xml")
    }
}
fn gif(b: &[u8], side: u16) -> bool {
    if b.len() < 14 {
        return false;
    }
    let read = |i| u16::from_le_bytes([b[i], b[i + 1]]) as usize;
    let w = read(6);
    let h = read(8);
    if w == 0 || h == 0 || w > side as usize || h > side as usize {
        return false;
    }
    let mut off = 13
        + if b[10] & 128 != 0 {
            3 * (1 << ((b[10] & 7) + 1))
        } else {
            0
        };
    let mut frames = 0;
    while off < b.len() {
        let marker = b[off];
        off += 1;
        if marker == 0x3b {
            return frames > 0 && off == b.len();
        }
        if marker == 0x21 {
            if off >= b.len() {
                return false;
            }
            off += 1;
        } else if marker == 0x2c {
            if off + 9 > b.len() {
                return false;
            }
            let fw = read(off + 4);
            let fh = read(off + 6);
            if fw == 0 || fh == 0 || read(off) + fw > w || read(off + 2) + fh > h {
                return false;
            }
            let packed = b[off + 8];
            off += 9 + if packed & 128 != 0 {
                3 * (1 << ((packed & 7) + 1))
            } else {
                0
            };
            if off >= b.len() || !(2..=8).contains(&b[off]) {
                return false;
            }
            off += 1;
            frames += 1;
        } else {
            return false;
        }
        loop {
            if off >= b.len() {
                return false;
            }
            let len = b[off] as usize;
            off += 1;
            if len == 0 {
                break;
            }
            off += len;
            if off > b.len() {
                return false;
            }
        }
    }
    false
}
pub fn validate(v: &str, max: usize, side: u16) -> Result<()> {
    if v.len() > 4 * max.div_ceil(3) + 32 {
        return Err(Error::new(413, "profile_image_too_large"));
    }
    let (head, encoded) = v
        .split_once(";base64,")
        .ok_or(Error::new(400, "invalid_profile_image"))?;
    let declared = head
        .strip_prefix("data:")
        .ok_or(Error::new(400, "invalid_profile_image"))?;
    if !["image/png", "image/jpeg", "image/webp", "image/gif"].contains(&declared) {
        return Err(Error::new(400, "invalid_profile_image"));
    }
    let b = STANDARD
        .decode(encoded)
        .map_err(|_| Error::new(400, "invalid_profile_image"))?;
    if b.len() > max {
        return Err(Error::new(413, "profile_image_too_large"));
    }
    if STANDARD.encode(&b) != encoded
        || mime(&b) != Some(declared)
        || (declared == "image/gif" && !gif(&b, side))
    {
        return Err(Error::new(400, "invalid_profile_image"));
    }
    Ok(())
}
/// Opt-in image links preserve the inline v1 contract for older clients.
pub fn link_profiles(value: &mut serde_json::Value) {
    use serde_json::Value;
    match value {
        Value::Array(items) => {
            for item in items {
                link_profiles(item);
            }
        }
        Value::Object(object) => {
            let base = object
                .get("id")
                .and_then(Value::as_str)
                .filter(|s| s.parse::<uuid::Uuid>().is_ok())
                .and_then(|id| {
                    if object.contains_key("handle") {
                        Some(format!("/v1/people/{id}"))
                    } else if object.contains_key("memberIds") && object.contains_key("kind") {
                        Some(format!("/v1/conversations/{id}"))
                    } else {
                        None
                    }
                });
            if let Some(base) = base {
                let revision = object
                    .get("profileRevision")
                    .and_then(Value::as_str)
                    .unwrap_or("1")
                    .to_owned();
                for key in ["avatar", "icon", "banner"] {
                    if object
                        .get(key)
                        .and_then(Value::as_str)
                        .is_some_and(|s| s.starts_with("data:image/"))
                    {
                        object.insert(
                            key.into(),
                            Value::String(format!("{base}/images/{key}?revision={revision}")),
                        );
                    }
                }
            }
            for item in object.values_mut() {
                link_profiles(item);
            }
        }
        _ => {}
    }
}
pub fn linked_event(raw: &str) -> String {
    let Ok(mut value) = serde_json::from_str(raw) else {
        return raw.to_owned();
    };
    link_profiles(&mut value);
    value.to_string()
}
fn response(data: Option<String>) -> Result<axum::response::Response> {
    use axum::response::IntoResponse;
    let data = data.ok_or(Error::new(404, "image_unavailable"))?;
    let (head, encoded) = data
        .split_once(";base64,")
        .ok_or(Error::new(404, "image_unavailable"))?;
    let mime = head
        .strip_prefix("data:")
        .filter(|s| ["image/png", "image/jpeg", "image/webp", "image/gif"].contains(s))
        .ok_or(Error::new(404, "image_unavailable"))?;
    if encoded.len() > 4 * BANNER.div_ceil(3) {
        return Err(Error::new(413, "profile_image_too_large"));
    }
    let bytes = STANDARD
        .decode(encoded)
        .map_err(|_| Error::new(404, "image_unavailable"))?;
    Ok((
        [
            ("content-type", mime),
            ("cache-control", "private, no-store"),
        ],
        bytes,
    )
        .into_response())
}
pub async fn person_image(
    axum::extract::State(app): axum::extract::State<crate::App>,
    axum::Extension(_id): axum::Extension<crate::auth::Identity>,
    axum::extract::Path((person, kind)): axum::extract::Path<(uuid::Uuid, String)>,
) -> Result<axum::response::Response> {
    // Authenticated people search already exposes these same profile fields.
    let column = match kind.as_str() {
        "avatar" => "avatar",
        "banner" => "banner",
        _ => return Err(Error::new(404, "image_unavailable")),
    };
    let query = format!("select {column} from berilyon_people where id=$1");
    let image: Option<Option<String>> = sqlx::query_scalar(&query)
        .bind(person)
        .fetch_optional(&app.db)
        .await?;
    response(image.flatten())
}
pub async fn conversation_image(
    axum::extract::State(app): axum::extract::State<crate::App>,
    axum::Extension(id): axum::Extension<crate::auth::Identity>,
    axum::extract::Path((conversation, kind)): axum::extract::Path<(uuid::Uuid, String)>,
) -> Result<axum::response::Response> {
    let column = match kind.as_str() {
        "icon" => "icon",
        "banner" => "banner",
        _ => return Err(Error::new(404, "image_unavailable")),
    };
    let mut db = app.db.acquire().await?;
    crate::chat::member(&mut db, conversation, id.person).await?;
    let query = format!("select {column} from berilyon_conversations where id=$1");
    let image: Option<Option<String>> = sqlx::query_scalar(&query)
        .bind(conversation)
        .fetch_optional(&mut *db)
        .await?;
    response(image.flatten())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn gifs_and_spoofing() {
        let gif = "data:image/gif;base64,R0lGODlhAQABAIAAAAAAAP///ywAAAAAAQABAAACAUwAOw==";
        assert!(validate(gif, AVATAR, 1024).is_ok());
        assert!(validate(&gif.replace("image/gif", "image/png"), AVATAR, 1024).is_err());
        assert!(validate("data:image/gif;base64,R0lGODlh", AVATAR, 1024).is_err());
        assert!(validate(gif, 10, 1024).is_err());
    }
}
