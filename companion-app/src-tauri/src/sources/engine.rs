use crate::state::{SourceSubscription, VideoSource};
use base64::Engine as _;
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
    pub origin: String,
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

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SourceMatchedTitle {
    pub anime_title: String,
    pub anime_ref: String,
    pub roads: Vec<SourceSearchRoad>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SourceSearchGroup {
    pub source_id: String,
    pub source_name: String,
    pub source_kind: String,
    pub keyword: String,
    pub status: String, // "success" | "no_result" | "error" | "captcha"
    pub message: String,
    pub items: Vec<SourceMatchedTitle>,
}

pub fn detect_stream_format(url: &str) -> String {
    let lower = url.to_lowercase();
    if lower.contains(".m3u8") || lower.contains("/sr/") {
        "hls".to_string()
    } else if lower.contains(".mpd") {
        "dash".to_string()
    } else if lower.contains(".mkv") {
        "mkv".to_string()
    } else if lower.contains(".mp4") || lower.contains("d=mp4") {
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
    let list_opt = val
        .get("list")
        .and_then(|l| l.as_array())
        .or_else(|| val.get("info").and_then(|i| i.as_array()));

    let mut items: Vec<&serde_json::Value> = Vec::new();
    if let Some(arr) = list_opt {
        items.extend(arr.iter());
    } else if let Some(info_obj) = val.get("info").filter(|i| i.is_object()) {
        items.push(info_obj);
    } else if val.get("vod_play_url").is_some() {
        items.push(&val);
    }

    for vod in items.into_iter().take(6) {
        let anime_title = vod
            .get("vod_name")
            .and_then(|v| v.as_str())
            .unwrap_or(&source.name)
            .to_string();
        let vod_id = vod.get("vod_id").map(|v| v.to_string()).unwrap_or_default();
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

/// Convert Kazumi XPath (including positional `[N]` and class/id predicates) into CSS selectors.
pub fn xpath_to_css(xpath: &str) -> (String, Option<String>) {
    let mut expr = xpath.trim().to_string();
    let mut attr: Option<String> = None;
    if let Some(pos) = expr.rfind("/@") {
        attr = Some(expr[pos + 2..].trim().to_string());
        expr = expr[..pos].to_string();
    } else if expr.ends_with("/text()") {
        expr = expr.trim_end_matches("/text()").to_string();
    }
    if expr == "//" || expr == "/" || expr.is_empty() {
        return (String::new(), attr);
    }

    let mut out = expr
        .replace("[@class='", "[class*='")
        .replace("[@class=\"", "[class*=\"")
        .replace("[@id='", "[id='")
        .replace("[@id=\"", "[id=\"");

    // Positional predicate tag[N] -> tag:nth-of-type(N)
    if let Ok(re_pos) = Regex::new(r"([a-zA-Z0-9_-]+)\[(\d+)\]") {
        out = re_pos.replace_all(&out, "$1:nth-of-type($2)").to_string();
    }

    // Handle leading // vs nested // vs /
    out = out.trim_start_matches('/').to_string();
    out = out.replace("//", " ").replace('/', " > ");
    out = out.trim().trim_start_matches('>').trim().to_string();
    (out, attr)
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

fn origin_of_url(raw: &str) -> String {
    let trimmed = raw.trim();
    if let Some(pos) = trimmed.find("://") {
        let rest = &trimmed[pos + 3..];
        if let Some(slash) = rest.find('/') {
            return trimmed[..pos + 3 + slash].to_string();
        }
        return trimmed.to_string();
    }
    String::new()
}

fn parse_header_lines(raw: &str) -> Vec<(String, String)> {
    raw.lines()
        .filter_map(|line| {
            let (k, v) = line.split_once(':')?;
            let key = k.trim();
            if key.is_empty() {
                None
            } else {
                Some((key.to_string(), v.trim().to_string()))
            }
        })
        .collect()
}

fn eval_jsonpath_array<'a>(val: &'a serde_json::Value, path: &str) -> Vec<&'a serde_json::Value> {
    let clean = path.trim().trim_start_matches('$').trim_start_matches('.');
    if clean.is_empty() {
        return vec![val];
    }
    let mut current: Vec<&serde_json::Value> = vec![val];
    for seg in clean.split('.').filter(|s| !s.is_empty()) {
        let mut next = Vec::new();
        if let Some(field) = seg.strip_suffix("[*]") {
            for item in current {
                let target = if field.is_empty() {
                    Some(item)
                } else {
                    item.get(field)
                };
                if let Some(arr) = target.and_then(|v| v.as_array()) {
                    next.extend(arr.iter());
                }
            }
        } else {
            for item in current {
                if let Some(v) = item.get(seg) {
                    next.push(v);
                }
            }
        }
        current = next;
    }
    current
}

fn eval_jsonpath_str(val: &serde_json::Value, path: &str) -> String {
    let clean = path.trim().trim_start_matches('$').trim_start_matches('.');
    if clean.is_empty() {
        return match val {
            serde_json::Value::String(s) => s.clone(),
            serde_json::Value::Number(n) => n.to_string(),
            serde_json::Value::Bool(b) => b.to_string(),
            _ => String::new(),
        };
    }
    let mut cur = val;
    for seg in clean.split('.').filter(|s| !s.is_empty()) {
        let key = seg.trim_end_matches("[*]");
        if let Some(next) = cur.get(key) {
            cur = next;
        } else {
            return String::new();
        }
    }
    match cur {
        serde_json::Value::String(s) => s.clone(),
        serde_json::Value::Number(n) => n.to_string(),
        serde_json::Value::Bool(b) => b.to_string(),
        _ => String::new(),
    }
}

/// Parses GitHub repository, `/tree/<branch>/<subdir>`, or `/git/trees/<branch>` URLs
/// into `(owner, repo, branch, path_prefix)`.
pub fn parse_github_tree_spec(url: &str) -> Option<(String, String, String, String)> {
    let trimmed = url.trim().trim_end_matches('/');
    let without_query = trimmed.split('?').next().unwrap_or(trimmed);
    if let Some(rest) = without_query.strip_prefix("https://api.github.com/repos/") {
        let parts: Vec<&str> = rest.split('/').collect();
        // <owner>/<repo>/git/trees/<branch>
        if parts.len() >= 5 && parts[2] == "git" && parts[3] == "trees" {
            return Some((
                parts[0].to_string(),
                parts[1].to_string(),
                parts[4].to_string(),
                String::new(),
            ));
        }
        return None;
    }
    if let Some(rest) = without_query.strip_prefix("https://github.com/") {
        let parts: Vec<&str> = rest.split('/').filter(|s| !s.is_empty()).collect();
        if parts.len() >= 2 {
            let owner = parts[0].to_string();
            let repo = parts[1].trim_end_matches(".git").to_string();
            if parts.len() >= 4 && parts[2] == "tree" {
                let branch = parts[3].to_string();
                let prefix = parts[4..].join("/");
                return Some((owner, repo, branch, prefix));
            }
            if parts.len() == 2 {
                return Some((owner, repo, "main".to_string(), String::new()));
            }
        }
    }
    None
}

fn encode_github_raw_path(path: &str) -> String {
    path.split('/')
        .map(|seg| urlencoding::encode(seg).replace('+', "%20"))
        .collect::<Vec<_>>()
        .join("/")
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

pub fn extract_player_aaaa_url(html: &str) -> Option<String> {
    let re = Regex::new(r#"(?s)player_aaaa\s*=\s*(\{.*?\})\s*[;<]"#).ok()?;
    let cap = re.captures(html)?;
    let raw_json = cap.get(1)?.as_str();
    let val: serde_json::Value = serde_json::from_str(raw_json).ok()?;
    let raw_url = val.get("url").and_then(|u| u.as_str())?.trim();
    if raw_url.is_empty() {
        return None;
    }
    let encrypt = val
        .get("encrypt")
        .and_then(|e| e.as_i64().or_else(|| e.as_str().and_then(|s| s.parse().ok())))
        .unwrap_or(0);

    let decoded = match encrypt {
        1 => urlencoding::decode(raw_url).map(|c| c.into_owned()).unwrap_or_else(|_| raw_url.to_string()),
        2 => {
            let b64 = base64::engine::general_purpose::STANDARD
                .decode(raw_url.as_bytes())
                .ok()
                .and_then(|b| String::from_utf8(b).ok())
                .unwrap_or_else(|| raw_url.to_string());
            urlencoding::decode(&b64).map(|c| c.into_owned()).unwrap_or(b64)
        }
        _ => raw_url.to_string(),
    };
    let clean = decoded.replace(r"\/", "/");
    if clean.starts_with("http://") || clean.starts_with("https://") {
        Some(clean)
    } else {
        None
    }
}

pub fn sniff_direct_media_url(html_or_json: &str) -> Option<String> {
    if let Some(u) = extract_player_aaaa_url(html_or_json) {
        if u.contains(".m3u8") || u.contains(".mp4") || u.contains(".mpd") {
            return Some(u);
        }
    }
    let normalized = html_or_json.replace(r"\/", "/");
    let re = Regex::new(r#"https?://[^\s"'<>\\]+\.(?:m3u8|mp4|mpd)(?:\?[^\s"'<>\\]*)?"#).ok()?;
    re.find(&normalized).map(|m| m.as_str().to_string())
}

pub fn ani_season_folder_from_rfc2822(pub_date: &str) -> (i32, String) {
    if let Ok(dt) = chrono::DateTime::parse_from_rfc2822(pub_date.trim()) {
        // ANi rounds up 14 days into Jan/Apr/Jul/Oct season folder
        let shifted = dt + chrono::Duration::days(14);
        let year = shifted.format("%Y").to_string().parse::<i32>().unwrap_or(2026);
        let month_num = shifted.format("%m").to_string().parse::<u32>().unwrap_or(10);
        let season_m = match month_num {
            1..=3 => "01",
            4..=6 => "04",
            7..=9 => "07",
            _ => "10",
        };
        return (year, season_m.to_string());
    }
    let now = chrono::Utc::now();
    let y = now.format("%Y").to_string().parse::<i32>().unwrap_or(2026);
    let m = now.format("%m").to_string().parse::<u32>().unwrap_or(10);
    let sm = match m {
        1..=3 => "01",
        4..=6 => "04",
        7..=9 => "07",
        _ => "10",
    };
    (y, sm.to_string())
}

fn matches_ani_keyword(title: &str, keyword: &str) -> bool {
    let kw = keyword.trim().to_lowercase();
    if kw.is_empty() {
        return true;
    }
    let norm_title: String = title
        .to_lowercase()
        .chars()
        .filter(|c| !c.is_whitespace() && !"[]()-_·:：!！?？".contains(*c))
        .collect();
    let norm_kw: String = kw
        .chars()
        .filter(|c| !c.is_whitespace() && !"[]()-_·:：!！?？".contains(*c))
        .collect();
    if !norm_kw.is_empty() && norm_title.contains(&norm_kw) {
        return true;
    }
    let title_lower = title.to_lowercase();
    for tok in kw.split(|c: char| c.is_whitespace() || "[]()-_·:：!！?？/".contains(c)) {
        if tok.chars().count() >= 2 && title_lower.contains(tok) {
            return true;
        }
    }
    false
}

pub fn parse_ani_rss_xml(source: &VideoSource, xml: &str, keyword: &str) -> Vec<SourceSearchRoad> {
    let Ok(item_re) = Regex::new(r"(?s)<item>.*?<title>(.*?)</title>.*?<pubDate>(.*?)</pubDate>.*?</item>") else {
        return Vec::new();
    };
    let Ok(title_re) = Regex::new(r"^\[ANi\]\s+(?:.+?\s[/-]\s\s)?(?P<file>(?P<series>.+?)\s-\s(?P<ep>\d+(?:\.\d+)?)[^\[]*\[.+\])\s*\[MP4\]$") else {
        return Vec::new();
    };

    let mut groups: HashMap<String, Vec<SourceEpisodeLink>> = HashMap::new();
    for cap in item_re.captures_iter(xml) {
        let raw_title = cap[1]
            .replace("<![CDATA[", "")
            .replace("]]>", "")
            .trim()
            .to_string();
        let pub_date = cap[2].trim();
        let Some(tcap) = title_re.captures(&raw_title) else {
            continue;
        };
        let file = tcap.name("file").map(|m| m.as_str()).unwrap_or("");
        let series = tcap.name("series").map(|m| m.as_str().trim()).unwrap_or("ANi");
        if !matches_ani_keyword(series, keyword) && !matches_ani_keyword(&raw_title, keyword) {
            continue;
        }
        let ep_num = tcap
            .name("ep")
            .and_then(|m| m.as_str().parse::<f64>().ok())
            .unwrap_or(1.0) as i32;
        let (year, month) = ani_season_folder_from_rfc2822(pub_date);
        let encoded_file = urlencoding::encode(file).replace('+', "%20");
        let mp4_url = format!("https://resources.ani.rip/{year}-{month}/%5BANi%5D%20{encoded_file}?d=mp4");

        groups.entry(series.to_string()).or_default().push(SourceEpisodeLink {
            episode_number: ep_num,
            label: format!("EP {ep_num}"),
            raw_ref: mp4_url,
        });
    }

    let mut roads = Vec::new();
    for (series, mut eps) in groups {
        eps.sort_by_key(|e| e.episode_number);
        eps.dedup_by_key(|e| e.episode_number);
        roads.push(SourceSearchRoad {
            source_id: source.id.clone(),
            source_name: source.name.clone(),
            anime_title: series.clone(),
            anime_ref: series,
            road_name: "1080P MP4".to_string(),
            episodes: eps,
        });
    }
    roads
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
        priority: 20,
        api_key: String::new(),
        username: String::new(),
        password: String::new(),
        subscription_url: String::new(),
        kazumi_rule: Some(val),
        last_checked_ms: None,
        last_latency_ms: None,
        last_ok: None,
        last_message: None,
    })
}

fn replace_url_vars(template: &str, keyword: &str, id: &str) -> String {
    template
        .replace("{keyword}", &urlencoding::encode(keyword))
        .replace("{page}", "1")
        .replace("{pageSize}", "10")
        .replace("{id}", &urlencoding::encode(id))
}

fn replace_body_vars(template: &str, keyword: &str, id: &str) -> String {
    let kw_escaped = serde_json::to_string(keyword)
        .map(|s| s[1..s.len().saturating_sub(1)].to_string())
        .unwrap_or_else(|_| keyword.to_string());
    let id_escaped = serde_json::to_string(id)
        .map(|s| s[1..s.len().saturating_sub(1)].to_string())
        .unwrap_or_else(|_| id.to_string());
    template
        .replace("{keyword}", &kw_escaped)
        .replace("{page}", "1")
        .replace("{pageSize}", "10")
        .replace("{id}", &id_escaped)
}

async fn send_animeko_json_request(
    client: &reqwest::Client,
    sc: &serde_json::Value,
    req_cfg: &serde_json::Value,
    keyword: &str,
    id: &str,
) -> Option<serde_json::Value> {
    let raw_url = req_cfg.get("url").and_then(|v| v.as_str()).unwrap_or("");
    if raw_url.is_empty() {
        return None;
    }
    let url = replace_url_vars(raw_url, keyword, id);
    let method = req_cfg
        .get("method")
        .and_then(|v| v.as_str())
        .unwrap_or("GET")
        .to_uppercase();
    let ua = sc
        .get("userAgent")
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .unwrap_or("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36");

    let mut builder = if method == "POST" {
        client.post(&url)
    } else {
        client.get(&url)
    };
    builder = builder.header("User-Agent", ua);

    if let Some(h) = sc.get("headers").and_then(|v| v.as_str()) {
        for (k, v) in parse_header_lines(h) {
            builder = builder.header(k, v);
        }
    }
    if let Some(h) = req_cfg.get("headers").and_then(|v| v.as_str()) {
        for (k, v) in parse_header_lines(h) {
            builder = builder.header(k, v);
        }
    }
    if method == "POST" {
        let raw_body = req_cfg.get("body").and_then(|v| v.as_str()).unwrap_or("{}");
        let body_str = replace_body_vars(raw_body, keyword, id);
        builder = builder
            .header("Content-Type", "application/json")
            .body(body_str);
    }
    let resp = builder.timeout(Duration::from_secs(7)).send().await.ok()?;
    resp.json::<serde_json::Value>().await.ok()
}

pub async fn resolve_source_roads(
    client: &reqwest::Client,
    source: &VideoSource,
    keyword: &str,
) -> Vec<SourceSearchRoad> {
    match source.kind.as_str() {
        "ani_rss" => {
            let url = source
                .base_url
                .replace("{keyword}", &urlencoding::encode(keyword));
            let Ok(resp) = client.get(&url).timeout(Duration::from_secs(6)).send().await else {
                return Vec::new();
            };
            let Ok(xml) = resp.text().await else {
                return Vec::new();
            };
            parse_ani_rss_xml(source, &xml, keyword)
        }
        "maccms_json" => {
            let clean = source.base_url.trim_end_matches('/');
            let sep = if clean.contains('?') { '&' } else { '?' };
            let url = format!("{clean}{sep}ac=detail&wd={}", urlencoding::encode(keyword));
            if let Ok(resp) = client.get(&url).timeout(Duration::from_secs(6)).send().await {
                if let Ok(body) = resp.text().await {
                    return parse_maccms_json(source, &body);
                }
            }
            Vec::new()
        }
        "izuko_rule" => {
            // Supports girigiri API rule (`/api.php/Vod/get_list` + `get_detail`) and similar rules
            let Some(rule_wrap) = &source.kazumi_rule else {
                return Vec::new();
            };
            let rule = rule_wrap.get("rule").unwrap_or(rule_wrap);
            let base = rule.get("baseUrl").and_then(|v| v.as_str()).unwrap_or(&source.base_url);
            if base.contains("girigirilove.com") {
                let search_url = format!(
                    "https://m3u8.girigirilove.com/api.php/Vod/get_list?vod_name={}&limit=10&offset=0",
                    urlencoding::encode(keyword)
                );
                let Ok(sr) = client.get(&search_url).timeout(Duration::from_secs(6)).send().await else {
                    return Vec::new();
                };
                let Ok(sv) = sr.json::<serde_json::Value>().await else {
                    return Vec::new();
                };
                let arr_opt = sv
                    .get("info")
                    .and_then(|i| i.get("rows"))
                    .and_then(|r| r.as_array())
                    .or_else(|| sv.get("list").and_then(|l| l.as_array()));
                let Some(arr) = arr_opt else {
                    return Vec::new();
                };
                let mut roads = Vec::new();
                for item in arr.iter().take(5) {
                    if let Some(vid) = item.get("vod_id").and_then(|v| v.as_i64()) {
                        let durl = format!("https://m3u8.girigirilove.com/api.php/Vod/get_detail?vod_id={vid}");
                        if let Ok(dr) = client.get(&durl).timeout(Duration::from_secs(6)).send().await {
                            if let Ok(body) = dr.text().await {
                                let mut parsed = parse_maccms_json(source, &body);
                                for r in &mut parsed {
                                    if r.road_name.eq_ignore_ascii_case("chs") {
                                        r.road_name = "简中".to_string();
                                    } else if r.road_name.eq_ignore_ascii_case("cht") {
                                        r.road_name = "繁中".to_string();
                                    }
                                }
                                roads.extend(parsed);
                            }
                        }
                    }
                }
                return roads;
            }
            Vec::new()
        }
        "izuko_json_api" => {
            let Some(cfg) = &source.kazumi_rule else {
                return Vec::new();
            };
            let sc = cfg.get("searchConfig").unwrap_or(cfg);
            let Some(search_cfg) = sc.get("search") else {
                return Vec::new();
            };
            let Some(search_req) = search_cfg.get("request") else {
                return Vec::new();
            };
            let Some(sv) = send_animeko_json_request(client, sc, search_req, keyword, "").await else {
                return Vec::new();
            };
            let items_path = search_cfg.get("selectItems").and_then(|v| v.as_str()).unwrap_or("$[*]");
            let name_path = search_cfg.get("selectName").and_then(|v| v.as_str()).unwrap_or("$.title");
            let id_path = search_cfg.get("selectId").and_then(|v| v.as_str()).unwrap_or("$.id");

            let mut matched = Vec::new();
            for item in eval_jsonpath_array(&sv, items_path).into_iter().take(5) {
                let item_id = eval_jsonpath_str(item, id_path);
                let title = eval_jsonpath_str(item, name_path);
                if !item_id.is_empty() {
                    matched.push((
                        if title.is_empty() { keyword.to_string() } else { title },
                        item_id,
                    ));
                }
            }

            let Some(subject_cfg) = sc.get("subject") else {
                return Vec::new();
            };
            let Some(subject_req) = subject_cfg.get("request") else {
                return Vec::new();
            };
            let Some(eps_cfg) = subject_cfg.get("episodes") else {
                return Vec::new();
            };
            let eps_path = eps_cfg.get("selectEpisodes").and_then(|v| v.as_str()).unwrap_or("$.episodes[*]");
            let ep_name_path = eps_cfg.get("selectName").and_then(|v| v.as_str()).unwrap_or("$.title");
            let ep_id_path = eps_cfg.get("selectId").and_then(|v| v.as_str()).unwrap_or("$.id");
            let ep_sort_path = eps_cfg.get("selectSort").and_then(|v| v.as_str()).unwrap_or("$.episode_number");
            let ep_video_path = eps_cfg.get("selectVideoUrl").and_then(|v| v.as_str()).unwrap_or("");
            let ch_fmt = subject_cfg.get("channelFormatId").and_then(|v| v.as_str()).unwrap_or("");

            let mut roads = Vec::new();
            for (anime_title, item_id) in matched {
                let Some(sub_val) = send_animeko_json_request(client, sc, subject_req, keyword, &item_id).await else {
                    continue;
                };
                let top_eps = eval_jsonpath_array(&sub_val, eps_path);
                let mut channel_groups: Vec<(String, Vec<&serde_json::Value>)> = Vec::new();

                if ch_fmt == "grouped" {
                    if let Some(grp) = subject_cfg.get("channelFormatGrouped") {
                        let ch_path = grp.get("selectChannels").and_then(|v| v.as_str()).unwrap_or("$.sources[*]");
                        let ch_name_path = grp.get("selectChannelName").and_then(|v| v.as_str()).unwrap_or("$.name");
                        for ch in eval_jsonpath_array(&sub_val, ch_path) {
                            let cname = eval_jsonpath_str(ch, ch_name_path);
                            if !cname.is_empty() {
                                let ch_eps = eval_jsonpath_array(ch, eps_path);
                                let use_eps = if ch_eps.is_empty() { top_eps.clone() } else { ch_eps };
                                if !use_eps.is_empty() {
                                    channel_groups.push((cname, use_eps));
                                }
                            }
                        }
                    }
                } else if ch_fmt == "declared" {
                    if let Some(arr) = subject_cfg
                        .get("channelFormatDeclared")
                        .and_then(|d| d.get("channels"))
                        .and_then(|c| c.as_array())
                    {
                        for c in arr {
                            let s = c.as_str().map(|x| x.to_string()).unwrap_or_else(|| eval_jsonpath_str(c, "$.name"));
                            if !s.is_empty() && !top_eps.is_empty() {
                                channel_groups.push((s, top_eps.clone()));
                            }
                        }
                    }
                }
                if channel_groups.is_empty() && !top_eps.is_empty() {
                    channel_groups.push(("Default".to_string(), top_eps));
                }

                for (ch_name, ep_items) in channel_groups {
                    let mut episodes = Vec::new();
                    for (idx, ep) in ep_items.iter().enumerate() {
                        let eid = eval_jsonpath_str(ep, ep_id_path);
                        let ename = eval_jsonpath_str(ep, ep_name_path);
                        let sort_s = eval_jsonpath_str(ep, ep_sort_path);
                        let ep_num = sort_s
                            .parse::<f64>()
                            .map(|n| n as i32)
                            .unwrap_or((idx + 1) as i32);
                        let direct_video = if !ep_video_path.is_empty() {
                            eval_jsonpath_str(ep, ep_video_path)
                        } else {
                            String::new()
                        };
                        let raw_ref = if direct_video.starts_with("http://") || direct_video.starts_with("https://") {
                            direct_video
                        } else if !eid.is_empty() {
                            format!("jsonapi://{eid}|{ch_name}")
                        } else {
                            continue;
                        };
                        episodes.push(SourceEpisodeLink {
                            episode_number: ep_num,
                            label: if ename.is_empty() { format!("EP {ep_num}") } else { ename },
                            raw_ref,
                        });
                    }
                    if !episodes.is_empty() {
                        roads.push(SourceSearchRoad {
                            source_id: source.id.clone(),
                            source_name: source.name.clone(),
                            anime_title: anime_title.clone(),
                            anime_ref: item_id.clone(),
                            road_name: ch_name,
                            episodes,
                        });
                    }
                }
            }
            roads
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
                .unwrap_or("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36");
            let use_post = rule.get("usePost").and_then(|v| v.as_bool()).unwrap_or(false);
            let req = if use_post {
                client.post(&search_url)
            } else {
                client.get(&search_url)
            };
            let Ok(resp) = req
                .header("User-Agent", ua)
                .timeout(Duration::from_secs(6))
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

            for (anime_title, detail_url) in matches.into_iter().take(5) {
                let Ok(dr) = client
                    .get(&detail_url)
                    .header("User-Agent", ua)
                    .timeout(Duration::from_secs(6))
                    .send()
                    .await
                else {
                    continue;
                };
                let Ok(d_html) = dr.text().await else {
                    continue;
                };
                let doc = Html::parse_document(&d_html);
                let Ok(e_sel) = Selector::parse(if ep_css.is_empty() { "a" } else { &ep_css }) else {
                    continue;
                };

                if road_css.is_empty() {
                    let mut episodes = Vec::new();
                    for (e_idx, ep_el) in doc.select(&e_sel).enumerate() {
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
                            road_name: "Line 1".to_string(),
                            episodes,
                        });
                    }
                } else if let Ok(r_sel) = Selector::parse(&road_css) {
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
            }
            roads
        }
        "izuko_web_selector" => {
            let Some(cfg) = &source.kazumi_rule else {
                return Vec::new();
            };
            let sc = cfg.get("searchConfig").unwrap_or(cfg);
            let search_tmpl = sc.get("searchUrl").and_then(|v| v.as_str()).unwrap_or("");
            if search_tmpl.is_empty() {
                return Vec::new();
            }
            let ua = sc
                .get("matchVideo")
                .and_then(|m| m.get("addHeadersToVideo"))
                .and_then(|h| h.get("userAgent"))
                .and_then(|v| v.as_str())
                .filter(|s| !s.is_empty())
                .or_else(|| {
                    sc.get("userAgent")
                        .and_then(|v| v.as_str())
                        .filter(|s| !s.is_empty())
                })
                .unwrap_or("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36");
            let search_url = search_tmpl.replace("{keyword}", &urlencoding::encode(keyword));
            let Ok(resp) = client
                .get(&search_url)
                .header("User-Agent", ua)
                .timeout(Duration::from_secs(6))
                .send()
                .await
            else {
                return Vec::new();
            };
            let Ok(html) = resp.text().await else {
                return Vec::new();
            };
            let subj_fmt = sc
                .get("subjectFormatId")
                .and_then(|v| v.as_str())
                .unwrap_or("a");
            let detail_links: Vec<(String, String)> = {
                let doc = Html::parse_document(&html);
                let mut links = Vec::new();
                if subj_fmt == "indexed" {
                    let names_css = sc
                        .get("selectorSubjectFormatIndexed")
                        .and_then(|s| s.get("selectNames"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("a");
                    let links_css = sc
                        .get("selectorSubjectFormatIndexed")
                        .and_then(|s| s.get("selectLinks"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("a");
                    if let (Ok(n_sel), Ok(l_sel)) =
                        (Selector::parse(names_css), Selector::parse(links_css))
                    {
                        for (n_el, l_el) in doc.select(&n_sel).zip(doc.select(&l_sel)).take(5) {
                            if let Some(href) = l_el.value().attr("href") {
                                links.push((
                                    n_el.text().collect::<String>().trim().to_string(),
                                    absolutize_url(&source.base_url, href),
                                ));
                            }
                        }
                    }
                } else {
                    let list_css = sc
                        .get("selectorSubjectFormatA")
                        .and_then(|s| s.get("selectLists"))
                        .and_then(|v| v.as_str())
                        .unwrap_or("a");
                    if let Ok(sel) = Selector::parse(list_css) {
                        for el in doc.select(&sel).take(5) {
                            if let Some(href) = el.value().attr("href") {
                                links.push((
                                    el.text().collect::<String>().trim().to_string(),
                                    absolutize_url(&source.base_url, href),
                                ));
                            }
                        }
                    }
                }
                links
            };
            if detail_links.is_empty() {
                return Vec::new();
            }

            let ch_fmt = sc
                .get("channelFormatId")
                .and_then(|v| v.as_str())
                .unwrap_or("index-grouped");
            let mut roads = Vec::new();
            for (anime_title, durl) in detail_links {
                let Ok(dr) = client
                    .get(&durl)
                    .header("User-Agent", ua)
                    .timeout(Duration::from_secs(6))
                    .send()
                    .await
                else {
                    continue;
                };
                let Ok(d_html) = dr.text().await else {
                    continue;
                };
                let parsed_roads = {
                    let ddoc = Html::parse_document(&d_html);
                    let mut out_roads = Vec::new();
                    if ch_fmt == "no-channel" {
                        let ep_css = sc
                            .get("selectorChannelFormatNoChannel")
                            .and_then(|c| c.get("selectEpisodes"))
                            .and_then(|v| v.as_str())
                            .unwrap_or("a");
                        let ep_link_css = sc
                            .get("selectorChannelFormatNoChannel")
                            .and_then(|c| c.get("selectEpisodeLinks"))
                            .and_then(|v| v.as_str())
                            .unwrap_or("");
                        if let Ok(e_sel) = Selector::parse(ep_css) {
                            let l_sel = if !ep_link_css.is_empty() {
                                Selector::parse(ep_link_css).ok()
                            } else {
                                None
                            };
                            let mut episodes = Vec::new();
                            if let Some(link_sel) = l_sel {
                                for (e_idx, (e_el, l_el)) in
                                    ddoc.select(&e_sel).zip(ddoc.select(&link_sel)).enumerate()
                                {
                                    if let Some(href) = l_el.value().attr("href") {
                                        episodes.push(SourceEpisodeLink {
                                            episode_number: (e_idx + 1) as i32,
                                            label: e_el.text().collect::<String>().trim().to_string(),
                                            raw_ref: absolutize_url(&source.base_url, href),
                                        });
                                    }
                                }
                            } else {
                                for (e_idx, e_el) in ddoc.select(&e_sel).enumerate() {
                                    if let Some(href) = e_el.value().attr("href") {
                                        episodes.push(SourceEpisodeLink {
                                            episode_number: (e_idx + 1) as i32,
                                            label: e_el.text().collect::<String>().trim().to_string(),
                                            raw_ref: absolutize_url(&source.base_url, href),
                                        });
                                    }
                                }
                            }
                            if !episodes.is_empty() {
                                out_roads.push(SourceSearchRoad {
                                    source_id: source.id.clone(),
                                    source_name: source.name.clone(),
                                    anime_title: anime_title.clone(),
                                    anime_ref: durl.clone(),
                                    road_name: "Line 1".to_string(),
                                    episodes,
                                });
                            }
                        }
                    } else {
                        let ch_names_css = sc
                            .get("selectorChannelFormatFlattened")
                            .and_then(|c| c.get("selectChannelNames"))
                            .and_then(|v| v.as_str())
                            .unwrap_or("");
                        let ep_css = sc
                            .get("selectorChannelFormatFlattened")
                            .and_then(|c| c.get("selectEpisodeLists"))
                            .and_then(|v| v.as_str())
                            .unwrap_or("ul");
                        let ep_item_css = sc
                            .get("selectorChannelFormatFlattened")
                            .and_then(|c| c.get("selectEpisodesFromList"))
                            .and_then(|v| v.as_str())
                            .unwrap_or("a");
                        let ep_links_css = sc
                            .get("selectorChannelFormatFlattened")
                            .and_then(|c| c.get("selectEpisodeLinksFromList"))
                            .and_then(|v| v.as_str())
                            .unwrap_or("");

                        let ch_names: Vec<String> = if !ch_names_css.is_empty() {
                            Selector::parse(ch_names_css)
                                .ok()
                                .map(|cs| {
                                    ddoc.select(&cs)
                                        .map(|el| el.text().collect::<String>().trim().to_string())
                                        .filter(|s| !s.is_empty())
                                        .collect()
                                })
                                .unwrap_or_default()
                        } else {
                            Vec::new()
                        };
                        if let (Ok(r_sel), Ok(e_sel)) =
                            (Selector::parse(ep_css), Selector::parse(ep_item_css))
                        {
                            let l_sel = if !ep_links_css.is_empty() {
                                Selector::parse(ep_links_css).ok()
                            } else {
                                None
                            };
                            for (r_idx, r_el) in ddoc.select(&r_sel).enumerate() {
                                let mut episodes = Vec::new();
                                if let Some(link_sel) = &l_sel {
                                    for (e_idx, (e_el, l_el)) in
                                        r_el.select(&e_sel).zip(r_el.select(link_sel)).enumerate()
                                    {
                                        if let Some(href) = l_el.value().attr("href") {
                                            episodes.push(SourceEpisodeLink {
                                                episode_number: (e_idx + 1) as i32,
                                                label: e_el.text().collect::<String>().trim().to_string(),
                                                raw_ref: absolutize_url(&source.base_url, href),
                                            });
                                        }
                                    }
                                } else {
                                    for (e_idx, e_el) in r_el.select(&e_sel).enumerate() {
                                        if let Some(href) = e_el.value().attr("href") {
                                            episodes.push(SourceEpisodeLink {
                                                episode_number: (e_idx + 1) as i32,
                                                label: e_el.text().collect::<String>().trim().to_string(),
                                                raw_ref: absolutize_url(&source.base_url, href),
                                            });
                                        }
                                    }
                                }
                                if !episodes.is_empty() {
                                    let road_name = ch_names
                                        .get(r_idx)
                                        .cloned()
                                        .unwrap_or_else(|| format!("Line {}", r_idx + 1));
                                    out_roads.push(SourceSearchRoad {
                                        source_id: source.id.clone(),
                                        source_name: source.name.clone(),
                                        anime_title: anime_title.clone(),
                                        anime_ref: durl.clone(),
                                        road_name,
                                        episodes,
                                    });
                                }
                            }
                        }
                    }
                    out_roads
                };
                roads.extend(parsed_roads);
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

pub fn source_request_headers(source: &VideoSource) -> HashMap<String, String> {
    let mut hdrs = HashMap::new();
    let ua = source
        .kazumi_rule
        .as_ref()
        .and_then(|r| {
            r.get("searchConfig")
                .and_then(|sc| sc.get("matchVideo"))
                .and_then(|m| m.get("addHeadersToVideo"))
                .and_then(|h| h.get("userAgent"))
                .or_else(|| r.get("searchConfig").and_then(|sc| sc.get("userAgent")))
                .or_else(|| r.get("rule").and_then(|rl| rl.get("matchVideo")).and_then(|m| m.get("addHeadersToVideo")).and_then(|h| h.get("userAgent")))
                .or_else(|| r.get("userAgent"))
        })
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .unwrap_or("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36");
    hdrs.insert("User-Agent".to_string(), ua.to_string());

    let referer = source
        .kazumi_rule
        .as_ref()
        .and_then(|r| {
            r.get("searchConfig")
                .and_then(|sc| sc.get("play"))
                .and_then(|p| p.get("referer"))
                .or_else(|| {
                    r.get("searchConfig")
                        .and_then(|sc| sc.get("matchVideo"))
                        .and_then(|m| m.get("addHeadersToVideo"))
                        .and_then(|h| h.get("referer"))
                })
        })
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .unwrap_or(&source.base_url);
    if !referer.is_empty() && referer.starts_with("http") {
        hdrs.insert("Referer".to_string(), referer.to_string());
    }
    hdrs
}

async fn verify_stream_http_probe(
    client: &reqwest::Client,
    url: &str,
    headers: &HashMap<String, String>,
) -> Result<u64, String> {
    let start = Instant::now();
    let lower = url.to_lowercase();
    if lower.contains(".m3u8") {
        let mut req = client.get(url).timeout(Duration::from_secs(7));
        for (k, v) in headers {
            req = req.header(k.as_str(), v.as_str());
        }
        let resp = req.send().await.map_err(|e| e.to_string())?;
        if !resp.status().is_success() {
            return Err(format!("HLS HTTP {}", resp.status().as_u16()));
        }
        let body = resp.text().await.map_err(|e| e.to_string())?;
        if !body.contains("#EXTM3U") {
            return Err("Invalid HLS playlist".to_string());
        }
        let next_uri = body
            .lines()
            .map(|l| l.trim())
            .find(|l| !l.is_empty() && !l.starts_with('#'));
        if let Some(rel) = next_uri {
            let sub_url = absolutize_url(url, rel);
            let mut sub_req = client.get(&sub_url).timeout(Duration::from_secs(7));
            for (k, v) in headers {
                sub_req = sub_req.header(k.as_str(), v.as_str());
            }
            let sub_resp = sub_req.send().await.map_err(|e| e.to_string())?;
            if !sub_resp.status().is_success() {
                return Err(format!("Segment HTTP {}", sub_resp.status().as_u16()));
            }
            if sub_url.to_lowercase().contains(".m3u8") {
                let sub_txt = sub_resp.text().await.map_err(|e| e.to_string())?;
                if let Some(seg_rel) = sub_txt
                    .lines()
                    .map(|l| l.trim())
                    .find(|l| !l.is_empty() && !l.starts_with('#'))
                {
                    let seg_url = absolutize_url(&sub_url, seg_rel);
                    let mut seg_req = client
                        .get(&seg_url)
                        .header("Range", "bytes=0-65535")
                        .timeout(Duration::from_secs(7));
                    for (k, v) in headers {
                        seg_req = seg_req.header(k.as_str(), v.as_str());
                    }
                    let seg_resp = seg_req.send().await.map_err(|e| e.to_string())?;
                    if !seg_resp.status().is_success() {
                        return Err(format!("TS HTTP {}", seg_resp.status().as_u16()));
                    }
                    let bytes = seg_resp.bytes().await.map_err(|e| e.to_string())?;
                    if bytes.len() < 1024 {
                        return Err("Empty HLS segment".to_string());
                    }
                }
            }
        }
        return Ok(start.elapsed().as_millis() as u64);
    }

    let mut req = client
        .get(url)
        .header("Range", "bytes=0-131071")
        .timeout(Duration::from_secs(8));
    for (k, v) in headers {
        req = req.header(k.as_str(), v.as_str());
    }
    let resp = req.send().await.map_err(|e| e.to_string())?;
    let status = resp.status();
    if !status.is_success() && status.as_u16() != 206 {
        return Err(format!("Media HTTP {}", status.as_u16()));
    }
    let ctype = resp
        .headers()
        .get("content-type")
        .and_then(|v| v.to_str().ok())
        .unwrap_or("")
        .to_lowercase();
    if ctype.contains("text/html") {
        return Err("Returned HTML instead of video".to_string());
    }
    let bytes = resp.bytes().await.map_err(|e| e.to_string())?;
    if bytes.len() < 8192 {
        return Err(format!("Media too short ({}B)", bytes.len()));
    }
    if bytes.starts_with(b"<html") || bytes.starts_with(b"<!DOCTYPE") || bytes.starts_with(b"<!doctype") {
        return Err("HTML body instead of video".to_string());
    }
    Ok(start.elapsed().as_millis() as u64)
}

/// Virtually verifies that a media stream URL actually decodes cleanly up to 1 second.
/// Uses silent FFmpeg (`-t 1 -f null -`) on desktop, falling back to HTTP/HLS segment probing
/// on Android or if FFmpeg is unavailable.
pub async fn verify_stream_playable_1s(
    client: &reqwest::Client,
    url: &str,
    headers: &HashMap<String, String>,
) -> Result<u64, String> {
    if !url.starts_with("http://") && !url.starts_with("https://") {
        return Err("Invalid stream URL scheme".to_string());
    }
    #[cfg(not(target_os = "android"))]
    {
        use std::process::Stdio;
        use tokio::io::AsyncReadExt;

        let start = Instant::now();
        let ff = crate::sr::resolve_ffmpeg_bin();
        let mut cmd = tokio::process::Command::new(&ff);
        cmd.args(["-v", "error", "-nostdin", "-rw_timeout", "6000000"])
            .kill_on_drop(true);
        if !headers.is_empty() {
            let mut hdr_blob = String::new();
            for (k, v) in headers {
                hdr_blob.push_str(&format!("{k}: {v}\r\n"));
            }
            cmd.args(["-headers", &hdr_blob]);
        }
        cmd.args(["-i", url, "-t", "1", "-f", "null", "-"])
            .stdin(Stdio::null())
            .stdout(Stdio::null())
            .stderr(Stdio::piped());

        #[cfg(windows)]
        {
            const CREATE_NO_WINDOW: u32 = 0x08000000;
            cmd.creation_flags(CREATE_NO_WINDOW);
        }

        if let Ok(mut child) = cmd.spawn() {
            let err_pipe = child.stderr.take();
            return match tokio::time::timeout(Duration::from_secs(9), child.wait()).await {
                Ok(Ok(status)) if status.success() => Ok(start.elapsed().as_millis() as u64),
                Ok(Ok(status)) => {
                    let mut err_msg = String::new();
                    if let Some(mut pipe) = err_pipe {
                        let _ = tokio::time::timeout(
                            Duration::from_millis(500),
                            pipe.read_to_string(&mut err_msg),
                        )
                        .await;
                    }
                    let first_line = err_msg
                        .lines()
                        .map(|l| l.trim())
                        .find(|l| !l.is_empty())
                        .unwrap_or("FFmpeg decode error");
                    let snippet: String = first_line.chars().take(120).collect();
                    if snippet.is_empty() {
                        Err(format!("FFmpeg exit {:?}", status.code()))
                    } else {
                        Err(snippet)
                    }
                }
                Ok(Err(e)) => Err(e.to_string()),
                Err(_) => {
                    let _ = child.kill().await;
                    Err("1s decode timeout".to_string())
                }
            };
        }
    }

    verify_stream_http_probe(client, url, headers).await
}

pub async fn resolve_episode_play_url(
    client: &reqwest::Client,
    source: &VideoSource,
    raw_ref: &str,
) -> Result<String, String> {
    if source.kind == "izuko_json_api" && raw_ref.starts_with("jsonapi://") {
        let rest = &raw_ref["jsonapi://".len()..];
        let (ep_id, ch_name) = rest.split_once('|').unwrap_or((rest, ""));
        let cfg = source
            .kazumi_rule
            .as_ref()
            .ok_or_else(|| "Missing JSON-API config".to_string())?;
        let sc = cfg.get("searchConfig").unwrap_or(cfg);
        let play_cfg = sc
            .get("play")
            .ok_or_else(|| "Missing JSON-API play config".to_string())?;
        let req_cfg = play_cfg
            .get("request")
            .ok_or_else(|| "Missing JSON-API play request".to_string())?;
        let pv = send_animeko_json_request(client, sc, req_cfg, "", ep_id)
            .await
            .ok_or_else(|| "Failed to query JSON-API playback endpoint".to_string())?;
        let cand_path = play_cfg
            .get("selectCandidates")
            .and_then(|v| v.as_str())
            .unwrap_or("$.candidates[*]");
        let cand_ch_path = play_cfg
            .get("selectCandidateChannel")
            .and_then(|v| v.as_str())
            .unwrap_or("$.source_name");
        let cand_url_path = play_cfg
            .get("selectVideoUrl")
            .and_then(|v| v.as_str())
            .unwrap_or("$.url");
        let cands = eval_jsonpath_array(&pv, cand_path);

        let mut ordered_urls: Vec<String> = Vec::new();
        for c in &cands {
            let cname = eval_jsonpath_str(c, cand_ch_path);
            let url = eval_jsonpath_str(c, cand_url_path);
            if (url.starts_with("http://") || url.starts_with("https://"))
                && (ch_name.is_empty()
                    || cname.eq_ignore_ascii_case(ch_name)
                    || cname.contains(ch_name))
                && !ordered_urls.contains(&url)
            {
                ordered_urls.push(url);
            }
        }
        for c in &cands {
            let url = eval_jsonpath_str(c, cand_url_path);
            if (url.starts_with("http://") || url.starts_with("https://"))
                && !ordered_urls.contains(&url)
            {
                ordered_urls.push(url);
            }
        }
        if ordered_urls.is_empty() {
            return Err("No playable candidate returned by JSON-API source".to_string());
        }

        let mut hdrs = source_request_headers(source);
        if let Some(vh) = play_cfg.get("videoHeaders").and_then(|v| v.as_str()) {
            for (k, v) in parse_header_lines(vh) {
                hdrs.insert(k, v);
            }
        }
        let mut last_err = String::from("No playable candidate passed 1s check");
        for u in ordered_urls {
            match verify_stream_playable_1s(client, &u, &hdrs).await {
                Ok(_) => return Ok(u),
                Err(e) => last_err = e,
            }
        }
        return Err(last_err);
    }

    let lower = raw_ref.to_lowercase();
    if lower.contains(".m3u8")
        || lower.contains(".mp4")
        || lower.contains(".mpd")
        || lower.contains("d=mp4")
        || lower.contains("/videos/")
    {
        return Ok(raw_ref.to_string());
    }
    let ua = source
        .kazumi_rule
        .as_ref()
        .and_then(|r| {
            r.get("searchConfig")
                .and_then(|sc| sc.get("matchVideo"))
                .and_then(|m| m.get("addHeadersToVideo"))
                .and_then(|h| h.get("userAgent"))
                .or_else(|| r.get("userAgent"))
        })
        .and_then(|v| v.as_str())
        .filter(|s| !s.is_empty())
        .unwrap_or("Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/126.0.0.0 Safari/537.36");

    let resp = client
        .get(raw_ref)
        .header("User-Agent", ua)
        .header("Referer", &source.base_url)
        .timeout(Duration::from_secs(8))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let body = resp.text().await.map_err(|e| e.to_string())?;
    if let Some(u) = sniff_direct_media_url(&body) {
        return Ok(u);
    }

    // Try following player_aaaa URL if it's an embedded player page
    if let Some(embed_url) = extract_player_aaaa_url(&body) {
        if let Ok(r2) = client
            .get(&embed_url)
            .header("User-Agent", ua)
            .header("Referer", raw_ref)
            .timeout(Duration::from_secs(6))
            .send()
            .await
        {
            if let Ok(b2) = r2.text().await {
                if let Some(u2) = sniff_direct_media_url(&b2) {
                    return Ok(u2);
                }
            }
        }
    }

    Err("Could not extract direct .m3u8/.mp4 URL from episode page".to_string())
}

pub async fn resolve_verified_play_url(
    client: &reqwest::Client,
    source: &VideoSource,
    raw_ref: &str,
) -> Result<(String, u64), String> {
    let start = Instant::now();
    let url = resolve_episode_play_url(client, source, raw_ref).await?;
    if source.kind == "izuko_json_api" && raw_ref.starts_with("jsonapi://") {
        // Already 1s-verified inside candidate fallback loop
        return Ok((url, start.elapsed().as_millis() as u64));
    }
    let hdrs = source_request_headers(source);
    let probe_ms = verify_stream_playable_1s(client, &url, &hdrs).await?;
    Ok((url, probe_ms))
}

pub async fn test_source_health(
    client: &reqwest::Client,
    source: &VideoSource,
) -> SourceHealthResult {
    let start = Instant::now();
    let mut roads = resolve_source_roads(client, source, "芙莉莲").await;
    if roads.is_empty() {
        roads = resolve_source_roads(client, source, "鬼灭之刃").await;
    }

    let first_ep = roads.iter().find_map(|r| r.episodes.first().map(|e| &e.raw_ref));
    let Some(raw_ref) = first_ep else {
        let latency_ms = start.elapsed().as_millis() as u64;
        return SourceHealthResult {
            source_id: source.id.clone(),
            ok: false,
            latency_ms,
            message: "No search matches".to_string(),
        };
    };

    match resolve_verified_play_url(client, source, raw_ref).await {
        Ok((_url, play_ms)) => SourceHealthResult {
            source_id: source.id.clone(),
            ok: true,
            latency_ms: play_ms,
            message: format!("Playable 1s ({play_ms}ms)"),
        },
        Err(reason) => {
            let latency_ms = start.elapsed().as_millis() as u64;
            SourceHealthResult {
                source_id: source.id.clone(),
                ok: false,
                latency_ms,
                message: format!("Invalid: {reason}"),
            }
        }
    }
}

pub fn group_roads_by_title(roads: Vec<SourceSearchRoad>) -> Vec<SourceMatchedTitle> {
    let mut items: Vec<SourceMatchedTitle> = Vec::new();
    for road in roads {
        if let Some(existing) = items
            .iter_mut()
            .find(|it| it.anime_title == road.anime_title && it.anime_ref == road.anime_ref)
        {
            existing.roads.push(road);
        } else {
            items.push(SourceMatchedTitle {
                anime_title: road.anime_title.clone(),
                anime_ref: road.anime_ref.clone(),
                roads: vec![road],
            });
        }
    }
    items
}

pub async fn search_single_source_grouped(
    client: &reqwest::Client,
    source: &VideoSource,
    keyword: &str,
) -> SourceSearchGroup {
    let roads = resolve_source_roads(client, source, keyword).await;
    let items = group_roads_by_title(roads);
    let anti_crawler = source
        .kazumi_rule
        .as_ref()
        .and_then(|r| r.get("antiCrawlerEnabled"))
        .and_then(|v| v.as_bool())
        .unwrap_or(false);

    let (status, message) = if !items.is_empty() {
        ("success".to_string(), format!("{} 个结果", items.len()))
    } else if anti_crawler {
        ("captcha".to_string(), "需要验证".to_string())
    } else {
        ("no_result".to_string(), "无结果".to_string())
    };

    SourceSearchGroup {
        source_id: source.id.clone(),
        source_name: source.name.clone(),
        source_kind: source.kind.clone(),
        keyword: keyword.to_string(),
        status,
        message,
        items,
    }
}

pub fn parse_single_animeko_media_source(
    sub_url: &str,
    ms: &serde_json::Value,
) -> Option<VideoSource> {
    let factory = ms.get("factoryId").and_then(|v| v.as_str()).unwrap_or("");
    let args = ms.get("arguments")?;
    let name = args.get("name").and_then(|v| v.as_str()).unwrap_or("").trim();
    if name.is_empty() {
        return None;
    }
    let lower_name = name.to_lowercase();
    let slug: String = lower_name
        .chars()
        .map(|c| if c.is_ascii_alphanumeric() { c } else { '-' })
        .collect();
    let stable_id = ms
        .get("id")
        .and_then(|v| v.as_str())
        .map(|s| s.trim())
        .filter(|s| !s.is_empty())
        .map(|s| s.to_string())
        .unwrap_or_else(|| format!("animeko-{factory}-{slug}"));
    let tier = args.get("tier").and_then(|v| v.as_i64());

    match factory {
        "rss" => {
            let surl = args
                .get("searchConfig")
                .and_then(|s| s.get("searchUrl"))
                .and_then(|v| v.as_str())?;
            Some(VideoSource {
                id: stable_id,
                name: name.to_string(),
                kind: "ani_rss".to_string(),
                base_url: surl.to_string(),
                enabled: true,
                priority: 1,
                api_key: String::new(),
                username: String::new(),
                password: String::new(),
                subscription_url: sub_url.to_string(),
                kazumi_rule: Some(args.clone()),
                last_checked_ms: None,
                last_latency_ms: None,
                last_ok: None,
                last_message: None,
            })
        }
        "json-api" => {
            let sc = args.get("searchConfig")?;
            let search_req_url = sc
                .get("search")
                .and_then(|s| s.get("request"))
                .and_then(|r| r.get("url"))
                .and_then(|v| v.as_str())
                .unwrap_or("");
            let base_url = sc
                .get("baseUrl")
                .and_then(|v| v.as_str())
                .filter(|s| !s.is_empty())
                .map(|s| s.to_string())
                .unwrap_or_else(|| origin_of_url(search_req_url));
            if base_url.is_empty() {
                return None;
            }
            Some(VideoSource {
                id: stable_id,
                name: name.to_string(),
                kind: "izuko_json_api".to_string(),
                base_url,
                enabled: true,
                priority: 2 + tier.unwrap_or(0) as i32,
                api_key: String::new(),
                username: String::new(),
                password: String::new(),
                subscription_url: sub_url.to_string(),
                kazumi_rule: Some(args.clone()),
                last_checked_ms: None,
                last_latency_ms: None,
                last_ok: None,
                last_message: None,
            })
        }
        "rule" => {
            let base_url = args
                .get("rule")
                .and_then(|r| r.get("baseUrl"))
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .to_string();
            if base_url.is_empty() {
                return None;
            }
            Some(VideoSource {
                id: stable_id,
                name: name.to_string(),
                kind: "izuko_rule".to_string(),
                base_url,
                enabled: true,
                priority: 4 + tier.unwrap_or(1) as i32,
                api_key: String::new(),
                username: String::new(),
                password: String::new(),
                subscription_url: sub_url.to_string(),
                kazumi_rule: Some(args.clone()),
                last_checked_ms: None,
                last_latency_ms: None,
                last_ok: None,
                last_message: None,
            })
        }
        "web-selector" => {
            let default_enabled =
                !(lower_name.contains("hanime") || lower_name.contains("里番"));
            let sc = args.get("searchConfig")?;
            let raw_base = sc
                .get("rawBaseUrl")
                .and_then(|v| v.as_str())
                .unwrap_or("")
                .trim();
            let search_url = sc
                .get("searchUrl")
                .and_then(|v| v.as_str())
                .unwrap_or("");
            let base_url = if !raw_base.is_empty() {
                raw_base.to_string()
            } else {
                origin_of_url(search_url)
            };
            if base_url.is_empty() {
                return None;
            }
            Some(VideoSource {
                id: stable_id,
                name: name.to_string(),
                kind: "izuko_web_selector".to_string(),
                base_url,
                enabled: default_enabled,
                priority: 10 + (tier.unwrap_or(3) as i32) * 3,
                api_key: String::new(),
                username: String::new(),
                password: String::new(),
                subscription_url: sub_url.to_string(),
                kazumi_rule: Some(args.clone()),
                last_checked_ms: None,
                last_latency_ms: None,
                last_ok: None,
                last_message: None,
            })
        }
        _ => None,
    }
}

pub fn parse_izuko_subscription_json(sub_url: &str, val: &serde_json::Value) -> Vec<VideoSource> {
    let mut out = Vec::new();
    let Some(list) = val
        .get("exportedMediaSourceDataList")
        .and_then(|e| e.get("mediaSources"))
        .and_then(|m| m.as_array())
    else {
        return out;
    };
    for ms in list {
        if let Some(src) = parse_single_animeko_media_source(sub_url, ms) {
            out.push(src);
        }
    }
    out
}

pub fn parse_any_source_json(sub_url: &str, val: &serde_json::Value) -> Vec<VideoSource> {
    if val.get("exportedMediaSourceDataList").is_some() {
        return parse_izuko_subscription_json(sub_url, val);
    }
    if val.get("factoryId").is_some() && val.get("arguments").is_some() {
        return parse_single_animeko_media_source(sub_url, val)
            .into_iter()
            .collect();
    }
    if val.get("searchList").is_some() || val.get("searchURL").is_some() {
        if let Ok(mut s) = parse_kazumi_rule_json(&val.to_string()) {
            s.subscription_url = sub_url.to_string();
            return vec![s];
        }
    }
    if let Some(arr) = val
        .as_array()
        .or_else(|| val.get("sources").and_then(|s| s.as_array()))
        .or_else(|| val.get("rules").and_then(|s| s.as_array()))
    {
        let mut parsed = Vec::new();
        for item in arr {
            if item.get("factoryId").is_some() && item.get("arguments").is_some() {
                if let Some(s) = parse_single_animeko_media_source(sub_url, item) {
                    parsed.push(s);
                }
            } else if item.get("searchList").is_some() || item.get("searchURL").is_some() {
                if let Ok(mut s) = parse_kazumi_rule_json(&item.to_string()) {
                    s.subscription_url = sub_url.to_string();
                    parsed.push(s);
                }
            } else if let Ok(mut s) = serde_json::from_value::<VideoSource>(item.clone()) {
                s.subscription_url = sub_url.to_string();
                parsed.push(s);
            }
        }
        return parsed;
    }
    Vec::new()
}

fn should_fetch_github_json(path: &str, prefix: &str) -> bool {
    if !path.ends_with(".json") {
        return false;
    }
    if !prefix.is_empty() && !path.starts_with(prefix) {
        return false;
    }
    let lower = path.to_lowercase();
    if lower.starts_with(".github/")
        || lower.starts_with("subs/bt/")
        || lower.contains("/bt/")
        || lower.ends_with("package.json")
        || lower.ends_with("tsconfig.json")
        || lower.ends_with("index.json")
        || lower.ends_with("subscription.json")
        || lower.ends_with("all.json")
        || lower.ends_with("bt.json")
    {
        return false;
    }
    true
}

fn dedup_sources_by_id(sources: Vec<VideoSource>) -> Vec<VideoSource> {
    let mut seen = std::collections::HashSet::new();
    let mut out = Vec::new();
    for s in sources {
        if seen.insert(s.id.clone()) {
            out.push(s);
        }
    }
    out
}

pub async fn fetch_subscription_sources(
    client: &reqwest::Client,
    sub: &SourceSubscription,
) -> Result<Vec<VideoSource>, String> {
    // 1. GitHub repository / tree / recursive tree auto-discovery
    if let Some((owner, repo, branch, prefix)) = parse_github_tree_spec(&sub.url) {
        let tree_api = format!(
            "https://api.github.com/repos/{owner}/{repo}/git/trees/{branch}?recursive=1"
        );
        let resp = client
            .get(&tree_api)
            .header("User-Agent", "IzukoCompanion/1.0")
            .timeout(Duration::from_secs(12))
            .send()
            .await
            .map_err(|e| e.to_string())?;
        let tree_val: serde_json::Value = resp.json().await.map_err(|e| e.to_string())?;
        let Some(entries) = tree_val.get("tree").and_then(|t| t.as_array()) else {
            return Err("GitHub tree response missing 'tree' array".to_string());
        };
        let mut futs = Vec::new();
        for entry in entries {
            let etype = entry.get("type").and_then(|v| v.as_str()).unwrap_or("");
            let path = entry.get("path").and_then(|v| v.as_str()).unwrap_or("");
            if etype != "blob" || !should_fetch_github_json(path, &prefix) {
                continue;
            }
            if futs.len() >= 40 {
                break;
            }
            let encoded_path = encode_github_raw_path(path);
            let raw_url =
                format!("https://raw.githubusercontent.com/{owner}/{repo}/{branch}/{encoded_path}");
            let c = client.clone();
            let sub_url = sub.url.clone();
            futs.push(async move {
                let r = c
                    .get(&raw_url)
                    .header("User-Agent", "IzukoCompanion/1.0")
                    .timeout(Duration::from_secs(10))
                    .send()
                    .await
                    .ok()?;
                let v: serde_json::Value = r.json().await.ok()?;
                Some(parse_any_source_json(&sub_url, &v))
            });
        }
        let mut parsed = Vec::new();
        for res in futures_util::future::join_all(futs).await.into_iter().flatten() {
            parsed.extend(res);
        }
        return Ok(dedup_sources_by_id(parsed));
    }

    let resp = client
        .get(&sub.url)
        .header("User-Agent", "IzukoCompanion/1.0")
        .timeout(Duration::from_secs(12))
        .send()
        .await
        .map_err(|e| e.to_string())?;
    let val: serde_json::Value = resp.json().await.map_err(|e| e.to_string())?;

    // 2. GitHub /contents directory listing
    if sub.url.contains("api.github.com/repos/") && sub.url.contains("/contents") {
        if let Some(arr) = val.as_array() {
            let mut futs = Vec::new();
            for item in arr {
                let itype = item.get("type").and_then(|v| v.as_str()).unwrap_or("");
                let name = item.get("name").and_then(|v| v.as_str()).unwrap_or("");
                let dl = item.get("download_url").and_then(|v| v.as_str()).unwrap_or("");
                if itype == "file" && name.ends_with(".json") && !dl.is_empty() && futs.len() < 40 {
                    let c = client.clone();
                    let dl_owned = dl.to_string();
                    let sub_url = sub.url.clone();
                    futs.push(async move {
                        let r = c
                            .get(&dl_owned)
                            .header("User-Agent", "IzukoCompanion/1.0")
                            .timeout(Duration::from_secs(10))
                            .send()
                            .await
                            .ok()?;
                        let v: serde_json::Value = r.json().await.ok()?;
                        Some(parse_any_source_json(&sub_url, &v))
                    });
                }
            }
            let mut parsed = Vec::new();
            for res in futures_util::future::join_all(futs).await.into_iter().flatten() {
                parsed.extend(res);
            }
            return Ok(dedup_sources_by_id(parsed));
        }
    }

    // 3. Direct Izuko / Animeko exportedMediaSourceDataList or single object
    if val.get("exportedMediaSourceDataList").is_some()
        || (val.get("factoryId").is_some() && val.get("arguments").is_some())
    {
        return Ok(dedup_sources_by_id(parse_any_source_json(&sub.url, &val)));
    }

    let arr_opt = val
        .as_array()
        .or_else(|| val.get("sources").and_then(|s| s.as_array()))
        .or_else(|| val.get("rules").and_then(|s| s.as_array()));

    if let Some(arr) = arr_opt {
        // 4. Detect KazumiRules index.json (entries have `name` & `version`, without `searchURL`)
        let is_kazumi_index = arr.first().is_some_and(|first| {
            first.get("name").is_some()
                && first.get("searchURL").is_none()
                && first.get("baseUrl").is_none()
        });
        if is_kazumi_index {
            let base_dir = sub
                .url
                .rsplit_once('/')
                .map(|(b, _)| format!("{b}/"))
                .unwrap_or_else(|| sub.url.clone());
            let mut futs = Vec::new();
            for item in arr.iter().take(25) {
                if let Some(rule_name) = item.get("name").and_then(|n| n.as_str()) {
                    let rule_url = format!("{base_dir}{}.json", urlencoding::encode(rule_name));
                    let c = client.clone();
                    let sub_url = sub.url.clone();
                    futs.push(async move {
                        let r = c.get(&rule_url).timeout(Duration::from_secs(8)).send().await.ok()?;
                        let txt = r.text().await.ok()?;
                        let mut s = parse_kazumi_rule_json(&txt).ok()?;
                        s.subscription_url = sub_url;
                        Some(s)
                    });
                }
            }
            let mut parsed = Vec::new();
            for res in futures_util::future::join_all(futs).await.into_iter().flatten() {
                parsed.push(res);
            }
            return Ok(dedup_sources_by_id(parsed));
        }
    }

    Ok(dedup_sources_by_id(parse_any_source_json(&sub.url, &val)))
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
            last_message: None,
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
    fn converts_positional_kazumi_xpath_to_css() {
        let (css, attr) = xpath_to_css("//div[2]/div/h5/a/@href");
        assert_eq!(css, "div:nth-of-type(2) > div > h5 > a");
        assert_eq!(attr.as_deref(), Some("href"));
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
    fn sniffs_direct_m3u8_and_player_aaaa_encrypted_urls() {
        let html = r#"<script>var player_aaaa={"flag":"play","encrypt":1,"url":"https%3A%2F%2Fcdn.example.com%2Fep1%2Findex.m3u8"};</script>"#;
        let found = sniff_direct_media_url(html).unwrap();
        assert_eq!(found, "https://cdn.example.com/ep1/index.m3u8");

        let b64 = base64::engine::general_purpose::STANDARD
            .encode("https%3A%2F%2Fcdn.example.com%2Fep2%2Findex.m3u8");
        let html2 = format!(r#"<script>var player_aaaa={{"encrypt":2,"url":"{b64}"}};</script>"#);
        let found2 = sniff_direct_media_url(&html2).unwrap();
        assert_eq!(found2, "https://cdn.example.com/ep2/index.m3u8");
    }

    #[test]
    fn parses_ani_rss_to_direct_mp4_url() {
        let src = VideoSource {
            id: "ani".to_string(),
            name: "ANi".to_string(),
            kind: "ani_rss".to_string(),
            base_url: "https://share.dmhy.org/topics/rss/rss.xml?keyword=ANi+{keyword}".to_string(),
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
            last_message: None,
        };
        let xml = r#"<rss><channel><item><title>[ANi] Oregairu - 01 [1080P][Baha][WEB-DL][AAC AVC][CHT][MP4]</title><pubDate>Fri, 09 Oct 2026 12:00:00 +0800</pubDate></item></channel></rss>"#;
        let roads = parse_ani_rss_xml(&src, xml, "Oregairu");
        assert_eq!(roads.len(), 1);
        assert_eq!(roads[0].episodes[0].episode_number, 1);
        assert!(roads[0].episodes[0].raw_ref.starts_with("https://resources.ani.rip/2026-10/%5BANi%5D%20Oregairu"));
        // Unrelated keyword should be filtered out
        assert!(parse_ani_rss_xml(&src, xml, "葬送的芙莉莲").is_empty());
    }

    #[test]
    fn parses_grouped_xifan_episodes_and_girigiri_rows() {
        let sub_val = serde_json::json!({
            "sources": [
                {
                    "name": "主线-1",
                    "episodes": [
                        {"id": 47468, "episode_number": 6, "title": "讨伐委托"}
                    ]
                }
            ]
        });
        let channels = eval_jsonpath_array(&sub_val, "$.sources[*]");
        assert_eq!(channels.len(), 1);
        assert_eq!(eval_jsonpath_str(channels[0], "$.name"), "主线-1");
        let ch_eps = eval_jsonpath_array(channels[0], "$.episodes[*]");
        assert_eq!(ch_eps.len(), 1);
        assert_eq!(eval_jsonpath_str(ch_eps[0], "$.id"), "47468");

        let giri_search = serde_json::json!({
            "info": {
                "rows": [
                    {"vod_id": 26879, "vod_name": "葬送的芙莉莲 第二季"}
                ]
            }
        });
        let rows = giri_search
            .get("info")
            .and_then(|i| i.get("rows"))
            .and_then(|r| r.as_array())
            .unwrap();
        assert_eq!(rows.len(), 1);
        assert_eq!(rows[0].get("vod_id").and_then(|v| v.as_i64()), Some(26879));
    }

    #[test]
    fn parses_animeko_json_api_and_single_source() {
        let val = serde_json::json!({
            "id": "xifan-dongman",
            "factoryId": "json-api",
            "version": 1,
            "arguments": {
                "name": "稀饭动漫",
                "tier": 0,
                "searchConfig": {
                    "baseUrl": "https://api.xifanacg.com",
                    "search": { "request": { "url": "https://api.xifanacg.com/rpc/search", "method": "POST" }, "selectItems": "$[*]", "selectName": "$.title", "selectId": "$.id" },
                    "subject": { "request": { "url": "https://api.xifanacg.com/rpc/detail" }, "episodes": { "selectEpisodes": "$.episodes[*]", "selectName": "$.title", "selectId": "$.id", "selectSort": "$.episode_number" }, "channelFormatId": "grouped", "channelFormatGrouped": { "selectChannels": "$.sources[*]", "selectChannelName": "$.name" } },
                    "play": { "request": { "url": "https://api.xifanacg.com/play" }, "selectCandidates": "$.candidates[*]", "selectCandidateChannel": "$.source_name", "selectVideoUrl": "$.url" }
                }
            }
        });
        let sources = parse_any_source_json("https://example.com/sub.json", &val);
        assert_eq!(sources.len(), 1);
        assert_eq!(sources[0].id, "xifan-dongman");
        assert_eq!(sources[0].kind, "izuko_json_api");
        assert_eq!(sources[0].priority, 2);
        assert_eq!(sources[0].base_url, "https://api.xifanacg.com");

        // Test JSONPath helpers
        let sample = serde_json::json!({
            "episodes": [{"id": 101, "title": "Ep 1"}],
            "sources": [{"name": "LineA"}]
        });
        let eps = eval_jsonpath_array(&sample, "$.episodes[*]");
        assert_eq!(eps.len(), 1);
        assert_eq!(eval_jsonpath_str(eps[0], "$.id"), "101");
        assert_eq!(eval_jsonpath_str(eps[0], "$.title"), "Ep 1");
    }

    #[test]
    fn parses_github_repo_and_tree_urls() {
        assert_eq!(
            parse_github_tree_spec("https://github.com/creamycake-anime/animeko-subs"),
            Some((
                "creamycake-anime".to_string(),
                "animeko-subs".to_string(),
                "main".to_string(),
                String::new()
            ))
        );
        assert_eq!(
            parse_github_tree_spec("https://github.com/creamycake-anime/animeko-subs/tree/main/subs/web"),
            Some((
                "creamycake-anime".to_string(),
                "animeko-subs".to_string(),
                "main".to_string(),
                "subs/web".to_string()
            ))
        );
        assert_eq!(
            parse_github_tree_spec("https://api.github.com/repos/creamycake-anime/animeko-subs/git/trees/main?recursive=1"),
            Some((
                "creamycake-anime".to_string(),
                "animeko-subs".to_string(),
                "main".to_string(),
                String::new()
            ))
        );
        assert!(parse_github_tree_spec("https://raw.githubusercontent.com/Predidit/KazumiRules/main/index.json").is_none());
    }

    #[test]
    fn parses_animeko_web_selector_indexed_and_no_channel() {
        let ms = serde_json::json!({
            "id": "age-dongman",
            "factoryId": "web-selector",
            "version": 2,
            "arguments": {
                "name": "AGE动漫",
                "tier": 1,
                "searchConfig": {
                    "searchUrl": "https://www.agedm.org/search?query={keyword}",
                    "subjectFormatId": "indexed",
                    "selectorSubjectFormatIndexed": {
                        "selectNames": ".thumb-txt",
                        "selectLinks": ".thumb-menu > a"
                    },
                    "channelFormatId": "no-channel",
                    "selectorChannelFormatNoChannel": {
                        "selectEpisodes": "a.ep"
                    }
                }
            }
        });
        let src = parse_single_animeko_media_source("https://example.com/sub", &ms).unwrap();
        assert_eq!(src.id, "age-dongman");
        assert_eq!(src.kind, "izuko_web_selector");
        assert_eq!(src.priority, 13);
        assert_eq!(src.base_url, "https://www.agedm.org");
    }

    #[test]
    fn groups_multiple_seasons_for_human_verification() {
        let mk = |title: &str, href: &str, road: &str| SourceSearchRoad {
            source_id: "giri".to_string(),
            source_name: "girigiri愛動漫".to_string(),
            anime_title: title.to_string(),
            anime_ref: href.to_string(),
            road_name: road.to_string(),
            episodes: vec![SourceEpisodeLink {
                episode_number: 1,
                label: "EP 1".to_string(),
                raw_ref: "https://cdn.test/1.mp4".to_string(),
            }],
        };
        let grouped = group_roads_by_title(vec![
            mk("我的青春恋爱物语果然有问题 完", "/3", "简中"),
            mk("我的青春恋爱物语果然有问题 完", "/3", "繁中"),
            mk("我的青春恋爱物语果然有问题", "/1", "简中"),
            mk("我的青春恋爱物语果然有问题 续", "/2", "简中"),
        ]);
        assert_eq!(grouped.len(), 3);
        assert_eq!(grouped[0].anime_title, "我的青春恋爱物语果然有问题 完");
        assert_eq!(grouped[0].roads.len(), 2);
        assert_eq!(grouped[1].anime_title, "我的青春恋爱物语果然有问题");
        assert_eq!(grouped[2].anime_title, "我的青春恋爱物语果然有问题 续");
    }
}
