use serde::{Deserialize, Serialize};
use std::collections::HashMap;
#[cfg(not(target_os = "android"))]
use std::path::{Path, PathBuf};

#[cfg(not(target_os = "android"))]
pub mod gpu_runtime;

#[derive(Debug, Clone, Serialize, Deserialize, PartialEq, Eq)]
#[serde(rename_all = "camelCase")]
pub struct GpuDeviceInfo {
    pub name: String,
    pub vendor: String, // "amd" | "nvidia" | "intel" | "unknown"
    pub backend: String, // "rocm" | "cuda" | "vulkan" | "directx"
    pub vram_mb: u64,
    pub vulkan_index: Option<u32>,
    pub vendor_device_index: Option<u32>,
    pub encoder: String,
    pub rocm_available: bool,
    #[serde(default)]
    pub arch: Option<String>,
    #[serde(default)]
    pub compute_api: Option<String>,
    #[serde(default)]
    pub runtime_version: Option<String>,
    #[serde(default)]
    pub compute_supported: bool,
    #[serde(default)]
    pub hsa_override_gfx_version: Option<String>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SrCapabilities {
    pub supported_on_this_device: bool,
    pub ffmpeg_available: bool,
    pub libplacebo_available: bool,
    pub gpu_encoder: String,
    pub available_encoders: Vec<String>,
    #[serde(default)]
    pub rocm_available: bool,
    #[serde(default)]
    pub cuda_available: bool,
    #[serde(default)]
    pub hip_available: bool,
    #[serde(default)]
    pub cuda_filters_available: bool,
    #[serde(default)]
    pub amf_sr_available: bool,
    #[serde(default)]
    pub selected_gpu: Option<GpuDeviceInfo>,
    #[serde(default)]
    pub detected_gpus: Vec<GpuDeviceInfo>,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct StartSrRequest {
    pub stream_url: String,
    #[serde(default)]
    pub fallback_stream_url: String,
    #[serde(default)]
    pub headers: HashMap<String, String>,
    #[serde(default = "default_preset")]
    pub preset: String,
    #[serde(default = "default_height")]
    pub target_height: u32,
    #[serde(default)]
    pub resume_sec: i32,
}

fn default_preset() -> String {
    "heavy".to_string()
}
fn default_height() -> u32 {
    1080
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct StartSrResponse {
    pub session_id: String,
    pub hls_url: String,
    pub encoder: String,
    pub preset: String,
    pub used_libplacebo: bool,
    #[serde(default)]
    pub gpu_name: String,
    #[serde(default)]
    pub backend: String,
}

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct HeartbeatResponse {
    pub status: String, // ok | fallback
    pub fallback_stream_url: String,
    pub position_offset: i32,
}

#[cfg(not(target_os = "android"))]
mod desktop_impl {
    use super::*;
    use std::process::Stdio;
    use std::sync::Arc;
    use std::time::Instant;
    use tokio::process::{Child, Command};
    use tokio::sync::RwLock;

    pub struct SrSession {
        pub id: String,
        pub dir: PathBuf,
        pub child: Option<Child>,
        pub fallback_stream_url: String,
        pub last_heartbeat: Instant,
        pub failed_to_fallback: bool,
        pub position_offset: i32,
    }

    impl Drop for SrSession {
        fn drop(&mut self) {
            if let Some(mut ch) = self.child.take() {
                let _ = ch.start_kill();
            }
            let _ = std::fs::remove_dir_all(&self.dir);
        }
    }

    pub struct SrManager {
        pub root_dir: PathBuf,
        pub sessions: Arc<RwLock<HashMap<String, SrSession>>>,
    }

    impl SrManager {
        pub fn new(root_dir: PathBuf) -> Self {
            let _ = std::fs::create_dir_all(&root_dir);
            Self {
                root_dir,
                sessions: Arc::new(RwLock::new(HashMap::new())),
            }
        }

        pub fn session_dir(&self, id: &str) -> PathBuf {
            self.root_dir.join(id)
        }

        pub async fn probe_capabilities() -> SrCapabilities {
            tokio::task::spawn_blocking(detect_sr_capabilities_sync)
                .await
                .unwrap_or(SrCapabilities {
                    supported_on_this_device: true,
                    ffmpeg_available: false,
                    libplacebo_available: false,
                    gpu_encoder: "none".to_string(),
                    available_encoders: Vec::new(),
                    rocm_available: false,
                    cuda_available: false,
                    hip_available: false,
                    cuda_filters_available: false,
                    amf_sr_available: false,
                    selected_gpu: None,
                    detected_gpus: Vec::new(),
                })
        }

        async fn spawn_and_wait_hls(
            &self,
            session_id: &str,
            sess_dir: &Path,
            args: &[String],
            selected_gpu: Option<&GpuDeviceInfo>,
            fallback_stream_url: &str,
            resume_sec: i32,
        ) -> Result<(), String> {
            use tokio::io::AsyncReadExt;

            let _ = tokio::fs::create_dir_all(sess_dir).await;
            let mut cmd = Command::new(resolve_ffmpeg_bin());
            cmd.args(args)
                .kill_on_drop(true)
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .stderr(Stdio::piped());

            if let Some(gpu) = selected_gpu {
                if gpu.vendor == "amd" && (gpu.rocm_available || gpu.compute_supported) {
                    if let Some(idx) = gpu.vendor_device_index {
                        let idx_str = idx.to_string();
                        cmd.env("HIP_VISIBLE_DEVICES", &idx_str);
                        cmd.env("ROCR_VISIBLE_DEVICES", &idx_str);
                    }
                    if let Some(ref ovr) = gpu.hsa_override_gfx_version {
                        cmd.env("HSA_OVERRIDE_GFX_VERSION", ovr);
                    }
                }
            }

            #[cfg(windows)]
            {
                const CREATE_NO_WINDOW: u32 = 0x08000000;
                cmd.creation_flags(CREATE_NO_WINDOW);
            }

            let mut child = cmd
                .spawn()
                .map_err(|e| format!("Failed to spawn ffmpeg: {e}"))?;

            let stderr_buf = Arc::new(tokio::sync::Mutex::new(String::new()));
            if let Some(mut stderr) = child.stderr.take() {
                let buf_clone = stderr_buf.clone();
                tokio::spawn(async move {
                    let mut tmp = [0u8; 1024];
                    while let Ok(n) = stderr.read(&mut tmp).await {
                        if n == 0 {
                            break;
                        }
                        let chunk = String::from_utf8_lossy(&tmp[..n]);
                        let mut guard = buf_clone.lock().await;
                        guard.push_str(&chunk);
                        if guard.len() > 4096 {
                            let trim_at = guard.len() - 4096;
                            let safe_idx = guard
                                .char_indices()
                                .find(|(i, _)| *i >= trim_at)
                                .map(|(i, _)| i)
                                .unwrap_or(0);
                            guard.drain(..safe_idx);
                        }
                    }
                });
            }

            let m3u8_path = sess_dir.join("index.m3u8");
            {
                let mut sessions = self.sessions.write().await;
                sessions.insert(
                    session_id.to_string(),
                    SrSession {
                        id: session_id.to_string(),
                        dir: sess_dir.to_path_buf(),
                        child: Some(child),
                        fallback_stream_url: fallback_stream_url.to_string(),
                        last_heartbeat: Instant::now(),
                        failed_to_fallback: false,
                        position_offset: resume_sec,
                    },
                );
            }

            // Wait up to 16s for FFmpeg to produce the first HLS segment
            let start = Instant::now();
            let mut ready = false;
            while start.elapsed().as_secs() < 16 {
                if let Ok(txt) = tokio::fs::read_to_string(&m3u8_path).await {
                    if txt.contains(".ts") {
                        ready = true;
                        break;
                    }
                }
                let mut dead = false;
                {
                    let mut sessions = self.sessions.write().await;
                    if let Some(s) = sessions.get_mut(session_id) {
                        if let Some(ch) = s.child.as_mut() {
                            if let Ok(Some(_)) = ch.try_wait() {
                                dead = true;
                            }
                        }
                    }
                }
                if dead {
                    break;
                }
                tokio::time::sleep(std::time::Duration::from_millis(300)).await;
            }

            if !ready {
                self.stop_session(session_id).await;
                let tail = stderr_buf
                    .lock()
                    .await
                    .lines()
                    .rev()
                    .take(4)
                    .collect::<Vec<_>>()
                    .into_iter()
                    .rev()
                    .collect::<Vec<_>>()
                    .join(" | ");
                let reason = if tail.is_empty() {
                    "FFmpeg Super-Resolution exited before producing HLS segments".to_string()
                } else {
                    format!("FFmpeg SR failed: {tail}")
                };
                return Err(reason);
            }
            Ok(())
        }

        pub async fn start_session(
            &self,
            req: StartSrRequest,
            shader_dir: &Path,
            lan_base: &str,
        ) -> Result<StartSrResponse, String> {
            let caps = Self::probe_capabilities().await;
            if !caps.ffmpeg_available {
                return Err("FFmpeg not found in PATH. Install via: winget install Gyan.FFmpeg".to_string());
            }

            let session_id = format!("sr-{}", &uuid::Uuid::new_v4().simple().to_string()[..10]);
            let sess_dir = self.session_dir(&session_id);
            tokio::fs::create_dir_all(&sess_dir)
                .await
                .map_err(|e| e.to_string())?;

            let selected_gpu = caps.selected_gpu.as_ref();
            if let Some(gpu) = selected_gpu {
                if gpu.vendor == "amd" && gpu.rocm_available && gpu.compute_supported {
                    let dev_idx = gpu.vendor_device_index.unwrap_or(0);
                    let arch = gpu.arch.clone();
                    let hsa_ovr = gpu.hsa_override_gfx_version.clone();
                    match tokio::task::spawn_blocking(move || {
                        gpu_runtime::verify_hiprtc_cas_kernel(
                            dev_idx,
                            arch.as_deref(),
                            hsa_ovr.as_deref(),
                        )
                    })
                    .await
                    {
                        Ok(Ok(v)) => {
                            tracing::info!(
                                "HIPRTC CAS kernel verified on GPU {} ({:?}, {} bytes, {} px)",
                                v.device_index,
                                v.arch,
                                v.code_bytes,
                                v.output_samples
                            );
                        }
                        Ok(Err(e)) => {
                            tracing::warn!("HIPRTC verification skipped/unavailable: {e}");
                        }
                        Err(e) => {
                            tracing::warn!("HIPRTC verification join error: {e}");
                        }
                    }
                }
            }

            let attempts = plan_sr_attempts(&req, &caps);
            let mut errors: Vec<String> = Vec::new();
            let mut winning: Option<(String, bool, String, Option<&GpuDeviceInfo>)> = None;

            for attempt in attempts {
                let gpu_ref = if attempt.use_gpu { selected_gpu } else { None };
                let args = build_ffmpeg_args_with_mode(
                    &req,
                    &sess_dir,
                    shader_dir,
                    &attempt.encoder,
                    gpu_ref,
                    attempt.mode,
                );
                match self
                    .spawn_and_wait_hls(
                        &session_id,
                        &sess_dir,
                        &args,
                        gpu_ref,
                        &req.fallback_stream_url,
                        req.resume_sec,
                    )
                    .await
                {
                    Ok(()) => {
                        winning = Some((
                            attempt.encoder,
                            attempt.used_libplacebo,
                            attempt.backend,
                            gpu_ref,
                        ));
                        break;
                    }
                    Err(e) => {
                        errors.push(format!("{} ({}): {e}", attempt.backend, attempt.encoder));
                    }
                }
            }

            let Some((actual_encoder, used_libplacebo, active_backend, active_gpu)) = winning else {
                return Err(errors.join("; "));
            };

            Ok(StartSrResponse {
                session_id: session_id.clone(),
                hls_url: format!("{lan_base}/sr/{session_id}/index.m3u8"),
                encoder: actual_encoder,
                preset: req.preset,
                used_libplacebo,
                gpu_name: active_gpu.map(|g| g.name.clone()).unwrap_or_default(),
                backend: active_backend,
            })
        }

        pub async fn heartbeat(&self, session_id: &str) -> Option<HeartbeatResponse> {
            let mut sessions = self.sessions.write().await;
            let sess = sessions.get_mut(session_id)?;
            sess.last_heartbeat = Instant::now();
            let mut exited_badly = false;
            if let Some(ch) = sess.child.as_mut() {
                if let Ok(Some(status)) = ch.try_wait() {
                    if !status.success() {
                        exited_badly = true;
                    }
                }
            }
            if exited_badly || sess.failed_to_fallback {
                sess.failed_to_fallback = true;
                Some(HeartbeatResponse {
                    status: "fallback".to_string(),
                    fallback_stream_url: sess.fallback_stream_url.clone(),
                    position_offset: sess.position_offset,
                })
            } else {
                Some(HeartbeatResponse {
                    status: "ok".to_string(),
                    fallback_stream_url: sess.fallback_stream_url.clone(),
                    position_offset: sess.position_offset,
                })
            }
        }

        pub async fn stop_session(&self, session_id: &str) {
            let mut sessions = self.sessions.write().await;
            if let Some(mut sess) = sessions.remove(session_id) {
                if let Some(mut ch) = sess.child.take() {
                    let _ = ch.kill().await;
                }
                let _ = tokio::fs::remove_dir_all(&sess.dir).await;
            }
        }

        pub fn stop_all_sessions_blocking(&self) {
            let drained: Vec<SrSession> = if let Ok(mut guard) = self.sessions.try_write() {
                guard.drain().map(|(_, s)| s).collect()
            } else {
                let sessions_arc = self.sessions.clone();
                std::thread::spawn(move || {
                    let mut guard = sessions_arc.blocking_write();
                    guard.drain().map(|(_, s)| s).collect::<Vec<_>>()
                })
                .join()
                .unwrap_or_default()
            };

            for mut sess in drained {
                if let Some(mut ch) = sess.child.take() {
                    #[cfg(windows)]
                    let pid_opt = ch.id();
                    let _ = ch.start_kill();
                    #[cfg(windows)]
                    if let Some(pid) = pid_opt {
                        use std::os::windows::process::CommandExt;
                        let _ = std::process::Command::new("taskkill")
                            .args(["/F", "/T", "/PID", &pid.to_string()])
                            .creation_flags(0x08000000)
                            .output();
                    }
                }
                let _ = std::fs::remove_dir_all(&sess.dir);
            }
        }

        pub async fn reap_stale_sessions(&self) {
            let stale_ids: Vec<String> = {
                let sessions = self.sessions.read().await;
                sessions
                    .iter()
                    .filter(|(_, s)| s.last_heartbeat.elapsed().as_secs() > 90)
                    .map(|(k, _)| k.clone())
                    .collect()
            };
            for id in stale_ids {
                self.stop_session(&id).await;
            }
        }
    }

    pub fn resolve_ffmpeg_bin() -> String {
        #[cfg(windows)]
        {
            if let Ok(local) = std::env::var("LOCALAPPDATA") {
                let winget = PathBuf::from(local).join("Microsoft").join("WinGet").join("Links").join("ffmpeg.exe");
                if winget.exists() {
                    return winget.to_string_lossy().to_string();
                }
            }
        }
        "ffmpeg".to_string()
    }

    static CAPABILITIES_CACHE: std::sync::OnceLock<std::sync::Mutex<Option<(Instant, SrCapabilities)>>> =
        std::sync::OnceLock::new();

    pub use gpu_runtime::run_cmd_stdout_stderr;

    pub fn normalize_gpu_name(name: &str) -> String {
        let mut s = name.to_lowercase();
        for tok in [
            "(discrete)",
            "(integrated)",
            "(tm)",
            "(r)",
            " graphics",
            " series",
        ] {
            s = s.replace(tok, "");
        }
        if let Some(pos) = s.rfind("(0x") {
            if s[pos..].ends_with(')') {
                s.truncate(pos);
            }
        }
        s.split_whitespace().collect::<Vec<_>>().join(" ")
    }

    pub fn infer_vendor_from_name(name: &str) -> String {
        let low = name.to_lowercase();
        if low.contains("amd") || low.contains("radeon") || low.contains("ati ") {
            "amd".to_string()
        } else if low.contains("nvidia") || low.contains("geforce") || low.contains("rtx") || low.contains("gtx") || low.contains("quadro") || low.contains("tesla") {
            "nvidia".to_string()
        } else if low.contains("intel") || low.contains("arc ") || low.contains("uhd") || low.contains("iris") {
            "intel".to_string()
        } else {
            "unknown".to_string()
        }
    }

    fn is_software_renderer(name: &str) -> bool {
        let low = name.to_lowercase();
        low.contains("llvmpipe")
            || low.contains("microsoft basic render")
            || low.contains("swiftshader")
            || low.contains("software rasterizer")
    }

    pub fn parse_ffmpeg_vulkan_listing(stderr: &str) -> Vec<(u32, String)> {
        let mut out = Vec::new();
        let re = regex::Regex::new(r"^\s*(?:\[[^\]]*\]\s*)?(\d+):\s+(.+?)\s*$").ok();
        let mut in_listing = false;
        for line in stderr.lines() {
            if line.contains("GPU listing:") {
                in_listing = true;
                continue;
            }
            if !in_listing {
                continue;
            }
            if line.contains("Device ") && line.contains("selected") {
                break;
            }
            if let Some(ref rx) = re {
                if let Some(cap) = rx.captures(line) {
                    if let Ok(idx) = cap[1].parse::<u32>() {
                        let mut raw_name = cap[2].trim().to_string();
                        if let Some(hex_pos) = raw_name.rfind(" (0x") {
                            raw_name.truncate(hex_pos);
                        }
                        for kind_tag in [" (discrete)", " (integrated)", " (virtual)", " (cpu)", " (other)"] {
                            raw_name = raw_name.replace(kind_tag, "");
                        }
                        let cleaned = raw_name.trim().to_string();
                        if !cleaned.is_empty() && !is_software_renderer(&cleaned) {
                            out.push((idx, cleaned));
                        }
                        continue;
                    }
                }
            }
            if !line.contains("Vulkan") {
                in_listing = false;
            }
        }
        out
    }

    fn parse_vulkaninfo_summary(text: &str) -> Vec<(u32, String)> {
        let mut out = Vec::new();
        let gpu_re = regex::Regex::new(r"^\s*GPU(\d+):").ok();
        let mut cur_idx: Option<u32> = None;
        for line in text.lines() {
            let trimmed = line.trim();
            if let Some(ref rx) = gpu_re {
                if let Some(cap) = rx.captures(trimmed) {
                    cur_idx = cap[1].parse::<u32>().ok();
                    continue;
                }
            }
            if let Some(idx) = cur_idx {
                if let Some(rest) = trimmed.strip_prefix("deviceName") {
                    if let Some((_, val)) = rest.split_once('=') {
                        let name = val.trim().to_string();
                        if !name.is_empty() && !is_software_renderer(&name) {
                            out.push((idx, name));
                        }
                        cur_idx = None;
                    }
                }
            }
        }
        out
    }

    pub fn probe_ffmpeg_vulkan_devices(ff: &str) -> Vec<(u32, String)> {
        if let Some((stdout, stderr)) = run_cmd_stdout_stderr(
            ff,
            &[
                "-hide_banner",
                "-loglevel",
                "verbose",
                "-init_hw_device",
                "vulkan=vk:0",
                "-f",
                "lavfi",
                "-i",
                "nullsrc=s=64x64:d=0.04",
                "-f",
                "null",
                "-",
            ],
        ) {
            let combined = format!("{stderr}\n{stdout}");
            let parsed = parse_ffmpeg_vulkan_listing(&combined);
            if !parsed.is_empty() {
                return parsed;
            }
        }
        if let Some((stdout, stderr)) = run_cmd_stdout_stderr("vulkaninfo", &["--summary"]) {
            let combined = format!("{stdout}\n{stderr}");
            let parsed = parse_vulkaninfo_summary(&combined);
            if !parsed.is_empty() {
                return parsed;
            }
        }
        Vec::new()
    }

    pub fn parse_hip_info_output(text: &str) -> Vec<(u32, String, u64)> {
        gpu_runtime::parse_hip_info_detailed(text)
            .into_iter()
            .map(|d| (d.index, d.name, d.vram_mb))
            .collect()
    }

    pub fn probe_rocm_gpus() -> Vec<(u32, String, u64)> {
        gpu_runtime::probe_hip_devices()
            .into_iter()
            .filter(|d| d.compute_supported)
            .map(|d| (d.index, d.name, d.vram_mb))
            .collect()
    }

    pub fn parse_nvidia_smi_output(text: &str) -> Vec<(u32, String, u64)> {
        gpu_runtime::parse_nvidia_smi_detailed(text)
            .into_iter()
            .map(|d| (d.index, d.name, d.vram_mb))
            .collect()
    }

    #[allow(dead_code)]
    fn probe_nvidia_gpus() -> Vec<(u32, String, u64)> {
        gpu_runtime::probe_cuda_devices()
            .into_iter()
            .map(|d| (d.index, d.name, d.vram_mb))
            .collect()
    }

    #[cfg(windows)]
    fn parse_reg_qword_or_binary(reg_type: &str, raw_val: &str) -> Option<u64> {
        let v = raw_val.trim();
        if reg_type.eq_ignore_ascii_case("REG_QWORD") || reg_type.eq_ignore_ascii_case("REG_DWORD") {
            if let Some(hex) = v.strip_prefix("0x").or_else(|| v.strip_prefix("0X")) {
                return u64::from_str_radix(hex, 16).ok();
            }
            return v.parse::<u64>().ok();
        }
        if reg_type.eq_ignore_ascii_case("REG_BINARY") && v.len() >= 16 && v.len() % 2 == 0 {
            let mut bytes = [0u8; 8];
            for (i, slot) in bytes.iter_mut().enumerate() {
                let b = u8::from_str_radix(&v[i * 2..i * 2 + 2], 16).ok()?;
                *slot = b;
            }
            return Some(u64::from_le_bytes(bytes));
        }
        None
    }

    #[cfg(windows)]
    fn probe_os_gpus() -> Vec<(String, String, u64)> {
        #[derive(Default)]
        struct RegAdapter {
            name: String,
            vendor: String,
            vram_mb: u64,
        }

        let mut map: HashMap<String, RegAdapter> = HashMap::new();
        let key_path = r"HKLM\SYSTEM\ControlSet001\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}";

        for val_name in [
            "DriverDesc",
            "HardwareInformation.qwMemorySize",
            "MatchingDeviceId",
        ] {
            let Some((stdout, _)) = run_cmd_stdout_stderr("reg", &["query", key_path, "/s", "/v", val_name]) else {
                continue;
            };
            let mut cur_key = String::new();
            for line in stdout.lines() {
                let t = line.trim();
                if t.starts_with("HKEY_LOCAL_MACHINE\\") {
                    cur_key = t.to_string();
                    continue;
                }
                if cur_key.is_empty() || t.is_empty() || t.starts_with("End of search") {
                    continue;
                }
                let cols: Vec<&str> = t.splitn(3, "    ").collect();
                if cols.len() < 3 {
                    continue;
                }
                let field = cols[0].trim();
                let rtype = cols[1].trim();
                let rval = cols[2].trim();
                let entry = map.entry(cur_key.clone()).or_default();
                if field.eq_ignore_ascii_case("DriverDesc") {
                    entry.name = rval.to_string();
                } else if field.eq_ignore_ascii_case("HardwareInformation.qwMemorySize") {
                    if let Some(bytes) = parse_reg_qword_or_binary(rtype, rval) {
                        entry.vram_mb = bytes / (1024 * 1024);
                    }
                } else if field.eq_ignore_ascii_case("MatchingDeviceId") {
                    let up = rval.to_uppercase();
                    if up.contains("VEN_1002") {
                        entry.vendor = "amd".to_string();
                    } else if up.contains("VEN_10DE") {
                        entry.vendor = "nvidia".to_string();
                    } else if up.contains("VEN_8086") {
                        entry.vendor = "intel".to_string();
                    }
                }
            }
        }

        map.into_values()
            .filter(|a| !a.name.is_empty() && !is_software_renderer(&a.name))
            .map(|a| {
                let vendor = if a.vendor.is_empty() {
                    infer_vendor_from_name(&a.name)
                } else {
                    a.vendor
                };
                (a.name, vendor, a.vram_mb)
            })
            .collect()
    }

    #[cfg(not(windows))]
    fn probe_os_gpus() -> Vec<(String, String, u64)> {
        #[cfg(target_os = "linux")]
        {
            let mut out = Vec::new();
            if let Ok(entries) = std::fs::read_dir("/sys/class/drm") {
                for entry in entries.flatten() {
                    let fname = entry.file_name().to_string_lossy().to_string();
                    if !fname.starts_with("card") || fname.contains('-') {
                        continue;
                    }
                    let dev_dir = entry.path().join("device");
                    let vendor_hex = std::fs::read_to_string(dev_dir.join("vendor"))
                        .unwrap_or_default()
                        .trim()
                        .to_lowercase();
                    let vendor = match vendor_hex.as_str() {
                        "0x1002" => "amd",
                        "0x10de" => "nvidia",
                        "0x8086" => "intel",
                        _ => "unknown",
                    };
                    let vram_bytes = std::fs::read_to_string(dev_dir.join("mem_info_vram_total"))
                        .ok()
                        .and_then(|s| s.trim().parse::<u64>().ok())
                        .unwrap_or(0);
                    let name = std::fs::read_to_string(dev_dir.join("product_name"))
                        .ok()
                        .map(|s| s.trim().to_string())
                        .filter(|s| !s.is_empty())
                        .unwrap_or_else(|| format!("{} GPU ({fname})", vendor.to_uppercase()));
                    if !is_software_renderer(&name) {
                        out.push((name, vendor.to_string(), vram_bytes / (1024 * 1024)));
                    }
                }
            }
            return out;
        }
        #[cfg(not(target_os = "linux"))]
        {
            Vec::new()
        }
    }

    pub fn select_encoder_for_vendor(vendor: &str, available_encoders: &[String]) -> String {
        let has = |enc: &str| available_encoders.iter().any(|e| e == enc);
        let prefs: &[&str] = match vendor {
            "amd" => {
                if cfg!(windows) {
                    &["h264_amf", "h264_vulkan", "libx264"]
                } else {
                    &["h264_vaapi", "h264_vulkan", "libx264"]
                }
            }
            "nvidia" => &["h264_nvenc", "h264_vulkan", "libx264"],
            "intel" => &["h264_qsv", "h264_vaapi", "h264_vulkan", "libx264"],
            _ => &[],
        };
        for cand in prefs {
            if has(cand) {
                return (*cand).to_string();
            }
        }
        available_encoders
            .iter()
            .find(|e| e.as_str() != "libx264")
            .cloned()
            .unwrap_or_else(|| {
                if has("libx264") {
                    "libx264".to_string()
                } else {
                    available_encoders.first().cloned().unwrap_or_else(|| "libx264".to_string())
                }
            })
    }

    fn names_match(a: &str, b: &str) -> bool {
        let na = normalize_gpu_name(a);
        let nb = normalize_gpu_name(b);
        if na.is_empty() || nb.is_empty() {
            return false;
        }
        na == nb || na.contains(&nb) || nb.contains(&na)
    }

    pub fn merge_and_select_gpus_detailed(
        vulkan_devs: &[(u32, String)],
        hip_devs: &[gpu_runtime::HipProbedDevice],
        cuda_devs: &[gpu_runtime::CudaProbedDevice],
        os_devs: &[(String, String, u64)],
        available_encoders: &[String],
    ) -> (Vec<GpuDeviceInfo>, Option<GpuDeviceInfo>) {
        let mut gpus: Vec<GpuDeviceInfo> = Vec::new();

        #[allow(clippy::too_many_arguments)]
        let upsert = |list: &mut Vec<GpuDeviceInfo>,
                      name: &str,
                      vendor_hint: Option<&str>,
                      backend_hint: Option<&str>,
                      vram_mb: u64,
                      vulkan_idx: Option<u32>,
                      vendor_idx: Option<u32>,
                      rocm_flag: bool,
                      arch: Option<&str>,
                      compute_api: Option<&str>,
                      runtime_version: Option<&str>,
                      compute_supported: bool,
                      hsa_override: Option<&str>| {
            if is_software_renderer(name) || name.trim().is_empty() {
                return;
            }
            if let Some(existing) = list.iter_mut().find(|g| names_match(&g.name, name)) {
                if existing.name.len() < name.len() {
                    existing.name = name.to_string();
                }
                if existing.vendor == "unknown" {
                    if let Some(vh) = vendor_hint {
                        existing.vendor = vh.to_string();
                    }
                }
                if vram_mb > existing.vram_mb {
                    existing.vram_mb = vram_mb;
                }
                if existing.vulkan_index.is_none() {
                    existing.vulkan_index = vulkan_idx;
                }
                if existing.vendor_device_index.is_none() {
                    existing.vendor_device_index = vendor_idx;
                }
                if existing.arch.is_none() {
                    existing.arch = arch.map(String::from);
                }
                if existing.compute_api.is_none() {
                    existing.compute_api = compute_api.map(String::from);
                }
                if existing.runtime_version.is_none() {
                    existing.runtime_version = runtime_version.map(String::from);
                }
                if existing.hsa_override_gfx_version.is_none() {
                    existing.hsa_override_gfx_version = hsa_override.map(String::from);
                }
                if compute_supported {
                    existing.compute_supported = true;
                }
                if rocm_flag && compute_supported {
                    existing.rocm_available = true;
                    existing.backend = "rocm".to_string();
                } else if existing.backend == "vulkan" || existing.backend == "directx" {
                    if let Some(bh) = backend_hint {
                        if compute_supported && (bh == "cuda" || bh == "rocm") {
                            existing.backend = bh.to_string();
                        }
                    }
                }
            } else {
                let vendor = vendor_hint
                    .map(String::from)
                    .unwrap_or_else(|| infer_vendor_from_name(name));
                let active_rocm = rocm_flag && compute_supported;
                let backend = if active_rocm {
                    "rocm".to_string()
                } else {
                    match backend_hint {
                        Some("cuda") | Some("rocm") if compute_supported => {
                            backend_hint.unwrap().to_string()
                        }
                        _ => {
                            if vulkan_idx.is_some() {
                                "vulkan".to_string()
                            } else {
                                "directx".to_string()
                            }
                        }
                    }
                };
                list.push(GpuDeviceInfo {
                    name: name.to_string(),
                    vendor,
                    backend,
                    vram_mb,
                    vulkan_index: vulkan_idx,
                    vendor_device_index: vendor_idx,
                    encoder: String::new(),
                    rocm_available: active_rocm,
                    arch: arch.map(String::from),
                    compute_api: compute_api.map(String::from),
                    runtime_version: runtime_version.map(String::from),
                    compute_supported,
                    hsa_override_gfx_version: hsa_override.map(String::from),
                });
            }
        };

        for (vk_idx, name) in vulkan_devs {
            upsert(
                &mut gpus,
                name,
                None,
                Some("vulkan"),
                0,
                Some(*vk_idx),
                None,
                false,
                None,
                None,
                None,
                false,
                None,
            );
        }
        for dev in hip_devs {
            upsert(
                &mut gpus,
                &dev.name,
                Some("amd"),
                Some("rocm"),
                dev.vram_mb,
                None,
                Some(dev.index),
                true,
                dev.arch.as_deref(),
                Some("hip"),
                dev.runtime_version.as_deref(),
                dev.compute_supported,
                dev.hsa_override_gfx_version.as_deref(),
            );
        }
        for dev in cuda_devs {
            upsert(
                &mut gpus,
                &dev.name,
                Some("nvidia"),
                Some("cuda"),
                dev.vram_mb,
                None,
                Some(dev.index),
                false,
                dev.arch.as_deref(),
                Some("cuda"),
                dev.runtime_version.as_deref(),
                dev.compute_supported,
                None,
            );
        }
        for (name, vendor, vram) in os_devs {
            upsert(
                &mut gpus,
                name,
                Some(vendor),
                None,
                *vram,
                None,
                None,
                false,
                None,
                None,
                None,
                false,
                None,
            );
        }

        for gpu in &mut gpus {
            if gpu.vendor == "unknown" {
                gpu.vendor = infer_vendor_from_name(&gpu.name);
            }
            gpu.encoder = select_encoder_for_vendor(&gpu.vendor, available_encoders);
        }

        gpus.sort_by(|a, b| {
            b.vram_mb
                .cmp(&a.vram_mb)
                .then_with(|| (b.encoder != "libx264").cmp(&(a.encoder != "libx264")))
                .then_with(|| b.vulkan_index.is_some().cmp(&a.vulkan_index.is_some()))
                .then_with(|| {
                    let a_compute = a.compute_supported && (a.rocm_available || a.backend == "cuda");
                    let b_compute = b.compute_supported && (b.rocm_available || b.backend == "cuda");
                    b_compute.cmp(&a_compute)
                })
        });

        let selected = gpus.first().cloned();
        (gpus, selected)
    }

    pub fn merge_and_select_gpus(
        vulkan_devs: &[(u32, String)],
        rocm_devs: &[(u32, String, u64)],
        nvidia_devs: &[(u32, String, u64)],
        os_devs: &[(String, String, u64)],
        available_encoders: &[String],
    ) -> (Vec<GpuDeviceInfo>, Option<GpuDeviceInfo>) {
        let hip_devs: Vec<gpu_runtime::HipProbedDevice> = rocm_devs
            .iter()
            .map(|(idx, name, vram)| gpu_runtime::HipProbedDevice {
                index: *idx,
                name: name.clone(),
                vram_mb: *vram,
                arch: None,
                runtime_version: None,
                compute_supported: true,
                hsa_override_gfx_version: None,
            })
            .collect();
        let cuda_devs: Vec<gpu_runtime::CudaProbedDevice> = nvidia_devs
            .iter()
            .map(|(idx, name, vram)| gpu_runtime::CudaProbedDevice {
                index: *idx,
                name: name.clone(),
                vram_mb: *vram,
                major: None,
                minor: None,
                arch: None,
                runtime_version: None,
                compute_supported: true,
            })
            .collect();
        merge_and_select_gpus_detailed(vulkan_devs, &hip_devs, &cuda_devs, os_devs, available_encoders)
    }

    pub fn detect_sr_capabilities_uncached() -> SrCapabilities {
        let ff = resolve_ffmpeg_bin();
        let empty_caps = || SrCapabilities {
            supported_on_this_device: true,
            ffmpeg_available: false,
            libplacebo_available: false,
            gpu_encoder: "none".to_string(),
            available_encoders: Vec::new(),
            rocm_available: false,
            cuda_available: false,
            hip_available: false,
            cuda_filters_available: false,
            amf_sr_available: false,
            selected_gpu: None,
            detected_gpus: Vec::new(),
        };

        let Some((ver_out, ver_err)) = run_cmd_stdout_stderr(&ff, &["-version"]) else {
            return empty_caps();
        };
        if !ver_out.contains("ffmpeg version") && !ver_err.contains("ffmpeg version") {
            return empty_caps();
        }

        let enc_out = run_cmd_stdout_stderr(&ff, &["-hide_banner", "-encoders"])
            .map(|(s, _)| s)
            .unwrap_or_default();

        let mut available_encoders = Vec::new();
        for cand in [
            "h264_nvenc",
            "h264_amf",
            "h264_vaapi",
            "h264_qsv",
            "h264_vulkan",
            "libx264",
        ] {
            if enc_out.contains(cand) {
                available_encoders.push(cand.to_string());
            }
        }

        let hwaccels_out = run_cmd_stdout_stderr(&ff, &["-hide_banner", "-hwaccels"])
            .map(|(s, _)| s)
            .unwrap_or_default();
        let flt_out = run_cmd_stdout_stderr(&ff, &["-hide_banner", "-filters"])
            .map(|(s, _)| s)
            .unwrap_or_default();
        let libplacebo_available = flt_out.contains("libplacebo");
        let cuda_filters_available =
            hwaccels_out.contains("cuda") && flt_out.contains("scale_cuda");
        let amf_sr_available = flt_out.contains("sr_amf") || flt_out.contains("vpp_amf");

        let vulkan_devs = probe_ffmpeg_vulkan_devices(&ff);
        let hip_devs = gpu_runtime::probe_hip_devices();
        let cuda_devs = gpu_runtime::probe_cuda_devices();
        let os_devs = probe_os_gpus();

        let (detected_gpus, selected_gpu) = merge_and_select_gpus_detailed(
            &vulkan_devs,
            &hip_devs,
            &cuda_devs,
            &os_devs,
            &available_encoders,
        );
        let hip_available = hip_devs.iter().any(|d| d.compute_supported)
            || detected_gpus.iter().any(|g| g.rocm_available && g.compute_supported);
        let rocm_available = hip_available;
        let cuda_available = cuda_devs.iter().any(|d| d.compute_supported)
            || detected_gpus
                .iter()
                .any(|g| g.vendor == "nvidia" && g.compute_supported);

        let gpu_encoder = selected_gpu
            .as_ref()
            .map(|g| g.encoder.clone())
            .filter(|e| !e.is_empty())
            .unwrap_or_else(|| {
                available_encoders
                    .iter()
                    .find(|e| e.as_str() != "libx264")
                    .cloned()
                    .or_else(|| available_encoders.first().cloned())
                    .unwrap_or_else(|| "libx264".to_string())
            });

        SrCapabilities {
            supported_on_this_device: true,
            ffmpeg_available: true,
            libplacebo_available,
            gpu_encoder,
            available_encoders,
            rocm_available,
            cuda_available,
            hip_available,
            cuda_filters_available,
            amf_sr_available,
            selected_gpu,
            detected_gpus,
        }
    }

    pub fn detect_sr_capabilities_sync() -> SrCapabilities {
        let lock = CAPABILITIES_CACHE.get_or_init(|| std::sync::Mutex::new(None));
        if let Ok(guard) = lock.lock() {
            if let Some((ts, ref caps)) = *guard {
                if ts.elapsed().as_secs() < 60 {
                    return caps.clone();
                }
            }
        }
        let fresh = detect_sr_capabilities_uncached();
        if let Ok(mut guard) = lock.lock() {
            *guard = Some((Instant::now(), fresh.clone()));
        }
        fresh
    }

    pub fn build_anime4k_filter_chain(
        preset: &str,
        shader_dir: &Path,
        target_height: u32,
        use_libplacebo: bool,
    ) -> String {
        if !use_libplacebo {
            return format!(
                "scale=-2:{target_height}:flags=lanczos,unsharp=5:5:0.85:5:5:0.0,format=yuv420p"
            );
        }

        let esc = |name: &str| -> String {
            let p = shader_dir.join(name).to_string_lossy().replace('\\', "/");
            // Escape colon for ffmpeg filtergraph on Windows (e.g. D\:/...)
            p.replace(':', "\\:")
        };

        if preset == "fsr" {
            if shader_dir.join("FSR.glsl").exists() {
                return format!(
                    "libplacebo=w=iw*2:h=ih*2:custom_shader_path='{}',scale=-2:{target_height}:flags=lanczos,format=yuv420p",
                    esc("FSR.glsl")
                );
            }
            return format!(
                "libplacebo=w=-2:h={target_height}:upscaler=ewa_lanczossharp:contrast_recovery=0.6,format=yuv420p"
            );
        }

        if preset == "fsrcnnx" {
            if shader_dir.join("FSRCNNX_x2_16-0-4-1.glsl").exists() {
                return format!(
                    "libplacebo=w=iw*2:h=ih*2:custom_shader_path='{}',scale=-2:{target_height}:flags=lanczos,format=yuv420p",
                    esc("FSRCNNX_x2_16-0-4-1.glsl")
                );
            }
        }

        // Pair at most ONE native-resolution restore shader (w=iw:h=ih) with ONE x2 upscale
        // shader (w=iw*2:h=ih*2) so multiple libplacebo filters never multiply dimensions by 2^N.
        let (restore_shader, upscale_shader): (Option<&str>, &str) = match preset {
            "fast" => (
                Some("Anime4K_Restore_CNN_M.glsl"),
                "Anime4K_Upscale_CNN_x2_M.glsl",
            ),
            "balanced" => (
                Some("Anime4K_Restore_CNN_VL.glsl"),
                "Anime4K_Upscale_CNN_x2_VL.glsl",
            ),
            "ultra" => (
                Some("Anime4K_Restore_GAN_UUL.glsl"),
                "Anime4K_Upscale_CNN_x2_UL.glsl",
            ),
            "soft" => (
                Some("Anime4K_Restore_CNN_Soft_VL.glsl"),
                "Anime4K_Upscale_CNN_x2_M.glsl",
            ),
            _ => (
                // "heavy" (and "cosy" alias): Heavy CNN UL restore + CNN x2 UL upscale
                Some("Anime4K_Restore_CNN_UL.glsl"),
                "Anime4K_Upscale_CNN_x2_UL.glsl",
            ),
        };

        let mut stages: Vec<String> = Vec::new();
        if let Some(restore) = restore_shader {
            if shader_dir.join(restore).exists() {
                stages.push(format!(
                    "libplacebo=w=iw:h=ih:custom_shader_path='{}'",
                    esc(restore)
                ));
            }
        }
        if target_height > 1440
            && preset == "ultra"
            && shader_dir.join("Anime4K_Upscale_GAN_x4_UUL.glsl").exists()
        {
            stages.push(format!(
                "libplacebo=w=iw*4:h=ih*4:custom_shader_path='{}'",
                esc("Anime4K_Upscale_GAN_x4_UUL.glsl")
            ));
        } else if shader_dir.join(upscale_shader).exists() {
            stages.push(format!(
                "libplacebo=w=iw*2:h=ih*2:custom_shader_path='{}'",
                esc(upscale_shader)
            ));
        }

        if stages.is_empty() {
            return format!(
                "scale=-2:{target_height}:flags=lanczos,unsharp=5:5:0.85:5:5:0.0,format=yuv420p"
            );
        }
        stages.push(format!(
            "scale=-2:{target_height}:flags=lanczos,format=yuv420p"
        ));
        stages.join(",")
    }

    #[derive(Debug, Clone, Copy, PartialEq, Eq)]
    pub enum SrPipelineMode {
        Libplacebo,
        CudaScale { cuvid_decode: bool },
        AmfSr,
        AmfVpp,
        SwLanczos,
    }

    #[derive(Debug, Clone, PartialEq, Eq)]
    pub struct SrAttempt {
        pub mode: SrPipelineMode,
        pub encoder: String,
        pub use_gpu: bool,
        pub used_libplacebo: bool,
        pub backend: String,
    }

    pub fn plan_sr_attempts(req: &StartSrRequest, caps: &SrCapabilities) -> Vec<SrAttempt> {
        let mut attempts = Vec::new();
        let selected_gpu = caps.selected_gpu.as_ref();
        let want_placebo = caps.libplacebo_available && req.preset != "sharpen";
        let enc = caps.gpu_encoder.clone();

        match selected_gpu {
            Some(gpu) if gpu.vendor == "nvidia" && gpu.compute_supported && caps.cuda_available => {
                if want_placebo {
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::Libplacebo,
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: true,
                        backend: "cuda+libplacebo".to_string(),
                    });
                }
                if caps.cuda_filters_available {
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::CudaScale { cuvid_decode: true },
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: false,
                        backend: "cuda".to_string(),
                    });
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::CudaScale { cuvid_decode: false },
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: false,
                        backend: "cuda".to_string(),
                    });
                }
                attempts.push(SrAttempt {
                    mode: SrPipelineMode::SwLanczos,
                    encoder: enc.clone(),
                    use_gpu: true,
                    used_libplacebo: false,
                    backend: if enc == "h264_nvenc" {
                        "cuda+lanczos".to_string()
                    } else {
                        gpu.backend.clone()
                    },
                });
            }
            Some(gpu) if gpu.vendor == "amd" => {
                let hip_active = gpu.rocm_available && gpu.compute_supported;
                if want_placebo {
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::Libplacebo,
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: true,
                        backend: if hip_active {
                            "hip+libplacebo".to_string()
                        } else {
                            "vulkan+libplacebo".to_string()
                        },
                    });
                }
                if caps.amf_sr_available && cfg!(windows) {
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::AmfSr,
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: false,
                        backend: if hip_active {
                            "hip+sr_amf".to_string()
                        } else {
                            "amf+sr_amf".to_string()
                        },
                    });
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::AmfVpp,
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: false,
                        backend: if hip_active {
                            "hip+vpp_amf".to_string()
                        } else {
                            "amf+vpp_amf".to_string()
                        },
                    });
                }
                attempts.push(SrAttempt {
                    mode: SrPipelineMode::SwLanczos,
                    encoder: enc.clone(),
                    use_gpu: true,
                    used_libplacebo: false,
                    backend: if hip_active {
                        "hip+lanczos".to_string()
                    } else {
                        gpu.backend.clone()
                    },
                });
            }
            Some(gpu) => {
                if want_placebo {
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::Libplacebo,
                        encoder: enc.clone(),
                        use_gpu: true,
                        used_libplacebo: true,
                        backend: format!("{}+libplacebo", gpu.backend),
                    });
                }
                attempts.push(SrAttempt {
                    mode: SrPipelineMode::SwLanczos,
                    encoder: enc.clone(),
                    use_gpu: true,
                    used_libplacebo: false,
                    backend: gpu.backend.clone(),
                });
            }
            None => {
                if want_placebo {
                    attempts.push(SrAttempt {
                        mode: SrPipelineMode::Libplacebo,
                        encoder: enc.clone(),
                        use_gpu: false,
                        used_libplacebo: true,
                        backend: "vulkan+libplacebo".to_string(),
                    });
                }
                attempts.push(SrAttempt {
                    mode: SrPipelineMode::SwLanczos,
                    encoder: enc.clone(),
                    use_gpu: false,
                    used_libplacebo: false,
                    backend: if enc == "libx264" {
                        "cpu".to_string()
                    } else {
                        "gpu".to_string()
                    },
                });
            }
        }

        if enc != "libx264" {
            attempts.push(SrAttempt {
                mode: SrPipelineMode::SwLanczos,
                encoder: "libx264".to_string(),
                use_gpu: false,
                used_libplacebo: false,
                backend: "cpu".to_string(),
            });
        }
        attempts
    }

    pub fn build_ffmpeg_args_with_mode(
        req: &StartSrRequest,
        sess_dir: &Path,
        shader_dir: &Path,
        encoder: &str,
        selected_gpu: Option<&GpuDeviceInfo>,
        mode: SrPipelineMode,
    ) -> Vec<String> {
        let mut args = vec![
            "-y".to_string(),
            "-hide_banner".to_string(),
            "-loglevel".to_string(),
            "warning".to_string(),
        ];

        let use_libplacebo = matches!(mode, SrPipelineMode::Libplacebo);
        match mode {
            SrPipelineMode::Libplacebo => {
                if let Some(gpu) = selected_gpu {
                    if gpu.vendor == "nvidia" && gpu.compute_supported {
                        let nv_idx = gpu.vendor_device_index.unwrap_or(0);
                        args.push("-init_hw_device".to_string());
                        args.push(format!("cuda=cu:{nv_idx}"));
                        args.push("-hwaccel".to_string());
                        args.push("cuda".to_string());
                        args.push("-hwaccel_device".to_string());
                        args.push(nv_idx.to_string());
                    }
                    if let Some(vk_idx) = gpu.vulkan_index {
                        args.push("-init_hw_device".to_string());
                        args.push(format!("vulkan=vk:{vk_idx}"));
                        args.push("-filter_hw_device".to_string());
                        args.push("vk".to_string());
                    }
                }
            }
            SrPipelineMode::CudaScale { cuvid_decode } => {
                let nv_idx = selected_gpu
                    .and_then(|g| g.vendor_device_index)
                    .unwrap_or(0);
                args.push("-init_hw_device".to_string());
                args.push(format!("cuda=cu:{nv_idx}"));
                if cuvid_decode {
                    args.push("-hwaccel".to_string());
                    args.push("cuda".to_string());
                    args.push("-hwaccel_device".to_string());
                    args.push(nv_idx.to_string());
                    args.push("-hwaccel_output_format".to_string());
                    args.push("cuda".to_string());
                }
                args.push("-filter_hw_device".to_string());
                args.push("cu".to_string());
            }
            SrPipelineMode::AmfSr | SrPipelineMode::AmfVpp => {
                args.push("-init_hw_device".to_string());
                args.push("amf=amf".to_string());
                args.push("-filter_hw_device".to_string());
                args.push("amf".to_string());
            }
            SrPipelineMode::SwLanczos => {}
        }

        if encoder == "h264_vaapi" {
            args.push("-vaapi_device".to_string());
            args.push("/dev/dri/renderD128".to_string());
        }

        let is_http = req.stream_url.starts_with("http://") || req.stream_url.starts_with("https://");

        if is_http && !req.headers.is_empty() {
            let hdr_str: String = req
                .headers
                .iter()
                .map(|(k, v)| format!("{k}: {v}\r\n"))
                .collect();
            args.push("-headers".to_string());
            args.push(hdr_str);
        }

        if req.resume_sec > 0 {
            args.push("-ss".to_string());
            args.push(req.resume_sec.to_string());
        }

        if is_http {
            args.push("-reconnect".to_string());
            args.push("1".to_string());
            args.push("-reconnect_streamed".to_string());
            args.push("1".to_string());
        }
        args.push("-i".to_string());
        args.push(req.stream_url.clone());

        let mut frames_stay_on_hw = false;
        let mut vf = match mode {
            SrPipelineMode::CudaScale { cuvid_decode } => {
                let mut chain = if cuvid_decode {
                    format!(
                        "scale_cuda=w=-2:h={}:interp_algo=lanczos:format=nv12",
                        req.target_height
                    )
                } else {
                    format!(
                        "format=nv12,hwupload_cuda,scale_cuda=w=-2:h={}:interp_algo=lanczos:format=nv12",
                        req.target_height
                    )
                };
                if encoder == "h264_nvenc" {
                    frames_stay_on_hw = true;
                } else {
                    chain.push_str(",hwdownload,format=nv12");
                }
                chain
            }
            SrPipelineMode::AmfSr => {
                let mut chain = format!(
                    "format=nv12,hwupload,sr_amf=w=-2:h={}:algorithm=sr1-1:sharpness=0.5",
                    req.target_height
                );
                if encoder == "h264_amf" {
                    frames_stay_on_hw = true;
                } else {
                    chain.push_str(",hwdownload,format=nv12");
                }
                chain
            }
            SrPipelineMode::AmfVpp => {
                let mut chain = format!(
                    "format=nv12,hwupload,vpp_amf=w=-2:h={}:scale_type=bicubic",
                    req.target_height
                );
                if encoder == "h264_amf" {
                    frames_stay_on_hw = true;
                } else {
                    chain.push_str(",hwdownload,format=nv12");
                }
                chain
            }
            SrPipelineMode::Libplacebo | SrPipelineMode::SwLanczos => {
                build_anime4k_filter_chain(&req.preset, shader_dir, req.target_height, use_libplacebo)
            }
        };

        if encoder == "h264_vaapi" && !frames_stay_on_hw {
            vf.push_str(",format=nv12,hwupload");
            frames_stay_on_hw = true;
        }
        args.push("-vf".to_string());
        args.push(vf);

        let (h264_level, bitrate, maxrate) = if req.target_height <= 720 {
            ("4.0", "5M", "9M")
        } else if req.target_height <= 1080 {
            ("4.1", "8M", "14M")
        } else if req.target_height <= 1440 {
            ("5.1", "15M", "26M")
        } else {
            ("5.2", "24M", "40M")
        };

        args.push("-c:v".to_string());
        args.push(encoder.to_string());
        match encoder {
            "h264_nvenc" => {
                args.extend(
                    ["-preset", "p4", "-rc", "vbr", "-cq", "20", "-b:v", bitrate, "-maxrate", maxrate]
                        .map(String::from),
                );
                if let Some(gpu) = selected_gpu {
                    if gpu.vendor == "nvidia" {
                        if let Some(nv_idx) = gpu.vendor_device_index {
                            args.push("-gpu".to_string());
                            args.push(nv_idx.to_string());
                        }
                    }
                }
            }
            "h264_amf" => {
                args.extend(
                    ["-usage", "transcoding", "-quality", "balanced", "-b:v", bitrate, "-maxrate", maxrate]
                        .map(String::from),
                );
            }
            "h264_vaapi" => {
                args.extend(["-b:v", bitrate, "-maxrate", maxrate].map(String::from));
            }
            "h264_qsv" => {
                args.extend(
                    ["-preset", "medium", "-global_quality", "20", "-b:v", bitrate, "-maxrate", maxrate]
                        .map(String::from),
                );
            }
            "h264_vulkan" => {
                args.extend(["-b:v", bitrate, "-maxrate", maxrate].map(String::from));
            }
            _ => {
                args.extend(["-preset", "veryfast", "-crf", "20"].map(String::from));
            }
        }

        args.extend(["-profile:v", "high", "-level:v", h264_level].map(String::from));
        if !frames_stay_on_hw {
            args.extend(["-pix_fmt", "yuv420p"].map(String::from));
        }

        args.extend(
            [
                "-g",
                "48",
                "-c:a",
                "aac",
                "-ac",
                "2",
                "-b:a",
                "192k",
                "-f",
                "hls",
                "-hls_time",
                "2",
                "-hls_list_size",
                "0",
                "-hls_flags",
                "append_list+independent_segments",
            ]
            .map(String::from),
        );

        let seg_pattern = sess_dir.join("seg_%05d.ts").to_string_lossy().to_string();
        let m3u8_out = sess_dir.join("index.m3u8").to_string_lossy().to_string();
        args.push("-hls_segment_filename".to_string());
        args.push(seg_pattern);
        args.push(m3u8_out);
        args
    }

    pub fn build_ffmpeg_args(
        req: &StartSrRequest,
        sess_dir: &Path,
        shader_dir: &Path,
        encoder: &str,
        selected_gpu: Option<&GpuDeviceInfo>,
        use_libplacebo: bool,
    ) -> Vec<String> {
        let mode = if use_libplacebo {
            SrPipelineMode::Libplacebo
        } else if let Some(gpu) = selected_gpu {
            if gpu.vendor == "nvidia" && gpu.compute_supported {
                SrPipelineMode::CudaScale { cuvid_decode: true }
            } else if gpu.vendor == "amd" && cfg!(windows) && encoder == "h264_amf" {
                SrPipelineMode::AmfSr
            } else {
                SrPipelineMode::SwLanczos
            }
        } else {
            SrPipelineMode::SwLanczos
        };
        build_ffmpeg_args_with_mode(req, sess_dir, shader_dir, encoder, selected_gpu, mode)
    }
}

