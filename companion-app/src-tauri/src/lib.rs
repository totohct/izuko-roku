pub mod downloads;
pub mod roku;
pub mod server;
pub mod sources;
pub mod sr;
pub mod state;

use downloads::{enqueue_download, QueueDownloadRequest};
use roku::{RokuCastResult, RokuDevice, RokuPlayPayload};
use server::{resolve_playback_plan, PlaybackPlan, PlaybackPlanRequest};
use sources::engine::{
    fetch_subscription_sources, parse_kazumi_rule_json, resolve_source_roads,
    resolve_verified_play_url, search_single_source_grouped, test_source_health,
    SourceHealthResult, SourceSearchGroup, SourceSearchRoad,
};
use sources::{AnimeCharacter, AnimeEpisode, AnimeSubject, CalendarDay, DanmakuItem};
use sr::SrCapabilities;
use state::{
    AppConfig, AppState, DownloadRecord, FavoriteItem, HistoryItem, PeerInfo, SourceSubscription,
    VideoSource,
};
use std::collections::HashSet;
use std::sync::Arc;
use tauri::{Emitter, Manager, State};

#[tauri::command]
async fn get_config(state: State<'_, Arc<AppState>>) -> Result<AppConfig, String> {
    Ok(state.store.read().await.config.clone())
}

#[tauri::command]
async fn save_config(state: State<'_, Arc<AppState>>, config: AppConfig) -> Result<(), String> {
    {
        let mut s = state.store.write().await;
        s.config = config;
    }
    state.persist().await
}

#[tauri::command]
async fn get_lan_info(state: State<'_, Arc<AppState>>) -> Result<serde_json::Value, String> {
    let cfg = state.store.read().await.config.clone();
    let mut peers: Vec<PeerInfo> = state.peers.read().await.values().cloned().collect();

    // Probe manually configured PC URL directly when UDP broadcast isn't active (e.g. Android Wi-Fi isolation)
    let has_online_pc = peers.iter().any(|p| p.online && p.role == "pc");
    if !has_online_pc && !cfg.peer_pc_url.trim().is_empty() && cfg.role != state::DeviceRole::Pc {
        let base = cfg.peer_pc_url.trim().trim_end_matches('/').to_string();
        let health_url = format!("{base}/api/health");
        if let Ok(resp) = state
            .http_client
            .get(&health_url)
            .timeout(std::time::Duration::from_millis(900))
            .send()
            .await
        {
            if resp.status().is_success() {
                if let Ok(val) = resp.json::<serde_json::Value>().await {
                    let sr = val
                        .pointer("/capabilities/superRes")
                        .and_then(|v| v.as_bool())
                        .unwrap_or(false);
                    let dev_id = val
                        .get("deviceId")
                        .and_then(|v| v.as_str())
                        .unwrap_or("configured-pc")
                        .to_string();
                    let dev_name = val
                        .get("deviceName")
                        .and_then(|v| v.as_str())
                        .unwrap_or("PC Companion")
                        .to_string();
                    peers.retain(|p| p.base_url.trim_end_matches('/') != base);
                    peers.push(PeerInfo {
                        device_id: dev_id,
                        device_name: dev_name,
                        role: "pc".to_string(),
                        base_url: base,
                        super_res: sr,
                        online: true,
                        last_seen: chrono::Utc::now(),
                    });
                }
            }
        }
    }

    let sr_caps = sr::probe_capabilities().await;
    Ok(serde_json::json!({
        "lanBaseUrl": AppState::local_lan_base_url(cfg.lan_port),
        "peers": peers,
        "srCapabilities": sr_caps,
        "isAndroid": cfg!(target_os = "android"),
    }))
}

#[tauri::command]
async fn get_sr_capabilities() -> Result<SrCapabilities, String> {
    Ok(sr::probe_capabilities().await)
}

#[tauri::command]
async fn fetch_trending(state: State<'_, Arc<AppState>>) -> Result<Vec<AnimeSubject>, String> {
    let token = state.store.read().await.config.bgm_token.clone();
    sources::bgm_trending(&state.http_client, &token).await
}

