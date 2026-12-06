import { useEffect, useState } from "react";
import { Loader2, Play, RefreshCw, Sparkles, Trash2, Tv } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { ActivePlayerContext, AppConfig, DownloadRecord, LanInfo } from "../types";

interface Props {
  dict: I18nDict;
  lanInfo: LanInfo | null;
  srPreset: AppConfig["srPreset"];
  srTargetHeight: AppConfig["srTargetHeight"];
  onOpenPlayer: (ctx: ActivePlayerContext) => void;
  onToast: (msg: string) => void;
}

export function DownloadsPage({ dict, lanInfo, srPreset, srTargetHeight, onOpenPlayer, onToast }: Props) {
  const [items, setItems] = useState<DownloadRecord[]>([]);
  const [busyId, setBusyId] = useState<string | null>(null);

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
    if (busyId) return;
    setBusyId(d.id);
    onToast(
      useSr && pcOnline
        ? `Starting PC Anime4K Super-Resolution for ${d.animeTitle} EP ${d.episodeNumber}...`
        : target === "roku"
        ? `Waking Sharp TX-LJ222K for ${d.animeTitle} EP ${d.episodeNumber}...`
        : `Loading ${d.animeTitle} EP ${d.episodeNumber}...`
    );
    try {
      const plan = await api.planPlayback({
        subjectId: d.subjectId,
        episodeNumber: d.episodeNumber,
        onlineStreamUrl: d.mediaUrl,
        target,
        preferSr: useSr && pcOnline,
        srPreset,
        srTargetHeight,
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
          srPreset,
          srTargetHeight,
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
    } catch (err) {
      onToast(String(err));
    } finally {
      setBusyId(null);
    }
  };

  return (
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 flex items-center justify-between border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navDownloads}</h1>
        <button
          onClick={load}
          className="inline-flex h-9 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-4 text-xs font-semibold text-[var(--m3-text)] hover:border-[var(--m3-accent)]"
        >
          <RefreshCw className="h-3.5 w-3.5" /> Refresh
        </button>
      </div>

      <div className="space-y-6 p-4 pb-8 md:p-6">

      {items.length === 0 ? (
        <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-8 text-center text-sm text-[var(--m3-muted)]">
          No downloads on this device or connected LAN peers yet.
        </div>
      ) : (
        <div className="space-y-3">
          {items.map((d) => (
            <div
              key={d.id}
              className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-4 transition hover:border-[var(--m3-accent)]"
            >
              <div className="min-w-0 flex-1 space-y-1.5">
                <div className="flex flex-wrap items-center gap-2">
                  <span className="rounded-full bg-[var(--m3-accent-soft)] px-2.5 py-0.5 text-[11px] font-bold text-[var(--m3-accent)]">
                    {d.deviceRole.toUpperCase()} · {d.deviceName}
                  </span>
                  <span className="text-sm font-bold text-[var(--m3-text)]">
                    {d.animeTitle} — EP {d.episodeNumber}
                  </span>
                </div>
                <div className="text-xs tabular-nums text-[var(--m3-muted)]">
                  {d.status} · {(d.progress * 100).toFixed(0)}% · {(d.fileSize / 1024 / 1024).toFixed(1)} MB
                </div>
                {d.status === "downloading" && (
                  <div className="h-1.5 w-full max-w-md overflow-hidden rounded-full bg-[var(--m3-card-elev)]">
                    <div
                      className="h-full rounded-full bg-[var(--m3-accent)] transition-all"
                      style={{ width: `${Math.min(100, d.progress * 100)}%` }}
                    />
                  </div>
                )}
              </div>

              <div className="flex flex-wrap items-center gap-2">
                {d.status === "completed" && (
                  <>
                    <button
                      disabled={busyId === d.id}
                      onClick={() => playDownload(d, "self", false)}
                      className="inline-flex h-9 items-center gap-1.5 rounded-full bg-[var(--m3-card-elev)] px-3.5 text-xs font-semibold text-[var(--m3-text)] hover:opacity-90 disabled:opacity-60"
                    >
                      {busyId === d.id ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Play className="h-3.5 w-3.5" />} {dict.playHere}
                    </button>
                    <button
                      disabled={busyId === d.id}
                      onClick={() => playDownload(d, "roku", false)}
                      className="inline-flex h-9 items-center gap-1.5 rounded-full bg-[var(--m3-accent)] px-3.5 text-xs font-semibold text-white hover:opacity-90 disabled:opacity-60"
                    >
                      <Tv className="h-3.5 w-3.5" /> Projector
                    </button>
                    {pcOnline && (
                      <button
                        disabled={busyId === d.id}
                        onClick={() => playDownload(d, "roku", true)}
                        className="inline-flex h-9 items-center gap-1.5 rounded-full bg-pink px-3.5 text-xs font-semibold text-white hover:opacity-90 disabled:opacity-60"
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
                  className="flex h-9 w-9 items-center justify-center rounded-full bg-rose-500/15 text-rose-400 hover:bg-rose-500/25"
                >
                  <Trash2 className="h-4 w-4" />
                </button>
              </div>
            </div>
          ))}
        </div>
      )}
      </div>
    </div>
  );
}
