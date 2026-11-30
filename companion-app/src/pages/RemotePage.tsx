import { useEffect, useState } from "react";
import { ArrowDown, ArrowLeft, ArrowRight, ArrowUp, Home, Loader2, Power, RefreshCw, Tv, Upload } from "lucide-react";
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
  const [busyAction, setBusyAction] = useState("");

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
    try {
      await api.rokuKeypress(activeIp, k);
    } catch (err) {
      onToast(String(err));
    }
  };

  return (
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 flex flex-wrap items-center justify-between gap-2 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">
          {dict.navRemote} · Sharp TX-LJ222K
        </h1>
        <button
          onClick={scan}
          disabled={scanning}
          className="inline-flex h-10 items-center gap-2 rounded-full bg-[var(--m3-accent)] px-5 text-xs font-semibold text-white shadow-sm hover:opacity-90"
        >
          <RefreshCw className={`h-4 w-4 ${scanning ? "animate-spin" : ""}`} />
          {dict.discoverProjectors}
        </button>
      </div>

      <div className="space-y-6 p-4 pb-24 md:p-6">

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
              className="flex items-center justify-between rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-4 text-left transition hover:border-[var(--m3-accent)]"
            >
              <div>
                <div className="font-bold text-[var(--m3-text)]">{d.friendlyName}</div>
                <div className="text-xs text-[var(--m3-muted)]">
                  {d.modelName} ({d.modelNumber}) · {d.ip} · {d.powerMode}
                </div>
              </div>
              <Tv className="h-5 w-5 text-[var(--m3-accent)]" />
            </button>
          ))}
        </div>
      )}

      <div className="grid gap-6 md:grid-cols-2">
        {/* Tactile D-Pad Remote */}
        <div className="space-y-5 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-6">
          <div className="flex items-center justify-between">
            <span className="text-sm font-bold text-[var(--m3-text)]">
              {cfg?.savedRokuName || "Sharp TX-LJ222K"}{" "}
              <span className="text-xs font-normal text-[var(--m3-muted)]">({activeIp || "Not paired"})</span>
            </span>
            <div className="flex gap-2">
              <button
                onClick={() => key("PowerOn")}
                className="inline-flex h-8 items-center gap-1 rounded-full bg-emerald-500/15 px-3 text-xs font-semibold text-emerald-400"
              >
                <Power className="h-3.5 w-3.5" /> On
              </button>
              <button
                onClick={() => key("PowerOff")}
                className="inline-flex h-8 items-center gap-1 rounded-full bg-rose-500/15 px-3 text-xs font-semibold text-rose-400"
              >
                <Power className="h-3.5 w-3.5" /> Off
              </button>
            </div>
          </div>

          <div className="mx-auto grid w-52 grid-cols-3 gap-2.5">
            <button onClick={() => key("Back")} className="rounded-2xl bg-[var(--m3-card-elev)] p-3 text-xs font-bold hover:opacity-80">
              Back
            </button>
            <button onClick={() => key("Up")} className="flex justify-center rounded-2xl bg-[var(--m3-card-elev)] p-3 hover:opacity-80">
              <ArrowUp className="h-5 w-5" />
            </button>
            <button onClick={() => key("Home")} className="flex justify-center rounded-2xl bg-[var(--m3-card-elev)] p-3 hover:opacity-80">
              <Home className="h-5 w-5" />
            </button>
            <button onClick={() => key("Left")} className="flex justify-center rounded-2xl bg-[var(--m3-card-elev)] p-3 hover:opacity-80">
              <ArrowLeft className="h-5 w-5" />
            </button>
            <button onClick={() => key("Select")} className="rounded-full bg-[var(--m3-accent)] p-3 text-xs font-bold text-white shadow-md hover:opacity-90">
              OK
            </button>
            <button onClick={() => key("Right")} className="flex justify-center rounded-2xl bg-[var(--m3-card-elev)] p-3 hover:opacity-80">
              <ArrowRight className="h-5 w-5" />
            </button>
            <button onClick={() => key("Rev")} className="rounded-2xl bg-[var(--m3-card-elev)] p-3 text-xs hover:opacity-80">
              Rev
            </button>
            <button onClick={() => key("Down")} className="flex justify-center rounded-2xl bg-[var(--m3-card-elev)] p-3 hover:opacity-80">
              <ArrowDown className="h-5 w-5" />
            </button>
            <button onClick={() => key("Fwd")} className="rounded-2xl bg-[var(--m3-card-elev)] p-3 text-xs hover:opacity-80">
              Fwd
            </button>
          </div>

          <div className="flex justify-center gap-2">
            <button onClick={() => key("Play")} className="rounded-full bg-[var(--m3-card-elev)] px-4 py-2 text-xs font-semibold">
              Play/Pause
            </button>
            <button onClick={() => key("VolumeDown")} className="rounded-full bg-[var(--m3-card-elev)] px-4 py-2 text-xs">
              Vol -
            </button>
            <button onClick={() => key("VolumeUp")} className="rounded-full bg-[var(--m3-card-elev)] px-4 py-2 text-xs">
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
              className="h-9 flex-1 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)] outline-none focus:border-[var(--m3-accent)]"
            />
            <button type="submit" className="h-9 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white">
              Send
            </button>
          </form>
        </div>

        {/* Config Sync + Desktop Sideload Deployer */}
        <div className="space-y-4 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-6">
          <h3 className="text-sm font-bold text-[var(--m3-text)]">Pairing & Deployment</h3>
          <button
            disabled={Boolean(busyAction)}
            onClick={async () => {
              if (!activeIp) return onToast("Pair projector IP first.");
              setBusyAction("sync");
              onToast("Syncing LAN URLs, tokens & sources to Sharp TX-LJ222K...");
              try {
                await api.rokuSyncConfig(activeIp);
                onToast("Synced LAN URLs, tokens & sources to Sharp TX-LJ222K!");
              } catch (err) {
                onToast(String(err));
              } finally {
                setBusyAction("");
              }
            }}
            className="inline-flex h-10 w-full items-center justify-center gap-2 rounded-full bg-[var(--m3-accent)] px-4 text-sm font-semibold text-white shadow-sm hover:opacity-90 disabled:opacity-60"
          >
            {busyAction === "sync" && <Loader2 className="h-4 w-4 animate-spin" />}
            {busyAction === "sync" ? "Syncing Config..." : dict.syncConfigBtn}
          </button>

          {!lanInfo?.isAndroid && (
            <div className="space-y-3 border-t border-[var(--m3-border)] pt-4">
              <div className="text-xs font-semibold text-[var(--m3-muted)]">
                Developer Mode Sideload (Username: rokudev)
              </div>
              <input
                type="password"
                value={devPassword}
                onChange={(e) => setDevPassword(e.target.value)}
                placeholder="Roku Developer Mode Password"
                className="h-10 w-full rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)] outline-none focus:border-[var(--m3-accent)]"
              />
              <button
                disabled={Boolean(busyAction)}
                onClick={async () => {
                  if (!activeIp || !devPassword) {
                    return onToast("Enter Roku IP and Developer password.");
                  }
                  setBusyAction("deploy");
                  onToast("Packing channel ZIP and sideloading to Sharp TX-LJ222K...");
                  try {
                    const msg = await api.rokuDeployChannel(activeIp, devPassword);
                    onToast(msg);
                  } catch (err) {
                    onToast(String(err));
                  } finally {
                    setBusyAction("");
                  }
                }}
                className="inline-flex h-10 w-full items-center justify-center gap-2 rounded-full bg-pink px-4 text-sm font-semibold text-white shadow-sm hover:opacity-90 disabled:opacity-60"
              >
                {busyAction === "deploy" ? (
                  <Loader2 className="h-4 w-4 animate-spin" />
                ) : (
                  <Upload className="h-4 w-4" />
                )}{" "}
                {busyAction === "deploy" ? "Deploying Channel..." : dict.deployRokuBtn}
              </button>
            </div>
          )}
        </div>
      </div>
      </div>
    </div>
  );
}
