import { useEffect, useState } from "react";
import { Activity, Plus, RefreshCw, Trash2 } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { SourceSubscription, VideoSource } from "../types";

interface Props {
  dict: I18nDict;
  onToast: (msg: string) => void;
}

export function SourcesPage({ dict, onToast }: Props) {
  const [sources, setSources] = useState<VideoSource[]>([]);
  const [subs, setSubs] = useState<SourceSubscription[]>([]);
  const [subName, setSubName] = useState("");
  const [subUrl, setSubUrl] = useState("");
  const [srcName, setSrcName] = useState("");
  const [srcKind, setSrcKind] = useState<VideoSource["kind"]>("maccms_json");
  const [srcUrl, setSrcUrl] = useState("");
  const [srcApiKey, setSrcApiKey] = useState("");
  const [kazumiRaw, setKazumiRaw] = useState("");

  const reload = async () => {
    const [s, sb] = await Promise.all([api.listSources(), api.listSubscriptions()]);
    setSources(s);
    setSubs(sb);
  };

  useEffect(() => {
    reload().catch(() => {});
  }, []);

  return (
    <div className="animate-kazumi-in space-y-6">
      <div className="sticky top-0 z-10 -mx-4 flex flex-wrap items-center justify-between gap-2 border-b border-[var(--m3-border)] bg-[var(--m3-surface)]/85 px-4 pb-3.5 pt-2 backdrop-blur-xl md:-mx-7 md:px-7">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navSources}</h1>
        <div className="flex gap-2">
          <button
            onClick={async () => {
              const count = await api.updateAllSubscriptions();
              await reload();
              onToast(`Updated ${count} source entries from subscriptions`);
            }}
            className="inline-flex h-9 items-center gap-1.5 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white"
          >
            <RefreshCw className="h-3.5 w-3.5" /> {dict.updateSubsBtn}
          </button>
          <button
            onClick={async () => {
              await api.testAllSources();
              await reload();
              onToast("Tested all sources");
            }}
            className="inline-flex h-9 items-center gap-1.5 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-4 text-xs font-semibold text-[var(--m3-text)] hover:border-[var(--m3-accent)]"
          >
            <Activity className="h-3.5 w-3.5" /> {dict.testHealthBtn}
          </button>
        </div>
      </div>

      {/* Dynamic Remote Subscriptions */}
      <div className="space-y-3 rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5">
        <h3 className="text-sm font-bold text-[var(--m3-text)]">Remote Source Subscriptions (Auto-Updating)</h3>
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
            placeholder="https://example.com/rules-index.json"
            className="h-9 flex-1 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-4 text-xs text-[var(--m3-text)]"
          />
          <button
            onClick={async () => {
              if (!subUrl.trim()) return;
              await api.addSubscription(subName || "Subscription", subUrl.trim());
              setSubName("");
              setSubUrl("");
              await reload();
            }}
            className="inline-flex h-9 items-center gap-1 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white"
          >
            <Plus className="h-3.5 w-3.5" /> {dict.addSubBtn}
          </button>
        </div>
        {subs.map((sb) => (
          <div key={sb.id} className="flex items-center justify-between rounded-2xl bg-[var(--m3-surface)] px-4 py-2.5 text-xs">
            <div>
              <span className="font-bold text-[var(--m3-text)]">{sb.name}</span>{" "}
              <span className="text-[var(--m3-muted)]">({sb.url})</span>
            </div>
            <button
              onClick={async () => {
                await api.deleteSubscription(sb.id);
                reload();
              }}
              className="text-rose-400"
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
            setSrcName("");
            setSrcUrl("");
            setSrcApiKey("");
            reload();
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
            className="flex flex-wrap items-center justify-between gap-2 rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] px-4 py-3 text-xs"
          >
            <div>
              <span className="font-bold text-[var(--m3-text)]">{s.name}</span>{" "}
              <span className="rounded-full bg-[var(--m3-card-elev)] px-2 py-0.5 text-[10px] text-[var(--m3-muted)]">
                {s.kind}
              </span>{" "}
              <span className="text-[var(--m3-muted)]">{s.baseUrl}</span>
              {s.lastLatencyMs !== undefined && (
                <span className={`ml-2 font-semibold ${s.lastOk ? "text-emerald-400" : "text-rose-400"}`}>
                  {s.lastOk ? `OK ${s.lastLatencyMs}ms` : "Unreachable"}
                </span>
              )}
            </div>
            <div className="flex items-center gap-3">
              <label className="flex items-center gap-1.5 text-[var(--m3-muted)]">
                <input
                  type="checkbox"
                  checked={s.enabled}
                  onChange={async (e) => {
                    await api.saveSource({ ...s, enabled: e.target.checked });
                    reload();
                  }}
                />
                Enabled
              </label>
              <button
                onClick={async () => {
                  await api.deleteSource(s.id);
                  reload();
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
  );
}
