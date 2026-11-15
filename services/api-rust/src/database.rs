use sqlx::{PgPool, Row};
pub async fn migrate(db: &PgPool) -> Result<(), sqlx::Error> {
    let mut tx = db.begin().await?;
    sqlx::query("select pg_advisory_xact_lock(hashtext('berilyon-next-schema-v1'))")
        .execute(&mut *tx)
        .await?;
    sqlx::raw_sql(include_str!("../migrations/000_legacy_brand.sql"))
        .execute(&mut *tx)
        .await?;
    sqlx::query("create table if not exists berilyon_migrations(version integer primary key,applied_at timestamptz not null default now())").execute(&mut *tx).await?;
    for (version, sql) in [
        (1, include_str!("../migrations/001.sql")),
        (2, include_str!("../migrations/002.sql")),
        (3, include_str!("../migrations/003.sql")),
        (4, include_str!("../migrations/004.sql")),
        (5, include_str!("../migrations/005.sql")),
        (6, include_str!("../migrations/006.sql")),
    ] {
        let exists = sqlx::query("select version from berilyon_migrations where version=$1")
            .bind(version)
            .fetch_optional(&mut *tx)
            .await?;
        if exists.is_none() {
            sqlx::raw_sql(sql).execute(&mut *tx).await?;
        }
    }
    tx.commit().await
}
pub async fn check(db: &PgPool) -> Result<i32, sqlx::Error> {
    let r = sqlx::query(
        "select count(*)::int as count from berilyon_migrations where version in(1,2,3,4,5,6)",
    )
    .fetch_one(db)
    .await?;
    Ok(r.get("count"))
}
