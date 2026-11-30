use crate::downloads::{enqueue_download, QueueDownloadRequest};
use crate::i18n::{get_i18n, I18n};
use crate::roku::{self, RokuDevice, RokuPlayPayload};
use crate::server::{resolve_playback_plan, PlaybackPlan, PlaybackPlanRequest};
use crate::sources::engine::{
    fetch_subscription_sources, parse_kazumi_rule_json, resolve_episode_play_url,
    resolve_source_roads, test_source_health, SourceSearchRoad,
};
use crate::sources::{self, AnimeEpisode, AnimeSubject, CalendarDay};
use crate::sr::{self, SrCapabilities};
use crate::state::{
    AppConfig, AppState, DownloadRecord, FavoriteItem, HistoryItem, PeerInfo, SourceSubscription,
    VideoSource,
};
use eframe::egui;
use std::collections::HashMap;
use std::sync::mpsc::{self, Receiver, Sender};
use std::sync::Arc;
use std::time::{Duration, Instant};

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum Tab {
    Popular,
    Timeline,
    Search,
    Collect,
    History,
    Downloads,
    Projector,
    Sources,
    Settings,
}

#[derive(Clone, Copy, PartialEq, Eq)]
pub enum CastTarget {
    SelfDevice,
    Roku,
}

#[derive(Clone)]
pub struct PendingCast {
    pub subject: AnimeSubject,
    pub ep_num: i32,
    pub ep_title: String,
    pub online_url: String,
    pub target: CastTarget,
    pub prefer_sr: bool,
}

pub enum UiEvent {
    Toast(String),
    Trending(Result<Vec<AnimeSubject>, String>),
    Calendar(Result<Vec<CalendarDay>, String>),
    SearchResults(Result<Vec<AnimeSubject>, String>),
    DetailLoaded(i64, AnimeSubject, Vec<AnimeEpisode>),
    RoadsLoaded(Vec<SourceSearchRoad>),
    SrCaps(SrCapabilities),
    RokuDiscovered(Vec<RokuDevice>),
    DownloadsList(Vec<DownloadRecord>),
    PlaybackPlanned {
        pending: PendingCast,
        plan: Result<PlaybackPlan, String>,
    },
    CastFinished {
        pending: PendingCast,
        plan: PlaybackPlan,
        result: roku::RokuCastResult,
    },
    RefreshSnapshot {
        cfg: AppConfig,
        sources: Vec<VideoSource>,
        subs: Vec<SourceSubscription>,
        favs: Vec<FavoriteItem>,
        history: Vec<HistoryItem>,
        peers: Vec<PeerInfo>,
    },
}

pub struct IzukoEguiApp {
    state: Arc<AppState>,
    rt: tokio::runtime::Handle,
    tx: Sender<UiEvent>,
    rx: Receiver<UiEvent>,

    tab: Tab,
    cfg: AppConfig,
    sr_caps: SrCapabilities,
    peers: Vec<PeerInfo>,

    trending: Vec<AnimeSubject>,
    calendar: Vec<CalendarDay>,
    active_weekday: usize,
    search_query: String,
    search_results: Vec<AnimeSubject>,

    selected_anime: Option<AnimeSubject>,
    detail_episodes: Vec<AnimeEpisode>,
    detail_roads: Vec<SourceSearchRoad>,
    active_road_idx: usize,
    selected_ep: i32,
    prefer_sr: bool,

    sources: Vec<VideoSource>,
    subs: Vec<SourceSubscription>,
    favorites: Vec<FavoriteItem>,
    history: Vec<HistoryItem>,
    downloads: Vec<DownloadRecord>,
    discovered_roku: Vec<RokuDevice>,

    // Form fields
    new_sub_name: String,
    new_sub_url: String,
    new_src_name: String,
    new_src_kind: String,
    new_src_url: String,
    new_src_key: String,
    kazumi_raw: String,
    remote_text: String,
    dev_password: String,

    // Modals & toast
    toast: Option<(String, Instant)>,
    phone_offline_pending: Option<PendingCast>,
    proj_unreachable_pending: Option<(PendingCast, PlaybackPlan, String)>,
    busy_text: Option<String>,
    last_poll: Instant,
}

impl IzukoEguiApp {
    pub fn new(
        cc: &eframe::CreationContext<'_>,
        state: Arc<AppState>,
        rt: tokio::runtime::Handle,
    ) -> Self {
        egui_extras::install_image_loaders(&cc.egui_ctx);
        let (tx, rx) = mpsc::channel();
        let cfg = state.store.blocking_read().config.clone();

        let app = Self {
            state,
            rt,
            tx,
            rx,
            tab: Tab::Popular,
            prefer_sr: cfg.sr_enabled,
            cfg,
            sr_caps: SrCapabilities {
                supported_on_this_device: true,
                ffmpeg_available: false,
                libplacebo_available: false,
                gpu_encoder: "probing...".to_string(),
                available_encoders: Vec::new(),
            },
            peers: Vec::new(),
            trending: Vec::new(),
            calendar: Vec::new(),
            active_weekday: 0,
            search_query: String::new(),
            search_results: Vec::new(),
            selected_anime: None,
            detail_episodes: Vec::new(),
            detail_roads: Vec::new(),
            active_road_idx: 0,
            selected_ep: 1,
            sources: Vec::new(),
            subs: Vec::new(),
            favorites: Vec::new(),
            history: Vec::new(),
            downloads: Vec::new(),
            discovered_roku: Vec::new(),
            new_sub_name: String::new(),
            new_sub_url: String::new(),
            new_src_name: String::new(),
            new_src_kind: "maccms_json".to_string(),
            new_src_url: String::new(),
            new_src_key: String::new(),
            kazumi_raw: String::new(),
            remote_text: String::new(),
            dev_password: String::new(),
            toast: None,
            phone_offline_pending: None,
            proj_unreachable_pending: None,
            busy_text: None,
            last_poll: Instant::now(),
        };

        app.refresh_snapshot(&cc.egui_ctx);
        app.probe_sr(&cc.egui_ctx);
        app.load_trending(&cc.egui_ctx);
        app.load_calendar(&cc.egui_ctx);
        app.load_downloads(&cc.egui_ctx);
        app
    }

    fn show_toast(&mut self, msg: impl Into<String>) {
        self.toast = Some((msg.into(), Instant::now()));
    }

