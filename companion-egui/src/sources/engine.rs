use crate::state::{SourceSubscription, VideoSource};
use regex::Regex;
use scraper::{Html, Selector};
use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::time::{Duration, Instant};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct ResolvedStream {
    pub source_id: String,
    pub source_name: String,
    pub road_name: String,
    pub episode_number: i32,
    pub stream_url: String,
    pub stream_format: String,
    pub headers: HashMap<String, String>,
    pub origin: String, // online | pc_download | phone_download
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SourceSearchRoad {
    pub source_id: String,
    pub source_name: String,
    pub anime_title: String,
    pub anime_ref: String,
    pub road_name: String,
    pub episodes: Vec<SourceEpisodeLink>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SourceEpisodeLink {
    pub episode_number: i32,
    pub label: String,
    pub raw_ref: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SourceHealthResult {
    pub source_id: String,
    pub ok: bool,
    pub latency_ms: u64,
    pub message: String,
}

pub fn detect_stream_format(url: &str) -> String {
    let lower = url.to_lowercase();
    if lower.contains(".m3u8") || lower.contains("/sr/") {
        "hls".to_string()
    } else if lower.contains(".mpd") {
        "dash".to_string()
    } else if lower.contains(".mkv") {
        "mkv".to_string()
    } else if lower.contains(".mp4") {
        "mp4".to_string()
    } else {
        "hls".to_string()
    }
}

pub fn parse_maccms_json(source: &VideoSource, body: &str) -> Vec<SourceSearchRoad> {
    let mut roads = Vec::new();
    let Ok(val) = serde_json::from_str::<serde_json::Value>(body) else {
        return roads;
    };
    let Some(list) = val.get("list").and_then(|l| l.as_array()) else {
        return roads;
    };
    for vod in list.iter().take(6) {
        let anime_title = vod
            .get("vod_name")
            .and_then(|v| v.as_str())
            .unwrap_or(&source.name)
            .to_string();
        let vod_id = vod
            .get("vod_id")
            .map(|v| v.to_string())
            .unwrap_or_default();
        let play_from: Vec<&str> = vod
            .get("vod_play_from")
            .and_then(|v| v.as_str())
            .unwrap_or("Default")
            .split("$$$")
            .collect();
        let play_urls: Vec<&str> = vod
            .get("vod_play_url")
            .and_then(|v| v.as_str())
            .unwrap_or("")
            .split("$$$")
            .collect();

        for (idx, raw_line) in play_urls.iter().enumerate() {
            let road_name = play_from
                .get(idx)
                .map(|s| s.trim())
                .filter(|s| !s.is_empty())
                .unwrap_or("Line")
                .to_string();
            let mut episodes = Vec::new();
            for (ep_idx, ep_raw) in raw_line.split('#').enumerate() {
                let parts: Vec<&str> = ep_raw.split('$').collect();
                let (label, url) = if parts.len() >= 2 {
                    (parts[0].trim().to_string(), parts[1].trim().to_string())
                } else {
                    (format!("EP {}", ep_idx + 1), parts[0].trim().to_string())
                };
                if url.starts_with("http://") || url.starts_with("https://") {
                    episodes.push(SourceEpisodeLink {
                        episode_number: (ep_idx + 1) as i32,
                        label,
                        raw_ref: url,
                    });
                }
            }
            if !episodes.is_empty() {
                roads.push(SourceSearchRoad {
                    source_id: source.id.clone(),
                    source_name: source.name.clone(),
                    anime_title: anime_title.clone(),
                    anime_ref: vod_id.clone(),
                    road_name,
                    episodes,
                });
            }
        }
    }
    roads
}

/// Convert a subset of Kazumi XPath expressions into CSS selectors for scraper.
fn xpath_to_css(xpath: &str) -> (String, Option<String>) {
    let mut expr = xpath.trim().to_string();
    let mut attr: Option<String> = None;
    if let Some(pos) = expr.rfind("/@") {
        attr = Some(expr[pos + 2..].trim().to_string());
        expr = expr[..pos].to_string();
    } else if expr.ends_with("/text()") {
        expr = expr.trim_end_matches("/text()").to_string();
    }

    let css = expr
        .replace("//", " ")
        .replace('/', " > ")
        .replace("[@class='", "[class*='")
        .replace("[@class=\"", "[class*=\"")
        .replace("[@id='", "[id='")
        .replace("[@id=\"", "[id=\"")
        .trim()
        .to_string();
    let css = css.trim_start_matches('>').trim().to_string();
    (css, attr)
}

fn absolutize_url(base: &str, raw: &str) -> String {
    let r = raw.trim();
    if r.starts_with("http://") || r.starts_with("https://") {
        return r.to_string();
    }
    let clean_base = base.trim_end_matches('/');
    if r.starts_with("//") {
        return format!("https:{r}");
    }
    if r.starts_with('/') {
        if let Some(pos) = clean_base.find("://") {
            if let Some(slash) = clean_base[pos + 3..].find('/') {
                return format!("{}{}", &clean_base[..pos + 3 + slash], r);
            }
        }
        return format!("{clean_base}{r}");
    }
    format!("{clean_base}/{r}")
}

pub fn parse_kazumi_search_html(
    source: &VideoSource,
    rule: &serde_json::Value,
    html_str: &str,
) -> Vec<(String, String)> {
    let mut out = Vec::new();
    let base_url = rule
        .get("baseURL")
        .and_then(|v| v.as_str())
        .unwrap_or(&source.base_url);
    let list_xp = rule.get("searchList").and_then(|v| v.as_str()).unwrap_or("");
    let name_xp = rule.get("searchName").and_then(|v| v.as_str()).unwrap_or("");
    let res_xp = rule.get("searchResult").and_then(|v| v.as_str()).unwrap_or("");

    let doc = Html::parse_document(html_str);
    let (list_css, _) = xpath_to_css(list_xp);
    let Ok(list_sel) = Selector::parse(if list_css.is_empty() { "a" } else { &list_css }) else {
        return out;
    };
    let (name_css, name_attr) = xpath_to_css(name_xp);
    let (res_css, res_attr) = xpath_to_css(res_xp);

    for el in doc.select(&list_sel).take(10) {
        let title = if name_css.is_empty() {
            el.text().collect::<String>().trim().to_string()
        } else if let Ok(sel) = Selector::parse(&name_css) {
            el.select(&sel)
                .next()
                .map(|n| match &name_attr {
                    Some(a) => n.value().attr(a).unwrap_or("").to_string(),
                    None => n.text().collect::<String>().trim().to_string(),
                })
                .unwrap_or_default()
        } else {
            String::new()
        };

        let href = if res_css.is_empty() {
            el.value().attr("href").unwrap_or("").to_string()
        } else if let Ok(sel) = Selector::parse(&res_css) {
            el.select(&sel)
                .next()
                .map(|n| match &res_attr {
                    Some(a) => n.value().attr(a).unwrap_or("").to_string(),
                    None => n.value().attr("href").unwrap_or("").to_string(),
                })
                .unwrap_or_default()
        } else {
            String::new()
        };

        if !title.is_empty() && !href.is_empty() {
            out.push((title, absolutize_url(base_url, &href)));
        }
    }
    out
}

pub fn sniff_direct_media_url(html_or_json: &str) -> Option<String> {
    let re = Regex::new(r#"https?://[^\s"'<>\\]+\.(?:m3u8|mp4|mpd)(?:\?[^\s"'<>\\]*)?"#).ok()?;
    re.find(html_or_json).map(|m| m.as_str().to_string())
}

pub fn parse_kazumi_rule_json(raw: &str) -> Result<VideoSource, String> {
    let val: serde_json::Value = serde_json::from_str(raw).map_err(|e| e.to_string())?;
    let name = val
        .get("name")
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .ok_or_else(|| "Kazumi rule missing 'name'".to_string())?
        .to_string();
    let base_url = val
        .get("baseURL")
        .or_else(|| val.get("baseUrl"))
        .and_then(|v| v.as_str())
        .unwrap_or("")
        .to_string();
    let id = format!(
        "kazumi-{}",
        name.to_lowercase()
            .chars()
            .map(|c| if c.is_ascii_alphanumeric() { c } else { '-' })
            .collect::<String>()
    );
    Ok(VideoSource {
        id,
        name,
        kind: "kazumi_rule".to_string(),
        base_url,
        enabled: true,
        priority: 10,
        api_key: String::new(),
        username: String::new(),
        password: String::new(),
        subscription_url: String::new(),
        kazumi_rule: Some(val),
        last_checked_ms: None,
        last_latency_ms: None,
        last_ok: None,
    })
}

pub async fn resolve_source_roads(
    client: &reqwest::Client,
    source: &VideoSource,
    keyword: &str,
) -> Vec<SourceSearchRoad> {
    match source.kind.as_str() {
        "maccms_json" => {
            let clean = source.base_url.trim_end_matches('/');
            let sep = if clean.contains('?') { '&' } else { '?' };
            let url = format!("{clean}{sep}ac=detail&wd={}", urlencoding::encode(keyword));
            if let Ok(resp) = client.get(&url).timeout(Duration::from_secs(7)).send().await {
                if let Ok(body) = resp.text().await {
                    return parse_maccms_json(source, &body);
                }
            }
            Vec::new()
        }
        "jellyfin" => {
            let clean = source.base_url.trim_end_matches('/');
            let search_url = format!(
                "{clean}/Items?SearchTerm={}&IncludeItemTypes=Series&Recursive=true&api_key={}",
                urlencoding::encode(keyword),
                urlencoding::encode(&source.api_key)
            );
            let Ok(r) = client.get(&search_url).timeout(Duration::from_secs(6)).send().await else {
                return Vec::new();
            };
            let Ok(v) = r.json::<serde_json::Value>().await else {
                return Vec::new();
            };
            let Some(series) = v.get("Items").and_then(|i| i.as_array()).and_then(|a| a.first()) else {
                return Vec::new();
            };
            let sid = series.get("Id").and_then(|i| i.as_str()).unwrap_or("");
            let anime_title = series
                .get("Name")
                .and_then(|n| n.as_str())
                .unwrap_or(keyword)
                .to_string();
            if sid.is_empty() {
                return Vec::new();
            }
            let ep_url = format!(
                "{clean}/Shows/{sid}/Episodes?api_key={}",
                urlencoding::encode(&source.api_key)
            );
            let Ok(er) = client.get(&ep_url).timeout(Duration::from_secs(6)).send().await else {
                return Vec::new();
            };
            let Ok(ev) = er.json::<serde_json::Value>().await else {
                return Vec::new();
            };
            let mut episodes = Vec::new();
            if let Some(arr) = ev.get("Items").and_then(|i| i.as_array()) {
                for (i, ep) in arr.iter().enumerate() {
                    let ep_num = ep
                        .get("IndexNumber")
                        .and_then(|n| n.as_i64())
                        .unwrap_or((i + 1) as i64) as i32;
                    let item_id = ep.get("Id").and_then(|v| v.as_str()).unwrap_or("");
                    if !item_id.is_empty() {
                        let stream = format!(
                            "{clean}/Videos/{item_id}/stream?static=true&api_key={}",
                            urlencoding::encode(&source.api_key)
                        );
                        episodes.push(SourceEpisodeLink {
                            episode_number: ep_num,
                            label: ep
                                .get("Name")
                                .and_then(|n| n.as_str())
                                .unwrap_or(&format!("EP {ep_num}"))
                                .to_string(),
                            raw_ref: stream,
                        });
                    }
                }
            }
            if episodes.is_empty() {
                Vec::new()
            } else {
                vec![SourceSearchRoad {
                    source_id: source.id.clone(),
                    source_name: source.name.clone(),
                    anime_title,
                    anime_ref: sid.to_string(),
                    road_name: "Jellyfin Direct".to_string(),
                    episodes,
                }]
            }
        }
        "kazumi_rule" => {
            let Some(rule) = &source.kazumi_rule else {
                return Vec::new();
            };
            let search_tmpl = rule.get("searchURL").and_then(|v| v.as_str()).unwrap_or("");
            if search_tmpl.is_empty() {
                return Vec::new();
            }
            let search_url = search_tmpl.replace("@keyword", &urlencoding::encode(keyword));
            let ua = rule
                .get("userAgent")
                .and_then(|v| v.as_str())
                .filter(|s| !s.is_empty())
                .unwrap_or("Mozilla/5.0");
            let Ok(resp) = client
                .get(&search_url)
                .header("User-Agent", ua)
                .timeout(Duration::from_secs(8))
                .send()
                .await
            else {
                return Vec::new();
            };
            let Ok(html) = resp.text().await else {
                return Vec::new();
            };
            let matches = parse_kazumi_search_html(source, rule, &html);
            let mut roads = Vec::new();
            let base_url = rule
                .get("baseURL")
                .and_then(|v| v.as_str())
                .unwrap_or(&source.base_url);
            let ch_roads_xp = rule.get("chapterRoads").and_then(|v| v.as_str()).unwrap_or("");
            let ch_res_xp = rule.get("chapterResult").and_then(|v| v.as_str()).unwrap_or("");
            let (road_css, _) = xpath_to_css(ch_roads_xp);
            let (ep_css, ep_attr) = xpath_to_css(ch_res_xp);

            for (anime_title, detail_url) in matches.into_iter().take(2) {
                let Ok(dr) = client
                    .get(&detail_url)
                    .header("User-Agent", ua)
                    .timeout(Duration::from_secs(8))
                    .send()
                    .await
                else {
                    continue;
                };
                let Ok(d_html) = dr.text().await else {
                    continue;
                };
                let doc = Html::parse_document(&d_html);
                let Ok(r_sel) = Selector::parse(if road_css.is_empty() { "ul" } else { &road_css }) else {
                    continue;
                };
                let Ok(e_sel) = Selector::parse(if ep_css.is_empty() { "a" } else { &ep_css }) else {
                    continue;
                };

                for (r_idx, road_el) in doc.select(&r_sel).enumerate() {
                    let mut episodes = Vec::new();
                    for (e_idx, ep_el) in road_el.select(&e_sel).enumerate() {
                        let href = match &ep_attr {
                            Some(a) => ep_el.value().attr(a).unwrap_or(""),
                            None => ep_el.value().attr("href").unwrap_or(""),
                        };
                        if !href.is_empty() {
                            episodes.push(SourceEpisodeLink {
                                episode_number: (e_idx + 1) as i32,
                                label: ep_el.text().collect::<String>().trim().to_string(),
                                raw_ref: absolutize_url(base_url, href),
                            });
                        }
                    }
                    if !episodes.is_empty() {
                        roads.push(SourceSearchRoad {
                            source_id: source.id.clone(),
                            source_name: source.name.clone(),
                            anime_title: anime_title.clone(),
                            anime_ref: detail_url.clone(),
                            road_name: format!("Line {}", r_idx + 1),
                            episodes,
                        });
                    }
                }
            }
            roads
        }
        "direct_hls" => {
            let mut eps = Vec::new();
            for ep in 1..=24 {
                eps.push(SourceEpisodeLink {
                    episode_number: ep,
                    label: format!("EP {ep}"),
                    raw_ref: source.base_url.replace("{ep}", &ep.to_string()),
                });
            }
            vec![SourceSearchRoad {
                source_id: source.id.clone(),
                source_name: source.name.clone(),
                anime_title: keyword.to_string(),
                anime_ref: source.base_url.clone(),
                road_name: "Direct".to_string(),
                episodes: eps,
            }]
        }
        _ => Vec::new(),
    }
}

pub async fn resolve_episode_play_url(
    client: &reqwest::Client,
    source: &VideoSource,
    raw_ref: &str,
) -> Result<String, String> {
    let lower = raw_ref.to_lowercase();
    if lower.contains(".m3u8") || lower.contains(".mp4") || lower.contains(".mpd") || lower.contains("/videos/") {
        return Ok(raw_ref.to_string());
    }
    let ua = source
        .kazumi_rule
        .as_ref()
        .and_then(|r| r.get("userAgent"))
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .unwrap_or("Mozilla/5.0");

    let resp = client
        .get(raw_ref)
        .header("User-Agent", ua)
        .header("Referer", &source.base_url)
        .timeout(Duration::from_secs(8))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let body = resp.text().await.map_err(|e| e.to_string())?;
    sniff_direct_media_url(&body)
        .ok_or_else(|| "Could not extract direct .m3u8/.mp4 URL from episode page".to_string())
}

pub async fn test_source_health(
    client: &reqwest::Client,
    source: &VideoSource,
) -> SourceHealthResult {
    let start = Instant::now();
    let probe_url = match source.kind.as_str() {
        "maccms_json" => {
            let clean = source.base_url.trim_end_matches('/');
            let sep = if clean.contains('?') { '&' } else { '?' };
            format!("{clean}{sep}ac=list")
        }
        "jellyfin" => format!(
            "{}/System/Info/Public",
            source.base_url.trim_end_matches('/')
        ),
        _ => source.base_url.clone(),
    };

    let res = client
        .get(&probe_url)
        .timeout(Duration::from_secs(5))
        .send()
        .await;
    let latency_ms = start.elapsed().as_millis() as u64;

    match res {
        Ok(r) if r.status().is_success() || r.status().as_u16() < 400 => SourceHealthResult {
            source_id: source.id.clone(),
            ok: true,
            latency_ms,
            message: format!("HTTP {} ({latency_ms}ms)", r.status().as_u16()),
        },
        Ok(r) => SourceHealthResult {
            source_id: source.id.clone(),
            ok: false,
            latency_ms,
            message: format!("HTTP {}", r.status().as_u16()),
        },
        Err(e) => SourceHealthResult {
            source_id: source.id.clone(),
            ok: false,
            latency_ms,
            message: e.to_string(),
        },
    }
}

pub async fn fetch_subscription_sources(
    client: &reqwest::Client,
    sub: &SourceSubscription,
) -> Result<Vec<VideoSource>, String> {
    let resp = client
        .get(&sub.url)
        .timeout(Duration::from_secs(12))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let val: serde_json::Value = resp.json().await.map_err(|e| e.to_string())?;
    let mut parsed = Vec::new();

    if let Some(arr) = val
        .as_array()
        .or_else(|| val.get("sources").and_then(|s| s.as_array()))
        .or_else(|| val.get("rules").and_then(|s| s.as_array()))
    {
        for item in arr {
            if item.get("searchList").is_some() || item.get("searchURL").is_some() {
                if let Ok(mut s) = parse_kazumi_rule_json(&item.to_string()) {
                    s.subscription_url = sub.url.clone();
                    parsed.push(s);
                }
            } else if let Ok(mut s) = serde_json::from_value::<VideoSource>(item.clone()) {
                s.subscription_url = sub.url.clone();
                parsed.push(s);
            }
        }
    } else if val.get("searchList").is_some() || val.get("searchURL").is_some() {
        let mut s = parse_kazumi_rule_json(&val.to_string())?;
        s.subscription_url = sub.url.clone();
        parsed.push(s);
    }

    Ok(parsed)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_maccms_json_roads_and_episodes() {
        let src = VideoSource {
            id: "test-mac".to_string(),
            name: "TestMac".to_string(),
            kind: "maccms_json".to_string(),
            base_url: "https://api.example.com/api.php/provide/vod/".to_string(),
            enabled: true,
            priority: 1,
            api_key: String::new(),
            username: String::new(),
            password: String::new(),
            subscription_url: String::new(),
            kazumi_rule: None,
            last_checked_ms: None,
            last_latency_ms: None,
            last_ok: None,
        };
        let sample = r#"{
            "list": [{
                "vod_id": 99,
                "vod_name": "Frieren",
                "vod_play_from": "HLS1$$$MP4",
                "vod_play_url": "EP1$https://cdn.test/1.m3u8#EP2$https://cdn.test/2.m3u8$$$EP1$https://cdn.test/1.mp4"
            }]
        }"#;
        let roads = parse_maccms_json(&src, sample);
        assert_eq!(roads.len(), 2);
        assert_eq!(roads[0].road_name, "HLS1");
        assert_eq!(roads[0].episodes.len(), 2);
        assert_eq!(roads[0].episodes[1].raw_ref, "https://cdn.test/2.m3u8");
    }

    #[test]
    fn parses_kazumi_rule_and_search_html() {
        let rule_json = r#"{
            "api": "1",
            "name": "SampleAnime",
            "baseURL": "https://anime.example.com",
            "searchURL": "https://anime.example.com/search?wd=@keyword",
            "searchList": "//div[@class='card']",
            "searchName": "//h3",
            "searchResult": "//a/@href",
            "chapterRoads": "//ul",
            "chapterResult": "//a/@href"
        }"#;
        let src = parse_kazumi_rule_json(rule_json).unwrap();
        assert_eq!(src.kind, "kazumi_rule");

        let html = r#"<div class="card"><h3>Frieren</h3><a href="/watch/42">Watch</a></div>"#;
        let matches = parse_kazumi_search_html(&src, src.kazumi_rule.as_ref().unwrap(), html);
        assert_eq!(matches.len(), 1);
        assert_eq!(matches[0].0, "Frieren");
        assert_eq!(matches[0].1, "https://anime.example.com/watch/42");
    }

    #[test]
    fn sniffs_direct_m3u8_url() {
        let html = r#"<script>var player = { url: "https://video.example.com/live/ep01/index.m3u8?token=abc" };</script>"#;
        let found = sniff_direct_media_url(html).unwrap();
        assert_eq!(found, "https://video.example.com/live/ep01/index.m3u8?token=abc");
    }
}