#[cfg(not(target_os = "android"))]
pub use desktop_impl::*;

#[cfg(not(target_os = "android"))]
pub async fn probe_capabilities() -> SrCapabilities {
    SrManager::probe_capabilities().await
}

#[cfg(target_os = "android")]
pub async fn probe_capabilities() -> SrCapabilities {
    SrCapabilities {
        supported_on_this_device: false,
        ffmpeg_available: false,
        libplacebo_available: false,
        gpu_encoder: "none".to_string(),
        available_encoders: Vec::new(),
        rocm_available: false,
        cuda_available: false,
        hip_available: false,
        cuda_filters_available: false,
        amf_sr_available: false,
        selected_gpu: None,
        detected_gpus: Vec::new(),
    }
}

#[cfg(all(test, not(target_os = "android")))]
mod tests {
    use super::*;

    #[test]
    fn builds_cosy_and_fast_anime4k_chains() {
        let dir = PathBuf::from("resources/shaders");
        let cosy = build_anime4k_filter_chain("cosy", &dir, 1080, false);
        assert!(cosy.contains("scale=-2:1080"));

        let req = StartSrRequest {
            stream_url: "https://cdn.example.com/1.m3u8".to_string(),
            fallback_stream_url: String::new(),
            headers: HashMap::new(),
            preset: "cosy".to_string(),
            target_height: 1080,
            resume_sec: 45,
        };
        let args = build_ffmpeg_args(&req, Path::new("/tmp/s1"), &dir, "h264_nvenc", None, false);
        assert!(args.contains(&"-ss".to_string()));
        assert!(args.contains(&"45".to_string()));
        assert!(args.contains(&"h264_nvenc".to_string()));
        assert!(args.contains(&"hls".to_string()));
        assert!(args.contains(&"-reconnect".to_string()));

        // Verify local input skips -reconnect
        let local_req = StartSrRequest {
            stream_url: "C:/videos/test.mp4".to_string(),
            fallback_stream_url: String::new(),
            headers: HashMap::new(),
            preset: "heavy".to_string(),
            target_height: 1080,
            resume_sec: 0,
        };
        let local_args = build_ffmpeg_args(&local_req, Path::new("/tmp/s2"), &dir, "h264_nvenc", None, true);
        assert!(!local_args.contains(&"-reconnect".to_string()));

        // Verify at most ONE 2x libplacebo stage for multi-shader presets when shaders exist
        for preset in ["heavy", "ultra", "balanced", "fast", "soft"] {
            let vf = build_anime4k_filter_chain(preset, &dir, 1080, true);
            assert!(
                vf.matches("w=iw*2:h=ih*2").count() <= 1,
                "preset {preset} chained multiple 2x upscales: {vf}"
            );
        }

        // Verify dynamic H.264 level scaling for 1440p and 2160p (4K)
        let req_1440 = StartSrRequest {
            target_height: 1440,
            ..req.clone()
        };
        let args_1440 = build_ffmpeg_args(&req_1440, Path::new("/tmp/s3"), &dir, "h264_nvenc", None, false);
        assert!(args_1440.contains(&"5.1".to_string()));

        let req_2160 = StartSrRequest {
            target_height: 2160,
            ..req
        };
        let args_2160 = build_ffmpeg_args(&req_2160, Path::new("/tmp/s4"), &dir, "h264_nvenc", None, false);
        assert!(args_2160.contains(&"5.2".to_string()));
    }