    fn refresh_snapshot(&self, ctx: &egui::Context) {
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let store = state.store.read().await.clone();
            let peers: Vec<PeerInfo> = state.peers.read().await.values().cloned().collect();
            let _ = tx.send(UiEvent::RefreshSnapshot {
                cfg: store.config,
                sources: store.sources,
                subs: store.subscriptions,
                favs: store.favorites,
                history: store.history,
                peers,
            });
            ctx.request_repaint();
        });
    }

    fn probe_sr(&self, ctx: &egui::Context) {
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let caps = sr::probe_capabilities().await;
            let _ = tx.send(UiEvent::SrCaps(caps));
            ctx.request_repaint();
        });
    }

    fn load_trending(&self, ctx: &egui::Context) {
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let token = state.store.read().await.config.bgm_token.clone();
            let res = sources::bgm_trending(&state.http_client, &token).await;
            let _ = tx.send(UiEvent::Trending(res));
            ctx.request_repaint();
        });
    }

    fn load_calendar(&self, ctx: &egui::Context) {
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let token = state.store.read().await.config.bgm_token.clone();
            let res = sources::bgm_calendar(&state.http_client, &token).await;
            let _ = tx.send(UiEvent::Calendar(res));
            ctx.request_repaint();
        });
    }

    fn run_search(&self, ctx: &egui::Context) {
        let kw = self.search_query.trim().to_string();
        if kw.is_empty() {
            return;
        }
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let token = state.store.read().await.config.bgm_token.clone();
            let res = sources::bgm_search(&state.http_client, &kw, &token).await;
            let _ = tx.send(UiEvent::SearchResults(res));
            ctx.request_repaint();
        });
    }

    fn open_anime_detail(&mut self, item: AnimeSubject, ctx: &egui::Context) {
        self.selected_anime = Some(item.clone());
        self.detail_episodes.clear();
        self.detail_roads.clear();
        self.active_road_idx = 0;
        self.selected_ep = 1;

        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx1 = ctx.clone();
        let sid = item.id;
        self.rt.spawn(async move {
            let token = state.store.read().await.config.bgm_token.clone();
            if let Ok((sub, eps)) = sources::bgm_subject_detail(&state.http_client, sid, &token).await {
                let _ = tx.send(UiEvent::DetailLoaded(sid, sub, eps));
                ctx1.request_repaint();
            }
        });

        let state2 = self.state.clone();
        let tx2 = self.tx.clone();
        let ctx2 = ctx.clone();
        let title = item.title.clone();
        let orig = item.original_title.clone();
        self.rt.spawn(async move {
            let sources = {
                let mut list = state2.store.read().await.sources.clone();
                list.retain(|s| s.enabled);
                list.sort_by_key(|s| s.priority);
                list
            };
            let mut out = Vec::new();
            for src in sources.iter().take(6) {
                let mut r = resolve_source_roads(&state2.http_client, src, &title).await;
                if r.is_empty() && !orig.is_empty() && orig != title {
                    r = resolve_source_roads(&state2.http_client, src, &orig).await;
                }
                out.append(&mut r);
            }
            let _ = tx2.send(UiEvent::RoadsLoaded(out));
            ctx2.request_repaint();
        });
    }

    fn load_downloads(&self, ctx: &egui::Context) {
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let mut all = state.store.read().await.downloads.clone();
            let peer_urls: Vec<String> = {
                let peers = state.peers.read().await;
                let cfg = &state.store.read().await.config;
                let mut u: Vec<String> = peers.values().filter(|p| p.online).map(|p| p.base_url.clone()).collect();
                if !cfg.peer_pc_url.is_empty() && !u.contains(&cfg.peer_pc_url) {
                    u.push(cfg.peer_pc_url.clone());
                }
                if !cfg.peer_phone_url.is_empty() && !u.contains(&cfg.peer_phone_url) {
                    u.push(cfg.peer_phone_url.clone());
                }
                u
            };
            for purl in peer_urls {
                if let Ok(r) = state
                    .http_client
                    .get(format!("{}/api/downloads", purl.trim_end_matches('/')))
                    .timeout(Duration::from_millis(1400))
                    .send()
                    .await
                {
                    if let Ok(list) = r.json::<Vec<DownloadRecord>>().await {
                        all.extend(list);
                    }
                }
            }
            let _ = tx.send(UiEvent::DownloadsList(all));
            ctx.request_repaint();
        });
    }

    fn resolve_and_play(&mut self, pending: PendingCast, skip_phone_prompt: bool, ctx: &egui::Context) {
        self.busy_text = Some(if matches!(pending.target, CastTarget::Roku) {
            "Waking Sharp TX-LJ222K & preparing stream...".to_string()
        } else {
            "Preparing playback...".to_string()
        });
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        let roads = self.detail_roads.clone();
        let road_idx = self.active_road_idx;

        self.rt.spawn(async move {
            let mut online_url = pending.online_url.clone();
            if online_url.is_empty() && !roads.is_empty() {
                let mut ordered = Vec::new();
                if let Some(r) = roads.get(road_idx) {
                    ordered.push(r);
                }
                for (i, r) in roads.iter().enumerate() {
                    if i != road_idx {
                        ordered.push(r);
                    }
                }
                let srcs = state.store.read().await.sources.clone();
                for r in ordered {
                    if let Some(ep) = r
                        .episodes
                        .iter()
                        .find(|e| e.episode_number == pending.ep_num)
                        .or_else(|| r.episodes.get((pending.ep_num.max(1) - 1) as usize))
                    {
                        if let Some(src) = srcs.iter().find(|s| s.id == r.source_id) {
                            if let Ok(u) = resolve_episode_play_url(&state.http_client, src, &ep.raw_ref).await {
                                online_url = u;
                                break;
                            }
                        }
                    }
                }
            }

            let req = PlaybackPlanRequest {
                subject_id: pending.subject.id,
                episode_number: pending.ep_num,
                online_stream_url: online_url,
                headers: HashMap::new(),
                target: match pending.target {
                    CastTarget::Roku => "roku".to_string(),
                    CastTarget::SelfDevice => "self".to_string(),
                },
                prefer_sr: pending.prefer_sr,
                skip_phone_prompt,
                resume_sec: 0,
            };
            let plan = resolve_playback_plan(&state, req).await;
            let _ = tx.send(UiEvent::PlaybackPlanned { pending, plan });
            ctx.request_repaint();
        });
    }

    fn launch_native_player(&self, title: &str, url: &str) -> Result<(), String> {
        // Try mpv first, then ffplay (installed via Gyan.FFmpeg)
        let title_arg = format!("--force-media-title={title}");
        if std::process::Command::new("mpv")
            .args([&title_arg, url])
            .spawn()
            .is_ok()
        {
            return Ok(());
        }

        let ffplay_candidates = [
            "ffplay".to_string(),
            format!(
                r"{}\Microsoft\WinGet\Links\ffplay.exe",
                std::env::var("LOCALAPPDATA").unwrap_or_default()
            ),
        ];
        for bin in ffplay_candidates {
            if std::process::Command::new(&bin)
                .args(["-window_title", title, "-autoexit", url])
                .spawn()
                .is_ok()
            {
                return Ok(());
            }
        }
        Err("Neither mpv nor ffplay found on PATH".to_string())
    }

    fn execute_cast_to_roku(&self, pending: PendingCast, plan: PlaybackPlan, ctx: &egui::Context) {
        let state = self.state.clone();
        let tx = self.tx.clone();
        let ctx = ctx.clone();
        self.rt.spawn(async move {
            let cfg = state.store.read().await.config.clone();
            let payload = RokuPlayPayload {
                subject_id: pending.subject.id,
                episode_number: pending.ep_num,
                title: pending.subject.title.clone(),
                episode_title: pending.ep_title.clone(),
                stream_url: plan.stream_url.clone(),
                fallback_stream_url: plan.fallback_stream_url.clone(),
                stream_format: plan.stream_format.clone(),
                resume_sec: 0,
                danmaku_id: 0,
                sr_session_id: plan.sr_session_id.clone(),
                sr_host: plan.sr_host.clone(),
                origin: plan.origin.clone(),
            };
            let result = roku::wake_and_play(
                &state.http_client,
                &cfg.saved_roku_ip,
                &cfg.saved_roku_mac,
                &payload,
            )
            .await;
            if result.ok && !result.used_ip.is_empty() && result.used_ip != cfg.saved_roku_ip {
                let mut s = state.store.write().await;
                s.config.saved_roku_ip = result.used_ip.clone();
                drop(s);
                let _ = state.persist().await;
            }
            let _ = tx.send(UiEvent::CastFinished {
                pending,
                plan,
                result,
            });
            ctx.request_repaint();
        });
    }

    fn drain_events(&mut self, ctx: &egui::Context) {
        while let Ok(ev) = self.rx.try_recv() {
            match ev {
                UiEvent::Toast(m) => self.show_toast(m),
                UiEvent::Trending(Ok(items)) => self.trending = items,
                UiEvent::Trending(Err(e)) => self.show_toast(format!("Bangumi trending error: {e}")),
                UiEvent::Calendar(Ok(days)) => self.calendar = days,
                UiEvent::Calendar(Err(_)) => {}
                UiEvent::SearchResults(Ok(items)) => self.search_results = items,
                UiEvent::SearchResults(Err(e)) => self.show_toast(format!("Search error: {e}")),
                UiEvent::DetailLoaded(sid, sub, eps) => {
                    if self.selected_anime.as_ref().map(|a| a.id) == Some(sid) {
                        self.selected_anime = Some(sub);
                        self.detail_episodes = eps;
                    }
                }
                UiEvent::RoadsLoaded(roads) => self.detail_roads = roads,
                UiEvent::SrCaps(caps) => self.sr_caps = caps,
                UiEvent::RokuDiscovered(devs) => {
                    if let Some(first) = devs.first() {
                        self.cfg.saved_roku_ip = first.ip.clone();
                        self.cfg.saved_roku_mac = if !first.wifi_mac.is_empty() {
                            first.wifi_mac.clone()
                        } else {
                            first.ethernet_mac.clone()
                        };
                        self.cfg.saved_roku_name = first.friendly_name.clone();
                        let state = self.state.clone();
                        let cfg = self.cfg.clone();
                        self.rt.spawn(async move {
                            state.store.write().await.config = cfg;
                            let _ = state.persist().await;
                        });
                        self.show_toast(format!("Paired {} ({})", first.friendly_name, first.ip));
                    } else {
                        self.show_toast("No Roku device answered SSDP scan.");
                    }
                    self.discovered_roku = devs;
                }
                UiEvent::DownloadsList(list) => self.downloads = list,
                UiEvent::PlaybackPlanned { pending, plan } => {
                    self.busy_text = None;
                    match plan {
                        Ok(p) if p.status == "phone_offline_has_download" => {
                            self.phone_offline_pending = Some(pending);
                        }
                        Ok(p) => match pending.target {
                            CastTarget::SelfDevice => {
                                let title = format!("{} - EP {}", pending.subject.title, pending.ep_num);
                                match self.launch_native_player(&title, &p.stream_url) {
                                    Ok(()) => self.show_toast(format!("Playing ({})", p.note)),
                                    Err(e) => self.show_toast(e),
                                }
                            }
                            CastTarget::Roku => {
                                self.busy_text = Some("Casting to Sharp TX-LJ222K...".to_string());
                                self.execute_cast_to_roku(pending, p, ctx);
                            }
                        },
                        Err(e) => self.show_toast(e),
                    }
                }
                UiEvent::CastFinished {
                    pending,
                    plan,
                    result,
                } => {
                    self.busy_text = None;
                    if result.ok {
                        self.show_toast(format!("{} ({})", result.message, plan.origin));
                    } else if result.unreachable {
                        self.proj_unreachable_pending =
                            Some((pending, plan, result.message));
                    } else {
                        self.show_toast(result.message);
                    }
                }
                UiEvent::RefreshSnapshot {
                    cfg,
                    sources,
                    subs,
                    favs,
                    history,
                    peers,
                } => {
                    self.cfg = cfg;
                    self.sources = sources;
                    self.subs = subs;
                    self.favorites = favs;
                    self.history = history;
                    self.peers = peers;
                }
            }
        }
    }

    fn render_anime_grid(&mut self, ui: &mut egui::Ui, items: &[AnimeSubject], ctx: &egui::Context) {
        let avail = ui.available_width();
        let card_w = 175.0_f32;
        let cols = ((avail / (card_w + 14.0)).floor() as usize).max(2);

        egui::ScrollArea::vertical().show(ui, |ui| {
            let mut picked: Option<AnimeSubject> = None;
            for chunk in items.chunks(cols) {
                ui.horizontal(|ui| {
                    for item in chunk {
                        egui::Frame::none()
                            .fill(egui::Color32::from_rgb(22, 27, 38))
                            .rounding(10.0)
                            .stroke(egui::Stroke::new(1.0_f32, egui::Color32::from_rgb(38, 46, 66)))
                            .inner_margin(8.0)
                            .show(ui, |ui| {
                                ui.set_width(card_w);
                                ui.set_height(285.0);
                                if !item.poster.is_empty() {
                                    ui.add(
                                        egui::Image::from_uri(&item.poster)
                                            .fit_to_exact_size(egui::vec2(card_w, 225.0))
                                            .rounding(8.0),
                                    );
                                } else {
                                    ui.allocate_space(egui::vec2(card_w, 225.0));
                                }
                                ui.add_space(4.0);
                                let title_btn = ui.add(
                                    egui::Button::new(
                                        egui::RichText::new(&item.title)
                                            .size(13.0)
                                            .strong()
                                            .color(egui::Color32::WHITE),
                                    )
                                    .frame(false)
                                    .wrap(),
                                );
                                if !item.score.is_empty() && item.score != "0.0" {
                                    ui.label(
                                        egui::RichText::new(format!("★ {}", item.score))
                                            .size(11.0)
                                            .color(egui::Color32::from_rgb(255, 209, 102)),
                                    );
                                }
                                if title_btn.clicked() {
                                    picked = Some(item.clone());
                                }
                            });
                        ui.add_space(6.0);
                    }
                });
                ui.add_space(8.0);
            }
            if let Some(p) = picked {
                self.open_anime_detail(p, ctx);
            }
        });
    }

    fn render_detail(&mut self, ui: &mut egui::Ui, t: I18n, ctx: &egui::Context) {
        let Some(detail) = self.selected_anime.clone() else {
            return;
        };

        if ui.button("← Back").clicked() {
            self.selected_anime = None;
            return;
        }
        ui.add_space(8.0);

        egui::ScrollArea::vertical().show(ui, |ui| {
            egui::Frame::none()
                .fill(egui::Color32::from_rgb(22, 27, 38))
                .rounding(12.0)
                .inner_margin(16.0)
                .show(ui, |ui| {
                    ui.horizontal(|ui| {
                        if !detail.poster.is_empty() {
                            ui.add(
                                egui::Image::from_uri(&detail.poster)
                                    .fit_to_exact_size(egui::vec2(180.0, 250.0))
                                    .rounding(10.0),
                            );
                        }
                        ui.add_space(12.0);
                        ui.vertical(|ui| {
                            ui.heading(
                                egui::RichText::new(&detail.title)
                                    .size(22.0)
                                    .color(egui::Color32::WHITE),
                            );
                            ui.label(
                                egui::RichText::new(format!(
                                    "★ {}   ·   {}   ·   {}",
                                    detail.score,
                                    detail.date,
                                    detail.tags.join(" / ")
                                ))
                                .color(egui::Color32::from_rgb(255, 209, 102)),
                            );
                            ui.add_space(6.0);
                            ui.add(
                                egui::Label::new(
                                    egui::RichText::new(&detail.summary)
                                        .size(13.0)
                                        .color(egui::Color32::from_rgb(200, 210, 224)),
                                )
                                .wrap(),
                            );
                            ui.add_space(10.0);

                            ui.horizontal_wrapped(|ui| {
                                let ep_title = self
                                    .detail_episodes
                                    .iter()
                                    .find(|e| e.sort == self.selected_ep)
                                    .map(|e| e.title.clone())
                                    .unwrap_or_else(|| format!("EP {}", self.selected_ep));

                                let wake_btn = egui::Button::new(
                                    egui::RichText::new(format!(
                                        "{} (EP {})",
                                        t.wake_and_play, self.selected_ep
                                    ))
                                    .color(egui::Color32::WHITE)
                                    .strong(),
                                )
                                .fill(egui::Color32::from_rgb(91, 140, 255));
                                if ui.add(wake_btn).clicked() {
                                    self.resolve_and_play(
                                        PendingCast {
                                            subject: detail.clone(),
                                            ep_num: self.selected_ep,
                                            ep_title: ep_title.clone(),
                                            online_url: String::new(),
                                            target: CastTarget::Roku,
                                            prefer_sr: self.prefer_sr && self.sr_caps.ffmpeg_available,
                                        },
                                        false,
                                        ctx,
                                    );
                                }

                                if ui.button(t.play_here).clicked() {
                                    self.resolve_and_play(
                                        PendingCast {
                                            subject: detail.clone(),
                                            ep_num: self.selected_ep,
                                            ep_title: ep_title.clone(),
                                            online_url: String::new(),
                                            target: CastTarget::SelfDevice,
                                            prefer_sr: self.prefer_sr && self.sr_caps.ffmpeg_available,
                                        },
                                        false,
                                        ctx,
                                    );
                                }

                                if ui.button(t.download_ep).clicked() {
                                    let state = self.state.clone();
                                    let tx = self.tx.clone();
                                    let ctx = ctx.clone();
                                    let roads = self.detail_roads.clone();
                                    let ridx = self.active_road_idx;
                                    let ep_num = self.selected_ep;
                                    let d_clone = detail.clone();
                                    self.rt.spawn(async move {
                                        let mut url = String::new();
                                        if let Some(r) = roads.get(ridx) {
                                            if let Some(ep) = r.episodes.iter().find(|e| e.episode_number == ep_num) {
                                                let srcs = state.store.read().await.sources.clone();
                                                if let Some(s) = srcs.iter().find(|x| x.id == r.source_id) {
                                                    url = resolve_episode_play_url(&state.http_client, s, &ep.raw_ref)
                                                        .await
                                                        .unwrap_or_default();
                                                }
                                            }
                                        }
                                        if url.is_empty() {
                                            let _ = tx.send(UiEvent::Toast("No source URL matched to download.".to_string()));
                                        } else {
                                            let res = enqueue_download(
                                                state.clone(),
                                                QueueDownloadRequest {
                                                    subject_id: d_clone.id,
                                                    anime_title: d_clone.title,
                                                    episode_number: ep_num,
                                                    episode_title: ep_title,
                                                    stream_url: url,
                                                    headers: HashMap::new(),
                                                    source_id: "detail".to_string(),
                                                },
                                            )
                                            .await;
                                            match res {
                                                Ok(_) => {
                                                    let _ = tx.send(UiEvent::Toast("Download queued!".to_string()));
                                                }
                                                Err(e) => {
                                                    let _ = tx.send(UiEvent::Toast(e));
                                                }
                                            }
                                        }
                                        ctx.request_repaint();
                                    });
                                }

                                let is_fav = self.favorites.iter().any(|f| f.subject_id == detail.id);
                                if ui.button(if is_fav { t.in_collect } else { t.add_collect }).clicked() {
                                    let state = self.state.clone();
                                    let tx = self.tx.clone();
                                    let ctx = ctx.clone();
                                    let d = detail.clone();
                                    self.rt.spawn(async move {
                                        {
                                            let mut s = state.store.write().await;
                                            if let Some(pos) = s.favorites.iter().position(|f| f.subject_id == d.id) {
                                                s.favorites.remove(pos);
                                            } else {
                                                s.favorites.insert(
                                                    0,
                                                    FavoriteItem {
                                                        subject_id: d.id,
                                                        title: d.title,
                                                        original_title: d.original_title,
                                                        poster: d.poster,
                                                        score: d.score,
                                                        summary: d.summary,
                                                        added_at: chrono::Utc::now().to_rfc3339(),
                                                    },
                                                );
                                            }
                                        }
                                        let _ = state.persist().await;
                                        let store = state.store.read().await.clone();
                                        let peers: Vec<PeerInfo> = state.peers.read().await.values().cloned().collect();
                                        let _ = tx.send(UiEvent::RefreshSnapshot {
                                            cfg: store.config,
                                            sources: store.sources,
                                            subs: store.subscriptions,
                                            favs: store.favorites,
                                            history: store.history,
                                            peers,
                                        });
                                        ctx.request_repaint();
                                    });
                                }

                                ui.checkbox(
                                    &mut self.prefer_sr,
                                    format!("{} ({}, {})", t.use_sr, self.cfg.sr_preset, self.sr_caps.gpu_encoder),
                                );
                            });
                        });
                    });
                });

            ui.add_space(12.0);
            ui.label(egui::RichText::new("Matched Sources").strong());
            if self.detail_roads.is_empty() {
                ui.label(
                    egui::RichText::new("No online sources matched yet (add MacCMS / Jellyfin / Kazumi rules in Sources tab).")
                        .size(12.0)
                        .color(egui::Color32::GRAY),
                );
            } else {
                ui.horizontal_wrapped(|ui| {
                    for (idx, r) in self.detail_roads.iter().enumerate() {
                        if ui
                            .selectable_label(
                                self.active_road_idx == idx,
                                format!("{} · {} ({})", r.source_name, r.road_name, r.episodes.len()),
                            )
                            .clicked()
                        {
                            self.active_road_idx = idx;
                        }
                    }
                });
            }

            ui.add_space(12.0);
            ui.label(egui::RichText::new("Episodes").strong());
            let ep_count = if self.detail_episodes.is_empty() {
                detail.eps.max(12)
            } else {
                self.detail_episodes.len() as i32
            };
            ui.horizontal_wrapped(|ui| {
                for n in 1..=ep_count {
                    let dl_tag = self
                        .downloads
                        .iter()
                        .find(|d| d.subject_id == detail.id && d.episode_number == n && d.status == "completed")
                        .map(|d| format!(" [{}]", d.device_role.to_uppercase()))
                        .unwrap_or_default();
                    if ui
                        .selectable_label(self.selected_ep == n, format!("EP {n}{dl_tag}"))
                        .clicked()
                    {
                        self.selected_ep = n;
                    }
                }
            });
        });
    }
}

