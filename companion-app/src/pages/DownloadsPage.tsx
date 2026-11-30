import { useEffect, useState } from "react";
import { Play, RefreshCw, Sparkles, Trash2, Tv } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { ActivePlayerContext, DownloadRecord, LanInfo } from "../types";

interface Props {
  dict: I18nDict;
  lanInfo: LanInfo | null;
  onOpenPlayer: (ctx: ActivePlayerContext) => void;
  onToast: (msg: string) => void;
}

export function DownloadsPage({ dict, lanInfo, onOpenPlayer, onToast }: Props) {
  const [items, setItems] = useState<DownloadRecord[]>([]);

  const load = () => {
    api.listAllDownloads().then(setItems).catch(() => {});
  };

  useEffect(() => {
    load();
    const t = setInterval(load, 4000);
    return () => clearInterval(t);
  }, []);

  const pcOnline = Boolean(
    lanInfo &&
      (!lanInfo.isAndroid
        ? lanInfo.srCapabilities.ffmpegAvailable
        : lanInfo.peers.some((p) => p.online && p.role === "pc" && p.superRes))
  );

  const playDownload = async (d: DownloadRecord, target: "self" | "roku", useSr: boolean) => {
    const plan = await api.planPlayback({
      subjectId: d.subjectId,
      episodeNumber: d.episodeNumber,
      onlineStreamUrl: d.mediaUrl,
      target,
      preferSr: useSr && pcOnline,
      skipPhonePrompt: true,
    });
    const danmaku = await api.fetchDanmaku(d.subjectId, d.episodeNumber).catch(() => []);
    if (target === "self") {
      onOpenPlayer({
        subject: {
          id: d.subjectId,
          title: d.animeTitle,
          originalTitle: d.animeTitle,
          poster: "",
          score: "",
          summary: "",
          date: "",
          eps: 0,
          tags: [],
        },
        episodeNumber: d.episodeNumber,
        episodeTitle: d.episodeTitle,
        plan,
        onlineRawUrl: d.mediaUrl,
        danmaku,
        resumeSec: 0,
      });
    } else {
      const res = await api.castToRoku({
        subjectId: d.subjectId,
        episodeNumber: d.episodeNumber,
        title: d.animeTitle,
        episodeTitle: d.episodeTitle,
        streamUrl: plan.streamUrl,
        fallbackStreamUrl: plan.fallbackStreamUrl,
        streamFormat: plan.streamFormat,
        resumeSec: 0,
        danmakuId: 0,
        srSessionId: plan.srSessionId,
        srHost: plan.srHost,
        origin: plan.origin,
      });
      onToast(res.message);
    }
  };

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h2 className="text-xl font-bold text-white">{dict.navDownloads}</h2>
        <button
          onClick={load}
          className="inline-flex items-center gap-1.5 rounded-xl bg-[#161b26] px-3 py-2 text-xs text-slate-200 hover:bg-slate-800"
        >
          <RefreshCw className="h-3.5 w-3.5" /> Refresh
        </button>
      </div>

      {items.length === 0 ? (
        <div className="rounded-xl border border-slate-800 bg-[#161b26] p-6 text-sm text-slate-400">
          No downloads on this device or connected LAN peers yet.
        </div>
      ) : (
        <div className="space-y-2.5">
          {items.map((d) => (
            <div
              key={d.id}
              className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-slate-800 bg-[#161b26] p-4"
            >
              <div>
                <div className="flex items-center gap-2">
                  <span className="rounded bg-accent/20 px-2 py-0.5 text-xs font-bold text-accent">
                    {d.deviceRole.toUpperCase()} · {d.deviceName}
                  </span>
                  <span className="text-sm font-bold text-white">
                    {d.animeTitle} — EP {d.episodeNumber}
                  </span>
                </div>
                <div className="mt-1 text-xs text-slate-400">
                  {d.status} · {(d.progress * 100).toFixed(0)}% ·{" "}
                  {(d.fileSize / 1024 / 1024).toFixed(1)} MB
                </div>
              </div>

              <div className="flex flex-wrap items-center gap-2">
                {d.status === "completed" && (
                  <>
                    <button
                      onClick={() => playDownload(d, "self", false)}
                      className="inline-flex items-center gap-1 rounded-xl bg-slate-800 px-3 py-1.5 text-xs text-white hover:bg-slate-700"
                    >
                      <Play className="h-3.5 w-3.5" /> {dict.playHere}
                    </button>
                    <button
                      onClick={() => playDownload(d, "roku", false)}
                      className="inline-flex items-center gap-1 rounded-xl bg-accent px-3 py-1.5 text-xs font-semibold text-white hover:opacity-90"
                    >
                      <Tv className="h-3.5 w-3.5" /> Projector
                    </button>
                    {pcOnline && (
                      <button
                        onClick={() => playDownload(d, "roku", true)}
                        className="inline-flex items-center gap-1 rounded-xl bg-pink px-3 py-1.5 text-xs font-semibold text-white hover:opacity-90"
                      >
                        <Sparkles className="h-3.5 w-3.5" /> Projector + PC SR
                      </button>
                    )}
                  </>
                )}
                <button
                  onClick={async () => {
                    await api.deleteLocalDownload(d.id);
                    load();
                  }}
                  className="rounded-xl bg-rose-950/50 p-2 text-rose-300 hover:bg-rose-900/60"
                >
                  <Trash2 className="h-4 w-4" />
                </button>
              </div>
            </div>
          ))}
        </div>
      )}
    </div>
  );
}
