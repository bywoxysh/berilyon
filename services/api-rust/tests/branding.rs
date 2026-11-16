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
        assert_eq!(berilyon_api::database::check(&db).await.unwrap(), 7);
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

#[tokio::test]
#[ignore = "Requires isolated schema access to PostgreSQL"]
async fn both_independently_numbered_v5_histories_upgrade_without_data_loss() {
    let path = std::env::var("BERILYON_ENV_FILE").expect("Isolated test env required");
    let values: std::collections::HashMap<String, String> = dotenvy::from_path_iter(path)
        .unwrap()
        .map(|v| v.unwrap())
        .collect();
    let admin = PgPool::connect(&values["DATABASE_URL"]).await.unwrap();
    for old_build in [50, 55] {
        let schema = format!("berilyon_upgrade_test_{}", uuid::Uuid::new_v4().simple());
        sqlx::query(&format!("create schema {schema}"))
            .execute(&admin)
            .await
            .unwrap();
        let namespace = schema.clone();
        let db = PgPoolOptions::new()
            .max_connections(2)
            .after_connect(move |conn, _| {
                let namespace = namespace.clone();
                Box::pin(async move {
                    sqlx::query(&format!("set search_path to {namespace}"))
                        .execute(conn)
                        .await?;
                    Ok(())
                })
            })
            .connect(&values["DATABASE_URL"])
            .await
            .unwrap();
        let result=AssertUnwindSafe(async {
            // The legacy fixture provides nonempty accounts, messages and files.
            for sql in [include_str!("fixtures/legacy_brand.sql"),include_str!("../migrations/000_legacy_brand.sql")] {
                sqlx::raw_sql(sql).execute(&db).await.unwrap();
            }
            for (version,sql) in [(1,include_str!("../migrations/001.sql")),(2,include_str!("../migrations/002.sql")),(3,include_str!("../migrations/003.sql")),(4,include_str!("../migrations/004.sql"))] {
                let applied:bool=sqlx::query_scalar("select exists(select 1 from berilyon_migrations where version=$1)").bind(version).fetch_one(&db).await.unwrap();
                if !applied { sqlx::raw_sql(sql).execute(&db).await.unwrap(); }
            }
            if old_build==50 {
                sqlx::raw_sql(include_str!("../migrations/005.sql")).execute(&db).await.unwrap();
                sqlx::raw_sql(include_str!("../migrations/006.sql")).execute(&db).await.unwrap();
            } else {
                sqlx::raw_sql("alter table berilyon_relationships drop constraint if exists berilyon_relationships_state_check; alter table berilyon_relationships add constraint berilyon_relationships_state_check check(state in ('pending','accepted','blocked')); insert into berilyon_migrations(version) values(5)").execute(&db).await.unwrap();
                let pair:(uuid::Uuid,uuid::Uuid)=sqlx::query_as("select min(id::text)::uuid,max(id::text)::uuid from berilyon_people").fetch_one(&db).await.unwrap();
                sqlx::query("insert into berilyon_relationships(id,pair_key,sender_id,recipient_id,state) values($1,$2,$3,$4,'blocked')").bind(uuid::Uuid::new_v4()).bind(format!("{}:{}",pair.0,pair.1)).bind(pair.0).bind(pair.1).execute(&db).await.unwrap();
            }
            berilyon_api::database::migrate(&db).await.unwrap();
            berilyon_api::database::migrate(&db).await.unwrap();
            assert_eq!(berilyon_api::database::check(&db).await.unwrap(),7);
            let message:String=sqlx::query_scalar("select text from berilyon_messages").fetch_one(&db).await.unwrap();
            assert_eq!(message,"Preserved message");
            let bytes:Vec<u8>=sqlx::query_scalar("select bytes from berilyon_files").fetch_one(&db).await.unwrap();
            assert_eq!(bytes,b"unchanged-bytes");
            let receipts:i64=sqlx::query_scalar("select count(*) from berilyon_message_sends").fetch_one(&db).await.unwrap();
            assert_eq!(receipts,1);
            let blocks:i64=sqlx::query_scalar("select count(*) from berilyon_blocks").fetch_one(&db).await.unwrap();
            assert_eq!(blocks,if old_build==55 {1} else {0});
        }).catch_unwind().await;
        db.close().await;
        sqlx::query(&format!("drop schema {schema} cascade"))
            .execute(&admin)
            .await
            .unwrap();
        if let Err(error) = result {
            std::panic::resume_unwind(error);
        }
    }
}