    #[test]
    fn parses_hip_info_nvidia_smi_and_vulkan_listing() {
        let hip_sample = r#"
--------------------------------------------------------------------------------
device#                           0
Name:                             AMD Radeon RX 9070 XT
pciBusID:                         3
totalGlobalMem:                   15.92 GB
sharedMemPerBlock:                64.00 KB
"#;
        let rocm = parse_hip_info_output(hip_sample);
        assert_eq!(rocm.len(), 1);
        assert_eq!(rocm[0].0, 0);
        assert_eq!(rocm[0].1, "AMD Radeon RX 9070 XT");
        assert_eq!(rocm[0].2, 16302);

        let nv_sample = "0, NVIDIA GeForce RTX 4060, 8188\n";
        let nv = parse_nvidia_smi_output(nv_sample);
        assert_eq!(nv, vec![(0, "NVIDIA GeForce RTX 4060".to_string(), 8188)]);

        let vk_sample = r#"
[Vulkan @ 000001e582ea4a00] GPU listing:
[Vulkan @ 000001e582ea4a00]     0: NVIDIA GeForce RTX 4060 (discrete) (0x2882)
[Vulkan @ 000001e582ea4a00]     1: AMD Radeon RX 9070 XT (discrete) (0x7550)
[Vulkan @ 000001e582ea4a00] Device 0 selected: NVIDIA GeForce RTX 4060
"#;
        let vk = parse_ffmpeg_vulkan_listing(vk_sample);
        assert_eq!(
            vk,
            vec![
                (0, "NVIDIA GeForce RTX 4060".to_string()),
                (1, "AMD Radeon RX 9070 XT".to_string())
            ]
        );
    }

