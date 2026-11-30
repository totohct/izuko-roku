#![cfg_attr(not(debug_assertions), windows_subsystem = "windows")]

mod app;
mod downloads;
mod i18n;
mod roku;
mod server;
mod sources;
mod sr;
mod state;

use app::IzukoEguiApp;
use eframe::egui;
use std::sync::Arc;

fn load_cjk_fonts(ctx: &egui::Context) {
    let mut fonts = egui::FontDefinitions::default();
    let font_candidates = [
        r"C:\Windows\Fonts\msjh.ttc",
        r"C:\Windows\Fonts\msyh.ttc",
        r"C:\Windows\Fonts\YuGothR.ttc",
    ];
    for path in font_candidates {
        if let Ok(bytes) = std::fs::read(path) {
            fonts
                .font_data
                .insert("cjk_fallback".to_owned(), egui::FontData::from_owned(bytes));
            fonts
                .families
                .entry(egui::FontFamily::Proportional)
                .or_default()
                .push("cjk_fallback".to_owned());
            fonts
                .families
                .entry(egui::FontFamily::Monospace)
                .or_default()
                .push("cjk_fallback".to_owned());
            break;
        }
    }
    ctx.set_fonts(fonts);
}

fn configure_cinema_theme(ctx: &egui::Context) {
    let mut visuals = egui::Visuals::dark();
    visuals.panel_fill = egui::Color32::from_rgb(14, 17, 23);
    visuals.window_fill = egui::Color32::from_rgb(22, 27, 38);
    visuals.extreme_bg_color = egui::Color32::from_rgb(18, 22, 32);
    visuals.selection.bg_fill = egui::Color32::from_rgb(91, 140, 255);
    ctx.set_visuals(visuals);
}

fn main() -> eframe::Result<()> {
    let _ = tracing_subscriber::fmt::try_init();

    let data_dir = directories::ProjectDirs::from("com", "izuko", "companion")
        .map(|d| d.data_dir().to_path_buf())
        .unwrap_or_else(|| std::env::temp_dir().join("izuko-companion"));

    let rt = tokio::runtime::Runtime::new().expect("Failed to start Tokio runtime");
    let state = Arc::new(state::AppState::load_or_init(data_dir));
    let port = rt.block_on(async { state.store.read().await.config.lan_port });

    let srv_state = state.clone();
    rt.spawn(async move {
        server::start_lan_server(srv_state.clone(), port);
        loop {
            tokio::time::sleep(std::time::Duration::from_secs(20)).await;
            srv_state.sr_manager.reap_stale_sessions().await;
        }
    });

    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_inner_size([1280.0, 820.0])
            .with_min_inner_size([880.0, 620.0])
            .with_title("Izuko Companion — Native Rust"),
        ..Default::default()
    };

    let _guard = rt.enter();
    let rt_handle = rt.handle().clone();
    let app_state = state.clone();
    eframe::run_native(
        "Izuko Companion",
        options,
        Box::new(move |cc| {
            load_cjk_fonts(&cc.egui_ctx);
            configure_cinema_theme(&cc.egui_ctx);
            server::beacon::spawn_peer_beacon(app_state.clone(), cc.egui_ctx.clone());
            Ok(Box::new(IzukoEguiApp::new(cc, app_state, rt_handle)))
        }),
    )
}