#[tauri::command]
async fn fetch_by_tag(
    state: State<'_, Arc<AppState>>,
    tag: String,
) -> Result<Vec<AnimeSubject>, String> {
    let token = state.store.read().await.config.bgm_token.clone();
    sources::bgm_by_tag(&state.http_client, &tag, &token).await
}

#[tauri::command]
async fn fetch_calendar(state: State<'_, Arc<AppState>>) -> Result<Vec<CalendarDay>, String> {
    let token = state.store.read().await.config.bgm_token.clone();
    sources::bgm_calendar(&state.http_client, &token).await
}

#[tauri::command]
async fn search_bangumi(
    state: State<'_, Arc<AppState>>,
    keyword: String,
) -> Result<Vec<AnimeSubject>, String> {
    let token = state.store.read().await.config.bgm_token.clone();
    sources::bgm_search(&state.http_client, &keyword, &token).await
}

#[tauri::command]
async fn fetch_subject_detail(
    state: State<'_, Arc<AppState>>,
    subject_id: i64,
) -> Result<(AnimeSubject, Vec<AnimeEpisode>), String> {
    let token = state.store.read().await.config.bgm_token.clone();
    sources::bgm_subject_detail(&state.http_client, subject_id, &token).await
}

#[tauri::command]
async fn fetch_subject_characters(
    state: State<'_, Arc<AppState>>,
    subject_id: i64,
) -> Result<Vec<AnimeCharacter>, String> {
    let token = state.store.read().await.config.bgm_token.clone();
    sources::bgm_subject_characters(&state.http_client, subject_id, &token).await
}

#[tauri::command]
async fn fetch_danmaku(
    state: State<'_, Arc<AppState>>,
    subject_id: i64,
    episode_number: i32,
) -> Result<Vec<DanmakuItem>, String> {
    let cfg = state.store.read().await.config.clone();
    Ok(sources::fetch_dandan_danmaku(&state.http_client, &cfg, subject_id, episode_number).await)
}

#[tauri::command]
async fn list_sources(state: State<'_, Arc<AppState>>) -> Result<Vec<VideoSource>, String> {
    Ok(state.store.read().await.sources.clone())
}

#[tauri::command]
async fn save_source(state: State<'_, Arc<AppState>>, source: VideoSource) -> Result<(), String> {
    {
        let mut s = state.store.write().await;
        if let Some(existing) = s.sources.iter_mut().find(|x| x.id == source.id) {
            *existing = source;
        } else {
            s.sources.push(source);
        }
    }
    state.persist().await
}

#[tauri::command]
async fn delete_source(state: State<'_, Arc<AppState>>, id: String) -> Result<(), String> {
    {
        let mut s = state.store.write().await;
        s.sources.retain(|x| x.id != id);
    }
    state.persist().await
}

#[tauri::command]
async fn import_kazumi_rule(
    state: State<'_, Arc<AppState>>,
    rule_json: String,
) -> Result<VideoSource, String> {
    let src = parse_kazumi_rule_json(&rule_json)?;
    {
        let mut s = state.store.write().await;
        s.sources.retain(|x| x.id != src.id);
        s.sources.push(src.clone());
    }
    state.persist().await?;
    Ok(src)
}

#[tauri::command]
async fn list_subscriptions(
    state: State<'_, Arc<AppState>>,
) -> Result<Vec<SourceSubscription>, String> {
    Ok(state.store.read().await.subscriptions.clone())
}

#[tauri::command]
async fn add_subscription(
    state: State<'_, Arc<AppState>>,
    name: String,
    url: String,
) -> Result<SourceSubscription, String> {
    let sub = SourceSubscription {
        id: format!("sub-{}", uuid::Uuid::new_v4().simple()),
        name,
        url: url.trim().to_string(),
        enabled: true,
        last_updated: None,
        source_count: 0,
    };
    {
        let mut s = state.store.write().await;
        s.subscriptions.push(sub.clone());
    }
    state.persist().await?;
    Ok(sub)
}

