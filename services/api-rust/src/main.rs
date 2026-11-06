#[tokio::main]
async fn main() -> Result<(), Box<dyn std::error::Error>> {
    if let Ok(path) = std::env::var("QUBECORD_ENV_FILE") {
        dotenvy::from_path(path)?;
    } else {
        let _ = dotenvy::dotenv();
    }
    let config = qubecord_api::config::Config::from_env()?;
    let address = config.bind;
    let app = qubecord_api::App::connect(config).await?;
    let listener = tokio::net::TcpListener::bind(address).await?;
    let workers = if std::env::var("RUST_WORKERS").as_deref() == Ok("0") {
        vec![]
    } else {
        qubecord_api::events::workers(app.clone())
    };
    let shutdown = app.shutdown.clone();
    let realtime = app.realtime.clone();
    eprintln!("QubeCord Rust API listening on {address}");
    axum::serve(
        listener,
        qubecord_api::router(app).into_make_service_with_connect_info::<std::net::SocketAddr>(),
    )
    .with_graceful_shutdown(async move {
        #[cfg(unix)]
        {
            let mut term =
                tokio::signal::unix::signal(tokio::signal::unix::SignalKind::terminate())
                    .expect("signal handler");
            tokio::select! {_=tokio::signal::ctrl_c()=>{},_=term.recv()=>{}}
        }
        #[cfg(not(unix))]
        {
            let _ = tokio::signal::ctrl_c().await;
        }
        let _ = shutdown.send(true);
    })
    .await?;
    realtime.drain().await;
    for worker in workers {
        worker.abort();
    }
    Ok(())
}
