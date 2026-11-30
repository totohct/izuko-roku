use regex::Regex;
use reqwest::multipart;
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::net::UdpSocket;
use std::time::Duration;

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RokuDevice {
    pub ip: String,
    pub port: u16,
    pub friendly_name: String,
    pub model_name: String,
    pub model_number: String,
    pub serial_number: String,
    pub wifi_mac: String,
    pub ethernet_mac: String,
    pub power_mode: String,
    pub supports_wake_on_wlan: bool,
    pub developer_enabled: bool,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RokuPlayPayload {
    pub subject_id: i64,
    pub episode_number: i32,
    pub title: String,
    pub episode_title: String,
    pub stream_url: String,
    pub fallback_stream_url: String,
    pub stream_format: String,
    pub resume_sec: i32,
    pub danmaku_id: i64,
    pub sr_session_id: String,
    pub sr_host: String,
    pub origin: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct RokuCastResult {
    pub ok: bool,
    pub used_ip: String,
    pub method: String, // input | launch
    pub message: String,
    pub unreachable: bool,
}

pub fn build_wol_magic_packet(mac_str: &str) -> Result<Vec<u8>, String> {
    let hex: String = mac_str
        .chars()
        .filter(|c| c.is_ascii_hexdigit())
        .collect();
    if hex.len() != 12 {
        return Err(format!("Invalid MAC address: {mac_str}"));
    }
    let mut mac = [0u8; 6];
    for i in 0..6 {
        mac[i] = u8::from_str_radix(&hex[i * 2..i * 2 + 2], 16)
            .map_err(|e| format!("MAC parse error: {e}"))?;
    }
    let mut pkt = Vec::with_capacity(102);
    pkt.extend_from_slice(&[0xFF; 6]);
    for _ in 0..16 {
        pkt.extend_from_slice(&mac);
    }
    Ok(pkt)
}

pub fn send_wol(mac_str: &str) -> Result<(), String> {
    let pkt = build_wol_magic_packet(mac_str)?;
    let socket = UdpSocket::bind("0.0.0.0:0").map_err(|e| e.to_string())?;
    socket.set_broadcast(true).map_err(|e| e.to_string())?;
    socket
        .send_to(&pkt, "255.255.255.255:9")
        .map_err(|e| e.to_string())?;
    let _ = socket.send_to(&pkt, "255.255.255.255:7");
    Ok(())
}

pub fn parse_ssdp_locations(raw_response: &str) -> Vec<(String, u16)> {
    let mut out = Vec::new();
    let re = Regex::new(r"(?im)^LOCATION:\s*http://([^:/\r\n]+)(?::(\d+))?").unwrap();
    for cap in re.captures_iter(raw_response) {
        let ip = cap[1].to_string();
        let port = cap
            .get(2)
            .and_then(|m| m.as_str().parse::<u16>().ok())
            .unwrap_or(8060);
        if !out.iter().any(|(x, _)| x == &ip) {
            out.push((ip, port));
        }
    }
    out
}

fn extract_xml_tag(xml: &str, tag: &str) -> String {
    let pattern = format!(r"(?s)<{tag}[^>]*>(.*?)</{tag}>");
    if let Ok(re) = Regex::new(&pattern) {
        if let Some(cap) = re.captures(xml) {
            return cap[1].trim().to_string();
        }
    }
    String::new()
}

pub fn parse_device_info_xml(ip: &str, port: u16, xml: &str) -> RokuDevice {
    let friendly = extract_xml_tag(xml, "friendly-device-name");
    let model_name = extract_xml_tag(xml, "model-name");
    let model_number = extract_xml_tag(xml, "model-number");
    let serial = extract_xml_tag(xml, "serial-number");
    let wifi_mac = extract_xml_tag(xml, "wifi-mac");
    let eth_mac = extract_xml_tag(xml, "ethernet-mac");
    let power_mode = extract_xml_tag(xml, "power-mode");
    let wol_str = extract_xml_tag(xml, "supports-wake-on-wlan");
    let dev_str = extract_xml_tag(xml, "developer-enabled");

    RokuDevice {
        ip: ip.to_string(),
        port,
        friendly_name: if friendly.is_empty() {
            format!("Roku ({ip})")
        } else {
            friendly
        },
        model_name,
        model_number,
        serial_number: serial,
        wifi_mac,
        ethernet_mac: eth_mac,
        power_mode: if power_mode.is_empty() {
            "Unknown".to_string()
        } else {
            power_mode
        },
        supports_wake_on_wlan: wol_str.eq_ignore_ascii_case("true"),
        developer_enabled: dev_str.eq_ignore_ascii_case("true"),
    }
}

pub async fn discover_roku_devices(client: &reqwest::Client) -> Vec<RokuDevice> {
    let endpoints = tokio::task::spawn_blocking(|| {
        let mut found: Vec<(String, u16)> = Vec::new();
        let socket = match UdpSocket::bind("0.0.0.0:0") {
            Ok(s) => s,
            Err(_) => return found,
        };
        let _ = socket.set_read_timeout(Some(Duration::from_millis(1600)));
        let msg = b"M-SEARCH * HTTP/1.1\r\nHost: 239.255.255.250:1900\r\nMan: \"ssdp:discover\"\r\nST: roku:ecp\r\nMX: 2\r\n\r\n";
        let _ = socket.send_to(msg, "239.255.255.250:1900");
        let _ = socket.send_to(msg, "239.255.255.250:1900");

        let start = std::time::Instant::now();
        let mut buf = [0u8; 4096];
        while start.elapsed() < Duration::from_millis(2200) {
            match socket.recv_from(&mut buf) {
                Ok((n, _addr)) => {
                    let txt = String::from_utf8_lossy(&buf[..n]);
                    for item in parse_ssdp_locations(&txt) {
                        if !found.iter().any(|(ip, _)| ip == &item.0) {
                            found.push(item);
                        }
                    }
                }
                Err(_) => break,
            }
        }
        found
    })
    .await
    .unwrap_or_default();

    let mut devices = Vec::new();
    for (ip, port) in endpoints {
        if let Ok(dev) = query_device_info(client, &ip, port).await {
            devices.push(dev);
        }
    }
    devices
}

pub async fn query_device_info(
    client: &reqwest::Client,
    ip: &str,
    port: u16,
) -> Result<RokuDevice, String> {
    let url = format!("http://{ip}:{port}/query/device-info");
    let resp = client
        .get(&url)
        .timeout(Duration::from_secs(3))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let xml = resp.text().await.map_err(|e| e.to_string())?;
    Ok(parse_device_info_xml(ip, port, &xml))
}

pub fn build_ecp_play_query(payload: &RokuPlayPayload) -> String {
    let params = [
        ("action", "play".to_string()),
        ("mediaType", "episode".to_string()),
        ("contentId", payload.subject_id.to_string()),
        ("episode", payload.episode_number.to_string()),
        ("title", payload.title.clone()),
        ("episodeTitle", payload.episode_title.clone()),
        ("streamUrl", payload.stream_url.clone()),
        ("fallbackStreamUrl", payload.fallback_stream_url.clone()),
        ("streamFormat", payload.stream_format.clone()),
        ("resumeSec", payload.resume_sec.to_string()),
        ("danmakuId", payload.danmaku_id.to_string()),
        ("srSessionId", payload.sr_session_id.clone()),
        ("srHost", payload.sr_host.clone()),
        ("origin", payload.origin.clone()),
    ];
    params
        .iter()
        .map(|(k, v)| format!("{k}={}", urlencoding::encode(v)))
        .collect::<Vec<_>>()
        .join("&")
}

pub async fn wake_and_play(
    client: &reqwest::Client,
    saved_ip: &str,
    saved_mac: &str,
    payload: &RokuPlayPayload,
) -> RokuCastResult {
    let mut target_ip = saved_ip.trim().to_string();
    if !saved_mac.trim().is_empty() {
        let _ = send_wol(saved_mac);
    }

    let mut device = if !target_ip.is_empty() {
        query_device_info(client, &target_ip, 8060).await.ok()
    } else {
        None
    };

    // If unreachable at saved IP, run SSDP re-scan to handle DHCP IP changes
    if device.is_none() {
        let discovered = discover_roku_devices(client).await;
        if let Some(d) = discovered.into_iter().next() {
            target_ip = d.ip.clone();
            if !d.wifi_mac.is_empty() {
                let _ = send_wol(&d.wifi_mac);
            }
            device = Some(d);
        }
    }

    if target_ip.is_empty() || device.is_none() {
        return RokuCastResult {
            ok: false,
            used_ip: target_ip,
            method: String::new(),
            message: "Projector is unreachable on LAN. Check power/Wi-Fi or play on this device.".to_string(),
            unreachable: true,
        };
    }

    let dev = device.unwrap();
    if !dev.power_mode.eq_ignore_ascii_case("PowerOn") {
        let _ = client
            .post(format!("http://{target_ip}:8060/keypress/PowerOn"))
            .timeout(Duration::from_secs(3))
            .send()
            .await;

        let mut powered = false;
        for i in 0..8 {
            tokio::time::sleep(Duration::from_millis(1200)).await;
            if let Ok(info) = query_device_info(client, &target_ip, 8060).await {
                if info.power_mode.eq_ignore_ascii_case("PowerOn") {
                    powered = true;
                    break;
                }
            }
            if i == 2 {
                // Fallback toggle on models that ignore PowerOn from Ready
                let _ = client
                    .post(format!("http://{target_ip}:8060/keypress/Power"))
                    .timeout(Duration::from_secs(2))
                    .send()
                    .await;
            }
        }
        if !powered {
            // Still try launching dev in case power-mode XML lagged
            let _ = client
                .post(format!("http://{target_ip}:8060/keypress/Home"))
                .timeout(Duration::from_secs(2))
                .send()
                .await;
        }
    }

    // Check if dev channel is already running
    let active_xml = match client
        .get(format!("http://{target_ip}:8060/query/active-app"))
        .timeout(Duration::from_secs(3))
        .send()
        .await
    {
        Ok(r) => r.text().await.unwrap_or_default(),
        Err(_) => String::new(),
    };

    let is_dev_running = active_xml.contains("id=\"dev\"") || active_xml.contains("id='dev'");
    let query = build_ecp_play_query(payload);
    let (endpoint, method) = if is_dev_running {
        (format!("http://{target_ip}:8060/input?{query}"), "input")
    } else {
        (format!("http://{target_ip}:8060/launch/dev?{query}"), "launch")
    };

    match client
        .post(&endpoint)
        .timeout(Duration::from_secs(5))
        .send()
        .await
    {
        Ok(r) if r.status().is_success() => RokuCastResult {
            ok: true,
            used_ip: target_ip,
            method: method.to_string(),
            message: "Playback started on Sharp TX-LJ222K".to_string(),
            unreachable: false,
        },
        Ok(r) => RokuCastResult {
            ok: false,
            used_ip: target_ip,
            method: method.to_string(),
            message: format!("Roku returned HTTP {}", r.status()),
            unreachable: false,
        },
        Err(e) => RokuCastResult {
            ok: false,
            used_ip: target_ip,
            method: method.to_string(),
            message: e.to_string(),
            unreachable: true,
        },
    }
}

pub async fn send_keypress(client: &reqwest::Client, ip: &str, key: &str) -> Result<(), String> {
    let url = format!("http://{ip}:8060/keypress/{key}");
    client
        .post(&url)
        .timeout(Duration::from_secs(3))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    Ok(())
}

pub async fn send_text(client: &reqwest::Client, ip: &str, text: &str) -> Result<(), String> {
    for ch in text.chars() {
        let enc = urlencoding::encode(&ch.to_string()).into_owned();
        let url = format!("http://{ip}:8060/keypress/Lit_{enc}");
        client
            .post(&url)
            .timeout(Duration::from_secs(2))
            .send()
            .await
            .map_err(|e| e.to_string())?;
    }
    Ok(())
}

pub async fn sync_config_to_roku(
    client: &reqwest::Client,
    ip: &str,
    params: &[(&str, String)],
) -> Result<(), String> {
    let mut pairs = vec![("action", "syncConfig".to_string())];
    for (k, v) in params {
        pairs.push((*k, v.clone()));
    }
    let query = pairs
        .iter()
        .map(|(k, v)| format!("{k}={}", urlencoding::encode(v)))
        .collect::<Vec<_>>()
        .join("&");

    let active = match client
        .get(format!("http://{ip}:8060/query/active-app"))
        .timeout(Duration::from_secs(3))
        .send()
        .await
    {
        Ok(r) => r.text().await.unwrap_or_default(),
        Err(_) => String::new(),
    };

    let url = if active.contains("id=\"dev\"") || active.contains("id='dev'") {
        format!("http://{ip}:8060/input?{query}")
    } else {
        format!("http://{ip}:8060/launch/dev?{query}")
    };

    let resp = client
        .post(&url)
        .timeout(Duration::from_secs(5))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    if !resp.status().is_success() {
        return Err(format!("Sync failed: HTTP {}", resp.status()));
    }
    Ok(())
}

fn parse_digest_challenge(header: &str) -> HashMap<String, String> {
    let mut map = HashMap::new();
    let trimmed = header.trim().trim_start_matches("Digest").trim();
    let re = Regex::new(r#"(\w+)=(?:"([^"]*)"|([^,\s]*))"#).unwrap();
    for cap in re.captures_iter(trimmed) {
        let key = cap[1].to_lowercase();
        let val = cap
            .get(2)
            .or_else(|| cap.get(3))
            .map(|m| m.as_str().to_string())
            .unwrap_or_default();
        map.insert(key, val);
    }
    map
}

fn md5_hex(input: &str) -> String {
    let digest = md5::compute(input.as_bytes());
    format!("{:x}", digest)
}

pub async fn deploy_roku_zip(
    client: &reqwest::Client,
    ip: &str,
    username: &str,
    password: &str,
    zip_bytes: Vec<u8>,
) -> Result<String, String> {
    let url = format!("http://{ip}/plugin_install");
    let probe = client
        .get(&url)
        .timeout(Duration::from_secs(5))
        .send()
        .await
        .map_err(|e| format!("Cannot reach Roku developer server: {e}"))?;

    let mut auth_header = None;
    if probe.status() == reqwest::StatusCode::UNAUTHORIZED {
        if let Some(www) = probe.headers().get("www-authenticate").and_then(|v| v.to_str().ok()) {
            let params = parse_digest_challenge(www);
            let realm = params.get("realm").cloned().unwrap_or_default();
            let nonce = params.get("nonce").cloned().unwrap_or_default();
            let qop = params.get("qop").cloned().unwrap_or_else(|| "auth".to_string());
            let cnonce = "0a4f113b".to_string();
            let nc = "00000001".to_string();
            let uri = "/plugin_install";
            let ha1 = md5_hex(&format!("{username}:{realm}:{password}"));
            let ha2 = md5_hex(&format!("POST:{uri}"));
            let response = if qop.contains("auth") {
                md5_hex(&format!("{ha1}:{nonce}:{nc}:{cnonce}:auth:{ha2}"))
            } else {
                md5_hex(&format!("{ha1}:{nonce}:{ha2}"))
            };
            auth_header = Some(format!(
                r#"Digest username="{username}", realm="{realm}", nonce="{nonce}", uri="{uri}", qop=auth, nc={nc}, cnonce="{cnonce}", response="{response}""#
            ));
        }
    }

    let part = multipart::Part::bytes(zip_bytes)
        .file_name("izuko-roku.zip")
        .mime_str("application/zip")
        .map_err(|e| e.to_string())?;
    let form = multipart::Form::new()
        .text("mysubmit", "Install")
        .part("archive", part);

    let mut req = client.post(&url).timeout(Duration::from_secs(30)).multipart(form);
    if let Some(ah) = auth_header {
        req = req.header("Authorization", ah);
    }
    let res = req.send().await.map_err(|e| e.to_string())?;
    let status = res.status();
    let body = res.text().await.unwrap_or_default();
    if status.is_success() || body.contains("Install Success") || body.contains("Identical") {
        Ok("Installed Izuko Roku cleanly on Sharp TX-LJ222K!".to_string())
    } else {
        Err(format!("Roku install returned HTTP {status}: {}", body.chars().take(200).collect::<String>()))
    }
}

#[cfg(not(target_os = "android"))]
pub fn pack_roku_channel_zip(channel_dir: &std::path::Path) -> Result<Vec<u8>, String> {
    use std::io::Write;
    let mut buf = std::io::Cursor::new(Vec::new());
    {
        let mut zip = zip::ZipWriter::new(&mut buf);
        let options = zip::write::SimpleFileOptions::default()
            .compression_method(zip::CompressionMethod::Deflated);
        for entry in walkdir::WalkDir::new(channel_dir).into_iter().filter_map(|e| e.ok()) {
            let path = entry.path();
            if path.is_dir() {
                continue;
            }
            let rel = path.strip_prefix(channel_dir).map_err(|e| e.to_string())?;
            let rel_str = rel.to_string_lossy().replace('\\', "/");
            if rel_str == "bsconfig.json" || rel_str.starts_with('.') {
                continue;
            }
            zip.start_file(rel_str, options).map_err(|e| e.to_string())?;
            let data = std::fs::read(path).map_err(|e| e.to_string())?;
            zip.write_all(&data).map_err(|e| e.to_string())?;
        }
        zip.finish().map_err(|e| e.to_string())?;
    }
    Ok(buf.into_inner())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn wol_packet_has_valid_header_and_repeated_mac() {
        let pkt = build_wol_magic_packet("AA:BB:CC:DD:EE:FF").unwrap();
        assert_eq!(pkt.len(), 102);
        assert_eq!(&pkt[0..6], &[0xFF; 6]);
        assert_eq!(&pkt[6..12], &[0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF]);
        assert_eq!(&pkt[96..102], &[0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF]);
    }

    #[test]
    fn ssdp_parser_extracts_ip_and_port() {
        let sample = "HTTP/1.1 200 OK\r\nLOCATION: http://192.168.1.120:8060/\r\nST: roku:ecp\r\n";
        let list = parse_ssdp_locations(sample);
        assert_eq!(list, vec![("192.168.1.120".to_string(), 8060)]);
    }

    #[test]
    fn ecp_play_query_encodes_all_fields() {
        let q = build_ecp_play_query(&RokuPlayPayload {
            subject_id: 424883,
            episode_number: 3,
            title: "Frieren & Fern".to_string(),
            episode_title: "Killing Magic".to_string(),
            stream_url: "http://192.168.1.50:19800/sr/abc/index.m3u8".to_string(),
            fallback_stream_url: "https://cdn.example.com/ep3.m3u8".to_string(),
            stream_format: "hls".to_string(),
            resume_sec: 120,
            danmaku_id: 0,
            sr_session_id: "abc".to_string(),
            sr_host: "http://192.168.1.50:19800".to_string(),
            origin: "pc_sr".to_string(),
        });
        assert!(q.contains("action=play"));
        assert!(q.contains("contentId=424883"));
        assert!(q.contains("episode=3"));
        assert!(q.contains("srSessionId=abc"));
        assert!(q.contains("origin=pc_sr"));
    }
}