impl eframe::App for IzukoEguiApp {
    fn update(&mut self, ctx: &egui::Context, _frame: &mut eframe::Frame) {
        self.drain_events(ctx);

        if self.last_poll.elapsed() > Duration::from_secs(6) {
            self.last_poll = Instant::now();
            self.refresh_snapshot(ctx);
            if self.tab == Tab::Downloads {
                self.load_downloads(ctx);
            }
        }

        let t = get_i18n(&self.cfg.lang);

        // Left Kazumi Navigation SidePanel
        egui::SidePanel::left("nav_panel")
            .default_width(210.0)
            .resizable(false)
            .show(ctx, |ui| {
                ui.add_space(10.0);
                ui.heading(
                    egui::RichText::new(t.app_title)
                        .size(20.0)
                        .strong()
                        .color(egui::Color32::from_rgb(91, 140, 255)),
                );
                ui.add_space(6.0);
                let sr_status = if self.sr_caps.ffmpeg_available {
                    format!("PC SR Ready ({})", self.sr_caps.gpu_encoder)
                } else {
                    "FFmpeg missing".to_string()
                };
                ui.label(egui::RichText::new(sr_status).size(11.0).color(egui::Color32::LIGHT_GREEN));
                let phone_up = self.peers.iter().any(|p| p.online && p.role == "phone");
                ui.label(
                    egui::RichText::new(if phone_up { "Phone Online" } else { "Phone Offline" })
                        .size(11.0)
                        .color(if phone_up {
                            egui::Color32::LIGHT_GREEN
                        } else {
                            egui::Color32::GRAY
                        }),
                );
                if !self.cfg.saved_roku_ip.is_empty() {
                    ui.label(
                        egui::RichText::new(format!("Roku: {}", self.cfg.saved_roku_ip))
                            .size(11.0)
                            .color(egui::Color32::LIGHT_BLUE),
                    );
                }

                ui.separator();
                let tabs = [
                    (Tab::Popular, t.popular),
                    (Tab::Timeline, t.timeline),
                    (Tab::Search, t.search),
                    (Tab::Collect, t.collect),
                    (Tab::History, t.history),
                    (Tab::Downloads, t.downloads),
                    (Tab::Projector, t.projector),
                    (Tab::Sources, t.sources),
                    (Tab::Settings, t.settings),
                ];
                for (id, label) in tabs {
                    if ui
                        .selectable_label(self.tab == id && self.selected_anime.is_none(), label)
                        .clicked()
                    {
                        self.selected_anime = None;
                        self.tab = id;
                        if id == Tab::Downloads {
                            self.load_downloads(ctx);
                        }
                    }
                }
            });

        // Main Central Panel
        egui::CentralPanel::default().show(ctx, |ui| {
            if let Some(busy) = &self.busy_text {
                ui.horizontal(|ui| {
                    ui.spinner();
                    ui.label(egui::RichText::new(busy).color(egui::Color32::from_rgb(91, 140, 255)));
                });
                ui.separator();
            }

            if self.selected_anime.is_some() {
                self.render_detail(ui, t, ctx);
                return;
            }

            match self.tab {
                Tab::Popular => {
                    ui.horizontal(|ui| {
                        ui.heading(t.popular);
                        if ui.button("↻").clicked() {
                            self.load_trending(ctx);
                        }
                    });
                    ui.add_space(8.0);
                    let list = self.trending.clone();
                    self.render_anime_grid(ui, &list, ctx);
                }
                Tab::Timeline => {
                    ui.heading(t.timeline);
                    ui.horizontal_wrapped(|ui| {
                        for (i, wd) in t.weekdays.iter().enumerate() {
                            if ui.selectable_label(self.active_weekday == i, *wd).clicked() {
                                self.active_weekday = i;
                            }
                        }
                    });
                    ui.add_space(8.0);
                    let items = self
                        .calendar
                        .get(self.active_weekday)
                        .map(|d| d.items.clone())
                        .unwrap_or_default();
                    self.render_anime_grid(ui, &items, ctx);
                }
                Tab::Search => {
                    ui.heading(t.search);
                    ui.horizontal(|ui| {
                        let resp = ui.add(
                            egui::TextEdit::singleline(&mut self.search_query)
                                .hint_text(t.search_hint)
                                .desired_width(420.0),
                        );
                        if (resp.lost_focus() && ui.input(|i| i.key_pressed(egui::Key::Enter)))
                            || ui.button(t.search_btn).clicked()
                        {
                            self.run_search(ctx);
                        }
                    });
                    ui.add_space(8.0);
                    let res = self.search_results.clone();
                    self.render_anime_grid(ui, &res, ctx);
                }
                Tab::Collect => {
                    ui.heading(t.collect);
                    let items: Vec<AnimeSubject> = self
                        .favorites
                        .iter()
                        .map(|f| AnimeSubject {
                            id: f.subject_id,
                            title: f.title.clone(),
                            original_title: f.original_title.clone(),
                            poster: f.poster.clone(),
                            score: f.score.clone(),
                            summary: f.summary.clone(),
                            date: String::new(),
                            eps: 0,
                            tags: Vec::new(),
                        })
                        .collect();
                    self.render_anime_grid(ui, &items, ctx);
                }
                Tab::History => {
                    ui.heading(t.history);
                    let items: Vec<AnimeSubject> = self
                        .history
                        .iter()
                        .map(|h| AnimeSubject {
                            id: h.subject_id,
                            title: format!("{} (EP {})", h.title, h.episode_number),
                            original_title: h.title.clone(),
                            poster: h.poster.clone(),
                            score: String::new(),
                            summary: String::new(),
                            date: String::new(),
                            eps: 0,
                            tags: Vec::new(),
                        })
                        .collect();
                    self.render_anime_grid(ui, &items, ctx);
                }
                Tab::Downloads => {
                    ui.horizontal(|ui| {
                        ui.heading(t.downloads);
                        if ui.button("↻ Refresh").clicked() {
                            self.load_downloads(ctx);
                        }
                    });
                    ui.add_space(8.0);
                    egui::ScrollArea::vertical().show(ui, |ui| {
                        let list = self.downloads.clone();
                        for d in list {
                            egui::Frame::none()
                                .fill(egui::Color32::from_rgb(22, 27, 38))
                                .rounding(10.0)
                                .inner_margin(10.0)
                                .show(ui, |ui| {
                                    ui.horizontal(|ui| {
                                        ui.label(
                                            egui::RichText::new(format!(
                                                "[{} · {}] {} — EP {} ({} {:.0}%)",
                                                d.device_role.to_uppercase(),
                                                d.device_name,
                                                d.anime_title,
                                                d.episode_number,
                                                d.status,
                                                d.progress * 100.0
                                            ))
                                            .strong(),
                                        );
                                        if d.status == "completed" {
                                            let sub = AnimeSubject {
                                                id: d.subject_id,
                                                title: d.anime_title.clone(),
                                                original_title: d.anime_title.clone(),
                                                poster: String::new(),
                                                score: String::new(),
                                                summary: String::new(),
                                                date: String::new(),
                                                eps: 0,
                                                tags: Vec::new(),
                                            };
                                            if ui.button(t.play_here).clicked() {
                                                self.resolve_and_play(
                                                    PendingCast {
                                                        subject: sub.clone(),
                                                        ep_num: d.episode_number,
                                                        ep_title: d.episode_title.clone(),
                                                        online_url: d.media_url.clone(),
                                                        target: CastTarget::SelfDevice,
                                                        prefer_sr: false,
                                                    },
                                                    true,
                                                    ctx,
                                                );
                                            }
                                            if ui.button("Projector + SR").clicked() {
                                                self.resolve_and_play(
                                                    PendingCast {
                                                        subject: sub,
                                                        ep_num: d.episode_number,
                                                        ep_title: d.episode_title.clone(),
                                                        online_url: d.media_url.clone(),
                                                        target: CastTarget::Roku,
                                                        prefer_sr: true,
                                                    },
                                                    true,
                                                    ctx,
                                                );
                                            }
                                        }
                                        if ui.button("Delete").clicked() {
                                            let state = self.state.clone();
                                            let id = d.id.clone();
                                            let ctx_c = ctx.clone();
                                            self.rt.spawn(async move {
                                                state.store.write().await.downloads.retain(|x| x.id != id);
                                                let _ = tokio::fs::remove_dir_all(state.downloads_dir().join(&id)).await;
                                                let _ = state.persist().await;
                                                ctx_c.request_repaint();
                                            });
                                            self.load_downloads(ctx);
                                        }
                                    });
                                });
                            ui.add_space(6.0);
                        }
                    });
                }
                Tab::Projector => {
                    ui.horizontal(|ui| {
                        ui.heading(format!("{} — Sharp TX-LJ222K", t.projector));
                        if ui.button(t.scan_roku).clicked() {
                            let state = self.state.clone();
                            let tx = self.tx.clone();
                            let ctx = ctx.clone();
                            self.rt.spawn(async move {
                                let devs = roku::discover_roku_devices(&state.http_client).await;
                                let _ = tx.send(UiEvent::RokuDiscovered(devs));
                                ctx.request_repaint();
                            });
                        }
                    });
                    ui.add_space(8.0);

                    let ip = self.cfg.saved_roku_ip.clone();
                    let send_key = |k: &'static str| {
                        if ip.is_empty() {
                            return;
                        }
                        let state = self.state.clone();
                        let ip_c = ip.clone();
                        self.rt.spawn(async move {
                            let _ = roku::send_keypress(&state.http_client, &ip_c, k).await;
                        });
                    };

                    ui.horizontal(|ui| {
                        if ui.button("Power On").clicked() {
                            send_key("PowerOn");
                        }
                        if ui.button("Power Off").clicked() {
                            send_key("PowerOff");
                        }
                        if ui.button("Home").clicked() {
                            send_key("Home");
                        }
                        if ui.button("Back").clicked() {
                            send_key("Back");
                        }
                    });
                    ui.add_space(8.0);
                    egui::Grid::new("dpad_grid").spacing([8.0, 8.0]).show(ui, |ui| {
                        ui.label("");
                        if ui.button("  ▲  ").clicked() {
                            send_key("Up");
                        }
                        ui.label("");
                        ui.end_row();
                        if ui.button("  ◀  ").clicked() {
                            send_key("Left");
                        }
                        if ui.button(" OK ").clicked() {
                            send_key("Select");
                        }
                        if ui.button("  ▶  ").clicked() {
                            send_key("Right");
                        }
                        ui.end_row();
                        if ui.button("Rev").clicked() {
                            send_key("Rev");
                        }
                        if ui.button("  ▼  ").clicked() {
                            send_key("Down");
                        }
                        if ui.button("Fwd").clicked() {
                            send_key("Fwd");
                        }
                        ui.end_row();
                    });

                    ui.add_space(8.0);
                    ui.horizontal(|ui| {
                        ui.add(
                            egui::TextEdit::singleline(&mut self.remote_text)
                                .hint_text("Send text to Roku...")
                                .desired_width(280.0),
                        );
                        if ui.button("Send Text").clicked() && !ip.is_empty() && !self.remote_text.is_empty() {
                            let state = self.state.clone();
                            let txt = self.remote_text.clone();
                            self.remote_text.clear();
                            let ip_c = ip.clone();
                            self.rt.spawn(async move {
                                let _ = roku::send_text(&state.http_client, &ip_c, &txt).await;
                            });
                        }
                    });

                    ui.separator();
                    if ui.button(t.sync_roku).clicked() && !ip.is_empty() {
                        let state = self.state.clone();
                        let tx = self.tx.clone();
                        let ctx = ctx.clone();
                        let ip_c = ip.clone();
                        self.rt.spawn(async move {
                            let store = state.store.read().await.clone();
                            let my_base = AppState::local_lan_base_url(store.config.lan_port);
                            let sources_json =
                                serde_json::to_string(&store.sources).unwrap_or_else(|_| "[]".to_string());
                            let params = [
                                ("pcUrl", my_base),
                                ("phoneUrl", store.config.peer_phone_url),
                                ("bgmToken", store.config.bgm_token),
                                ("dandanAppId", store.config.dandan_app_id),
                                ("dandanAppSecret", store.config.dandan_app_secret),
                                ("lang", store.config.lang),
                                ("sourcesJson", sources_json),
                            ];
                            let msg = match roku::sync_config_to_roku(&state.http_client, &ip_c, &params).await {
                                Ok(()) => "Synced config & sources to Sharp TX-LJ222K!".to_string(),
                                Err(e) => format!("Sync error: {e}"),
                            };
                            let _ = tx.send(UiEvent::Toast(msg));
                            ctx.request_repaint();
                        });
                    }

                    ui.add_space(6.0);
                    ui.horizontal(|ui| {
                        ui.add(
                            egui::TextEdit::singleline(&mut self.dev_password)
                                .password(true)
                                .hint_text("Roku Developer Password")
                                .desired_width(220.0),
                        );
                        if ui.button(t.deploy_roku).clicked() && !ip.is_empty() && !self.dev_password.is_empty() {
                            let state = self.state.clone();
                            let tx = self.tx.clone();
                            let ctx = ctx.clone();
                            let ip_c = ip.clone();
                            let pw = self.dev_password.clone();
                            self.rt.spawn(async move {
                                let msg = match AppState::roku_channel_dir() {
                                    Some(dir) => match roku::pack_roku_channel_zip(&dir) {
                                        Ok(bytes) => roku::deploy_roku_zip(
                                            &state.http_client,
                                            &ip_c,
                                            "rokudev",
                                            &pw,
                                            bytes,
                                        )
                                        .await
                                        .unwrap_or_else(|e| e),
                                        Err(e) => e,
                                    },
                                    None => "Could not locate roku-channel/ directory".to_string(),
                                };
                                let _ = tx.send(UiEvent::Toast(msg));
                                ctx.request_repaint();
                            });
                        }
                    });
                }
                Tab::Sources => {
                    ui.horizontal(|ui| {
                        ui.heading(t.sources);
                        if ui.button(t.update_subs).clicked() {
                            let state = self.state.clone();
                            let tx = self.tx.clone();
                            let ctx = ctx.clone();
                            self.rt.spawn(async move {
                                let subs = state.store.read().await.subscriptions.clone();
                                let mut cnt = 0usize;
                                for sub in subs.into_iter().filter(|s| s.enabled) {
                                    if let Ok(fetched) = fetch_subscription_sources(&state.http_client, &sub).await {
                                        let mut store = state.store.write().await;
                                        for src in fetched {
                                            if let Some(ex) = store.sources.iter_mut().find(|x| x.id == src.id) {
                                                ex.base_url = src.base_url;
                                                ex.kazumi_rule = src.kazumi_rule;
                                            } else {
                                                store.sources.push(src);
                                            }
                                            cnt += 1;
                                        }
                                    }
                                }
                                let _ = state.persist().await;
                                let _ = tx.send(UiEvent::Toast(format!("Updated {cnt} sources")));
                                ctx.request_repaint();
                            });
                        }
                        if ui.button(t.test_sources).clicked() {
                            let state = self.state.clone();
                            let tx = self.tx.clone();
                            let ctx = ctx.clone();
                            self.rt.spawn(async move {
                                let srcs = state.store.read().await.sources.clone();
                                for s in &srcs {
                                    let res = test_source_health(&state.http_client, s).await;
                                    let mut store = state.store.write().await;
                                    if let Some(x) = store.sources.iter_mut().find(|x| x.id == res.source_id) {
                                        x.last_ok = Some(res.ok);
                                        x.last_latency_ms = Some(res.latency_ms);
                                    }
                                }
                                let _ = state.persist().await;
                                let _ = tx.send(UiEvent::Toast("Health check complete".to_string()));
                                ctx.request_repaint();
                            });
                        }
                    });
                    ui.separator();

                    ui.horizontal(|ui| {
                        ui.add(egui::TextEdit::singleline(&mut self.new_sub_name).hint_text("Sub Name").desired_width(120.0));
                        ui.add(egui::TextEdit::singleline(&mut self.new_sub_url).hint_text("Subscription URL").desired_width(340.0));
                        if ui.button("+ Subscription").clicked() && !self.new_sub_url.trim().is_empty() {
                            let state = self.state.clone();
                            let name = if self.new_sub_name.is_empty() { "Subscription".to_string() } else { self.new_sub_name.clone() };
                            let url = self.new_sub_url.trim().to_string();
                            self.new_sub_name.clear();
                            self.new_sub_url.clear();
                            let ctx_c = ctx.clone();
                            self.rt.spawn(async move {
                                state.store.write().await.subscriptions.push(SourceSubscription {
                                    id: format!("sub-{}", uuid::Uuid::new_v4().simple()),
                                    name,
                                    url,
                                    enabled: true,
                                    last_updated: None,
                                    source_count: 0,
                                });
                                let _ = state.persist().await;
                                ctx_c.request_repaint();
                            });
                            self.refresh_snapshot(ctx);
                        }
                    });

                    ui.horizontal(|ui| {
                        ui.add(egui::TextEdit::singleline(&mut self.new_src_name).hint_text("Name").desired_width(110.0));
                        egui::ComboBox::from_id_salt("src_kind_combo")
                            .selected_text(&self.new_src_kind)
                            .show_ui(ui, |ui| {
                                for k in ["maccms_json", "jellyfin", "webdav", "direct_hls"] {
                                    ui.selectable_value(&mut self.new_src_kind, k.to_string(), k);
                                }
                            });
                        ui.add(egui::TextEdit::singleline(&mut self.new_src_url).hint_text("API / Server URL").desired_width(240.0));
                        ui.add(egui::TextEdit::singleline(&mut self.new_src_key).hint_text("API Key").desired_width(100.0));
                        if ui.button("+ Source").clicked() && !self.new_src_name.trim().is_empty() && !self.new_src_url.trim().is_empty() {
                            let state = self.state.clone();
                            let src = VideoSource {
                                id: format!("src-{}", uuid::Uuid::new_v4().simple()),
                                name: self.new_src_name.trim().to_string(),
                                kind: self.new_src_kind.clone(),
                                base_url: self.new_src_url.trim().to_string(),
                                enabled: true,
                                priority: (self.sources.len() + 1) as i32,
                                api_key: self.new_src_key.trim().to_string(),
                                username: String::new(),
                                password: String::new(),
                                subscription_url: String::new(),
                                kazumi_rule: None,
                                last_checked_ms: None,
                                last_latency_ms: None,
                                last_ok: None,
                            };
                            self.new_src_name.clear();
                            self.new_src_url.clear();
                            self.new_src_key.clear();
                            let ctx_c = ctx.clone();
                            self.rt.spawn(async move {
                                state.store.write().await.sources.push(src);
                                let _ = state.persist().await;
                                ctx_c.request_repaint();
                            });
                            self.refresh_snapshot(ctx);
                        }
                    });

                    ui.add(egui::TextEdit::multiline(&mut self.kazumi_raw).desired_rows(2).hint_text("Paste Kazumi rule JSON here...").desired_width(600.0));
                    if ui.button(t.import_kazumi).clicked() && !self.kazumi_raw.trim().is_empty() {
                        match parse_kazumi_rule_json(&self.kazumi_raw) {
                            Ok(src) => {
                                let name = src.name.clone();
                                self.kazumi_raw.clear();
                                let state = self.state.clone();
                                let ctx_c = ctx.clone();
                                self.rt.spawn(async move {
                                    let mut s = state.store.write().await;
                                    s.sources.retain(|x| x.id != src.id);
                                    s.sources.push(src);
                                    drop(s);
                                    let _ = state.persist().await;
                                    ctx_c.request_repaint();
                                });
                                self.show_toast(format!("Imported Kazumi rule: {name}"));
                                self.refresh_snapshot(ctx);
                            }
                            Err(e) => self.show_toast(e),
                        }
                    }

                    ui.separator();
                    egui::ScrollArea::vertical().show(ui, |ui| {
                        for s in self.sources.clone() {
                            ui.horizontal(|ui| {
                                ui.label(format!("{} [{}] {}", s.name, s.kind, s.base_url));
                                if let Some(ms) = s.last_latency_ms {
                                    ui.label(if s.last_ok == Some(true) {
                                        egui::RichText::new(format!("OK {ms}ms")).color(egui::Color32::LIGHT_GREEN)
                                    } else {
                                        egui::RichText::new("ERR").color(egui::Color32::RED)
                                    });
                                }
                                if ui.button("Delete").clicked() {
                                    let state = self.state.clone();
                                    let id = s.id.clone();
                                    let ctx_c = ctx.clone();
                                    self.rt.spawn(async move {
                                        state.store.write().await.sources.retain(|x| x.id != id);
                                        let _ = state.persist().await;
                                        ctx_c.request_repaint();
                                    });
                                    self.refresh_snapshot(ctx);
                                }
                            });
                        }
                    });
                }
                Tab::Settings => {
                    ui.heading(t.settings);
                    ui.add_space(8.0);
                    egui::ScrollArea::vertical().show(ui, |ui| {
                        egui::Grid::new("settings_grid").spacing([12.0, 10.0]).show(ui, |ui| {
                            ui.label("Language / 語言");
                            egui::ComboBox::from_id_salt("lang_combo")
                                .selected_text(&self.cfg.lang)
                                .show_ui(ui, |ui| {
                                    ui.selectable_value(&mut self.cfg.lang, "en".to_string(), "English");
                                    ui.selectable_value(&mut self.cfg.lang, "zh-TW".to_string(), "繁體中文");
                                });
                            ui.end_row();

                            ui.label("Device Name");
                            ui.text_edit_singleline(&mut self.cfg.device_name);
                            ui.end_row();

                            ui.label("Sharp TX-LJ222K IP");
                            ui.text_edit_singleline(&mut self.cfg.saved_roku_ip);
                            ui.end_row();

                            ui.label("Phone LAN URL");
                            ui.text_edit_singleline(&mut self.cfg.peer_phone_url);
                            ui.end_row();

                            ui.label("Super-Resolution Preset");
                            egui::ComboBox::from_id_salt("sr_combo")
                                .selected_text(&self.cfg.sr_preset)
                                .show_ui(ui, |ui| {
                                    for (k, label) in [
                                        ("heavy", "heavy (Anime4K CNN UL + GAN UUL)"),
                                        ("ultra", "ultra (Anime4K GAN UUL x4 Max)"),
                                        ("fsrcnnx", "fsrcnnx (FSRCNNX 16-0-4-1 Neural)"),
                                        ("fsr", "fsr (AMD FSR 1.0 Spatial + CAS)"),
                                        ("balanced", "balanced (Anime4K Mode A+A)"),
                                        ("fast", "fast (Anime4K Mode A)"),
                                        ("soft", "soft (Anime4K Soft Restore)"),
                                        ("sharpen", "sharpen (Lanczos + Unsharp)"),
                                    ] {
                                        ui.selectable_value(&mut self.cfg.sr_preset, k.to_string(), label);
                                    }
                                });
                            ui.end_row();

                            ui.label("Enable PC Super-Res");
                            ui.checkbox(&mut self.cfg.sr_enabled, "");
                            ui.end_row();

                            ui.label("Bangumi Token");
                            ui.add(egui::TextEdit::singleline(&mut self.cfg.bgm_token).password(true));
                            ui.end_row();

                            ui.label("DandanPlay AppId");
                            ui.text_edit_singleline(&mut self.cfg.dandan_app_id);
                            ui.end_row();

                            ui.label("DandanPlay AppSecret");
                            ui.add(egui::TextEdit::singleline(&mut self.cfg.dandan_app_secret).password(true));
                            ui.end_row();
                        });

                        ui.add_space(10.0);
                        ui.label(
                            egui::RichText::new(format!(
                                "LAN Server: {}   ·   FFmpeg: {}   ·   libplacebo Vulkan: {}   ·   GPU Encoder: {}",
                                AppState::local_lan_base_url(self.cfg.lan_port),
                                self.sr_caps.ffmpeg_available,
                                self.sr_caps.libplacebo_available,
                                self.sr_caps.gpu_encoder
                            ))
                            .size(12.0)
                            .color(egui::Color32::LIGHT_BLUE),
                        );

                        ui.add_space(10.0);
                        if ui.button(t.save_settings).clicked() {
                            let state = self.state.clone();
                            let cfg = self.cfg.clone();
                            let tx = self.tx.clone();
                            let ctx = ctx.clone();
                            self.rt.spawn(async move {
                                state.store.write().await.config = cfg;
                                let _ = state.persist().await;
                                let _ = tx.send(UiEvent::Toast("Settings saved!".to_string()));
                                ctx.request_repaint();
                            });
                        }
                    });
                }
            }
        });

