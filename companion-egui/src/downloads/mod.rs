use crate::state::{AppState, DownloadRecord};
use futures_util::StreamExt;
use reqwest::header::{HeaderMap, HeaderName, HeaderValue};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::PathBuf;
use std::sync::Arc;
use tokio::io::AsyncWriteExt;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct QueueDownloadRequest {
    pub subject_id: i64,
    pub anime_title: String,
    pub episode_number: i32,
    pub episode_title: String,
    pub stream_url: String,
    #[serde(default)]
    pub headers: HashMap<String, String>,
    #[serde(default)]
    pub source_id: String,
}

fn build_headers(raw: &HashMap<String, String>) -> HeaderMap {
    let mut map = HeaderMap::new();
    for (k, v) in raw {
        if let (Ok(hn), Ok(hv)) = (
            HeaderName::from_bytes(k.as_bytes()),
            HeaderValue::from_str(v),
        ) {
            map.insert(hn, hv);
        }
    }
    map
}

fn resolve_m3u8_url(base_url: &str, line: &str) -> String {
    let l = line.trim();
    if l.starts_with("http://") || l.starts_with("https://") {
        return l.to_string();
    }
    if let Some(pos) = base_url.rfind('/') {
        if l.starts_with('/') {
            if let Some(scheme_end) = base_url.find("://") {
                if let Some(host_end) = base_url[scheme_end + 3..].find('/') {
                    return format!("{}{}", &base_url[..scheme_end + 3 + host_end], l);
                }
            }
        }
        return format!("{}/{}", &base_url[..pos], l);
    }
    l.to_string()
}

pub async fn enqueue_download(
    state: Arc<AppState>,
    req: QueueDownloadRequest,
) -> Result<DownloadRecord, String> {
    let id = format!("dl-{}", uuid::Uuid::new_v4().simple());
    let is_hls = req.stream_url.to_lowercase().contains(".m3u8");
    let format = if is_hls { "hls" } else { "mp4" }.to_string();
    let cfg = state.store.read().await.config.clone();
    let lan_base = AppState::local_lan_base_url(cfg.lan_port);
    let media_url = if is_hls {
        format!("{lan_base}/media/{id}/index.m3u8")
    } else {
        format!("{lan_base}/media/{id}/video")
    };
    let dl_dir = state.downloads_dir().join(&id);
    let _ = tokio::fs::create_dir_all(&dl_dir).await;
    let local_path = if is_hls {
        dl_dir.join("index.m3u8").to_string_lossy().to_string()
    } else {
        dl_dir.join("video.mp4").to_string_lossy().to_string()
    };

    let record = DownloadRecord {
        id: id.clone(),
        subject_id: req.subject_id,
        anime_title: req.anime_title.clone(),
        episode_number: req.episode_number,
        episode_title: req.episode_title.clone(),
        status: "downloading".to_string(),
        progress: 0.0,
        format: format.clone(),
        file_size: 0,
        local_path: local_path.clone(),
        media_url,
        device_id: cfg.device_id.clone(),
        device_name: cfg.device_name.clone(),
        device_role: match cfg.role {
            crate::state::DeviceRole::Pc => "pc".to_string(),
            crate::state::DeviceRole::Phone => "phone".to_string(),
        },
        error: None,
        updated_at: chrono::Utc::now().to_rfc3339(),
    };

    {
        let mut store = state.store.write().await;
        store.downloads.retain(|d| {
            !(d.subject_id == req.subject_id && d.episode_number == req.episode_number)
        });
        store.downloads.insert(0, record.clone());
    }
    let _ = state.persist().await;

    let state_bg = state.clone();
    let rec_id = id.clone();
    let stream_url = req.stream_url.clone();
    let headers = req.headers.clone();
    tokio::spawn(async move {
        let res = if is_hls {
            download_hls(&state_bg, &rec_id, &stream_url, &headers, dl_dir).await
        } else {
            download_mp4(&state_bg, &rec_id, &stream_url, &headers, dl_dir.join("video.mp4")).await
        };
        let mut store = state_bg.store.write().await;
        if let Some(item) = store.downloads.iter_mut().find(|d| d.id == rec_id) {
            match res {
                Ok(total_bytes) => {
                    item.status = "completed".to_string();
                    item.progress = 1.0;
                    item.file_size = total_bytes;
                    item.error = None;
                }
                Err(err) => {
                    item.status = "failed".to_string();
                    item.error = Some(err);
                }
            }
            item.updated_at = chrono::Utc::now().to_rfc3339();
        }
        drop(store);
        let _ = state_bg.persist().await;
    });

    Ok(record)
}

async fn update_progress(state: &AppState, id: &str, progress: f64, bytes: u64) {
    let mut store = state.store.write().await;
    if let Some(item) = store.downloads.iter_mut().find(|d| d.id == id) {
        item.progress = progress.clamp(0.0, 0.99);
        item.file_size = bytes;
        item.updated_at = chrono::Utc::now().to_rfc3339();
    }
}

