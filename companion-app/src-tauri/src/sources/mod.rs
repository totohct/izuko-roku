pub mod engine;

use crate::state::AppConfig;
use base64::Engine as _;
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AnimeSubject {
    pub id: i64,
    pub title: String,
    pub original_title: String,
    pub poster: String,
    pub score: String,
    pub summary: String,
    pub date: String,
    pub eps: i32,
    pub tags: Vec<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AnimeEpisode {
    pub id: i64,
    pub sort: i32,
    pub title: String,
    pub airdate: String,
    pub duration: String,
    pub desc: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct CalendarDay {
    pub weekday_id: i32,
    pub items: Vec<AnimeSubject>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DanmakuItem {
    pub time: f64,
    pub mode: i32,
    pub color: String,
    pub text: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct AnimeCharacter {
    pub id: i64,
    pub name: String,
    pub relation: String,
    pub image: String,
    pub actors: Vec<String>,
}

fn bgm_headers(token: &str) -> reqwest::header::HeaderMap {
    let mut map = reqwest::header::HeaderMap::new();
    map.insert(
        reqwest::header::USER_AGENT,
        reqwest::header::HeaderValue::from_static(
            "IzukoCompanion/1.0 (https://github.com/GrahamZen/izuko-tv)",
        ),
    );
    map.insert(
        reqwest::header::ACCEPT,
        reqwest::header::HeaderValue::from_static("application/json"),
    );
    if !token.trim().is_empty() {
        if let Ok(v) = reqwest::header::HeaderValue::from_str(&format!("Bearer {}", token.trim())) {
            map.insert(reqwest::header::AUTHORIZATION, v);
        }
    }
    map
}

fn normalize_bgm_subject(raw: &serde_json::Value) -> Option<AnimeSubject> {
    let id = raw.get("id")?.as_i64()?;
    let cn = raw
        .get("name_cn")
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .trim()
        .to_string();
    let orig = raw
        .get("name")
        .and_then(|v| v.as_str())
        .unwrap_or("Unknown")
        .trim()
        .to_string();
    let title = if cn.is_empty() { orig.clone() } else { cn };

    let poster = raw
        .get("images")
        .and_then(|imgs| {
            imgs.get("large")
                .or_else(|| imgs.get("common"))
                .or_else(|| imgs.get("medium"))
        })
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .to_string();

    let score = raw
        .get("rating")
        .and_then(|r| r.get("score"))
        .or_else(|| raw.get("score"))
        .and_then(|v| v.as_f64())
        .map(|s| format!("{s:.1}"))
        .unwrap_or_else(|| "0.0".to_string());

    let tags = raw
        .get("tags")
        .and_then(|t| t.as_array())
        .map(|arr| {
            arr.iter()
                .filter_map(|t| t.get("name").and_then(|n| n.as_str()).map(|s| s.to_string()))
                .take(6)
                .collect()
        })
        .unwrap_or_default();

    Some(AnimeSubject {
        id,
        title,
        original_title: orig,
        poster,
        score,
        summary: raw
            .get("summary")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string(),
        date: raw
            .get("date")
            .or_else(|| raw.get("air_date"))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string(),
        eps: raw.get("eps").and_then(|v| v.as_i64()).unwrap_or(0) as i32,
        tags,
    })
}

pub async fn bgm_trending(
    client: &reqwest::Client,
    token: &str,
) -> Result<Vec<AnimeSubject>, String> {
    bgm_by_tag(client, "", token).await
}

pub async fn bgm_by_tag(
    client: &reqwest::Client,
    tag: &str,
    token: &str,
) -> Result<Vec<AnimeSubject>, String> {
    let filter = if tag.trim().is_empty() {
        serde_json::json!({ "type": [2] })
    } else {
        serde_json::json!({ "type": [2], "tag": [tag.trim()] })
    };
    let body = serde_json::json!({
        "keyword": "",
        "sort": "heat",
        "filter": filter
    });
    let resp = client
        .post("https://api.bgm.tv/v0/search/subjects?limit=30&offset=0")
        .headers(bgm_headers(token))
        .json(&body)
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let val: serde_json::Value = resp.json().await.map_err(|e| e.to_string())?;
    let items = val
        .get("data")
        .and_then(|d| d.as_array())
        .map(|arr| arr.iter().filter_map(normalize_bgm_subject).collect())
        .unwrap_or_default();
    Ok(items)
}

pub async fn bgm_calendar(
    client: &reqwest::Client,
    token: &str,
) -> Result<Vec<CalendarDay>, String> {
    let resp = client
        .get("https://api.bgm.tv/calendar")
        .headers(bgm_headers(token))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let arr: Vec<serde_json::Value> = resp.json().await.map_err(|e| e.to_string())?;
    let mut out = Vec::new();
    for d in arr {
        let wd = d
            .get("weekday")
            .and_then(|w| w.get("id"))
            .and_then(|v| v.as_i64())
            .unwrap_or(1) as i32;
        let items = d
            .get("items")
            .and_then(|i| i.as_array())
            .map(|a| a.iter().filter_map(normalize_bgm_subject).collect())
            .unwrap_or_default();
        out.push(CalendarDay {
            weekday_id: wd,
            items,
        });
    }
    Ok(out)
}

pub async fn bgm_search(
    client: &reqwest::Client,
    keyword: &str,
    token: &str,
) -> Result<Vec<AnimeSubject>, String> {
    let body = serde_json::json!({
        "keyword": keyword,
        "sort": "match",
        "filter": { "type": [2] }
    });
    let resp = client
        .post("https://api.bgm.tv/v0/search/subjects?limit=24&offset=0")
        .headers(bgm_headers(token))
        .json(&body)
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let val: serde_json::Value = resp.json().await.map_err(|e| e.to_string())?;
    let items = val
        .get("data")
        .and_then(|d| d.as_array())
        .map(|arr| arr.iter().filter_map(normalize_bgm_subject).collect())
        .unwrap_or_default();
    Ok(items)
}

pub async fn bgm_subject_detail(
    client: &reqwest::Client,
    subject_id: i64,
    token: &str,
) -> Result<(AnimeSubject, Vec<AnimeEpisode>), String> {
    let sub_url = format!("https://api.bgm.tv/v0/subjects/{subject_id}");
    let ep_url = format!("https://api.bgm.tv/v0/episodes?subject_id={subject_id}&type=0&limit=100&offset=0");
    let (sub_res, ep_res) = tokio::join!(
        client.get(&sub_url).headers(bgm_headers(token)).send(),
        client.get(&ep_url).headers(bgm_headers(token)).send()
    );

    let sub_val: serde_json::Value = sub_res
        .map_err(|e| e.to_string())?
        .json()
        .await
        .map_err(|e| e.to_string())?;
    let subject = normalize_bgm_subject(&sub_val)
        .ok_or_else(|| "Invalid Bangumi subject response".to_string())?;

    let mut episodes = Vec::new();
    if let Ok(er) = ep_res {
        if let Ok(ep_val) = er.json::<serde_json::Value>().await {
            if let Some(arr) = ep_val.get("data").and_then(|d| d.as_array()) {
                for (idx, ep) in arr.iter().enumerate() {
                    let sort = ep.get("sort").and_then(|v| v.as_f64()).unwrap_or((idx + 1) as f64) as i32;
                    let name_cn = ep.get("name_cn").and_then(|v| v.as_str()).unwrap_or("").trim();
                    let name = ep.get("name").and_then(|v| v.as_str()).unwrap_or("").trim();
                    let title = if !name_cn.is_empty() {
                        name_cn.to_string()
                    } else if !name.is_empty() {
                        name.to_string()
                    } else {
                        format!("Episode {sort}")
                    };
                    episodes.push(AnimeEpisode {
                        id: ep.get("id").and_then(|v| v.as_i64()).unwrap_or(0),
                        sort,
                        title,
                        airdate: ep.get("airdate").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                        duration: ep.get("duration").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                        desc: ep.get("desc").and_then(|v| v.as_str()).unwrap_or("").to_string(),
                    });
                }
            }
        }
    }

    Ok((subject, episodes))
}

pub async fn bgm_subject_characters(
    client: &reqwest::Client,
    subject_id: i64,
    token: &str,
) -> Result<Vec<AnimeCharacter>, String> {
    let url = format!("https://api.bgm.tv/v0/subjects/{subject_id}/characters");
    let resp = client
        .get(&url)
        .headers(bgm_headers(token))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let arr: Vec<serde_json::Value> = resp.json().await.map_err(|e| e.to_string())?;
    let mut out = Vec::new();
    for item in arr.into_iter().take(24) {
        let id = item.get("id").and_then(|v| v.as_i64()).unwrap_or(0);
        let name = item
            .get("name")
            .and_then(|v| v.as_str())
            .unwrap_or("Unknown")
            .to_string();
        let relation = item
            .get("relation")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let image = item
            .get("images")
            .and_then(|i| i.get("medium").or_else(|| i.get("grid")).or_else(|| i.get("large")))
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .to_string();
        let actors = item
            .get("actors")
            .and_then(|a| a.as_array())
            .map(|a| {
                a.iter()
                    .filter_map(|x| x.get("name").and_then(|n| n.as_str()).map(|s| s.to_string()))
                    .collect()
            })
            .unwrap_or_default();
        out.push(AnimeCharacter {
            id,
            name,
            relation,
            image,
            actors,
        });
    }
    Ok(out)
}

fn dandan_headers(path: &str, cfg: &AppConfig) -> reqwest::header::HeaderMap {
    let mut map = reqwest::header::HeaderMap::new();
    map.insert(
        reqwest::header::ACCEPT,
        reqwest::header::HeaderValue::from_static("application/json"),
    );
    if !cfg.dandan_app_id.trim().is_empty() && !cfg.dandan_app_secret.trim().is_empty() {
        let ts = chrono::Utc::now().timestamp().to_string();
        let data = format!("{}{}{}{}", cfg.dandan_app_id.trim(), ts, path, cfg.dandan_app_secret.trim());
        let mut hasher = Sha256::new();
        hasher.update(data.as_bytes());
        let sig = base64::engine::general_purpose::STANDARD.encode(hasher.finalize());
        if let Ok(v) = reqwest::header::HeaderValue::from_str(cfg.dandan_app_id.trim()) {
            map.insert("X-AppId", v);
        }
        if let Ok(v) = reqwest::header::HeaderValue::from_str(&ts) {
            map.insert("X-Timestamp", v);
        }
        if let Ok(v) = reqwest::header::HeaderValue::from_str(&sig) {
            map.insert("X-Signature", v);
        }
    }
    map
}

pub async fn fetch_dandan_danmaku(
    client: &reqwest::Client,
    cfg: &AppConfig,
    subject_id: i64,
    episode_number: i32,
) -> Vec<DanmakuItem> {
    if subject_id <= 0 {
        return Vec::new();
    }
    let path1 = format!("/api/v2/bangumi/bgmtv/{subject_id}");
    let url1 = format!("https://api.dandanplay.net{path1}");
    let Ok(r1) = client
        .get(&url1)
        .headers(dandan_headers(&path1, cfg))
        .send()
        .await
    else {
        return Vec::new();
    };
    let Ok(v1) = r1.json::<serde_json::Value>().await else {
        return Vec::new();
    };
    let Some(eps) = v1
        .get("bangumi")
        .and_then(|b| b.get("episodes"))
        .and_then(|e| e.as_array())
    else {
        return Vec::new();
    };
    let mut ep_id = 0_i64;
    for ep in eps {
        if ep.get("episodeNumber").and_then(|v| v.as_i64()) == Some(episode_number as i64) {
            ep_id = ep.get("episodeId").and_then(|v| v.as_i64()).unwrap_or(0);
            break;
        }
    }
    if ep_id == 0 && episode_number > 0 && (episode_number as usize) <= eps.len() {
        ep_id = eps[(episode_number - 1) as usize]
            .get("episodeId")
            .and_then(|v| v.as_i64())
            .unwrap_or(0);
    }
    if ep_id == 0 {
        return Vec::new();
    }

    let path2 = format!("/api/v2/comment/{ep_id}");
    let url2 = format!("https://api.dandanplay.net{path2}?withRelated=true");
    let Ok(r2) = client
        .get(&url2)
        .headers(dandan_headers(&path2, cfg))
        .send()
        .await
    else {
        return Vec::new();
    };
    let Ok(v2) = r2.json::<serde_json::Value>().await else {
        return Vec::new();
    };
    let mut out = Vec::new();
    if let Some(arr) = v2.get("comments").and_then(|c| c.as_array()) {
        for c in arr.iter().take(3000) {
            let p = c.get("p").and_then(|v| v.as_str()).unwrap_or("");
            let m = c.get("m").and_then(|v| v.as_str()).unwrap_or("");
            if p.is_empty() || m.is_empty() {
                continue;
            }
            let parts: Vec<&str> = p.split(',').collect();
            if parts.len() >= 3 {
                let time = parts[0].parse::<f64>().unwrap_or(0.0);
                let mode = parts[1].parse::<i32>().unwrap_or(1);
                let color_num = parts[2].parse::<u32>().unwrap_or(0xFFFFFF);
                out.push(DanmakuItem {
                    time,
                    mode,
                    color: format!("#{color_num:06x}"),
                    text: m.to_string(),
                });
            }
        }
    }
    out.sort_by(|a, b| a.time.partial_cmp(&b.time).unwrap_or(std::cmp::Ordering::Equal));
    out
}