        // Toast Overlay
        if let Some((msg, at)) = &self.toast {
            if at.elapsed() < Duration::from_secs(4) {
                egui::Area::new(egui::Id::new("toast_area"))
                    .anchor(egui::Align2::RIGHT_TOP, egui::vec2(-16.0, 16.0))
                    .show(ctx, |ui| {
                        egui::Frame::none()
                            .fill(egui::Color32::from_rgb(28, 35, 51))
                            .stroke(egui::Stroke::new(1.0_f32, egui::Color32::from_rgb(91, 140, 255)))
                            .rounding(10.0)
                            .inner_margin(12.0)
                            .show(ui, |ui| {
                                ui.label(egui::RichText::new(msg).color(egui::Color32::WHITE).strong());
                            });
                    });
            } else {
                self.toast = None;
            }
        }

        // Phone-Offline Modal
        if let Some(pending) = self.phone_offline_pending.clone() {
            egui::Window::new(t.phone_offline_title)
                .collapsible(false)
                .resizable(false)
                .anchor(egui::Align2::CENTER_CENTER, egui::Vec2::ZERO)
                .show(ctx, |ui| {
                    ui.set_max_width(420.0);
                    ui.label(t.phone_offline_desc);
                    ui.add_space(10.0);
                    ui.horizontal(|ui| {
                        if ui.button(t.retry_phone).clicked() {
                            self.phone_offline_pending = None;
                            self.resolve_and_play(pending.clone(), false, ctx);
                        }
                        if ui.button(t.stream_online).clicked() {
                            self.phone_offline_pending = None;
                            self.resolve_and_play(pending.clone(), true, ctx);
                        }
                        if ui.button(t.cancel).clicked() {
                            self.phone_offline_pending = None;
                        }
                    });
                });
        }