    #[test]
    fn auto_selects_highest_vram_gpu_and_builds_target_args() {
        let encoders = vec![
            "h264_nvenc".to_string(),
            "h264_amf".to_string(),
            "h264_qsv".to_string(),
            "libx264".to_string(),
        ];
        let vk = vec![
            (0, "NVIDIA GeForce RTX 4060".to_string()),
            (1, "AMD Radeon RX 9070 XT".to_string()),
        ];
        let rocm = vec![(0, "AMD Radeon RX 9070 XT".to_string(), 16302)];
        let nv = vec![(0, "NVIDIA GeForce RTX 4060".to_string(), 8188)];
        let os_devs = vec![
            ("NVIDIA GeForce RTX 4060".to_string(), "nvidia".to_string(), 8188),
            ("AMD Radeon RX 9070 XT".to_string(), "amd".to_string(), 16304),
        ];

        let (gpus, selected) = merge_and_select_gpus(&vk, &rocm, &nv, &os_devs, &encoders);
        assert_eq!(gpus.len(), 2);
        let sel = selected.expect("should select highest-VRAM GPU");
        assert_eq!(sel.name, "AMD Radeon RX 9070 XT");
        assert_eq!(sel.vram_mb, 16304);
        assert!(sel.rocm_available);
        assert_eq!(sel.backend, "rocm");
        assert_eq!(sel.vulkan_index, Some(1));
        assert_eq!(sel.vendor_device_index, Some(0));
        assert_eq!(sel.encoder, "h264_amf");

        let req = StartSrRequest {
            stream_url: "https://cdn.example.com/1.m3u8".to_string(),
            fallback_stream_url: String::new(),
            headers: HashMap::new(),
            preset: "heavy".to_string(),
            target_height: 1080,
            resume_sec: 0,
        };
        let dir = PathBuf::from("resources/shaders");
        let args = build_ffmpeg_args(&req, Path::new("/tmp/s_amd"), &dir, &sel.encoder, Some(&sel), true);
        assert!(args.windows(2).any(|w| w == ["-init_hw_device", "vulkan=vk:1"]));
        assert!(args.windows(2).any(|w| w == ["-filter_hw_device", "vk"]));
        assert!(args.windows(2).any(|w| w == ["-c:v", "h264_amf"]));
        assert!(args.windows(2).any(|w| w == ["-usage", "transcoding"]));

        // Reverse case: 24 GB RTX 4090 beats 16 GB RX 9070 XT
        let nv_4090 = vec![(0, "NVIDIA GeForce RTX 4090".to_string(), 24564)];
        let vk_4090 = vec![
            (0, "NVIDIA GeForce RTX 4090".to_string()),
            (1, "AMD Radeon RX 9070 XT".to_string()),
        ];
        let (_gpus2, selected2) = merge_and_select_gpus(&vk_4090, &rocm, &nv_4090, &[], &encoders);
        let sel2 = selected2.expect("should select 24GB 4090");
        assert_eq!(sel2.name, "NVIDIA GeForce RTX 4090");
        assert_eq!(sel2.vulkan_index, Some(0));
        assert_eq!(sel2.encoder, "h264_nvenc");
        let args2 = build_ffmpeg_args(&req, Path::new("/tmp/s_nv"), &dir, &sel2.encoder, Some(&sel2), true);
        assert!(args2.windows(2).any(|w| w == ["-init_hw_device", "vulkan=vk:0"]));
        assert!(args2.windows(2).any(|w| w == ["-gpu", "0"]));
    }