#[tauri::command]
async fn delete_subscription(state: State<'_, Arc<AppState>>, id: String) -> Result<(), String> {
    {
        let mut s = state.store.write().await;
        if id.starts_with("sub-") && !s.dismissed_default_subs.contains(&id) {
            s.dismissed_default_subs.push(id.clone());
        }
        s.subscriptions.retain(|x| x.id != id);
    }
    state.persist().await
}

pub(crate) fn select_top_enabled_sources(sources: &[VideoSource], limit: usize) -> Vec<VideoSource> {
    let mut list: Vec<VideoSource> = sources.iter().filter(|s| s.enabled).cloned().collect();
    list.sort_by(|a, b| a.priority.cmp(&b.priority).then_with(|| a.name.cmp(&b.name)));
    let mut seen_endpoints = HashSet::new();
    let mut out = Vec::new();
    for src in list {
        let key = (src.base_url.trim_end_matches('/').to_lowercase(), src.kind.clone());
        if seen_endpoints.insert(key) {
            out.push(src);
            if out.len() >= limit {
                break;
            }
        }
    }
    out
}

pub(crate) async fn sync_subscriptions_inner(state: &Arc<AppState>) -> Result<usize, String> {
    let subs: Vec<SourceSubscription> = state
        .store
        .read()
        .await
        .subscriptions
        .iter()
        .filter(|s| s.enabled)
        .cloned()
        .collect();
    let results = futures_util::future::join_all(subs.into_iter().map(|sub| {
        let client = state.http_client.clone();
        async move {
            let res = fetch_subscription_sources(&client, &sub).await;
            (sub, res)
        }
    }))
    .await;

    let mut total_synced = 0usize;
    {
        let mut store = state.store.write().await;
        let now_iso = chrono::Utc::now().to_rfc3339();
        for (sub, res) in results {
            if let Ok(fetched) = res {
                if fetched.is_empty() {
                    continue;
                }
                let count = fetched.len();
                let fetched_ids: HashSet<String> = fetched.iter().map(|s| s.id.clone()).collect();
                store
                    .sources
                    .retain(|x| x.subscription_url != sub.url || fetched_ids.contains(&x.id));
                for src in fetched {
                    if let Some(ex) = store.sources.iter_mut().find(|x| x.id == src.id) {
                        ex.base_url = src.base_url;
                        ex.kazumi_rule = src.kazumi_rule;
                        ex.name = src.name;
                        ex.kind = src.kind;
                        ex.priority = src.priority;
                        ex.subscription_url = src.subscription_url;
                    } else {
                        store.sources.push(src);
                    }
                    total_synced += 1;
                }
                if let Some(s_entry) = store.subscriptions.iter_mut().find(|x| x.id == sub.id) {
                    s_entry.last_updated = Some(now_iso.clone());
                    s_entry.source_count = count;
                }
            }
        }
        store
            .sources
            .sort_by(|a, b| a.priority.cmp(&b.priority).then_with(|| a.name.cmp(&b.name)));
    }
    state.persist().await?;
    Ok(total_synced)
}

#[tauri::command]
async fn update_all_subscriptions(state: State<'_, Arc<AppState>>) -> Result<usize, String> {
    sync_subscriptions_inner(state.inner()).await
}

pub(crate) async fn test_sources_inner(
    state: &Arc<AppState>,
    limit: Option<usize>,
) -> Vec<SourceHealthResult> {
    let sources: Vec<VideoSource> = {
        let mut enabled: Vec<VideoSource> = state
            .store
            .read()
            .await
            .sources
            .iter()
            .filter(|s| s.enabled)
            .cloned()
            .collect();
        if enabled.is_empty() {
            enabled = state.store.read().await.sources.clone();
        }
        enabled.sort_by(|a, b| a.priority.cmp(&b.priority).then_with(|| a.name.cmp(&b.name)));
        if let Some(max_n) = limit {
            enabled.truncate(max_n);
        }
        enabled
    };

    let mut results = Vec::new();
    for chunk in sources.chunks(6) {
        let futs = chunk.iter().map(|src| {
            let client = state.http_client.clone();
            let s = src.clone();
            async move { test_source_health(&client, &s).await }
        });
        results.extend(futures_util::future::join_all(futs).await);
    }

    {
        let mut s = state.store.write().await;
        let now = chrono::Utc::now().timestamp_millis();
        for res in &results {
            if let Some(src) = s.sources.iter_mut().find(|x| x.id == res.source_id) {
                src.last_ok = Some(res.ok);
                src.last_latency_ms = Some(res.latency_ms);
                src.last_checked_ms = Some(now);
                src.last_message = Some(res.message.clone());
            }
        }
    }
    let _ = state.persist().await;
    results
}