        // Projector-Unreachable Modal
        if let Some((pending, plan, msg)) = self.proj_unreachable_pending.clone() {
            egui::Window::new(t.proj_unreachable_title)
                .collapsible(false)
                .resizable(false)
                .anchor(egui::Align2::CENTER_CENTER, egui::Vec2::ZERO)
                .show(ctx, |ui| {
                    ui.set_max_width(440.0);
                    ui.label(t.proj_unreachable_desc);
                    ui.label(egui::RichText::new(&msg).size(11.0).color(egui::Color32::GRAY));
                    ui.add_space(10.0);
                    ui.horizontal_wrapped(|ui| {
                        if ui.button(t.retry_wake).clicked() {
                            self.proj_unreachable_pending = None;
                            self.execute_cast_to_roku(pending.clone(), plan.clone(), ctx);
                        }
                        if ui.button(t.rescan_lan).clicked() {
                            self.proj_unreachable_pending = None;
                            let state = self.state.clone();
                            let tx = self.tx.clone();
                            let ctx_c = ctx.clone();
                            self.rt.spawn(async move {
                                let devs = roku::discover_roku_devices(&state.http_client).await;
                                let _ = tx.send(UiEvent::RokuDiscovered(devs));
                                ctx_c.request_repaint();
                            });
                        }
                        if ui.button(t.play_here_instead).clicked() {
                            self.proj_unreachable_pending = None;
                            let title = format!("{} - EP {}", pending.subject.title, pending.ep_num);
                            if let Err(e) = self.launch_native_player(&title, &plan.stream_url) {
                                self.show_toast(e);
                            }
                        }
                        if ui.button(t.cancel).clicked() {
                            self.proj_unreachable_pending = None;
                        }
                    });
                });
        }
    }
}
