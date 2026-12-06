pub mod beacon;

use crate::downloads::{enqueue_download, QueueDownloadRequest};
use crate::sources::engine::{resolve_source_roads, resolve_verified_play_url, ResolvedStream};
use crate::sr::StartSrRequest;
use crate::state::{
    AppState, DeviceRole, DownloadRecord, PeerDownloadIndexItem, PeerInfo, PersistentStore,
};
use axum::body::Body;
use axum::extract::{Path, State};
use axum::http::{header, HeaderMap, StatusCode};
use axum::response::{IntoResponse, Response};
use axum::routing::{delete, get, post};
use axum::{Json, Router};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use tokio::io::{AsyncReadExt, AsyncSeekExt};
use tower_http::cors::CorsLayer;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HealthResponse {
    pub device_id: String,
    pub device_name: String,
    pub role: String,
    pub version: String,
    pub capabilities: HealthCapabilities,
    pub lan_base_url: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HealthCapabilities {
    pub super_res: bool,
    pub ffmpeg_available: bool,
    pub gpu_encoder: String,
    pub libplacebo_available: bool,
    pub downloads: bool,
    #[serde(default)]
    pub rocm_available: bool,
    #[serde(default)]
    pub selected_gpu_name: String,
    #[serde(default)]
    pub selected_gpu_vram_mb: u64,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ResolveSourcesRequest {
    pub subject_id: i64,
    pub keyword: String,
    pub episode_number: i32,
    #[serde(default)]
    pub original_title: String,
    #[serde(default)]
    pub preferred_source_id: String,
    #[serde(default)]
    pub raw_ref: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ResolveOneRequest {
    pub source_id: String,
    pub raw_ref: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ResolveOneResponse {
    pub ok: bool,
    pub stream_url: String,
    pub stream_format: String,
    pub error: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ResolveSourcesResponse {
    pub streams: Vec<ResolvedStream>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DownloadIndexResponse {
    pub device_id: String,
    pub device_name: String,
    pub role: String,
    pub items: Vec<PeerDownloadIndexItem>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PlaybackPlanRequest {
    pub subject_id: i64,
    pub episode_number: i32,
    pub online_stream_url: String,
    #[serde(default)]
    pub headers: HashMap<String, String>,
    pub target: String, // "self" | "roku"
    pub prefer_sr: bool,
    #[serde(default)]
    pub sr_preset: Option<String>,
    #[serde(default)]
    pub sr_target_height: Option<u32>,
    #[serde(default)]
    pub skip_phone_prompt: bool,
    #[serde(default)]
    pub resume_sec: i32,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PlaybackPlan {
    pub status: String, // "ready" | "phone_offline_has_download"
    pub stream_url: String,
    pub fallback_stream_url: String,
    pub stream_format: String,
    pub origin: String, // "pc_download" | "phone_download" | "pc_sr" | "phone_pc_sr" | "online"
    pub sr_session_id: String,
    pub sr_host: String,
    pub note: String,
}

pub fn start_lan_server(state: Arc<AppState>, port: u16) {
    tokio::spawn(async move {
        #[cfg_attr(target_os = "android", allow(unused_mut))]
        let mut app = Router::new()
            .route("/demo", get(serve_debug_demo))
            .route("/api/health", get(api_health))
            .route("/api/downloads", get(api_list_downloads).post(api_queue_download))
            .route("/api/downloads/:id", delete(api_delete_download))
            .route("/api/downloads/index", get(api_download_index))
            .route("/api/downloads/index/sync", post(api_sync_download_index))
            .route("/api/sources", get(api_list_sources))
            .route("/api/sources/sync", post(api_sync_sources))
            .route("/api/sources/test", post(api_test_sources))
            .route("/api/sources/search-grouped", post(api_search_sources_grouped))
            .route("/api/sources/resolve", post(api_resolve_sources))
            .route("/api/sources/resolve-one", post(api_resolve_one))
            .route("/media/:id/:file", get(serve_media_file));

        #[cfg(not(target_os = "android"))]
        {
            app = app
                .route("/api/sr/start", post(api_sr_start))
                .route("/api/sr/heartbeat/:id", post(api_sr_heartbeat))
                .route("/api/sr/:id", delete(api_sr_stop))
                .route("/sr/:id/:file", get(serve_sr_file));
        }

        let app = app.layer(CorsLayer::permissive()).with_state(state);
        let addr = format!("0.0.0.0:{port}");
        if let Ok(listener) = tokio::net::TcpListener::bind(&addr).await {
            let _ = axum::serve(listener, app).await;
        }
    });
}

async fn api_health(State(state): State<Arc<AppState>>) -> Json<HealthResponse> {
    let cfg = state.store.read().await.config.clone();
    let sr_caps = crate::sr::probe_capabilities().await;
    let role_str = match cfg.role {
        DeviceRole::Pc => "pc",
        DeviceRole::Phone => "phone",
    };
    Json(HealthResponse {
        device_id: cfg.device_id,
        device_name: cfg.device_name,
        role: role_str.to_string(),
        version: "1.0.0".to_string(),
        capabilities: HealthCapabilities {
            super_res: sr_caps.supported_on_this_device && sr_caps.ffmpeg_available && cfg.sr_enabled,
            ffmpeg_available: sr_caps.ffmpeg_available,
            gpu_encoder: sr_caps.gpu_encoder,
            libplacebo_available: sr_caps.libplacebo_available,
            downloads: true,
            rocm_available: sr_caps.rocm_available,
            selected_gpu_name: sr_caps
                .selected_gpu
                .as_ref()
                .map(|g| g.name.clone())
                .unwrap_or_default(),
            selected_gpu_vram_mb: sr_caps
                .selected_gpu
                .as_ref()
                .map(|g| g.vram_mb)
                .unwrap_or(0),
        },
        lan_base_url: AppState::local_lan_base_url(cfg.lan_port),
    })
}

async fn api_list_downloads(State(state): State<Arc<AppState>>) -> Json<Vec<DownloadRecord>> {
    let list = state.store.read().await.downloads.clone();
    Json(list)
}

async fn api_queue_download(
    State(state): State<Arc<AppState>>,
    Json(req): Json<QueueDownloadRequest>,
) -> Result<Json<DownloadRecord>, (StatusCode, String)> {
    enqueue_download(state, req)
        .await
        .map(Json)
        .map_err(|e| (StatusCode::BAD_REQUEST, e))
}

async fn api_delete_download(
    State(state): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> StatusCode {
    {
        let mut store = state.store.write().await;
        store.downloads.retain(|d| d.id != id);
    }
    let _ = tokio::fs::remove_dir_all(state.downloads_dir().join(&id)).await;
    let _ = state.persist().await;
    StatusCode::NO_CONTENT
}

async fn api_download_index(State(state): State<Arc<AppState>>) -> Json<DownloadIndexResponse> {
    let store = state.store.read().await;
    let role_str = match store.config.role {
        DeviceRole::Pc => "pc",
        DeviceRole::Phone => "phone",
    };
    let items = store
        .downloads
        .iter()
        .filter(|d| d.status == "completed")
        .map(|d| PeerDownloadIndexItem {
            subject_id: d.subject_id,
            episode_number: d.episode_number,
            anime_title: d.anime_title.clone(),
            episode_title: d.episode_title.clone(),
            device_id: store.config.device_id.clone(),
            device_name: store.config.device_name.clone(),
            device_role: role_str.to_string(),
            updated_at: d.updated_at.clone(),
        })
        .collect();
    Json(DownloadIndexResponse {
        device_id: store.config.device_id.clone(),
        device_name: store.config.device_name.clone(),
        role: role_str.to_string(),
        items,
    })
}

async fn api_sync_download_index(
    State(state): State<Arc<AppState>>,
    Json(payload): Json<DownloadIndexResponse>,
) -> StatusCode {
    {
        let mut store = state.store.write().await;
        for item in payload.items {
            store.peer_index.retain(|x| {
                !(x.device_id == item.device_id
                    && x.subject_id == item.subject_id
                    && x.episode_number == item.episode_number)
            });
            store.peer_index.push(item);
        }
    }
    let _ = state.persist().await;
    StatusCode::OK
}

async fn serve_debug_demo() -> Response {
    (
        StatusCode::OK,
        [(header::CONTENT_TYPE, "text/html; charset=utf-8")],
        include_str!("../../../../docs/ui-debug-demo.html"),
    )
        .into_response()
}

#[derive(Debug, Clone, Deserialize)]
#[serde(rename_all = "camelCase")]
struct SearchGroupedRequest {
    keyword: String,
    #[serde(default)]
    source_id: Option<String>,
}

async fn api_list_sources(State(state): State<Arc<AppState>>) -> Json<Vec<crate::state::VideoSource>> {
    let sources = state.store.read().await.sources.clone();
    Json(sources)
}

async fn api_sync_sources(State(state): State<Arc<AppState>>) -> Json<serde_json::Value> {
    match crate::sync_subscriptions_inner(&state).await {
        Ok(synced) => Json(serde_json::json!({ "synced": synced })),
        Err(e) => Json(serde_json::json!({ "synced": 0, "error": e })),
    }
}

async fn api_test_sources(
    State(state): State<Arc<AppState>>,
) -> Json<Vec<crate::sources::engine::SourceHealthResult>> {
    Json(crate::test_sources_inner(&state, Some(10)).await)
}

async fn api_search_sources_grouped(
    State(state): State<Arc<AppState>>,
    Json(req): Json<SearchGroupedRequest>,
) -> Json<Vec<crate::sources::engine::SourceSearchGroup>> {
    Json(crate::search_sources_grouped_inner(&state, req.keyword, req.source_id).await)
}

async fn api_resolve_one(
    State(state): State<Arc<AppState>>,
    Json(req): Json<ResolveOneRequest>,
) -> Json<ResolveOneResponse> {
    let src_opt = {
        let store = state.store.read().await;
        store.sources.iter().find(|s| s.id == req.source_id).cloned()
    };
    let Some(src) = src_opt else {
        return Json(ResolveOneResponse {
            ok: false,
            stream_url: String::new(),
            stream_format: String::new(),
            error: "Source not found on Companion".to_string(),
        });
    };
    match resolve_verified_play_url(&state.http_client, &src, &req.raw_ref).await {
        Ok((url, _ms)) => Json(ResolveOneResponse {
            ok: true,
            stream_format: crate::sources::engine::detect_stream_format(&url),
            stream_url: url,
            error: String::new(),
        }),
        Err(e) => Json(ResolveOneResponse {
            ok: false,
            stream_url: String::new(),
            stream_format: String::new(),
            error: e,
        }),
    }
}

async fn api_resolve_sources(
    State(state): State<Arc<AppState>>,
    Json(req): Json<ResolveSourcesRequest>,
) -> Json<ResolveSourcesResponse> {
    let all_sources = {
        let store = state.store.read().await;
        store.sources.clone()
    };

    // Fast path: if Roku picked a specific matched source & raw_ref, resolve it directly first
    if !req.preferred_source_id.is_empty() && !req.raw_ref.is_empty() {
        if let Some(src) = all_sources.iter().find(|s| s.id == req.preferred_source_id) {
            if let Ok((url, _ms)) = resolve_verified_play_url(&state.http_client, src, &req.raw_ref).await {
                return Json(ResolveSourcesResponse {
                    streams: vec![ResolvedStream {
                        source_id: src.id.clone(),
                        source_name: src.name.clone(),
                        road_name: "Selected".to_string(),
                        episode_number: req.episode_number,
                        stream_format: crate::sources::engine::detect_stream_format(&url),
                        stream_url: url,
                        headers: HashMap::new(),
                        origin: "online".to_string(),
                    }],
                });
            }
        }
    }

    let sources = crate::select_top_enabled_sources(&all_sources, 12);
    let futs = sources.into_iter().map(|src| {
        let client = state.http_client.clone();
        let keyword = req.keyword.clone();
        let orig = req.original_title.clone();
        let ep_num = req.episode_number;
        async move {
            let mut found = Vec::new();
            let mut roads = resolve_source_roads(&client, &src, &keyword).await;
            if roads.is_empty() && !orig.is_empty() && orig != keyword {
                roads = resolve_source_roads(&client, &src, &orig).await;
            }
            for r in roads.into_iter().take(2) {
                if let Some(ep) = r
                    .episodes
                    .iter()
                    .find(|e| e.episode_number == ep_num)
                    .or_else(|| r.episodes.get((ep_num.max(1) - 1) as usize))
                {
                    if let Ok((url, _ms)) = resolve_verified_play_url(&client, &src, &ep.raw_ref).await {
                        found.push(ResolvedStream {
                            source_id: src.id.clone(),
                            source_name: format!("{} · {}", src.name, r.road_name),
                            road_name: r.road_name,
                            episode_number: ep_num,
                            stream_format: crate::sources::engine::detect_stream_format(&url),
                            stream_url: url,
                            headers: HashMap::new(),
                            origin: "online".to_string(),
                        });
                    }
                }
            }
            found
        }
    });
    let nested = futures_util::future::join_all(futs).await;
    let streams = nested.into_iter().flatten().collect();
    Json(ResolveSourcesResponse { streams })
}

async fn serve_media_file(
    State(state): State<Arc<AppState>>,
    Path((id, file)): Path<(String, String)>,
    headers: HeaderMap,
) -> Response {
    if id.contains("..") || file.contains("..") || file.contains('/') || file.contains('\\') {
        return StatusCode::BAD_REQUEST.into_response();
    }
    let real_name = if file == "video" { "video.mp4" } else { file.as_str() };
    let path = state.downloads_dir().join(&id).join(real_name);
    serve_file_with_range(path, &headers).await
}

async fn serve_file_with_range(path: PathBuf, headers: &HeaderMap) -> Response {
    let Ok(meta) = tokio::fs::metadata(&path).await else {
        return StatusCode::NOT_FOUND.into_response();
    };
    let file_size = meta.len();
    let mime = match path.extension().and_then(|e| e.to_str()).unwrap_or("") {
        "m3u8" => "application/vnd.apple.mpegurl",
        "ts" => "video/mp2t",
        "mp4" => "video/mp4",
        "mkv" => "video/x-matroska",
        _ => "application/octet-stream",
    };

    if let Some(range_val) = headers.get(header::RANGE).and_then(|v| v.to_str().ok()) {
        if let Some(spec) = range_val.strip_prefix("bytes=") {
            let parts: Vec<&str> = spec.split('-').collect();
            let start = parts[0].parse::<u64>().unwrap_or(0);
            let end = parts
                .get(1)
                .and_then(|s| s.parse::<u64>().ok())
                .unwrap_or_else(|| file_size.saturating_sub(1))
                .min(file_size.saturating_sub(1));
            if start <= end && start < file_size {
                let len = end - start + 1;
                if let Ok(mut f) = tokio::fs::File::open(&path).await {
                    if f.seek(std::io::SeekFrom::Start(start)).await.is_ok() {
                        let mut buf = vec![0u8; len.min(8 * 1024 * 1024) as usize];
                        if let Ok(n) = f.read(&mut buf).await {
                            buf.truncate(n);
                            let actual_end = start + n as u64 - 1;
                            return Response::builder()
                                .status(StatusCode::PARTIAL_CONTENT)
                                .header(header::CONTENT_TYPE, mime)
                                .header(header::ACCEPT_RANGES, "bytes")
                                .header(
                                    header::CONTENT_RANGE,
                                    format!("bytes {start}-{actual_end}/{file_size}"),
                                )
                                .header(header::CONTENT_LENGTH, n)
                                .body(Body::from(buf))
                                .unwrap_or_else(|_| StatusCode::INTERNAL_SERVER_ERROR.into_response());
                        }
                    }
                }
            }
        }
    }

    match tokio::fs::read(&path).await {
        Ok(bytes) => Response::builder()
            .status(StatusCode::OK)
            .header(header::CONTENT_TYPE, mime)
            .header(header::ACCEPT_RANGES, "bytes")
            .header(header::CONTENT_LENGTH, bytes.len())
            .body(Body::from(bytes))
            .unwrap_or_else(|_| StatusCode::INTERNAL_SERVER_ERROR.into_response()),
        Err(_) => StatusCode::NOT_FOUND.into_response(),
    }
}

#[cfg(not(target_os = "android"))]
async fn api_sr_start(
    State(state): State<Arc<AppState>>,
    Json(req): Json<StartSrRequest>,
) -> Result<Json<crate::sr::StartSrResponse>, (StatusCode, String)> {
    let port = state.store.read().await.config.lan_port;
    let lan_base = AppState::local_lan_base_url(port);
    let shader_dir = AppState::shader_dir(None);
    state
        .sr_manager
        .start_session(req, &shader_dir, &lan_base)
        .await
        .map(Json)
        .map_err(|e| (StatusCode::INTERNAL_SERVER_ERROR, e))
}

#[cfg(not(target_os = "android"))]
async fn api_sr_heartbeat(
    State(state): State<Arc<AppState>>,
    Path(id): Path<String>,
) -> Result<Json<crate::sr::HeartbeatResponse>, StatusCode> {
    state
        .sr_manager
        .heartbeat(&id)
        .await
        .map(Json)
        .ok_or(StatusCode::NOT_FOUND)
}

#[cfg(not(target_os = "android"))]
async fn api_sr_stop(State(state): State<Arc<AppState>>, Path(id): Path<String>) -> StatusCode {
    state.sr_manager.stop_session(&id).await;
    StatusCode::NO_CONTENT
}

#[cfg(not(target_os = "android"))]
async fn serve_sr_file(
    State(state): State<Arc<AppState>>,
    Path((id, file)): Path<(String, String)>,
    headers: HeaderMap,
) -> Response {
    if id.contains("..") || file.contains("..") || file.contains('/') || file.contains('\\') {
        return StatusCode::BAD_REQUEST.into_response();
    }
    let path = state.sr_manager.session_dir(&id).join(&file);
    serve_file_with_range(path, &headers).await
}

/// Core Downloaded-First + Offline-Resilient Playback Planner.
pub fn decide_source_from_snapshot(
    store: &PersistentStore,
    peers: &HashMap<String, PeerInfo>,
    peer_downloads: &[DownloadRecord],
    req: &PlaybackPlanRequest,
    local_lan_base: &str,
) -> PlaybackPlan {
    // 1. Check local downloads first
    if let Some(local_dl) = store.downloads.iter().find(|d| {
        d.status == "completed"
            && d.subject_id == req.subject_id
            && d.episode_number == req.episode_number
    }) {
        let local_origin = match store.config.role {
            DeviceRole::Pc => "pc_download",
            DeviceRole::Phone => "phone_download",
        };
        let url = if local_dl.format == "hls" {
            format!("{local_lan_base}/media/{}/index.m3u8", local_dl.id)
        } else {
            format!("{local_lan_base}/media/{}/video", local_dl.id)
        };
        return PlaybackPlan {
            status: "ready".to_string(),
            stream_url: url.clone(),
            fallback_stream_url: if req.online_stream_url.is_empty() {
                url
            } else {
                req.online_stream_url.clone()
            },
            stream_format: local_dl.format.clone(),
            origin: local_origin.to_string(),
            sr_session_id: String::new(),
            sr_host: String::new(),
            note: format!("Using local {} download", local_dl.device_name),
        };
    }

    // 2. Check live peer LAN downloads
    if let Some(peer_dl) = peer_downloads.iter().find(|d| {
        d.status == "completed"
            && d.subject_id == req.subject_id
            && d.episode_number == req.episode_number
    }) {
        let origin = if peer_dl.device_role == "phone" {
            "phone_download"
        } else {
            "pc_download"
        };
        return PlaybackPlan {
            status: "ready".to_string(),
            stream_url: peer_dl.media_url.clone(),
            fallback_stream_url: if req.online_stream_url.is_empty() {
                peer_dl.media_url.clone()
            } else {
                req.online_stream_url.clone()
            },
            stream_format: peer_dl.format.clone(),
            origin: origin.to_string(),
            sr_session_id: String::new(),
            sr_host: String::new(),
            note: format!("Using peer download on {}", peer_dl.device_name),
        };
    }

    // 3. Check cached peer_index for Phone download while Phone is offline
    if !req.skip_phone_prompt {
        let phone_online = peers
            .values()
            .any(|p| p.online && p.role == "phone");
        if !phone_online
            && store.peer_index.iter().any(|idx| {
                idx.device_role == "phone"
                    && idx.subject_id == req.subject_id
                    && idx.episode_number == req.episode_number
            })
        {
            return PlaybackPlan {
                status: "phone_offline_has_download".to_string(),
                stream_url: String::new(),
                fallback_stream_url: req.online_stream_url.clone(),
                stream_format: crate::sources::engine::detect_stream_format(&req.online_stream_url),
                origin: "phone_download".to_string(),
                sr_session_id: String::new(),
                sr_host: String::new(),
                note: "Episode is downloaded on your Phone, which is currently offline.".to_string(),
            };
        }
    }

    // 4. Online fallback
    PlaybackPlan {
        status: "ready".to_string(),
        stream_url: req.online_stream_url.clone(),
        fallback_stream_url: req.online_stream_url.clone(),
        stream_format: crate::sources::engine::detect_stream_format(&req.online_stream_url),
        origin: "online".to_string(),
        sr_session_id: String::new(),
        sr_host: String::new(),
        note: "Direct online source".to_string(),
    }
}

fn format_sr_plan_note(effective_height: u32, sr_res: &crate::sr::StartSrResponse) -> String {
    let mut details = vec![sr_res.preset.clone(), sr_res.encoder.clone()];
    if !sr_res.gpu_name.is_empty() {
        let gpu_label = match sr_res.backend.as_str() {
            "rocm" => format!("{} · ROCm", sr_res.gpu_name),
            "cuda" => format!("{} · CUDA", sr_res.gpu_name),
            "vulkan" => format!("{} · Vulkan", sr_res.gpu_name),
            _ => sr_res.gpu_name.clone(),
        };
        details.push(gpu_label);
    }
    if !sr_res.used_libplacebo {
        details.push("lanczos fallback".to_string());
    }
    format!("Upscaled via PC Anime4K {}p ({})", effective_height, details.join(", "))
}

pub async fn resolve_playback_plan(
    state: &AppState,
    req: PlaybackPlanRequest,
    #[cfg_attr(target_os = "android", allow(unused_variables))] shader_dir: Option<&PathBuf>,
) -> Result<PlaybackPlan, String> {
    let (store_snap, peers_snap, local_base) = {
        let s = state.store.read().await;
        let p = state.peers.read().await;
        let base = AppState::local_lan_base_url(s.config.lan_port);
        (s.clone(), p.clone(), base)
    };

    // Fetch live peer downloads
    let mut peer_urls: Vec<String> = peers_snap
        .values()
        .filter(|p| p.online)
        .map(|p| p.base_url.clone())
        .collect();
    if !store_snap.config.peer_pc_url.is_empty() && !peer_urls.contains(&store_snap.config.peer_pc_url) {
        peer_urls.push(store_snap.config.peer_pc_url.clone());
    }
    if !store_snap.config.peer_phone_url.is_empty() && !peer_urls.contains(&store_snap.config.peer_phone_url) {
        peer_urls.push(store_snap.config.peer_phone_url.clone());
    }

    let mut peer_downloads = Vec::new();
    for purl in peer_urls {
        let endpoint = format!("{}/api/downloads", purl.trim_end_matches('/'));
        if let Ok(resp) = state
            .http_client
            .get(&endpoint)
            .timeout(std::time::Duration::from_millis(1600))
            .send()
            .await
        {
            if let Ok(list) = resp.json::<Vec<DownloadRecord>>().await {
                peer_downloads.extend(list);
            }
        }
    }

    let mut plan =
        decide_source_from_snapshot(&store_snap, &peers_snap, &peer_downloads, &req, &local_base);

    if plan.status != "ready" {
        return Ok(plan);
    }

    if plan.stream_url.is_empty() {
        return Err("No playable stream URL available for this episode.".to_string());
    }

    // Apply PC Anime4K Super-Resolution if requested
    if req.prefer_sr {
        let chosen_preset = req
            .sr_preset
            .clone()
            .filter(|p| !p.trim().is_empty())
            .unwrap_or_else(|| store_snap.config.sr_preset.clone());
        let requested_height = req
            .sr_target_height
            .unwrap_or(store_snap.config.sr_target_height)
            .clamp(720, 2160);
        // Sharp Roku TV is 1080p FHD; cap Roku casts at 1080p while allowing up to 4K on PC/Phone
        let effective_height = if req.target == "roku" {
            requested_height.min(1080)
        } else {
            requested_height
        };
        let start_req = StartSrRequest {
            stream_url: plan.stream_url.clone(),
            fallback_stream_url: plan.fallback_stream_url.clone(),
            headers: req.headers.clone(),
            preset: chosen_preset.clone(),
            target_height: effective_height,
            resume_sec: req.resume_sec,
        };

        #[cfg(not(target_os = "android"))]
        if store_snap.config.role == DeviceRole::Pc {
            let s_dir = shader_dir
                .map(|p| p.as_path().to_path_buf())
                .unwrap_or_else(|| AppState::shader_dir(None));
            match state
                .sr_manager
                .start_session(start_req.clone(), &s_dir, &local_base)
                .await
            {
                Ok(sr_res) => {
                    plan.note = format_sr_plan_note(effective_height, &sr_res);
                    plan.origin = if plan.origin == "phone_download" {
                        "phone_pc_sr".to_string()
                    } else {
                        "pc_sr".to_string()
                    };
                    plan.stream_url = sr_res.hls_url;
                    plan.stream_format = "hls".to_string();
                    plan.sr_session_id = sr_res.session_id;
                    plan.sr_host = local_base;
                    return Ok(plan);
                }
                Err(e) => {
                    plan.note = format!("PC Anime4K fallback: {e}");
                    return Ok(plan);
                }
            }
        }

        // If on Phone (or remote), ask PC peer to upscale!
        let pc_peer_url = peers_snap
            .values()
            .find(|p| p.online && p.role == "pc" && p.super_res)
            .map(|p| p.base_url.clone())
            .or_else(|| {
                if !store_snap.config.peer_pc_url.is_empty() {
                    Some(store_snap.config.peer_pc_url.clone())
                } else {
                    None
                }
            });

        if let Some(pc_url) = pc_peer_url {
            let ep = format!("{}/api/sr/start", pc_url.trim_end_matches('/'));
            match state
                .http_client
                .post(&ep)
                .json(&start_req)
                .timeout(std::time::Duration::from_secs(24))
                .send()
                .await
            {
                Ok(resp) if resp.status().is_success() => {
                    match resp.json::<crate::sr::StartSrResponse>().await {
                        Ok(sr_res) => {
                            plan.note = format_sr_plan_note(effective_height, &sr_res);
                            plan.origin = if plan.origin == "phone_download" {
                                "phone_pc_sr".to_string()
                            } else {
                                "pc_sr".to_string()
                            };
                            plan.stream_url = sr_res.hls_url;
                            plan.stream_format = "hls".to_string();
                            plan.sr_session_id = sr_res.session_id;
                            plan.sr_host = pc_url;
                        }
                        Err(e) => {
                            plan.note = format!("PC Anime4K fallback: invalid SR response ({e})");
                        }
                    }
                }
                Ok(resp) => {
                    let status = resp.status();
                    let body = resp.text().await.unwrap_or_default();
                    let msg = body.trim();
                    plan.note = if msg.is_empty() {
                        format!("PC Anime4K fallback: PC returned HTTP {status}")
                    } else {
                        format!("PC Anime4K fallback: {msg}")
                    };
                }
                Err(e) => {
                    plan.note = format!("PC Anime4K fallback: PC unreachable ({e})");
                }
            }
        } else {
            plan.note = "PC Anime4K fallback: No online PC peer found".to_string();
        }
    }

    Ok(plan)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::state::AppConfig;

    #[test]
    fn downloaded_first_prefers_local_then_peer_then_prompts_phone_offline() {
        let mut store = PersistentStore::default();
        store.config = AppConfig {
            role: DeviceRole::Pc,
            ..Default::default()
        };
        store.peer_index.push(PeerDownloadIndexItem {
            subject_id: 100,
            episode_number: 2,
            anime_title: "Frieren".to_string(),
            episode_title: "EP 2".to_string(),
            device_id: "phone-1".to_string(),
            device_name: "Pixel".to_string(),
            device_role: "phone".to_string(),
            updated_at: "2026-11-30T00:00:00Z".to_string(),
        });

        let peers = HashMap::new();
        let req = PlaybackPlanRequest {
            subject_id: 100,
            episode_number: 2,
            online_stream_url: "https://cdn.example.com/2.m3u8".to_string(),
            headers: HashMap::new(),
            target: "roku".to_string(),
            prefer_sr: true,
            sr_preset: None,
            sr_target_height: Some(1080),
            skip_phone_prompt: false,
            resume_sec: 0,
        };

        // Case 1: Phone offline, known in peer_index -> prompts user
        let plan1 = decide_source_from_snapshot(&store, &peers, &[], &req, "http://192.168.1.50:19800");
        assert_eq!(plan1.status, "phone_offline_has_download");

        // Case 2: User chooses Stream Online Instead
        let mut req_skip = req.clone();
        req_skip.skip_phone_prompt = true;
        let plan2 = decide_source_from_snapshot(&store, &peers, &[], &req_skip, "http://192.168.1.50:19800");
        assert_eq!(plan2.status, "ready");
        assert_eq!(plan2.origin, "online");

        // Case 3: Phone is online with the download -> uses phone_download first!
        let peer_dl = DownloadRecord {
            id: "dl-9".to_string(),
            subject_id: 100,
            anime_title: "Frieren".to_string(),
            episode_number: 2,
            episode_title: "EP 2".to_string(),
            status: "completed".to_string(),
            progress: 1.0,
            format: "mp4".to_string(),
            file_size: 123456,
            local_path: "/data/dl-9/video.mp4".to_string(),
            media_url: "http://192.168.1.77:19800/media/dl-9/video".to_string(),
            device_id: "phone-1".to_string(),
            device_name: "Pixel".to_string(),
            device_role: "phone".to_string(),
            error: None,
            updated_at: "2026-11-30T00:00:00Z".to_string(),
        };
        let plan3 = decide_source_from_snapshot(&store, &peers, &[peer_dl], &req, "http://192.168.1.50:19800");
        assert_eq!(plan3.status, "ready");
        assert_eq!(plan3.origin, "phone_download");
        assert_eq!(plan3.stream_url, "http://192.168.1.77:19800/media/dl-9/video");
    }
}