#[tauri::command]
async fn test_all_sources(
    state: State<'_, Arc<AppState>>,
) -> Result<Vec<SourceHealthResult>, String> {
    Ok(test_sources_inner(state.inner(), None).await)
}

#[tauri::command]
async fn search_sources_for_anime(
    state: State<'_, Arc<AppState>>,
    keyword: String,
) -> Result<Vec<SourceSearchRoad>, String> {
    let sources = {
        let store = state.store.read().await;
        select_top_enabled_sources(&store.sources, 16)
    };
    let futs = sources.into_iter().map(|src| {
        let client = state.http_client.clone();
        let kw = keyword.clone();
        async move { resolve_source_roads(&client, &src, &kw).await }
    });
    let nested = futures_util::future::join_all(futs).await;
    let mut out = Vec::new();
    for mut roads in nested {
        out.append(&mut roads);
    }
    Ok(out)
}

pub(crate) async fn search_sources_grouped_inner(
    state: &Arc<AppState>,
    keyword: String,
    source_id: Option<String>,
) -> Vec<SourceSearchGroup> {
    let sources: Vec<VideoSource> = {
        let store = state.store.read().await;
        if let Some(sid) = source_id.as_deref().filter(|s| !s.is_empty()) {
            store
                .sources
                .iter()
                .filter(|s| s.id == sid)
                .cloned()
                .collect()
        } else {
            select_top_enabled_sources(&store.sources, 16)
        }
    };
    let futs = sources.into_iter().enumerate().map(|(idx, src)| {
        let client = state.http_client.clone();
        let kw = keyword.clone();
        async move { (idx, search_single_source_grouped(&client, &src, &kw).await) }
    });
    let mut ranked = futures_util::future::join_all(futs).await;
    ranked.sort_by(|(idx_a, a), (idx_b, b)| {
        let rank = |s: &str| match s {
            "success" => 0,
            "captcha" => 1,
            "no_result" => 2,
            _ => 3,
        };
        rank(&a.status)
            .cmp(&rank(&b.status))
            .then_with(|| idx_a.cmp(idx_b))
            .then_with(|| a.source_name.cmp(&b.source_name))
    });
    ranked.into_iter().map(|(_, g)| g).collect()
}

#[tauri::command]
async fn search_sources_grouped(
    state: State<'_, Arc<AppState>>,
    keyword: String,
    source_id: Option<String>,
) -> Result<Vec<SourceSearchGroup>, String> {
    Ok(search_sources_grouped_inner(state.inner(), keyword, source_id).await)
}

#[tauri::command]
async fn resolve_stream_url(
    state: State<'_, Arc<AppState>>,
    source_id: String,
    raw_ref: String,
) -> Result<String, String> {
    let src = state
        .store
        .read()
        .await
        .sources
        .iter()
        .find(|s| s.id == source_id)
        .cloned()
        .ok_or_else(|| "Source not found".to_string())?;
    resolve_verified_play_url(&state.http_client, &src, &raw_ref)
        .await
        .map(|(url, _ms)| url)
}

#[tauri::command]
async fn plan_playback(
    app: tauri::AppHandle,
    state: State<'_, Arc<AppState>>,
    request: PlaybackPlanRequest,
) -> Result<PlaybackPlan, String> {
    let res_dir = app.path().resource_dir().ok();
    let shader_dir = res_dir.map(|d| AppState::shader_dir(Some(&d)));
    resolve_playback_plan(&state, request, shader_dir.as_ref()).await
}