    #[test]
    fn live_probe_selects_highest_vram_gpu() {
        let caps = detect_sr_capabilities_uncached();
        if !caps.ffmpeg_available || caps.detected_gpus.is_empty() {
            return;
        }
        let max_vram = caps.detected_gpus.iter().map(|g| g.vram_mb).max().unwrap_or(0);
        let sel = caps.selected_gpu.as_ref().expect("selected_gpu should be populated");
        assert_eq!(sel.vram_mb, max_vram);
        eprintln!("LIVE_SR_CAPS: encoder={} rocm={} hip={} cuda={} cuda_flt={} amf_sr={} selected={:?} all={:?}",
            caps.gpu_encoder, caps.rocm_available, caps.hip_available, caps.cuda_available,
            caps.cuda_filters_available, caps.amf_sr_available, caps.selected_gpu, caps.detected_gpus);
    }

    #[test]
    fn validates_cuda_compute_capabilities_and_drivers() {
        for (major, minor, expected_arch) in [
            (5, 0, "sm_50"),
            (6, 1, "sm_61"),
            (7, 5, "sm_75"),
            (8, 6, "sm_86"),
            (8, 9, "sm_89"),
            (9, 0, "sm_90"),
            (10, 0, "sm_100"),
            (12, 0, "sm_120"),
        ] {
            assert_eq!(gpu_runtime::format_cuda_arch(major, minor), expected_arch);
            assert!(
                gpu_runtime::is_cuda_compute_supported(major, minor, Some(11000), Some("450.51")),
                "{expected_arch} should be accepted with CUDA 11.0+"
            );
            assert!(
                gpu_runtime::is_cuda_compute_supported(major, minor, Some(13020), Some("621.40")),
                "{expected_arch} should be accepted with CUDA 13.2"
            );
        }
        // Kepler sm_35 and pre-CUDA-11 drivers rejected cleanly
        assert!(!gpu_runtime::is_cuda_compute_supported(3, 5, Some(11000), Some("450.51")));
        assert!(!gpu_runtime::is_cuda_compute_supported(8, 9, Some(10020), Some("440.33")));
        assert!(!gpu_runtime::is_cuda_compute_supported(7, 5, None, Some("440.33")));

        let smi_out = "0, NVIDIA GeForce RTX 4060, 8188, 8.9, 621.40\n1, NVIDIA GeForce GT 730, 2048, 3.5, 470.10\n";
        let rows = gpu_runtime::parse_nvidia_smi_detailed(smi_out);
        assert_eq!(rows.len(), 2);
        assert_eq!(rows[0].compute_cap, Some((8, 9)));
        assert_eq!(rows[1].compute_cap, Some((3, 5)));
    }

