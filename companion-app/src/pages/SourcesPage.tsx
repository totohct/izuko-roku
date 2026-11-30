import { useEffect, useState } from "react";
import { listen } from "@tauri-apps/api/event";
import { Activity, Plus, RefreshCw, Trash2 } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AppConfig, SourceSubscription, VideoSource } from "../types";

interface Props {
  dict: I18nDict;
  onToast: (msg: string) => void;
}

export function SourcesPage({ dict, onToast }: Props) {
  const [sources, setSources] = useState<VideoSource[]>([]);
  const [subs, setSubs] = useState<SourceSubscription[]>([]);
  const [config, setConfig] = useState<AppConfig | null>(null);
  const [syncing, setSyncing] = useState(false);
  const [testing, setTesting] = useState(false);
  const [subName, setSubName] = useState("");
  const [subUrl, setSubUrl] = useState("");
  const [srcName, setSrcName] = useState("");
  const [srcKind, setSrcKind] = useState<VideoSource["kind"]>("maccms_json");
  const [srcUrl, setSrcUrl] = useState("");
  const [srcApiKey, setSrcApiKey] = useState("");
  const [kazumiRaw, setKazumiRaw] = useState("");

  const reload = async () => {
    const [s, sb, cfg] = await Promise.all([
      api.listSources(),
      api.listSubscriptions(),
      api.getConfig(),
    ]);
    setSources(s);
    setSubs(sb);
    setConfig(cfg);
  };

  useEffect(() => {
    reload().catch(() => {});
    let unlisten: (() => void) | undefined;
    try {
      listen("sources-updated", () => {
        reload().catch(() => {});
      })
        .then((fn) => {
          unlisten = fn;
        })
        .catch(() => {});
    } catch {
      // Browser preview fallback when Tauri event bridge is unavailable
    }
    return () => {
      if (unlisten) unlisten();
    };
  }, []);

  return (
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 flex flex-wrap items-center justify-between gap-2 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navSources}</h1>
        <div className="flex gap-2">
          <button
            disabled={syncing}
            onClick={async () => {
              setSyncing(true);
              try {
                const count = await api.updateAllSubscriptions();
                await reload();
                onToast(`Updated ${count} source entries from GitHub subscriptions`);
              } catch (err) {
                onToast(String(err));
              } finally {
                setSyncing(false);
              }
            }}
            className="inline-flex h-9 items-center gap-1.5 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white disabled:opacity-60"
          >
            <RefreshCw className={`h-3.5 w-3.5 ${syncing ? "animate-spin" : ""}`} />{" "}
            {syncing ? "Syncing..." : dict.updateSubsBtn}
          </button>
          <button
            disabled={testing}
            onClick={async () => {
              setTesting(true);
              try {
                const res = await api.testAllSources();
                await reload();
                const playable = res.filter((r) => r.ok).length;
                onToast(`Verified ${playable} / ${res.length} sources playable to 1s`);
              } catch (err) {
                onToast(String(err));
              } finally {
                setTesting(false);
              }
            }}
            className="inline-flex h-9 items-center gap-1.5 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-4 text-xs font-semibold text-[var(--m3-text)] hover:border-[var(--m3-accent)] disabled:opacity-60"
          >
            <Activity className={`h-3.5 w-3.5 ${testing ? "animate-pulse text-[var(--m3-accent)]" : ""}`} />{" "}
            {testing ? "Verifying 1s play..." : dict.testHealthBtn}
          </button>
        </div>
      </div>

      <div className="space-y-6 p-4 pb-24 md:p-6">
      {/* Dynamic Remote Subscriptions */}
      <div className="space-y-3 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5">
        <div className="flex flex-wrap items-center justify-between gap-2">
          <h3 className="text-sm font-bold text-[var(--m3-text)]">
            Remote Source Subscriptions (GitHub Auto-Updating)
          </h3>
          {config && (
            <label className="inline-flex cursor-pointer items-center gap-2 text-xs text-[var(--m3-muted)]">
              <input
                type="checkbox"
                checked={config.autoUpdateSources}
                onChange={async (e) => {
                  const next = { ...config, autoUpdateSources: e.target.checked };
                  setConfig(next);
                  await api.saveConfig(next);
                  onToast(
                    e.target.checked
                      ? "GitHub source auto-update enabled (every 6h)"
                      : "GitHub source auto-update paused"
                  );
                }}
              />
              Auto-update from GitHub
            </label>
          )}
        </div>
        <div className="flex flex-wrap gap-2">
          <input
            value={subName}
            onChange={(e) => setSubName(e.target.value)}
            placeholder="Subscription Name"
            className="h-9 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)]"
          />
          <input
            value={subUrl}
            onChange={(e) => setSubUrl(e.target.value)}
            placeholder="https://github.com/owner/repo or raw JSON URL"
            className="h-9 flex-1 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)]"
          />
          <button
            onClick={async () => {
              if (!subUrl.trim()) return;
              try {
                await api.addSubscription(subName || "Subscription", subUrl.trim());
                setSubName("");
                setSubUrl("");
                await reload();
                onToast("Added subscription — click Update Subscriptions to sync");
              } catch (err) {
                onToast(String(err));
              }
            }}
            className="inline-flex h-9 items-center gap-1 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white"
          >
            <Plus className="h-3.5 w-3.5" /> {dict.addSubBtn}
          </button>
        </div>
        {subs.map((sb) => (
          <div key={sb.id} className="flex items-center justify-between gap-3 rounded-2xl bg-[var(--m3-surface)] px-4 py-2.5 text-xs">
            <div className="min-w-0 flex-1">
              <div className="flex flex-wrap items-center gap-2">
                <span className="font-bold text-[var(--m3-text)]">{sb.name}</span>
                <span className="rounded-full bg-[var(--m3-card-elev)] px-2 py-0.5 text-[10px] font-semibold text-[var(--m3-accent-light)]">
                  {sb.sourceCount} sources
                </span>
                {sb.lastUpdated && (
                  <span className="text-[10px] text-[var(--m3-muted)]">
                    Updated {new Date(sb.lastUpdated).toLocaleString()}
                  </span>
                )}
              </div>
              <div className="truncate text-[11px] text-[var(--m3-muted)]">{sb.url}</div>
            </div>
            <button
              onClick={async () => {
                try {
                  await api.deleteSubscription(sb.id);
                  await reload();
                  onToast(`Removed subscription: ${sb.name}`);
                } catch (err) {
                  onToast(String(err));
                }
              }}
              className="shrink-0 text-rose-400"
            >
              <Trash2 className="h-4 w-4" />
            </button>
          </div>
        ))}
      </div>

      {/* Add Direct Source */}
      <div className="space-y-3 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5">
        <h3 className="text-sm font-bold text-[var(--m3-text)]">Add Direct Video Source (MacCMS / Jellyfin / WebDAV / HLS)</h3>
        <div className="grid gap-2.5 md:grid-cols-4">
          <input
            value={srcName}
            onChange={(e) => setSrcName(e.target.value)}
            placeholder="Source Name"
            className="h-9 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)]"
          />
          <select
            value={srcKind}
            onChange={(e) => setSrcKind(e.target.value as VideoSource["kind"])}
            className="h-9 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-xs text-[var(--m3-text)]"
          >
            <option value="maccms_json">MacCMS v10 JSON API</option>
            <option value="jellyfin">Jellyfin / Emby</option>
            <option value="webdav">WebDAV</option>
            <option value="direct_hls">Direct HLS Template</option>
          </select>
          <input
            value={srcUrl}
            onChange={(e) => setSrcUrl(e.target.value)}
            placeholder="https://api.example.com/api.php/provide/vod/"
            className="h-9 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)]"
          />
          <input
            value={srcApiKey}
            onChange={(e) => setSrcApiKey(e.target.value)}
            placeholder="API Key (Jellyfin optional)"
            className="h-9 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)]"
          />
        </div>
        <button
          onClick={async () => {
            if (!srcName.trim() || !srcUrl.trim()) return;
            try {
              await api.saveSource({
                id: `src-${Date.now()}`,
                name: srcName.trim(),
                kind: srcKind,
                baseUrl: srcUrl.trim(),
                enabled: true,
                priority: sources.length + 1,
                apiKey: srcApiKey.trim(),
                username: "",
                password: "",
                subscriptionUrl: "",
              });
              onToast(`Added source: ${srcName.trim()}`);
              setSrcName("");
              setSrcUrl("");
              setSrcApiKey("");
              reload();
            } catch (err) {
              onToast(String(err));
            }
          }}
          className="h-9 rounded-full bg-[var(--m3-accent)] px-5 text-xs font-semibold text-white"
        >
          {dict.addSourceBtn}
        </button>
      </div>

      {/* Import Kazumi JSON Rule */}
      <div className="space-y-3 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5">
        <h3 className="text-sm font-bold text-[var(--m3-text)]">{dict.importKazumiBtn}</h3>
        <textarea
          rows={3}
          value={kazumiRaw}
          onChange={(e) => setKazumiRaw(e.target.value)}
          placeholder='{"api":"1","name":"MySite","baseURL":"https://...","searchURL":"...","searchList":"..."}'
          className="w-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-surface)] p-3 font-mono text-xs text-[var(--m3-text)] outline-none focus:border-[var(--m3-accent)]"
        />
        <button
          onClick={async () => {
            try {
              const s = await api.importKazumiRule(kazumiRaw);
              setKazumiRaw("");
              reload();
              onToast(`Imported Kazumi rule: ${s.name}`);
            } catch (err) {
              onToast(String(err));
            }
          }}
          className="h-9 rounded-full bg-pink px-5 text-xs font-semibold text-white"
        >
          {dict.importKazumiBtn}
        </button>
      </div>

      {/* Active Sources List */}
      <div className="space-y-2">
        {sources.map((s) => (
          <div
            key={s.id}
            data-ui-label="S01: SourceHealthRow"
            className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] px-4 py-3 text-xs"
          >
            <div>
              <span className="font-bold text-[var(--m3-text)]">{s.name}</span>{" "}
              <span className="rounded-full bg-[var(--m3-card-elev)] px-2 py-0.5 text-[10px] text-[var(--m3-muted)]">
                {s.kind}
              </span>{" "}
              <span className="text-[var(--m3-muted)]">{s.baseUrl}</span>
              {s.lastOk === true && (
                <span className="ml-2 font-semibold text-emerald-400">
                  {s.lastMessage || `Playable 1s · ${s.lastLatencyMs ?? 0}ms`}
                </span>
              )}
              {s.lastOk === false && (
                <span className="ml-2 font-semibold text-rose-400">
                  {s.lastMessage || "Unreachable"}
                </span>
              )}
              {s.lastOk == null && (
                <span className="ml-2 font-medium text-[var(--m3-muted)]">Untested</span>
              )}
            </div>
            <div className="flex items-center gap-3">
              <label className="flex items-center gap-1.5 text-[var(--m3-muted)]">
                <input
                  type="checkbox"
                  checked={s.enabled}
                  onChange={async (e) => {
                    try {
                      await api.saveSource({ ...s, enabled: e.target.checked });
                      reload();
                    } catch (err) {
                      onToast(String(err));
                    }
                  }}
                />
                Enabled
              </label>
              <button
                onClick={async () => {
                  try {
                    await api.deleteSource(s.id);
                    reload();
                    onToast(`Deleted source: ${s.name}`);
                  } catch (err) {
                    onToast(String(err));
                  }
                }}
                className="text-rose-400"
              >
                <Trash2 className="h-4 w-4" />
              </button>
            </div>
          </div>
        ))}
      </div>
      </div>
    </div>
  );
}
