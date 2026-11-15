use futures_util::FutureExt;
use sqlx::{PgPool, postgres::PgPoolOptions};
use std::panic::AssertUnwindSafe;

#[tokio::test]
#[ignore = "Requires isolated schema access to PostgreSQL"]
async fn existing_accounts_messages_and_files_survive_brand_migration() {
    let path = std::env::var("BERILYON_ENV_FILE").expect("Test environment file required");
    let values: std::collections::HashMap<String, String> = dotenvy::from_path_iter(path)
        .unwrap()
        .map(|entry| entry.unwrap())
        .collect();
    let url = &values["DATABASE_URL"];
    let admin = PgPool::connect(url).await.unwrap();
    let schema = format!("berilyon_brand_test_{}", uuid::Uuid::new_v4().simple());
    sqlx::query(&format!("CREATE SCHEMA {schema}"))
        .execute(&admin)
        .await
        .unwrap();
    let namespace = schema.clone();
    let db = PgPoolOptions::new()
        .max_connections(2)
        .after_connect(move |conn, _| {
            let namespace = namespace.clone();
            Box::pin(async move {
                sqlx::query(&format!("SET search_path TO {namespace}"))
                    .execute(conn)
                    .await?;
                Ok(())
            })
        })
        .connect(url)
        .await
        .unwrap();
    let result = AssertUnwindSafe(async {
        sqlx::raw_sql(include_str!("fixtures/legacy_brand.sql")).execute(&db).await.unwrap();
        berilyon_api::database::migrate(&db).await.unwrap();
        // Repeated startup must not duplicate or reset the imported data.
        berilyon_api::database::migrate(&db).await.unwrap();
        let people: i64 = sqlx::query_scalar("select count(*) from berilyon_people").fetch_one(&db).await.unwrap();
        assert_eq!(people, 2);
        let hash: String = sqlx::query_scalar("select password_hash from berilyon_people where handle='legacy_a'").fetch_one(&db).await.unwrap();
        assert_eq!(hash, "unchanged-hash");
        let message: String = sqlx::query_scalar("select text from berilyon_messages").fetch_one(&db).await.unwrap();
        assert_eq!(message, "Preserved message");
        let receipts:i64=sqlx::query_scalar("select count(*) from berilyon_message_sends where not deleted and length(request_hash)=64").fetch_one(&db).await.unwrap();
        assert_eq!(receipts,1,"existing messages must receive durable retry receipts");
        let bytes: Vec<u8> = sqlx::query_scalar("select bytes from berilyon_files").fetch_one(&db).await.unwrap();
        assert_eq!(bytes, b"unchanged-bytes");
        // The renamed trigger must use the renamed table inside its SQL body.
        sqlx::query("insert into berilyon_people(id,handle,name) values($1,'new_person','new_person')").bind(uuid::Uuid::new_v4()).execute(&db).await.unwrap();
        let tag: String = sqlx::query_scalar("select discriminator from berilyon_people where handle='new_person'").fetch_one(&db).await.unwrap();
        assert_eq!(tag.len(), 4);
        let old_objects: i64 = sqlx::query_scalar("select count(*) from pg_class c join pg_namespace n on n.oid=c.relnamespace where n.nspname=current_schema() and left(c.relname,3)='qc_'").fetch_one(&db).await.unwrap();
        assert_eq!(old_objects, 0);
        assert_eq!(berilyon_api::database::check(&db).await.unwrap(), 6);
    }).catch_unwind().await;
    db.close().await;
    sqlx::query(&format!("DROP SCHEMA {schema} CASCADE"))
        .execute(&admin)
        .await
        .unwrap();
    if let Err(payload) = result {
        std::panic::resume_unwind(payload);
    }
}