    #[test]
    fn validates_hip_rocm_gcn_arches_and_overrides() {
        let cases: &[(&str, bool, Option<&str>)] = &[
            ("gfx900", true, None),
            ("gfx906", true, None),
            ("gfx90a:sramecc+:xnack-", true, None),
            ("gfx942", true, None),
            ("gfx1010", true, Some("10.3.0")),
            ("gfx1012", true, Some("10.3.0")),
            ("gfx1030", true, None),
            ("gfx1031", true, Some("10.3.0")),
            ("gfx1036", true, Some("10.3.0")),
            ("gfx1100", true, None),
            ("gfx1101", true, Some("11.0.0")),
            ("gfx1103", true, Some("11.0.0")),
            ("gfx1151", true, None),
            ("gfx1200", true, None),
            ("gfx1201", true, None),
            ("gfx803", false, None),
            ("gfx701", false, None),
        ];
        for (raw, expected_ok, expected_ovr) in cases {
            let (arch, ok, ovr) = gpu_runtime::evaluate_hip_arch(raw);
            assert!(arch.is_some(), "expected normalized arch for {raw}");
            assert_eq!(ok, *expected_ok, "arch support mismatch for {raw}");
            assert_eq!(ovr.as_deref(), *expected_ovr, "HSA override mismatch for {raw}");
        }
        assert!(gpu_runtime::is_hip_version_supported(70260201));
        assert!(gpu_runtime::is_hip_version_supported(50000000));
        assert!(!gpu_runtime::is_hip_version_supported(40500000));
        assert_eq!(gpu_runtime::format_hip_version(70260201), "7.2");
    }