#[tauri::command]
async fn stop_sr_session(
    state: State<'_, Arc<AppState>>,
    session_id: String,
    sr_host: String,
) -> Result<(), String> {
    if session_id.is_empty() {
        return Ok(());
    }
    #[cfg(not(target_os = "android"))]
    {
        let port = state.store.read().await.config.lan_port;
        let local = AppState::local_lan_base_url(port);
        if sr_host.is_empty() || sr_host == local {
            state.sr_manager.stop_session(&session_id).await;
            return Ok(());
        }
    }
    if !sr_host.is_empty() {
        let _ = state
            .http_client
            .delete(format!("{}/api/sr/{session_id}", sr_host.trim_end_matches('/')))
            .send()
            .await;
    }
    Ok(())
}

#[tauri::command]
async fn list_favorites(state: State<'_, Arc<AppState>>) -> Result<Vec<FavoriteItem>, String> {
    Ok(state.store.read().await.favorites.clone())
}

#[tauri::command]
async fn toggle_favorite(
    state: State<'_, Arc<AppState>>,
    item: FavoriteItem,
) -> Result<bool, String> {
    let added;
    {
        let mut s = state.store.write().await;
        if let Some(pos) = s.favorites.iter().position(|f| f.subject_id == item.subject_id) {
            s.favorites.remove(pos);
            added = false;
        } else {
            s.favorites.insert(0, item);
            added = true;
        }
    }
    state.persist().await?;
    Ok(added)
}

#[tauri::command]
async fn list_history(state: State<'_, Arc<AppState>>) -> Result<Vec<HistoryItem>, String> {
    Ok(state.store.read().await.history.clone())
}

#[tauri::command]
async fn save_history(state: State<'_, Arc<AppState>>, item: HistoryItem) -> Result<(), String> {
    {
        let mut s = state.store.write().await;
        s.history.retain(|h| h.subject_id != item.subject_id);
        s.history.insert(0, item);
        s.history.truncate(60);
    }
    state.persist().await
}

#[tauri::command]
async fn list_all_downloads(state: State<'_, Arc<AppState>>) -> Result<Vec<DownloadRecord>, String> {
    let mut all = state.store.read().await.downloads.clone();
    let peer_urls: Vec<String> = {
        let peers = state.peers.read().await;
        let cfg = &state.store.read().await.config;
        let mut urls: Vec<String> = peers
            .values()
            .filter(|p| p.online)
            .map(|p| p.base_url.clone())
            .collect();
        if !cfg.peer_pc_url.is_empty() && !urls.contains(&cfg.peer_pc_url) {
            urls.push(cfg.peer_pc_url.clone());
        }
        if !cfg.peer_phone_url.is_empty() && !urls.contains(&cfg.peer_phone_url) {
            urls.push(cfg.peer_phone_url.clone());
        }
        urls
    };
    for u in peer_urls {
        if let Ok(r) = state
            .http_client
            .get(format!("{}/api/downloads", u.trim_end_matches('/')))
            .timeout(std::time::Duration::from_millis(1500))
            .send()
            .await
        {
            if let Ok(list) = r.json::<Vec<DownloadRecord>>().await {
                all.extend(list);
            }
        }
    }
    Ok(all)
}

#[tauri::command]
async fn queue_local_download(
    state: State<'_, Arc<AppState>>,
    request: QueueDownloadRequest,
) -> Result<DownloadRecord, String> {
    enqueue_download(state.inner().clone(), request).await
}

#[tauri::command]
async fn delete_local_download(
    state: State<'_, Arc<AppState>>,
    id: String,
) -> Result<(), String> {
    {
        let mut s = state.store.write().await;
        s.downloads.retain(|d| d.id != id);
    }
    let _ = tokio::fs::remove_dir_all(state.downloads_dir().join(&id)).await;
    state.persist().await
}

#[tauri::command]
async fn discover_roku(state: State<'_, Arc<AppState>>) -> Result<Vec<RokuDevice>, String> {
    Ok(roku::discover_roku_devices(&state.http_client).await)
}