async fn download_mp4(
    state: &AppState,
    id: &str,
    url: &str,
    headers: &HashMap<String, String>,
    dest_file: PathBuf,
) -> Result<u64, String> {
    let resp = state
        .http_client
        .get(url)
        .headers(build_headers(headers))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    if !resp.status().is_success() {
        return Err(format!("HTTP {}", resp.status()));
    }
    let total = resp.content_length().unwrap_or(0);
    let mut file = tokio::fs::File::create(&dest_file)
        .await
        .map_err(|e| e.to_string())?;
    let mut downloaded: u64 = 0;
    let mut stream = resp.bytes_stream();
    let mut last_tick = std::time::Instant::now();
    while let Some(chunk) = stream.next().await {
        let bytes = chunk.map_err(|e| e.to_string())?;
        file.write_all(&bytes).await.map_err(|e| e.to_string())?;
        downloaded += bytes.len() as u64;
        if last_tick.elapsed().as_millis() >= 600 && total > 0 {
            update_progress(state, id, downloaded as f64 / total as f64, downloaded).await;
            last_tick = std::time::Instant::now();
        }
    }
    file.flush().await.map_err(|e| e.to_string())?;
    Ok(downloaded)
}

async fn fetch_media_playlist(
    client: &reqwest::Client,
    url: &str,
    headers: &HeaderMap,
) -> Result<(String, String), String> {
    let text = client
        .get(url)
        .headers(headers.clone())
        .send()
        .await
        .map_err(|e| e.to_string())?
        .text()
        .await
        .map_err(|e| e.to_string())?;

    // Handle master playlist by picking the highest bandwidth / first variant
    if text.contains("#EXT-X-STREAM-INF") {
        let mut best_url = None;
        let mut next_is_url = false;
        for line in text.lines() {
            let trimmed = line.trim();
            if trimmed.starts_with("#EXT-X-STREAM-INF") {
                next_is_url = true;
                continue;
            }
            if next_is_url && !trimmed.is_empty() && !trimmed.starts_with('#') {
                best_url = Some(resolve_m3u8_url(url, trimmed));
                break;
            }
        }
        if let Some(sub) = best_url {
            let sub_text = client
                .get(&sub)
                .headers(headers.clone())
                .send()
                .await
                .map_err(|e| e.to_string())?
                .text()
                .await
                .map_err(|e| e.to_string())?;
            return Ok((sub, sub_text));
        }
    }
    Ok((url.to_string(), text))
}

async fn download_hls(
    state: &AppState,
    id: &str,
    url: &str,
    raw_headers: &HashMap<String, String>,
    dest_dir: PathBuf,
) -> Result<u64, String> {
    let headers = build_headers(raw_headers);
    let (playlist_url, playlist_txt) =
        fetch_media_playlist(&state.http_client, url, &headers).await?;

    let mut rewritten = Vec::new();
    let mut segments: Vec<(String, String)> = Vec::new();
    let mut seg_idx = 0usize;

    for line in playlist_txt.lines() {
        let trimmed = line.trim();
        if trimmed.is_empty() {
            continue;
        }
        if trimmed.starts_with('#') {
            rewritten.push(trimmed.to_string());
        } else {
            let abs = resolve_m3u8_url(&playlist_url, trimmed);
            let local_name = format!("seg_{seg_idx:05}.ts");
            seg_idx += 1;
            segments.push((abs, local_name.clone()));
            rewritten.push(local_name);
        }
    }

    if segments.is_empty() {
        return Err("HLS playlist had no downloadable segments".to_string());
    }

    let total_segs = segments.len();
    let mut total_bytes = 0u64;

    // Download segments in batches of 4
    let mut idx = 0usize;
    for chunk in segments.chunks(4) {
        let mut futs = Vec::new();
        for (seg_url, local_name) in chunk {
            let client = state.http_client.clone();
            let hdrs = headers.clone();
            let su = seg_url.clone();
            let path = dest_dir.join(local_name);
            futs.push(async move {
                let bytes = client
                    .get(&su)
                    .headers(hdrs)
                    .send()
                    .await
                    .map_err(|e| e.to_string())?
                    .bytes()
                    .await
                    .map_err(|e| e.to_string())?;
                let len = bytes.len() as u64;
                tokio::fs::write(path, &bytes)
                    .await
                    .map_err(|e| e.to_string())?;
                Ok::<u64, String>(len)
            });
        }
        for res in futures_util::future::join_all(futs).await {
            total_bytes += res?;
            idx += 1;
        }
        update_progress(state, id, idx as f64 / total_segs as f64, total_bytes).await;
    }

    let final_m3u8 = rewritten.join("\n") + "\n";
    tokio::fs::write(dest_dir.join("index.m3u8"), final_m3u8)
        .await
        .map_err(|e| e.to_string())?;

    Ok(total_bytes)
}
