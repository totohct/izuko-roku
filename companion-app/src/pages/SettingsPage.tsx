import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AppConfig, Language, LanInfo } from "../types";

export type ThemeMode = "dark" | "light";
export type AccentScheme = "indigo" | "sakura" | "emerald";

interface Props {
  dict: I18nDict;
  lanInfo: LanInfo | null;
  themeMode: ThemeMode;
  accentScheme: AccentScheme;
  onThemeChange: (m: ThemeMode) => void;
  onAccentChange: (a: AccentScheme) => void;
  onConfigSaved: (cfg: AppConfig) => void;
  onToast: (msg: string) => void;
}

export function SettingsPage({
  dict,
  lanInfo,
  themeMode,
  accentScheme,
  onThemeChange,
  onAccentChange,
  onConfigSaved,
  onToast,
}: Props) {
  const [cfg, setCfg] = useState<AppConfig | null>(null);

  useEffect(() => {
    api.getConfig().then(setCfg).catch(() => {});
  }, []);

  if (!cfg) return <div className="text-sm text-[var(--m3-muted)]">Loading...</div>;

  const save = async () => {
    await api.saveConfig(cfg);
    onConfigSaved(cfg);
    onToast(dict.savedMsg);
  };

  return (
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navSettings}</h1>
      </div>

      <div className="max-w-3xl space-y-6 p-4 pb-8 md:p-6">

      {/* Kazumi Appearance Card */}
      <div className="space-y-4 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5 text-sm">
        <h3 className="font-bold text-[var(--m3-text)]">Appearance · Kazumi Material 3</h3>
        <div className="flex flex-wrap items-center justify-between gap-4">
          <div className="flex gap-2">
            {(["dark", "light"] as ThemeMode[]).map((m) => (
              <button
                key={m}
                onClick={() => onThemeChange(m)}
                className={`rounded-full px-4 py-1.5 text-xs font-semibold capitalize transition ${
                  themeMode === m
                    ? "bg-[var(--m3-accent)] text-white"
                    : "bg-[var(--m3-card-elev)] text-[var(--m3-muted)]"
                }`}
              >
                {m}
              </button>
            ))}
          </div>

          <div className="flex items-center gap-2">
            {(
              [
                { id: "indigo", color: "#6c8cff", label: "Indigo" },
                { id: "sakura", color: "#f472b6", label: "Sakura" },
                { id: "emerald", color: "#34d399", label: "Emerald" },
              ] as const
            ).map((a) => (
              <button
                key={a.id}
                onClick={() => onAccentChange(a.id)}
                className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1.5 text-xs font-semibold transition ${
                  accentScheme === a.id
                    ? "border-[var(--m3-accent)] bg-[var(--m3-accent-soft)] text-[var(--m3-text)]"
                    : "border-[var(--m3-border)] bg-[var(--m3-card-elev)] text-[var(--m3-muted)]"
                }`}
              >
                <span className="h-3 w-3 rounded-full" style={{ backgroundColor: a.color }} />
                {a.label}
              </button>
            ))}
          </div>
        </div>
      </div>

      <div className="space-y-5 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5 text-sm">
        <div className="grid gap-4 md:grid-cols-2">
          <label className="space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">Language / 語言</span>
            <select
              value={cfg.lang}
              onChange={(e) => setCfg({ ...cfg, lang: e.target.value as Language })}
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            >
              <option value="en">English</option>
              <option value="zh-TW">繁體中文</option>
            </select>
          </label>
          <label className="space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">Device Role</span>
            <select
              value={cfg.role}
              onChange={(e) => setCfg({ ...cfg, role: e.target.value as "pc" | "phone" })}
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            >
              <option value="pc">PC Workstation (Anime4K / FSR Host)</option>
              <option value="phone">Phone (Android)</option>
            </select>
          </label>
        </div>

        <div className="grid gap-4 md:grid-cols-2">
          <label className="space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">This Device Name</span>
            <input
              value={cfg.deviceName}
              onChange={(e) => setCfg({ ...cfg, deviceName: e.target.value })}
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            />
          </label>
          <label className="space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">Saved Roku IP</span>
            <input
              value={cfg.savedRokuIp}
              onChange={(e) => setCfg({ ...cfg, savedRokuIp: e.target.value })}
              placeholder="192.168.1.120"
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            />
          </label>
        </div>

        <div className="grid gap-4 md:grid-cols-2">
          <label className="space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">PC LAN URL (Auto-detected)</span>
            <input
              value={cfg.peerPcUrl}
              onChange={(e) => setCfg({ ...cfg, peerPcUrl: e.target.value })}
              placeholder="http://192.168.1.50:19800"
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            />
          </label>
          <label className="space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">Phone LAN URL (Auto-detected)</span>
            <input
              value={cfg.peerPhoneUrl}
              onChange={(e) => setCfg({ ...cfg, peerPhoneUrl: e.target.value })}
              placeholder="http://192.168.1.77:19800"
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            />
          </label>
        </div>

        <div className="space-y-3 border-t border-[var(--m3-border)] pt-4">
          <div className="flex items-center justify-between">
            <span className="font-bold text-[var(--m3-text)]">PC Super-Resolution (RTX 4060 / RX 9070 XT)</span>
            <input
              type="checkbox"
              checked={cfg.srEnabled}
              onChange={(e) => setCfg({ ...cfg, srEnabled: e.target.checked })}
              className="h-4 w-4 accent-[var(--m3-accent)]"
            />
          </div>
          <select
            value={cfg.srPreset}
            onChange={(e) => setCfg({ ...cfg, srPreset: e.target.value as AppConfig["srPreset"] })}
            className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
          >
            <option value="heavy">{dict.srHeavyDesc}</option>
            <option value="ultra">{dict.srUltraDesc}</option>
            <option value="fsrcnnx">{dict.srFsrcnnxDesc}</option>
            <option value="fsr">{dict.srFsrDesc}</option>
            <option value="balanced">{dict.srBalancedDesc}</option>
            <option value="fast">{dict.srFastDesc}</option>
            <option value="soft">{dict.srSoftDesc}</option>
            <option value="sharpen">{dict.srSharpenDesc}</option>
          </select>

          <label className="block space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">
              Super-Resolution Target Resolution (Roku auto-caps at 1080p)
            </span>
            <select
              value={cfg.srTargetHeight || 1080}
              onChange={(e) =>
                setCfg({
                  ...cfg,
                  srTargetHeight: Number(e.target.value) as AppConfig["srTargetHeight"],
                })
              }
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            >
              <option value={720}>720p HD (Fastest)</option>
              <option value={1080}>1080p FHD (Recommended / Roku Max)</option>
              <option value={1440}>1440p 2K QHD (PC / Phone)</option>
              <option value={2160}>2160p 4K UHD (High-End PC / Phone)</option>
            </select>
          </label>

          {lanInfo && (
            <div className="space-y-1.5 rounded-2xl bg-[var(--m3-surface)] p-3.5 text-xs text-[var(--m3-muted)]">
              <div>LAN Server: <span className="font-semibold text-[var(--m3-text)]">{lanInfo.lanBaseUrl}</span></div>
              <div>
                FFmpeg: <span className="font-semibold text-emerald-400">{lanInfo.srCapabilities.ffmpegAvailable ? "Ready" : "Missing"}</span> ·{" "}
                libplacebo Vulkan: <span className="font-semibold text-[var(--m3-text)]">{lanInfo.srCapabilities.libplaceboAvailable ? "Yes" : "Fallback"}</span> ·{" "}
                Encoder: <span className="font-semibold text-[var(--m3-accent)]">{lanInfo.srCapabilities.gpuEncoder}</span>
              </div>
              <div>
                Compute Runtime:{" "}
                <span className="font-semibold text-[var(--m3-text)]">
                  HIP/ROCm {lanInfo.srCapabilities.hipAvailable ?? lanInfo.srCapabilities.rocmAvailable ? "Ready" : "Off"}
                </span>{" "}
                ({lanInfo.srCapabilities.amfSrAvailable ? "sr_amf Ready" : "libplacebo/AMF"}) ·{" "}
                <span className="font-semibold text-[var(--m3-text)]">
                  CUDA {lanInfo.srCapabilities.cudaAvailable ? "Ready" : "Off"}
                </span>{" "}
                ({lanInfo.srCapabilities.cudaFiltersAvailable ? "scale_cuda Ready" : "NVENC/Vulkan"})
              </div>
              {lanInfo.srCapabilities.selectedGpu && (
                <div>
                  Auto-selected GPU (Max VRAM):{" "}
                  <span className="font-semibold text-[var(--m3-text)]">
                    {lanInfo.srCapabilities.selectedGpu.name}
                  </span>{" "}
                  (
                  {lanInfo.srCapabilities.selectedGpu.vramMb > 0
                    ? `${(lanInfo.srCapabilities.selectedGpu.vramMb / 1024).toFixed(1)} GB · `
                    : ""}
                  {lanInfo.srCapabilities.selectedGpu.arch
                    ? `${lanInfo.srCapabilities.selectedGpu.arch} · `
                    : ""}
                  {lanInfo.srCapabilities.selectedGpu.runtimeVersion
                    ? `${lanInfo.srCapabilities.selectedGpu.computeApi?.toUpperCase() || "Runtime"} ${lanInfo.srCapabilities.selectedGpu.runtimeVersion} · `
                    : ""}
                  <span className="font-semibold text-[var(--m3-accent)]">
                    {lanInfo.srCapabilities.selectedGpu.backend.toUpperCase()}
                  </span>
                  {lanInfo.srCapabilities.selectedGpu.computeSupported === false ? " · Fallback Only" : ""}
                  {lanInfo.srCapabilities.selectedGpu.hsaOverrideGfxVersion
                    ? ` · HSA_OVERRIDE=${lanInfo.srCapabilities.selectedGpu.hsaOverrideGfxVersion}`
                    : ""}
                  )
                </div>
              )}
              {(lanInfo.srCapabilities.detectedGpus?.length ?? 0) > 1 && (
                <div className="text-[11px] opacity-80">
                  Detected GPUs:{" "}
                  {lanInfo.srCapabilities.detectedGpus!
                    .map((g) => {
                      const mem = g.vramMb > 0 ? `${(g.vramMb / 1024).toFixed(1)} GB` : "?";
                      const archTag = g.arch ? `, ${g.arch}` : "";
                      const rtTag = g.runtimeVersion ? ` v${g.runtimeVersion}` : "";
                      return `${g.name} (${mem}${archTag}, ${g.backend.toUpperCase()}${rtTag})`;
                    })
                    .join(" · ")}
                </div>
              )}
            </div>
          )}
        </div>

        <div className="space-y-3 border-t border-[var(--m3-border)] pt-4">
          <label className="block space-y-1.5">
            <span className="text-xs font-medium text-[var(--m3-muted)]">Bangumi Personal Access Token (Direct api.bgm.tv)</span>
            <input
              type="password"
              value={cfg.bgmToken}
              onChange={(e) => setCfg({ ...cfg, bgmToken: e.target.value })}
              className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
            />
          </label>
          <div className="grid gap-4 md:grid-cols-2">
            <label className="space-y-1.5">
              <span className="text-xs font-medium text-[var(--m3-muted)]">DandanPlay AppId (Optional)</span>
              <input
                value={cfg.dandanAppId}
                onChange={(e) => setCfg({ ...cfg, dandanAppId: e.target.value })}
                className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
              />
            </label>
            <label className="space-y-1.5">
              <span className="text-xs font-medium text-[var(--m3-muted)]">DandanPlay AppSecret (Optional)</span>
              <input
                type="password"
                value={cfg.dandanAppSecret}
                onChange={(e) => setCfg({ ...cfg, dandanAppSecret: e.target.value })}
                className="h-10 w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-[var(--m3-text)]"
              />
            </label>
          </div>
        </div>

        <button
          onClick={save}
          className="h-10 rounded-full bg-[var(--m3-accent)] px-6 text-sm font-semibold text-white shadow-sm hover:opacity-90"
        >
          {dict.saveSettings}
        </button>
      </div>
      </div>
    </div>
  );
}