    #[test]
    fn builds_cuda_and_hip_ffmpeg_args_and_fallback_order() {
        let dir = PathBuf::from("resources/shaders");
        let nv_gpu = GpuDeviceInfo {
            name: "NVIDIA GeForce RTX 4060".to_string(),
            vendor: "nvidia".to_string(),
            backend: "cuda".to_string(),
            vram_mb: 8188,
            vulkan_index: Some(0),
            vendor_device_index: Some(0),
            encoder: "h264_nvenc".to_string(),
            rocm_available: false,
            arch: Some("sm_89".to_string()),
            compute_api: Some("cuda".to_string()),
            runtime_version: Some("13.2".to_string()),
            compute_supported: true,
            hsa_override_gfx_version: None,
        };
        let nv_caps = SrCapabilities {
            supported_on_this_device: true,
            ffmpeg_available: true,
            libplacebo_available: true,
            gpu_encoder: "h264_nvenc".to_string(),
            available_encoders: vec!["h264_nvenc".to_string(), "libx264".to_string()],
            rocm_available: false,
            cuda_available: true,
            hip_available: false,
            cuda_filters_available: true,
            amf_sr_available: false,
            selected_gpu: Some(nv_gpu.clone()),
            detected_gpus: vec![nv_gpu.clone()],
        };
        let req_heavy = StartSrRequest {
            stream_url: "C:/videos/test.mp4".to_string(),
            fallback_stream_url: String::new(),
            headers: HashMap::new(),
            preset: "heavy".to_string(),
            target_height: 1080,
            resume_sec: 0,
        };
        let plan_nv = plan_sr_attempts(&req_heavy, &nv_caps);
        assert_eq!(plan_nv[0].backend, "cuda+libplacebo");
        assert_eq!(plan_nv[1].backend, "cuda");
        assert_eq!(plan_nv[1].mode, SrPipelineMode::CudaScale { cuvid_decode: true });
        assert_eq!(plan_nv[2].mode, SrPipelineMode::CudaScale { cuvid_decode: false });
        assert_eq!(plan_nv.last().unwrap().backend, "cpu");

        // CUDA-only GT 1030 (no NVENC -> libx264) downloads frames from scale_cuda before libx264
        let cuda_only_args = build_ffmpeg_args_with_mode(
            &req_heavy,
            Path::new("/tmp/s_gt1030"),
            &dir,
            "libx264",
            Some(&nv_gpu),
            SrPipelineMode::CudaScale { cuvid_decode: true },
        );
        let vf_gt1030 = cuda_only_args
            .windows(2)
            .find(|w| w[0] == "-vf")
            .map(|w| w[1].clone())
            .unwrap();
        assert!(vf_gt1030.contains("scale_cuda=w=-2:h=1080:interp_algo=lanczos:format=nv12,hwdownload,format=nv12"));
        assert!(cuda_only_args.contains(&"-pix_fmt".to_string()));

        // Resident GPU CUDA scale_cuda -> h264_nvenc omits -pix_fmt yuv420p so frames stay on CUDA
        let cuda_res_args = build_ffmpeg_args_with_mode(
            &req_heavy,
            Path::new("/tmp/s_nv_res"),
            &dir,
            "h264_nvenc",
            Some(&nv_gpu),
            SrPipelineMode::CudaScale { cuvid_decode: true },
        );
        assert!(cuda_res_args.windows(2).any(|w| w == ["-hwaccel_output_format", "cuda"]));
        assert!(!cuda_res_args.contains(&"-pix_fmt".to_string()));

        // AMD HIP + AMF SR plan
        let amd_gpu = GpuDeviceInfo {
            name: "AMD Radeon RX 9070 XT".to_string(),
            vendor: "amd".to_string(),
            backend: "rocm".to_string(),
            vram_mb: 16304,
            vulkan_index: Some(1),
            vendor_device_index: Some(0),
            encoder: "h264_amf".to_string(),
            rocm_available: true,
            arch: Some("gfx1201".to_string()),
            compute_api: Some("hip".to_string()),
            runtime_version: Some("7.2".to_string()),
            compute_supported: true,
            hsa_override_gfx_version: None,
        };
        let amd_caps = SrCapabilities {
            supported_on_this_device: true,
            ffmpeg_available: true,
            libplacebo_available: true,
            gpu_encoder: "h264_amf".to_string(),
            available_encoders: vec!["h264_amf".to_string(), "libx264".to_string()],
            rocm_available: true,
            cuda_available: false,
            hip_available: true,
            cuda_filters_available: false,
            amf_sr_available: true,
            selected_gpu: Some(amd_gpu.clone()),
            detected_gpus: vec![amd_gpu.clone()],
        };
        let plan_amd = plan_sr_attempts(&req_heavy, &amd_caps);
        assert_eq!(plan_amd[0].backend, "hip+libplacebo");
        if cfg!(windows) {
            assert_eq!(plan_amd[1].backend, "hip+sr_amf");
            assert_eq!(plan_amd[1].mode, SrPipelineMode::AmfSr);
        }
        assert_eq!(plan_amd.last().unwrap().backend, "cpu");

        let amf_sr_args = build_ffmpeg_args_with_mode(
            &req_heavy,
            Path::new("/tmp/s_amf"),
            &dir,
            "h264_amf",
            Some(&amd_gpu),
            SrPipelineMode::AmfSr,
        );
        assert!(amf_sr_args.windows(2).any(|w| w == ["-init_hw_device", "amf=amf"]));
        let vf_amf = amf_sr_args
            .windows(2)
            .find(|w| w[0] == "-vf")
            .map(|w| w[1].clone())
            .unwrap();
        assert!(vf_amf.contains("sr_amf=w=-2:h=1080:algorithm=sr1-1"));
        assert!(!amf_sr_args.contains(&"-pix_fmt".to_string()));
    }