#[tauri::command]
async fn cast_to_roku(
    state: State<'_, Arc<AppState>>,
    payload: RokuPlayPayload,
) -> Result<RokuCastResult, String> {
    let cfg = state.store.read().await.config.clone();
    let res = roku::wake_and_play(
        &state.http_client,
        &cfg.saved_roku_ip,
        &cfg.saved_roku_mac,
        &payload,
    )
    .await;
    if res.ok && !res.used_ip.is_empty() && res.used_ip != cfg.saved_roku_ip {
        let mut s = state.store.write().await;
        s.config.saved_roku_ip = res.used_ip.clone();
        drop(s);
        let _ = state.persist().await;
    }
    Ok(res)
}

#[tauri::command]
async fn roku_keypress(
    state: State<'_, Arc<AppState>>,
    ip: String,
    key: String,
) -> Result<(), String> {
    roku::send_keypress(&state.http_client, &ip, &key).await
}

#[tauri::command]
async fn roku_send_text(
    state: State<'_, Arc<AppState>>,
    ip: String,
    text: String,
) -> Result<(), String> {
    roku::send_text(&state.http_client, &ip, &text).await
}

#[tauri::command]
async fn roku_sync_config(state: State<'_, Arc<AppState>>, ip: String) -> Result<(), String> {
    let store = state.store.read().await.clone();
    let my_base = AppState::local_lan_base_url(store.config.lan_port);
    let (pc_url, phone_url) = match store.config.role {
        state::DeviceRole::Pc => (my_base, store.config.peer_phone_url.clone()),
        state::DeviceRole::Phone => (store.config.peer_pc_url.clone(), my_base),
    };
    let params = [
        ("pcUrl", pc_url),
        ("phoneUrl", phone_url),
        ("bgmToken", store.config.bgm_token),
        ("dandanAppId", store.config.dandan_app_id),
        ("dandanAppSecret", store.config.dandan_app_secret),
        ("lang", store.config.lang),
    ];
    roku::sync_config_to_roku(&state.http_client, &ip, &params).await
}

#[tauri::command]
async fn roku_deploy_channel(
    state: State<'_, Arc<AppState>>,
    ip: String,
    password: String,
    channel_dir: Option<String>,
) -> Result<String, String> {
    #[cfg(target_os = "android")]
    {
        let _ = (state, ip, password, channel_dir);
        return Err("Channel sideloading is supported from the Windows Desktop app or scripts/deploy-roku.ps1".to_string());
    }
    #[cfg(not(target_os = "android"))]
    {
        let dir = channel_dir
            .map(std::path::PathBuf::from)
            .unwrap_or_else(|| {
                let mut candidates = vec![
                    std::path::PathBuf::from("../roku-channel"),
                    std::path::PathBuf::from("roku-channel"),
                    std::path::PathBuf::from(r"d:\TV_app\roku-channel"),
                ];
                if let Ok(exe) = std::env::current_exe() {
                    if let Some(p) = exe.parent() {
                        candidates.insert(0, p.join("roku-channel"));
                    }
                }
                candidates
                    .into_iter()
                    .find(|c| c.join("manifest").exists())
                    .unwrap_or_else(|| std::path::PathBuf::from("../roku-channel"))
            });
        if !dir.join("manifest").exists() {
            return Err(format!("Could not find roku-channel/manifest at {}", dir.display()));
        }
        let zip_bytes = roku::pack_roku_channel_zip(&dir)?;
        roku::deploy_roku_zip(&state.http_client, &ip, "rokudev", &password, zip_bytes).await
    }
}

