import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AppConfig, Language, LanInfo } from "../types";

interface Props {
  dict: I18nDict;
  lanInfo: LanInfo | null;
  onConfigSaved: (cfg: AppConfig) => void;
  onToast: (msg: string) => void;
}

export function SettingsPage({ dict, lanInfo, onConfigSaved, onToast }: Props) {
  const [cfg, setCfg] = useState<AppConfig | null>(null);

  useEffect(() => {
    api.getConfig().then(setCfg).catch(() => {});
  }, []);

  if (!cfg) return <div className="text-sm text-slate-400">Loading...</div>;

  const save = async () => {
    await api.saveConfig(cfg);
    onConfigSaved(cfg);
    onToast(dict.savedMsg);
  };

  return (
    <div className="max-w-3xl space-y-6">
      <h2 className="text-xl font-bold text-white">{dict.navSettings}</h2>

      <div className="space-y-4 rounded-2xl border border-slate-800 bg-[#161b26] p-5 text-sm">
        <div className="grid gap-4 md:grid-cols-2">
          <label className="space-y-1">
            <span className="text-xs text-slate-400">Language / 語言</span>
            <select
              value={cfg.lang}
              onChange={(e) => setCfg({ ...cfg, lang: e.target.value as Language })}
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            >
              <option value="en">English</option>
              <option value="zh-TW">繁體中文</option>
            </select>
          </label>
          <label className="space-y-1">
            <span className="text-xs text-slate-400">Device Role</span>
            <select
              value={cfg.role}
              onChange={(e) => setCfg({ ...cfg, role: e.target.value as "pc" | "phone" })}
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            >
              <option value="pc">PC Workstation (Anime4K/FSR Host)</option>
              <option value="phone">Phone (Android)</option>
            </select>
          </label>
        </div>

        <div className="grid gap-4 md:grid-cols-2">
          <label className="space-y-1">
            <span className="text-xs text-slate-400">This Device Name</span>
            <input
              value={cfg.deviceName}
              onChange={(e) => setCfg({ ...cfg, deviceName: e.target.value })}
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            />
          </label>
          <label className="space-y-1">
            <span className="text-xs text-slate-400">Saved Roku IP</span>
            <input
              value={cfg.savedRokuIp}
              onChange={(e) => setCfg({ ...cfg, savedRokuIp: e.target.value })}
              placeholder="192.168.1.120"
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            />
          </label>
        </div>

        <div className="grid gap-4 md:grid-cols-2">
          <label className="space-y-1">
            <span className="text-xs text-slate-400">PC Companion LAN URL (Auto-detected via beacon)</span>
            <input
              value={cfg.peerPcUrl}
              onChange={(e) => setCfg({ ...cfg, peerPcUrl: e.target.value })}
              placeholder="http://192.168.1.50:19800"
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            />
          </label>
          <label className="space-y-1">
            <span className="text-xs text-slate-400">Phone Companion LAN URL (Auto-detected via beacon)</span>
            <input
              value={cfg.peerPhoneUrl}
              onChange={(e) => setCfg({ ...cfg, peerPhoneUrl: e.target.value })}
              placeholder="http://192.168.1.77:19800"
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            />
          </label>
        </div>

        <div className="space-y-3 border-t border-slate-800 pt-4">
          <div className="flex items-center justify-between">
            <span className="font-bold text-white">PC Super-Resolution (RTX 4060 / RX 9070 XT)</span>
            <input
              type="checkbox"
              checked={cfg.srEnabled}
              onChange={(e) => setCfg({ ...cfg, srEnabled: e.target.checked })}
            />
          </div>
          <select
            value={cfg.srPreset}
            onChange={(e) => setCfg({ ...cfg, srPreset: e.target.value as AppConfig["srPreset"] })}
            className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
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

          {lanInfo && (
            <div className="rounded-xl bg-[#0e1117] p-3 text-xs text-slate-300 space-y-1">
              <div>LAN Server: {lanInfo.lanBaseUrl}</div>
              <div>
                FFmpeg: {lanInfo.srCapabilities.ffmpegAvailable ? "Ready" : "Not found (winget install Gyan.FFmpeg)"} ·{" "}
                libplacebo Vulkan: {lanInfo.srCapabilities.libplaceboAvailable ? "Yes" : "Fallback"} ·{" "}
                Encoder: {lanInfo.srCapabilities.gpuEncoder}
              </div>
            </div>
          )}
        </div>

        <div className="space-y-3 border-t border-slate-800 pt-4">
          <label className="block space-y-1">
            <span className="text-xs text-slate-400">Bangumi Personal Access Token (Direct api.bgm.tv)</span>
            <input
              type="password"
              value={cfg.bgmToken}
              onChange={(e) => setCfg({ ...cfg, bgmToken: e.target.value })}
              className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
            />
          </label>
          <div className="grid gap-4 md:grid-cols-2">
            <label className="space-y-1">
              <span className="text-xs text-slate-400">DandanPlay AppId (Optional)</span>
              <input
                value={cfg.dandanAppId}
                onChange={(e) => setCfg({ ...cfg, dandanAppId: e.target.value })}
                className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
              />
            </label>
            <label className="space-y-1">
              <span className="text-xs text-slate-400">DandanPlay AppSecret (Optional)</span>
              <input
                type="password"
                value={cfg.dandanAppSecret}
                onChange={(e) => setCfg({ ...cfg, dandanAppSecret: e.target.value })}
                className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-white"
              />
            </label>
          </div>
        </div>

        <button
          onClick={save}
          className="rounded-xl bg-accent px-5 py-2.5 text-sm font-semibold text-white hover:opacity-90"
        >
          {dict.saveSettings}
        </button>
      </div>
    </div>
  );
}
