use crate::state::{AppState, DeviceRole, PeerDownloadIndexItem, PeerInfo};
use chrono::Utc;
use serde::{Deserialize, Serialize};
use std::net::UdpSocket;
use std::sync::Arc;
use std::time::Duration;
use tauri::Emitter;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct BeaconPacket {
    pub magic: String,
    pub device_id: String,
    pub device_name: String,
    pub role: String,
    pub http_port: u16,
    pub super_res: bool,
}

pub fn spawn_peer_beacon(state: Arc<AppState>, app_handle: tauri::AppHandle) {
    // Broadcaster loop
    let state_tx = state.clone();
    tokio::spawn(async move {
        loop {
            let (cfg, sr_cap) = {
                let s = state_tx.store.read().await;
                let cfg = s.config.clone();
                let sr = cfg.role == DeviceRole::Pc && cfg.sr_enabled;
                (cfg, sr)
            };

            let pkt = BeaconPacket {
                magic: "IZUKO_PEER_V1".to_string(),
                device_id: cfg.device_id.clone(),
                device_name: cfg.device_name.clone(),
                role: match cfg.role {
                    DeviceRole::Pc => "pc".to_string(),
                    DeviceRole::Phone => "phone".to_string(),
                },
                http_port: cfg.lan_port,
                super_res: sr_cap,
            };

            if let Ok(bytes) = serde_json::to_vec(&pkt) {
                let _ = tokio::task::spawn_blocking(move || {
                    if let Ok(sock) = UdpSocket::bind("0.0.0.0:0") {
                        let _ = sock.set_broadcast(true);
                        let _ = sock.send_to(&bytes, "255.255.255.255:19801");
                    }
                })
                .await;
            }

            // Expire peers not seen for > 35s
            let mut changed = false;
            {
                let mut peers = state_tx.peers.write().await;
                let now = Utc::now();
                for p in peers.values_mut() {
                    if p.online && (now - p.last_seen).num_seconds() > 35 {
                        p.online = false;
                        changed = true;
                    }
                }
            }
            if changed {
                let _ = app_handle.emit("peer-status-changed", ());
            }

            tokio::time::sleep(Duration::from_secs(10)).await;
        }
    });

    // Listener loop
    let state_rx = state.clone();
    tokio::spawn(async move {
        let Ok(sock) = UdpSocket::bind("0.0.0.0:19801") else {
            return;
        };
        let _ = sock.set_nonblocking(true);
        let Ok(async_sock) = tokio::net::UdpSocket::from_std(sock) else {
            return;
        };

        let mut buf = [0u8; 2048];
        loop {
            let Ok((len, src_addr)) = async_sock.recv_from(&mut buf).await else {
                tokio::time::sleep(Duration::from_millis(200)).await;
                continue;
            };
            // Fast active discovery response for Roku / mobile LAN probes
            if buf[..len].starts_with(b"IZUKO_DISCOVER_V1") {
                let (cfg, sr_cap) = {
                    let s = state_rx.store.read().await;
                    let cfg = s.config.clone();
                    let sr = cfg.role == DeviceRole::Pc && cfg.sr_enabled;
                    (cfg, sr)
                };
                let reply_pkt = BeaconPacket {
                    magic: "IZUKO_PEER_V1".to_string(),
                    device_id: cfg.device_id,
                    device_name: cfg.device_name,
                    role: match cfg.role {
                        DeviceRole::Pc => "pc".to_string(),
                        DeviceRole::Phone => "phone".to_string(),
                    },
                    http_port: cfg.lan_port,
                    super_res: sr_cap,
                };
                if let Ok(bytes) = serde_json::to_vec(&reply_pkt) {
                    let _ = async_sock.send_to(&bytes, src_addr).await;
                }
                continue;
            }
            let Ok(pkt) = serde_json::from_slice::<BeaconPacket>(&buf[..len]) else {
                continue;
            };
            if pkt.magic != "IZUKO_PEER_V1" {
                continue;
            }
            let my_id = state_rx.store.read().await.config.device_id.clone();
            if pkt.device_id == my_id {
                continue;
            }

            let base_url = format!("http://{}:{}", src_addr.ip(), pkt.http_port);
            let became_online = {
                let mut peers = state_rx.peers.write().await;
                let was_online = peers.get(&pkt.device_id).map(|p| p.online).unwrap_or(false);
                peers.insert(
                    pkt.device_id.clone(),
                    PeerInfo {
                        device_id: pkt.device_id.clone(),
                        device_name: pkt.device_name.clone(),
                        role: pkt.role.clone(),
                        base_url: base_url.clone(),
                        super_res: pkt.super_res,
                        online: true,
                        last_seen: Utc::now(),
                    },
                );
                !was_online
            };

            // Auto-heal DHCP IP changes in config
            {
                let mut store = state_rx.store.write().await;
                if pkt.role == "pc" && store.config.peer_pc_url != base_url {
                    store.config.peer_pc_url = base_url.clone();
                } else if pkt.role == "phone" && store.config.peer_phone_url != base_url {
                    store.config.peer_phone_url = base_url.clone();
                }
            }

            if became_online {
                // Exchange download metadata index
                let st = state_rx.clone();
                let peer_url = base_url.clone();
                tokio::spawn(async move {
                    sync_index_with_peer(&st, &peer_url).await;
                });
            }
        }
    });
}

pub async fn sync_index_with_peer(state: &AppState, peer_base_url: &str) {
    let url = format!("{}/api/downloads/index", peer_base_url.trim_end_matches('/'));
    let Ok(resp) = state
        .http_client
        .get(&url)
        .timeout(Duration::from_secs(3))
        .send()
        .await
    else {
        return;
    };
    #[derive(Deserialize)]
    struct IndexResp {
        items: Vec<PeerDownloadIndexItem>,
    }
    let Ok(parsed) = resp.json::<IndexResp>().await else {
        return;
    };
    {
        let mut store = state.store.write().await;
        for item in parsed.items {
            store.peer_index.retain(|x| {
                !(x.device_id == item.device_id
                    && x.subject_id == item.subject_id
                    && x.episode_number == item.episode_number)
            });
            store.peer_index.push(item);
        }
    }
    let _ = state.persist().await;
}
