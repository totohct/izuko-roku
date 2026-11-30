use serde::{Deserialize, Serialize};
use std::collections::HashMap;
use std::path::{Path, PathBuf};

#[derive(Debug, Clone, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct SrCapabilities {
    pub supported_on_this_device: bool,
    pub ffmpeg_available: bool,
    pub libplacebo_available: bool,
    pub gpu_encoder: String,
    pub available_encoders: Vec<String>,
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
                })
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

            let use_placebo = caps.libplacebo_available && req.preset != "sharpen";
            let args = build_ffmpeg_args(
                &req,
                &sess_dir,
                shader_dir,
                &caps.gpu_encoder,
                use_placebo,
            );

            let mut cmd = Command::new(resolve_ffmpeg_bin());
            cmd.args(&args)
                .stdin(Stdio::null())
                .stdout(Stdio::null())
                .stderr(Stdio::piped());

            #[cfg(windows)]
            {
                const CREATE_NO_WINDOW: u32 = 0x08000000;
                cmd.creation_flags(CREATE_NO_WINDOW);
            }

            let child = cmd
                .spawn()
                .map_err(|e| format!("Failed to spawn ffmpeg: {e}"))?;

            let m3u8_path = sess_dir.join("index.m3u8");
            {
                let mut sessions = self.sessions.write().await;
                sessions.insert(
                    session_id.clone(),
                    SrSession {
                        id: session_id.clone(),
                        dir: sess_dir.clone(),
                        child: Some(child),
                        fallback_stream_url: req.fallback_stream_url.clone(),
                        last_heartbeat: Instant::now(),
                        failed_to_fallback: false,
                        position_offset: req.resume_sec,
                    },
                );
            }

            // Wait up to 18s for FFmpeg to produce the first HLS segment
            let start = Instant::now();
            let mut ready = false;
            while start.elapsed().as_secs() < 18 {
                if let Ok(txt) = tokio::fs::read_to_string(&m3u8_path).await {
                    if txt.contains(".ts") {
                        ready = true;
                        break;
                    }
                }
                // Check if child exited early
                let mut dead = false;
                {
                    let mut sessions = self.sessions.write().await;
                    if let Some(s) = sessions.get_mut(&session_id) {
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
                let _ = self.stop_session(&session_id).await;
                return Err("FFmpeg Super-Resolution failed to initialize HLS output in time".to_string());
            }

            Ok(StartSrResponse {
                session_id: session_id.clone(),
                hls_url: format!("{lan_base}/sr/{session_id}/index.m3u8"),
                encoder: caps.gpu_encoder,
                preset: req.preset,
                used_libplacebo: use_placebo,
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

    pub fn detect_sr_capabilities_sync() -> SrCapabilities {
        let ff = resolve_ffmpeg_bin();
        let mut cmd = std::process::Command::new(&ff);
        cmd.arg("-version");
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            cmd.creation_flags(0x08000000);
        }
        let Ok(ver) = cmd.output() else {
            return SrCapabilities {
                supported_on_this_device: true,
                ffmpeg_available: false,
                libplacebo_available: false,
                gpu_encoder: "none".to_string(),
                available_encoders: Vec::new(),
            };
        };
        if !ver.status.success() {
            return SrCapabilities {
                supported_on_this_device: true,
                ffmpeg_available: false,
                libplacebo_available: false,
                gpu_encoder: "none".to_string(),
                available_encoders: Vec::new(),
            };
        }

        let mut enc_cmd = std::process::Command::new(&ff);
        enc_cmd.args(["-hide_banner", "-encoders"]);
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            enc_cmd.creation_flags(0x08000000);
        }
        let enc_out = enc_cmd
            .output()
            .map(|o| String::from_utf8_lossy(&o.stdout).to_string())
            .unwrap_or_default();

        let mut available_encoders = Vec::new();
        for cand in ["h264_nvenc", "h264_amf", "h264_qsv", "libx264"] {
            if enc_out.contains(cand) {
                available_encoders.push(cand.to_string());
            }
        }
        let gpu_encoder = available_encoders
            .first()
            .cloned()
            .unwrap_or_else(|| "libx264".to_string());

        let mut flt_cmd = std::process::Command::new(&ff);
        flt_cmd.args(["-hide_banner", "-filters"]);
        #[cfg(windows)]
        {
            use std::os::windows::process::CommandExt;
            flt_cmd.creation_flags(0x08000000);
        }
        let flt_out = flt_cmd
            .output()
            .map(|o| String::from_utf8_lossy(&o.stdout).to_string())
            .unwrap_or_default();
        let libplacebo_available = flt_out.contains("libplacebo");

        SrCapabilities {
            supported_on_this_device: true,
            ffmpeg_available: true,
            libplacebo_available,
            gpu_encoder,
            available_encoders,
        }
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
                    "libplacebo=w=-2:h={target_height}:custom_shader_path='{}':contrast_recovery=0.5,format=yuv420p",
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

        let shaders: Vec<&str> = match preset {
            "fast" => vec![
                "Anime4K_Clamp_Highlights.glsl",
                "Anime4K_Restore_CNN_M.glsl",
                "Anime4K_Upscale_CNN_x2_M.glsl",
            ],
            "balanced" => vec![
                "Anime4K_Clamp_Highlights.glsl",
                "Anime4K_Restore_CNN_VL.glsl",
                "Anime4K_Upscale_CNN_x2_VL.glsl",
                "Anime4K_AutoDownscalePre_x2.glsl",
                "Anime4K_Restore_CNN_M.glsl",
                "Anime4K_Upscale_CNN_x2_M.glsl",
            ],
            "ultra" => vec![
                // Ultra Max GAN: heaviest compute for RTX 4060 / RX 9070 XT
                "Anime4K_Clamp_Highlights.glsl",
                "Anime4K_Restore_GAN_UUL.glsl",
                "Anime4K_Upscale_GAN_x4_UUL.glsl",
                "Anime4K_AutoDownscalePre_x4.glsl",
                "Anime4K_Restore_CNN_UL.glsl",
                "Anime4K_Upscale_CNN_x2_UL.glsl",
            ],
            "soft" => vec![
                "Anime4K_Clamp_Highlights.glsl",
                "Anime4K_Restore_CNN_Soft_VL.glsl",
                "Anime4K_Upscale_CNN_x2_M.glsl",
            ],
            _ => vec![
                // "heavy" (and "cosy" alias): Heavy Quality CNN UL + GAN UUL restore
                "Anime4K_Clamp_Highlights.glsl",
                "Anime4K_Restore_CNN_UL.glsl",
                "Anime4K_Upscale_CNN_x2_UL.glsl",
                "Anime4K_AutoDownscalePre_x2.glsl",
                "Anime4K_Restore_GAN_UUL.glsl",
                "Anime4K_Upscale_CNN_x2_VL.glsl",
            ],
        };

        let mut chain = String::new();
        for s in shaders {
            if shader_dir.join(s).exists() {
                chain.push_str(&format!(
                    "libplacebo=w=iw*2:h=ih*2:custom_shader_path='{}',",
                    esc(s)
                ));
            }
        }
        if chain.is_empty() {
            return format!(
                "scale=-2:{target_height}:flags=lanczos,unsharp=5:5:0.85,format=yuv420p"
            );
        }
        // Final clean scale to 1080p Roku-safe dimensions
        chain.push_str(&format!(
            "scale=-2:{target_height}:flags=lanczos,format=yuv420p"
        ));
        chain
    }

    pub fn build_ffmpeg_args(
        req: &StartSrRequest,
        sess_dir: &Path,
        shader_dir: &Path,
        encoder: &str,
        use_libplacebo: bool,
    ) -> Vec<String> {
        let mut args = vec!["-y".to_string(), "-hide_banner".to_string(), "-loglevel".to_string(), "warning".to_string()];

        if !req.headers.is_empty() {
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

        args.push("-reconnect".to_string());
        args.push("1".to_string());
        args.push("-reconnect_streamed".to_string());
        args.push("1".to_string());
        args.push("-i".to_string());
        args.push(req.stream_url.clone());

        let vf = build_anime4k_filter_chain(&req.preset, shader_dir, req.target_height, use_libplacebo);
        args.push("-vf".to_string());
        args.push(vf);

        args.push("-c:v".to_string());
        args.push(encoder.to_string());
        match encoder {
            "h264_nvenc" => {
                args.extend(["-preset", "p4", "-rc", "vbr", "-cq", "20", "-b:v", "8M", "-maxrate", "14M"].map(String::from));
            }
            "h264_amf" => {
                args.extend(["-quality", "balanced", "-b:v", "8M", "-maxrate", "14M"].map(String::from));
            }
            _ => {
                args.extend(["-preset", "veryfast", "-crf", "20"].map(String::from));
            }
        }

        args.extend(
            [
                "-profile:v",
                "high",
                "-level:v",
                "4.1",
                "-pix_fmt",
                "yuv420p",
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
        let args = build_ffmpeg_args(&req, Path::new("/tmp/s1"), &dir, "h264_nvenc", false);
        assert!(args.contains(&"-ss".to_string()));
        assert!(args.contains(&"45".to_string()));
        assert!(args.contains(&"h264_nvenc".to_string()));
        assert!(args.contains(&"hls".to_string()));
    }
}
