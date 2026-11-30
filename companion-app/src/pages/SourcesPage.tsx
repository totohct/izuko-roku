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
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-xl font-bold text-white">{dict.navSources}</h2>
        <div className="flex gap-2">
          <button
            onClick={async () => {
              const count = await api.updateAllSubscriptions();
              await reload();
              onToast(`Updated ${count} source entries from subscriptions`);
            }}
            className="inline-flex items-center gap-1.5 rounded-xl bg-accent px-3.5 py-2 text-xs font-semibold text-white"
          >
            <RefreshCw className="h-3.5 w-3.5" /> {dict.updateSubsBtn}
          </button>
          <button
            onClick={async () => {
              await api.testAllSources();
              await reload();
              onToast("Tested all sources");
            }}
            className="inline-flex items-center gap-1.5 rounded-xl bg-[#161b26] px-3.5 py-2 text-xs font-semibold text-slate-200 hover:bg-slate-800"
          >
            <Activity className="h-3.5 w-3.5" /> {dict.testHealthBtn}
          </button>
        </div>
      </div>

      {/* Dynamic Remote Subscriptions */}
      <div className="space-y-3 rounded-2xl border border-slate-800 bg-[#161b26] p-4">
        <h3 className="text-sm font-bold text-white">Remote Source Subscriptions (Auto-Updating)</h3>
        <div className="flex flex-wrap gap-2">
          <input
            value={subName}
            onChange={(e) => setSubName(e.target.value)}
            placeholder="Subscription Name"
            className="rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
          />
          <input
            value={subUrl}
            onChange={(e) => setSubUrl(e.target.value)}
            placeholder="https://example.com/rules-index.json"
            className="flex-1 rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
          />
          <button
            onClick={async () => {
              if (!subUrl.trim()) return;
              await api.addSubscription(subName || "Subscription", subUrl.trim());
              setSubName("");
              setSubUrl("");
              await reload();
            }}
            className="inline-flex items-center gap-1 rounded-xl bg-accent px-3.5 py-2 text-xs font-semibold text-white"
          >
            <Plus className="h-3.5 w-3.5" /> {dict.addSubBtn}
          </button>
        </div>
        {subs.map((sb) => (
          <div key={sb.id} className="flex items-center justify-between rounded-xl bg-[#0e1117] px-3 py-2 text-xs">
            <div>
              <span className="font-bold text-white">{sb.name}</span>{" "}
              <span className="text-slate-400">({sb.url})</span>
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
      <div className="space-y-3 rounded-2xl border border-slate-800 bg-[#161b26] p-4">
        <h3 className="text-sm font-bold text-white">Add Direct Video Source (MacCMS / Jellyfin / WebDAV / HLS)</h3>
        <div className="grid gap-2 md:grid-cols-4">
          <input
            value={srcName}
            onChange={(e) => setSrcName(e.target.value)}
            placeholder="Source Name"
            className="rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
          />
          <select
            value={srcKind}
            onChange={(e) => setSrcKind(e.target.value as VideoSource["kind"])}
            className="rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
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
            className="rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
          />
          <input
            value={srcApiKey}
            onChange={(e) => setSrcApiKey(e.target.value)}
            placeholder="API Key (Jellyfin optional)"
            className="rounded-xl border border-slate-700 bg-[#0e1117] px-3 py-2 text-xs text-white"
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
          className="rounded-xl bg-accent px-4 py-2 text-xs font-semibold text-white"
        >
          {dict.addSourceBtn}
        </button>
      </div>

      {/* Import Kazumi JSON Rule */}
      <div className="space-y-2 rounded-2xl border border-slate-800 bg-[#161b26] p-4">
        <h3 className="text-sm font-bold text-white">{dict.importKazumiBtn}</h3>
        <textarea
          rows={3}
          value={kazumiRaw}
          onChange={(e) => setKazumiRaw(e.target.value)}
          placeholder='{"api":"1","name":"MySite","baseURL":"https://...","searchURL":"...","searchList":"..."}'
          className="w-full rounded-xl border border-slate-700 bg-[#0e1117] p-3 font-mono text-xs text-white"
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
          className="rounded-xl bg-pink px-4 py-2 text-xs font-semibold text-white"
        >
          {dict.importKazumiBtn}
        </button>
      </div>

      {/* Active Sources List */}
      <div className="space-y-2">
        {sources.map((s) => (
          <div
            key={s.id}
            className="flex flex-wrap items-center justify-between gap-2 rounded-xl border border-slate-800 bg-[#161b26] p-3 text-xs"
          >
            <div>
              <span className="font-bold text-white">{s.name}</span>{" "}
              <span className="rounded bg-slate-800 px-1.5 py-0.5 text-[10px] text-slate-300">
                {s.kind}
              </span>{" "}
              <span className="text-slate-400">{s.baseUrl}</span>
              {s.lastLatencyMs !== undefined && (
                <span className={`ml-2 ${s.lastOk ? "text-emerald-400" : "text-rose-400"}`}>
                  {s.lastOk ? `OK ${s.lastLatencyMs}ms` : "Unreachable"}
                </span>
              )}
            </div>
            <div className="flex items-center gap-3">
              <label className="flex items-center gap-1 text-slate-300">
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