    #[test]
    fn live_hip_and_cuda_hardware_execution() {
        let caps = detect_sr_capabilities_uncached();
        if !caps.ffmpeg_available {
            return;
        }
        let ff = resolve_ffmpeg_bin();
        let tmp_root = std::env::temp_dir().join(format!("izuko_sr_live_{}", std::process::id()));
        let _ = std::fs::create_dir_all(&tmp_root);
        let sample_in = tmp_root.join("input_360p.mp4");
        let gen = run_cmd_stdout_stderr(
            &ff,
            &[
                "-y",
                "-hide_banner",
                "-loglevel",
                "warning",
                "-f",
                "lavfi",
                "-i",
                "testsrc2=s=640x360:d=1.0",
                "-f",
                "lavfi",
                "-i",
                "sine=frequency=440:duration=1.0",
                "-c:v",
                "libx264",
                "-pix_fmt",
                "yuv420p",
                "-c:a",
                "aac",
                sample_in.to_str().unwrap(),
            ],
        );
        if gen.is_none() || !sample_in.exists() {
            let _ = std::fs::remove_dir_all(&tmp_root);
            return;
        }

        let shader_dir = PathBuf::from("resources/shaders");
        let req = StartSrRequest {
            stream_url: sample_in.to_string_lossy().to_string(),
            fallback_stream_url: String::new(),
            headers: HashMap::new(),
            preset: "heavy".to_string(),
            target_height: 720,
            resume_sec: 0,
        };

        // 1. Live NVIDIA CUDA hardware test (scale_cuda + h264_nvenc AND cuda+libplacebo)
        if let Some(nv_gpu) = caps
            .detected_gpus
            .iter()
            .find(|g| g.vendor == "nvidia" && g.compute_supported)
        {
            if caps.cuda_filters_available {
                let out_cuda = tmp_root.join("hls_cuda");
                let _ = std::fs::create_dir_all(&out_cuda);
                let args = build_ffmpeg_args_with_mode(
                    &req,
                    &out_cuda,
                    &shader_dir,
                    &nv_gpu.encoder,
                    Some(nv_gpu),
                    SrPipelineMode::CudaScale { cuvid_decode: true },
                );
                let mut cmd = std::process::Command::new(&ff);
                cmd.args(&args);
                let status = cmd.status().expect("ffmpeg cuda scale_cuda should run");
                assert!(status.success(), "CUDA scale_cuda HLS failed on {}", nv_gpu.name);
                let m3u8 = std::fs::read_to_string(out_cuda.join("index.m3u8")).unwrap_or_default();
                assert!(m3u8.contains(".ts"), "CUDA HLS missing .ts segment");
            }
            if caps.libplacebo_available && nv_gpu.vulkan_index.is_some() {
                let out_nv_lp = tmp_root.join("hls_nv_libplacebo");
                let _ = std::fs::create_dir_all(&out_nv_lp);
                let args = build_ffmpeg_args_with_mode(
                    &req,
                    &out_nv_lp,
                    &shader_dir,
                    &nv_gpu.encoder,
                    Some(nv_gpu),
                    SrPipelineMode::Libplacebo,
                );
                let mut cmd = std::process::Command::new(&ff);
                cmd.args(&args);
                let status = cmd.status().expect("ffmpeg cuda+libplacebo should run");
                assert!(status.success(), "CUDA+libplacebo HLS failed on {}", nv_gpu.name);
                let m3u8 = std::fs::read_to_string(out_nv_lp.join("index.m3u8")).unwrap_or_default();
                assert!(m3u8.contains(".ts"), "CUDA+libplacebo HLS missing .ts segment");
            }
        }

        // 2. Live AMD HIP/ROCm hardware test (HIPRTC CAS kernel + FFmpeg libplacebo & sr_amf)
        if let Some(amd_gpu) = caps
            .detected_gpus
            .iter()
            .find(|g| g.vendor == "amd" && g.rocm_available && g.compute_supported)
        {
            let verified = gpu_runtime::verify_hiprtc_cas_kernel(
                amd_gpu.vendor_device_index.unwrap_or(0),
                amd_gpu.arch.as_deref(),
                amd_gpu.hsa_override_gfx_version.as_deref(),
            )
            .expect("HIPRTC CAS kernel should compile & run on live AMD HIP GPU");
            assert!(verified.code_bytes > 0);
            assert!(verified.output_samples > 0);
            eprintln!("LIVE_HIPRTC_VERIFIED: {:?}", verified);

            if caps.libplacebo_available && amd_gpu.vulkan_index.is_some() {
                let out_amd_lp = tmp_root.join("hls_amd_libplacebo");
                let _ = std::fs::create_dir_all(&out_amd_lp);
                let args = build_ffmpeg_args_with_mode(
                    &req,
                    &out_amd_lp,
                    &shader_dir,
                    &amd_gpu.encoder,
                    Some(amd_gpu),
                    SrPipelineMode::Libplacebo,
                );
                let mut cmd = std::process::Command::new(&ff);
                cmd.args(&args);
                if let Some(idx) = amd_gpu.vendor_device_index {
                    cmd.env("HIP_VISIBLE_DEVICES", idx.to_string());
                    cmd.env("ROCR_VISIBLE_DEVICES", idx.to_string());
                }
                let status = cmd.status().expect("ffmpeg hip+libplacebo should run");
                assert!(status.success(), "HIP+libplacebo HLS failed on {}", amd_gpu.name);
                let m3u8 = std::fs::read_to_string(out_amd_lp.join("index.m3u8")).unwrap_or_default();
                assert!(m3u8.contains(".ts"), "HIP+libplacebo HLS missing .ts segment");
            }
            if caps.amf_sr_available && cfg!(windows) {
                let out_amd_sr = tmp_root.join("hls_amd_sr_amf");
                let _ = std::fs::create_dir_all(&out_amd_sr);
                let args = build_ffmpeg_args_with_mode(
                    &req,
                    &out_amd_sr,
                    &shader_dir,
                    &amd_gpu.encoder,
                    Some(amd_gpu),
                    SrPipelineMode::AmfSr,
                );
                let mut cmd = std::process::Command::new(&ff);
                cmd.args(&args);
                let status = cmd.status().expect("ffmpeg hip+sr_amf should run");
                assert!(status.success(), "HIP+sr_amf HLS failed on {}", amd_gpu.name);
                let m3u8 = std::fs::read_to_string(out_amd_sr.join("index.m3u8")).unwrap_or_default();
                assert!(m3u8.contains(".ts"), "HIP+sr_amf HLS missing .ts segment");
            }
        }

        let _ = std::fs::remove_dir_all(&tmp_root);
    }
}
