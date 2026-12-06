use chrono::{DateTime, Utc};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::{Path, PathBuf};
use std::sync::Arc;
use tokio::sync::RwLock;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "lowercase")]
pub enum DeviceRole {
    Pc,
    Phone,
}

impl Default for DeviceRole {
    fn default() -> Self {
        #[cfg(target_os = "android")]
        {
            DeviceRole::Phone
        }
        #[cfg(not(target_os = "android"))]
        {
            DeviceRole::Pc
        }
    }
}

fn default_sr_target_height() -> u32 {
    1080
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AppConfig {
    pub lang: String,
    pub device_id: String,
    pub device_name: String,
    pub role: DeviceRole,
    pub lan_port: u16,
    pub bgm_token: String,
    pub dandan_app_id: String,
    pub dandan_app_secret: String,
    pub saved_roku_ip: String,
    pub saved_roku_mac: String,
    pub saved_roku_name: String,
    pub peer_pc_url: String,
    pub peer_phone_url: String,
    pub sr_enabled: bool,
    pub sr_preset: String,
    #[serde(default = "default_sr_target_height")]
    pub sr_target_height: u32,
    pub auto_update_sources: bool,
}

impl Default for AppConfig {
    fn default() -> Self {
        let default_name = if cfg!(target_os = "android") {
            "My Phone".to_string()
        } else {
            "My PC".to_string()
        };
        Self {
            lang: "en".to_string(),
            device_id: uuid::Uuid::new_v4().to_string(),
            device_name: default_name,
            role: DeviceRole::default(),
            lan_port: 19800,
            bgm_token: String::new(),
            dandan_app_id: String::new(),
            dandan_app_secret: String::new(),
            saved_roku_ip: String::new(),
            saved_roku_mac: String::new(),
            saved_roku_name: "Sharp TX-LJ222K".to_string(),
            peer_pc_url: String::new(),
            peer_phone_url: String::new(),
            sr_enabled: true,
            sr_preset: "heavy".to_string(),
            sr_target_height: 1080,
            auto_update_sources: true,
        }
    }
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct VideoSource {
    pub id: String,
    pub name: String,
    pub kind: String, // maccms_json | jellyfin | webdav | kazumi_rule | direct_hls
    pub base_url: String,
    pub enabled: bool,
    pub priority: i32,
    #[serde(default)]
    pub api_key: String,
    #[serde(default)]
    pub username: String,
    #[serde(default)]
    pub password: String,
    #[serde(default)]
    pub subscription_url: String,
    #[serde(default)]
    pub kazumi_rule: Option<serde_json::Value>,
    #[serde(default)]
    pub last_checked_ms: Option<i64>,
    #[serde(default)]
    pub last_latency_ms: Option<u64>,
    #[serde(default)]
    pub last_ok: Option<bool>,
    #[serde(default)]
    pub last_message: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SourceSubscription {
    pub id: String,
    pub name: String,
    pub url: String,
    pub enabled: bool,
    pub last_updated: Option<String>,
    pub source_count: usize,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FavoriteItem {
    pub subject_id: i64,
    pub title: String,
    pub original_title: String,
    pub poster: String,
    pub score: String,
    pub summary: String,
    pub added_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HistoryItem {
    pub subject_id: i64,
    pub title: String,
    pub poster: String,
    pub episode_number: i32,
    pub episode_title: String,
    pub position_sec: i32,
    pub duration_sec: i32,
    pub updated_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DownloadRecord {
    pub id: String,
    pub subject_id: i64,
    pub anime_title: String,
    pub episode_number: i32,
    pub episode_title: String,
    pub status: String, // queued | downloading | completed | failed
    pub progress: f64,
    pub format: String, // mp4 | hls
    pub file_size: u64,
    pub local_path: String,
    pub media_url: String,
    pub device_id: String,
    pub device_name: String,
    pub device_role: String,
    pub error: Option<String>,
    pub updated_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PeerDownloadIndexItem {
    pub subject_id: i64,
    pub episode_number: i32,
    pub anime_title: String,
    pub episode_title: String,
    pub device_id: String,
    pub device_name: String,
    pub device_role: String,
    pub updated_at: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PeerInfo {
    pub device_id: String,
    pub device_name: String,
    pub role: String, // pc | phone
    pub base_url: String,
    pub super_res: bool,
    pub online: bool,
    pub last_seen: DateTime<Utc>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PersistentStore {
    pub config: AppConfig,
    pub sources: Vec<VideoSource>,
    pub subscriptions: Vec<SourceSubscription>,
    #[serde(default)]
    pub dismissed_default_subs: Vec<String>,
    pub favorites: Vec<FavoriteItem>,
    pub history: Vec<HistoryItem>,
    pub downloads: Vec<DownloadRecord>,
    pub peer_index: Vec<PeerDownloadIndexItem>,
}

pub fn default_subscriptions() -> Vec<SourceSubscription> {
    vec![
        SourceSubscription {
            id: "sub-izuko-official".to_string(),
            name: "Izuko Direct Sources (weixianweide/sources)".to_string(),
            url: "https://raw.githubusercontent.com/weixianweide/sources/main/subscription.json"
                .to_string(),
            enabled: true,
            last_updated: None,
            source_count: 0,
        },
        SourceSubscription {
            id: "sub-animeko-creamycake".to_string(),
            name: "Animeko Tiered Subs (creamycake-anime/animeko-subs)".to_string(),
            url: "https://api.github.com/repos/creamycake-anime/animeko-subs/git/trees/main?recursive=1"
                .to_string(),
            enabled: true,
            last_updated: None,
            source_count: 0,
        },
        SourceSubscription {
            id: "sub-animeko-majo".to_string(),
            name: "Animeko Community Online (MajoSissi/animeko-source)".to_string(),
            url: "https://raw.githubusercontent.com/MajoSissi/animeko-source/main/dist/online.json"
                .to_string(),
            enabled: true,
            last_updated: None,
            source_count: 0,
        },
        SourceSubscription {
            id: "sub-kazumi-official".to_string(),
            name: "Kazumi Official Rules (Predidit/KazumiRules)".to_string(),
            url: "https://raw.githubusercontent.com/Predidit/KazumiRules/main/index.json"
                .to_string(),
            enabled: true,
            last_updated: None,
            source_count: 0,
        },
    ]
}

impl Default for PersistentStore {
    fn default() -> Self {
        Self {
            config: AppConfig::default(),
            sources: Vec::new(),
            subscriptions: default_subscriptions(),
            dismissed_default_subs: Vec::new(),
            favorites: Vec::new(),
            history: Vec::new(),
            downloads: Vec::new(),
            peer_index: Vec::new(),
        }
    }
}

pub struct AppState {
    pub data_dir: PathBuf,
    pub store: Arc<RwLock<PersistentStore>>,
    pub peers: Arc<RwLock<HashMap<String, PeerInfo>>>,
    pub http_client: reqwest::Client,
    #[cfg(not(target_os = "android"))]
    pub sr_manager: Arc<crate::sr::SrManager>,
}

impl AppState {
    pub fn load_or_init(data_dir: PathBuf) -> Self {
        let _ = std::fs::create_dir_all(&data_dir);
        let _ = std::fs::create_dir_all(data_dir.join("downloads"));
        let store_path = data_dir.join("store.json");
        let mut store = if store_path.exists() {
            std::fs::read_to_string(&store_path)
                .ok()
                .and_then(|s| serde_json::from_str::<PersistentStore>(&s).ok())
                .unwrap_or_default()
        } else {
            PersistentStore::default()
        };

        // Ensure role matches current OS if fresh
        if store.config.device_id.is_empty() {
            store.config.device_id = uuid::Uuid::new_v4().to_string();
        }
        for def in default_subscriptions() {
            if !store.dismissed_default_subs.contains(&def.id)
                && !store
                    .subscriptions
                    .iter()
                    .any(|s| s.id == def.id || s.url == def.url)
            {
                store.subscriptions.push(def);
            }
        }

        let http_client = reqwest::Client::builder()
            .timeout(std::time::Duration::from_secs(20))
            .user_agent("IzukoCompanion/1.0")
            .build()
            .unwrap_or_else(|_| reqwest::Client::new());

        Self {
            #[cfg(not(target_os = "android"))]
            sr_manager: Arc::new(crate::sr::SrManager::new(data_dir.join("sr_sessions"))),
            data_dir,
            store: Arc::new(RwLock::new(store)),
            peers: Arc::new(RwLock::new(HashMap::new())),
            http_client,
        }
    }

    pub async fn persist(&self) -> Result<(), String> {
        let snapshot = self.store.read().await.clone();
        let json = serde_json::to_string_pretty(&snapshot).map_err(|e| e.to_string())?;
        let path = self.data_dir.join("store.json");
        tokio::fs::write(path, json)
            .await
            .map_err(|e| e.to_string())
    }

    pub fn downloads_dir(&self) -> PathBuf {
        self.data_dir.join("downloads")
    }

    pub fn local_lan_base_url(port: u16) -> String {
        let ip = local_ip_address::local_ip()
            .map(|ip| ip.to_string())
            .unwrap_or_else(|_| "127.0.0.1".to_string());
        format!("http://{ip}:{port}")
    }

    pub fn shader_dir(app_resource_dir: Option<&Path>) -> PathBuf {
        if let Some(res) = app_resource_dir {
            let p = res.join("resources").join("shaders");
            if p.exists() {
                return p;
            }
            let p2 = res.join("shaders");
            if p2.exists() {
                return p2;
            }
        }
        if let Ok(exe) = std::env::current_exe() {
            if let Some(dir) = exe.parent() {
                let p = dir.join("resources").join("shaders");
                if p.exists() {
                    return p;
                }
            }
        }
        let candidates = [
            PathBuf::from("resources/shaders"),
            PathBuf::from("src-tauri/resources/shaders"),
            PathBuf::from("companion-app/src-tauri/resources/shaders"),
            PathBuf::from(r"d:\TV_app\companion-app\src-tauri\resources\shaders"),
        ];
        for c in candidates {
            if c.exists() {
                return c;
            }
        }
        PathBuf::from("src-tauri/resources/shaders")
    }
}
