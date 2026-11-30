import { useEffect, useState } from "react";
import { ArrowDown, ArrowLeft, ArrowRight, ArrowUp, Home, Power, RefreshCw, Tv, Upload } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AppConfig, LanInfo, RokuDevice } from "../types";

interface Props {
  dict: I18nDict;
  lanInfo: LanInfo | null;
  onToast: (msg: string) => void;
}

export function RemotePage({ dict, lanInfo, onToast }: Props) {
  const [devices, setDevices] = useState<RokuDevice[]>([]);
  const [cfg, setCfg] = useState<AppConfig | null>(null);
  const [textInput, setTextInput] = useState("");
  const [devPassword, setDevPassword] = useState("");
  const [scanning, setScanning] = useState(false);

  useEffect(() => {
    api.getConfig().then(setCfg).catch(() => {});
  }, []);

  const scan = async () => {
    setScanning(true);
    try {
      const found = await api.discoverRoku();
      setDevices(found);
      if (found.length > 0 && cfg) {
        const d = found[0];
        const next = {
          ...cfg,
          savedRokuIp: d.ip,
          savedRokuMac: d.wifiMac || d.ethernetMac || cfg.savedRokuMac,
          savedRokuName: d.friendlyName || d.modelName || cfg.savedRokuName,
        };
        setCfg(next);
        await api.saveConfig(next);
        onToast(`Paired ${next.savedRokuName} (${d.ip})`);
      } else if (found.length === 0) {
        onToast("No Roku devices answered SSDP on LAN.");
      }
    } finally {
      setScanning(false);
    }
  };

  const activeIp = cfg?.savedRokuIp || "";

  const key = async (k: string) => {
    if (!activeIp) return onToast("Enter or scan your Sharp TX-LJ222K IP first.");
    await api.rokuKeypress(activeIp, k);
  };

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-xl font-bold text-white">{dict.navRemote} — Sharp TX-LJ222K</h2>
        <button
          onClick={scan}
          disabled={scanning}
          className="inline-flex items-center gap-2 rounded-xl bg-accent px-4 py-2 text-sm font-semibold text-white hover:opacity-90"
        >
          <RefreshCw className={`h-4 w-4 ${scanning ? "animate-spin" : ""}`} />
          {dict.discoverProjectors}
        </button>
      </div>

      {devices.length > 0 && (
        <div className="grid gap-3 md:grid-cols-2">
          {devices.map((d) => (
            <button
              key={d.ip}
              onClick={async () => {
                if (!cfg) return;
                const next = {
                  ...cfg,
                  savedRokuIp: d.ip,
                  savedRokuMac: d.wifiMac || d.ethernetMac,
                  savedRokuName: d.friendlyName,
                };
                setCfg(next);
                await api.saveConfig(next);
              }}
              className="flex items-center justify-between rounded-2xl border border-slate-700 bg-[#161b26] p-4 text-left hover:border-accent"
            >
              <div>
                <div className="font-bold text-white">{d.friendlyName}</div>
                <div className="text-xs text-slate-400">
                  {d.modelName} ({d.modelNumber}) · {d.ip} · {d.powerMode}
                </div>
              </div>
              <Tv className="h-5 w-5 text-accent" />
            </button>
          ))}
        </div>
      )}

      <div className="grid gap-6 md:grid-cols-2">
        {/* D-Pad Remote */}
        <div className="space-y-4 rounded-2xl border border-slate-800 bg-[#161b26] p-5">
          <div className="flex items-center justify-between">
            <span className="text-sm font-bold text-slate-200">
              {cfg?.savedRokuName || "Sharp TX-LJ222K"} ({activeIp || "Not paired"})
            </span>
            <div className="flex gap-2">
              <button
                onClick={() => key("PowerOn")}
                className="inline-flex items-center gap-1 rounded-xl bg-emerald-600/20 px-3 py-1.5 text-xs font-semibold text-emerald-300"
              >
                <Power className="h-3.5 w-3.5" /> On
              </button>
              <button
                onClick={() => key("PowerOff")}
                className="inline-flex items-center gap-1 rounded-xl bg-rose-600/20 px-3 py-1.5 text-xs font-semibold text-rose-300"
              >
                <Power className="h-3.5 w-3.5" /> Off
              </button>
            </div>
          </div>

          <div className="mx-auto grid w-48 grid-cols-3 gap-2">
            <button onClick={() => key("Back")} className="rounded-xl bg-slate-800 p-3 text-xs font-bold">
              Back
            </button>
            <button onClick={() => key("Up")} className="flex justify-center rounded-xl bg-slate-800 p-3">
              <ArrowUp className="h-5 w-5" />
            </button>
            <button onClick={() => key("Home")} className="flex justify-center rounded-xl bg-slate-800 p-3">
              <Home className="h-5 w-5" />
            </button>
            <button onClick={() => key("Left")} className="flex justify-center rounded-xl bg-slate-800 p-3">
              <ArrowLeft className="h-5 w-5" />
            </button>
            <button onClick={() => key("Select")} className="rounded-xl bg-accent p-3 text-xs font-bold text-white">
              OK
            </button>
            <button onClick={() => key("Right")} className="flex justify-center rounded-xl bg-slate-800 p-3">
              <ArrowRight className="h-5 w-5" />
            </button>
            <button onClick={() => key("Rev")} className="rounded-xl bg-slate-800 p-3 text-xs">
              Rev
            </button>
            <button onClick={() => key("Down")} className="flex justify-center rounded-xl bg-slate-800 p-3">
              <ArrowDown className="h-5 w-5" />
            </button>
            <button onClick={() => key("Fwd")} className="rounded-xl bg-slate-800 p-3 text-xs">
              Fwd
            </button>
          </div>

          <div className="flex justify-center gap-2">
            <button onClick={() => key("Play")} className="rounded-xl bg-slate-800 px-4 py-2 text-xs font-semibold">
              Play/Pause
            </button>
            <button onClick={() => key("VolumeDown")} className="rounded-xl bg-slate-800 px-4 py-2 text-xs">
              Vol -
            </button>
            <button onClick={() => key("VolumeUp")} className="rounded-xl bg-slate-800 px-4 py-2 text-xs">
              Vol +
            </button>
          </div>

          <form
            onSubmit={async (e) => {
              e.preventDefault();
              if (!activeIp || !textInput) return;
              await api.rokuSendText(activeIp, textInput);
              setTextInput("");
              onToast("Text sent to projector");
            }}
            className="flex gap-2"
          >
            <input
              value={textInput}
              onChange={(e) => setTextInput(e.target.value)}
              placeholder="Send keyboard text to Roku..."
              className="flex-1 rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
            />
            <button type="submit" className="rounded-xl bg-accent px-4 py-2 text-xs font-semibold text-white">
              Send
            </button>
          </form>
        </div>

        {/* Config Sync + Desktop Sideload Deployer */}
        <div className="space-y-4 rounded-2xl border border-slate-800 bg-[#161b26] p-5">
          <h3 className="text-sm font-bold text-white">Pairing & Deployment</h3>
          <button
            onClick={async () => {
              if (!activeIp) return onToast("Pair projector IP first.");
              await api.rokuSyncConfig(activeIp);
              onToast("Synced LAN URLs, tokens & sources to Sharp TX-LJ222K!");
            }}
            className="w-full rounded-xl bg-accent px-4 py-2.5 text-sm font-semibold text-white hover:opacity-90"
          >
            {dict.syncConfigBtn}
          </button>

          {!lanInfo?.isAndroid && (
            <div className="space-y-2.5 border-t border-slate-800 pt-4">
              <div className="text-xs font-semibold text-slate-300">
                Developer Mode Sideload (Username: rokudev)
              </div>
              <input
                type="password"
                value={devPassword}
                onChange={(e) => setDevPassword(e.target.value)}
                placeholder="Roku Developer Mode Password"
                className="w-full rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
              />
              <button
                onClick={async () => {
                  if (!activeIp || !devPassword) {
                    return onToast("Enter Roku IP and Developer password.");
                  }
                  try {
                    const msg = await api.rokuDeployChannel(activeIp, devPassword);
                    onToast(msg);
                  } catch (err) {
                    onToast(String(err));
                  }
                }}
                className="inline-flex w-full items-center justify-center gap-2 rounded-xl bg-pink px-4 py-2.5 text-sm font-semibold text-white hover:opacity-90"
              >
                <Upload className="h-4 w-4" /> {dict.deployRokuBtn}
              </button>
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
