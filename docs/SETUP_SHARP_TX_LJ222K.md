# Sharp TX-LJ222K Setup & Usage Guide (EN / 繁體中文)

## English Guide

### 1. Prepare Your Sharp TX-LJ222K (Roku TV OS)
1. **Enable Fast TV Start** (required so Wake-on-LAN & ECP `PowerOn` can turn on the projector from standby):
   - Go to **Settings → System → Power → Fast TV Start** → **Enable**.
2. **Enable Mobile App Control (ECP)**:
   - Go to **Settings → System → Advanced system settings → Control by mobile apps → Network access** → set to **Permissive**.
3. **Enable Developer Mode** (required to sideload `izuko-roku.zip`):
   - On the Sharp Roku remote, press:
     **Home × 3, Up × 2, Right, Left, Right, Left, Right**.
   - Enable the installer, reboot, and set a Developer Password (username is always `rokudev`).
   - Note the projector's IP address shown on screen (e.g., `192.168.1.120`).

### 2. Sideload Izuko Roku
- **Option A (PowerShell one-click)**:
  ```powershell
  powershell -ExecutionPolicy Bypass -File d:\TV_app\scripts\deploy-roku.ps1 -RokuIp 192.168.1.120 -Password YOUR_DEV_PASSWORD
  ```
- **Option B (From the Native Rust `egui` Windows App)**:
  - Double-click `d:\TV_app\dist\izuko-companion.exe` (or run `cargo run --release` inside `companion-egui/`).
  - Open **Projector → Build & Sideload Izuko Roku (.zip)**, enter your Developer Password, and click Deploy.
- **Option C (VS Code F5 Live Debugging)**:
  - Open `d:\TV_app` in **Visual Studio Code**, press **F5**, select **BrightScript: Launch on Sharp TX-LJ222K**, and enter your Roku IP + password.

### 3. PC Super-Resolution (RTX 4060 / RX 9070 XT)
- `FFmpeg` (with `libplacebo` Vulkan shaders + `h264_nvenc` / `h264_amf`) is used automatically by the Windows Companion app.
- Recommended presets in **Settings**:
  - **Heavy (`heavy`, default)**: `Anime4K_Restore_CNN_UL` + `Anime4K_Upscale_CNN_x2_UL` + `Anime4K_Restore_GAN_UUL`
  - **Ultra Max GAN (`ultra`)**: `Anime4K_Restore_GAN_UUL` + `Anime4K_Upscale_GAN_x4_UUL`
  - **FSRCNNX 16-0-4-1 (`fsrcnnx`)**: Heavy neural-network video super-resolution
  - **AMD FSR 1.0 (`fsr`)**: Spatial EASU + Contrast Recovery
- If the PC disconnects mid-playback, Roku and Phone automatically fall back to the direct stream at your current timestamp.

### 4. Android Companion App (.apk)
- **Local Build** (JDK 17, Android SDK 34, NDK 26.3, and Rust Android targets are already configured):
  ```powershell
  cd d:\TV_app\companion-app
  npx tauri android init
  npx tauri android build --apk
  ```
- **GitHub Actions CI**: Push to `totohct/izuko-roku` or run **Build Izuko Companion Android APK** in GitHub Actions to download the compiled `.apk`.

---

## 繁體中文設定指南

### 1. 設定 Sharp TX-LJ222K 投影機 (Roku TV OS)
1. **開啟快速開機 (Fast TV Start)**（讓手機/電腦可從待機喚醒投影機）：
   - 前往 **設定 (Settings) → 系統 (System) → 電源 (Power) → 快速電視啟動 (Fast TV Start)** → **啟用**。
2. **開啟行動裝置網路控制 (ECP)**：
   - 前往 **設定 → 系統 → 進階系統設定 → 行動應用程式控制 (Control by mobile apps) → 網路存取** → 設為 **寬鬆 (Permissive)**。
3. **開啟開發者模式 (Developer Mode)**：
   - 使用遙控器依序按下：**Home × 3、上 × 2、右、左、右、左、右**。
   - 同意條款並重新開機，設定開發者密碼（使用者名稱固定為 `rokudev`），記下螢幕顯示的 IP 位址。

### 2. 安裝 Izuko Roku 至投影機
- 執行 `scripts\deploy-roku.ps1 -RokuIp <投影機IP> -Password <密碼>`，或直接在電腦版 Companion 的「投影機」分頁點擊一鍵打包安裝。
- 若要在 **VS Code** 即時偵錯，打開 `d:\TV_app` 後直接按 **F5** 即可。

### 3. 電腦端超解像與斷線自動備援
- 您的電腦配備 **RTX 4060 / RX 9070 XT**，支援 **Anime4K Heavy / Ultra GAN x4 / FSRCNNX 16-0-4-1 / AMD FSR 1.0** 即時 1080p 超解像串流。
- 電腦、手機、投影機皆可**獨立運作**：
  - 優先讀取電腦或手機已下載的集數；若該集數已下載於手機但手機未開啟，會提示您開啟手機端（也可直接用電腦將手機內的影片超解像後推播給投影機或傳回手機），或改用線上片源。
  - 若播放中途電腦或手機斷線，會保留當前秒數並自動切換至直連片源，不會中斷觀影。