#[cfg_attr(mobile, tauri::mobile_entry_point)]
pub fn run() {
    let _ = tracing_subscriber::fmt::try_init();

    let app = tauri::Builder::default()
        .setup(|app| {
            let data_dir = app
                .path()
                .app_data_dir()
                .unwrap_or_else(|_| std::env::temp_dir().join("izuko-companion"));
            let state = Arc::new(AppState::load_or_init(data_dir));

            let (port, needs_sync) = {
                let st = state.store.blocking_read();
                let six_hours_ago = chrono::Utc::now() - chrono::Duration::hours(6);
                let stale = st.config.auto_update_sources
                    && st.subscriptions.iter().filter(|s| s.enabled).any(|s| {
                        s.last_updated
                            .as_deref()
                            .and_then(|ts| chrono::DateTime::parse_from_rfc3339(ts).ok())
                            .map(|dt| dt.with_timezone(&chrono::Utc) < six_hours_ago)
                            .unwrap_or(true)
                    });
                (st.config.lan_port, st.sources.is_empty() || stale)
            };

            // Start Axum LAN HTTP server + UDP :19801 peer beacon on Tauri's async runtime
            let srv_state = state.clone();
            let handle = app.handle().clone();
            tauri::async_runtime::spawn(async move {
                server::start_lan_server(srv_state.clone(), port);
                server::beacon::spawn_peer_beacon(srv_state.clone(), handle.clone());

                if needs_sync {
                    let sync_state = srv_state.clone();
                    let emit_handle = handle.clone();
                    tokio::spawn(async move {
                        if let Ok(count) = sync_subscriptions_inner(&sync_state).await {
                            let _ = emit_handle.emit("sources-updated", count);
                        }
                    });
                }

                // Periodic GitHub auto-update every 6 hours while auto_update_sources is enabled
                {
                    let auto_state = srv_state.clone();
                    let emit_handle = handle.clone();
                    tokio::spawn(async move {
                        loop {
                            tokio::time::sleep(std::time::Duration::from_secs(6 * 3600)).await;
                            let enabled = auto_state.store.read().await.config.auto_update_sources;
                            if enabled {
                                if let Ok(count) = sync_subscriptions_inner(&auto_state).await {
                                    let _ = emit_handle.emit("sources-updated", count);
                                }
                            }
                        }
                    });
                }

                #[cfg(not(target_os = "android"))]
                {
                    let sr_state = srv_state.clone();
                    tokio::spawn(async move {
                        loop {
                            tokio::time::sleep(std::time::Duration::from_secs(20)).await;
                            sr_state.sr_manager.reap_stale_sessions().await;
                        }
                    });
                }
            });

            app.manage(state);
            Ok(())
        })
        .on_window_event(|window, event| {
            #[cfg(not(target_os = "android"))]
            if matches!(
                event,
                tauri::WindowEvent::CloseRequested { .. } | tauri::WindowEvent::Destroyed
            ) {
                if let Some(st) = window.try_state::<Arc<AppState>>() {
                    st.sr_manager.stop_all_sessions_blocking();
                }
            }
            #[cfg(target_os = "android")]
            let _ = (window, event);
        })
        .invoke_handler(tauri::generate_handler![
            get_config,
            save_config,
            get_lan_info,
            get_sr_capabilities,
            fetch_trending,
            fetch_by_tag,
            fetch_calendar,
            search_bangumi,
            fetch_subject_detail,
            fetch_subject_characters,
            fetch_danmaku,
            list_sources,
            save_source,
            delete_source,
            import_kazumi_rule,
            list_subscriptions,
            add_subscription,
            delete_subscription,
            update_all_subscriptions,
            test_all_sources,
            search_sources_for_anime,
            search_sources_grouped,
            resolve_stream_url,
            plan_playback,
            stop_sr_session,
            list_favorites,
            toggle_favorite,
            list_history,
            save_history,
            list_all_downloads,
            queue_local_download,
            delete_local_download,
            discover_roku,
            cast_to_roku,
            roku_keypress,
            roku_send_text,
            roku_sync_config,
            roku_deploy_channel,
        ])
        .build(tauri::generate_context!())
        .expect("error while building Izuko Companion");

    app.run(|app_handle, event| {
        #[cfg(not(target_os = "android"))]
        if matches!(
            event,
            tauri::RunEvent::Exit | tauri::RunEvent::ExitRequested { .. }
        ) {
            if let Some(st) = app_handle.try_state::<Arc<AppState>>() {
                st.sr_manager.stop_all_sessions_blocking();
            }
        }
        #[cfg(target_os = "android")]
        let _ = (app_handle, event);
    });
}
