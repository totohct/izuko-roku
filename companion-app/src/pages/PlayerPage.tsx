import { useEffect, useRef, useState } from "react";
import Hls from "hls.js";
import { AlertCircle, ArrowLeft, Loader2, RefreshCw, Sparkles, Tv } from "lucide-react";
import { api } from "../api/tauri";
import { DanmakuCanvas } from "../components/DanmakuCanvas";
import type { I18nDict } from "../i18n/en";
import type { ActivePlayerContext, LanInfo } from "../types";

interface Props {
  context: ActivePlayerContext;
  dict: I18nDict;
  lanInfo: LanInfo | null;
  onBack: () => void;
  onToast: (msg: string) => void;
}

export function PlayerPage({ context, dict, lanInfo, onBack, onToast }: Props) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const stageRef = useRef<HTMLDivElement | null>(null);
  const [plan, setPlan] = useState(context.plan);
  const [currentTime, setCurrentTime] = useState(context.resumeSec || 0);
  const [paused, setPaused] = useState(false);
  const [danmakuOn, setDanmakuOn] = useState(true);
  const [rate, setRate] = useState(1);
  const [didFailover, setDidFailover] = useState(false);
  const [buffering, setBuffering] = useState(true);
  const [playbackError, setPlaybackError] = useState("");
  const [srBusy, setSrBusy] = useState(false);
  const [castingBusy, setCastingBusy] = useState(false);
  const [retryNonce, setRetryNonce] = useState(0);
  const lastPosRef = useRef(context.resumeSec || 0);
  const missedHbRef = useRef(0);

  const pcOnline = Boolean(
    lanInfo &&
      (!lanInfo.isAndroid
        ? lanInfo.srCapabilities.ffmpegAvailable
        : lanInfo.peers.some((p) => p.online && p.role === "pc" && p.superRes))
  );

  // Attach HLS or native playback
  useEffect(() => {
    const video = videoRef.current;
    if (!video) return;

    setPlaybackError("");
    setBuffering(true);
    let hls: Hls | null = null;
    const isHls = plan.streamFormat === "hls" || plan.streamUrl.includes(".m3u8");

    if (isHls && Hls.isSupported()) {
      hls = new Hls({ startPosition: lastPosRef.current > 2 ? lastPosRef.current : -1 });
      hls.loadSource(plan.streamUrl);
      hls.attachMedia(video);
      hls.on(Hls.Events.MANIFEST_PARSED, () => {
        setBuffering(false);
        video.play().catch(() => {});
      });
      hls.on(Hls.Events.ERROR, (_ev, data) => {
        if (data.fatal) {
          if (!triggerFailover()) {
            setBuffering(false);
            setPlaybackError(
              data.details ? `HLS playback failed (${data.details})` : "Stream failed to load"
            );
          }
        }
      });
    } else {
      video.src = plan.streamUrl;
      video.onloadedmetadata = () => {
        setBuffering(false);
        if (lastPosRef.current > 2) {
          video.currentTime = lastPosRef.current;
        }
        video.play().catch(() => {});
      };
    }

    return () => {
      if (hls) hls.destroy();
    };
  }, [plan.streamUrl, retryNonce]);

  // Keep PC SR heartbeat alive & auto-failover if PC disconnects mid-stream
  useEffect(() => {
    if (!plan.srSessionId || !plan.srHost) return;
    const timer = setInterval(async () => {
      try {
        const resp = await fetch(
          `${plan.srHost.replace(/\/$/, "")}/api/sr/heartbeat/${plan.srSessionId}`,
          { method: "POST" }
        );
        if (!resp.ok) throw new Error("hb failed");
        const data = await resp.json();
        missedHbRef.current = 0;
        if (data.status === "fallback") {
          triggerFailover();
        }
      } catch {
        missedHbRef.current += 1;
        if (missedHbRef.current >= 2) {
          triggerFailover();
        }
      }
    }, 10000);
    return () => clearInterval(timer);
  }, [plan.srSessionId, plan.srHost]);

  // Save watch history every 10s & on unmount
  useEffect(() => {
    return () => {
      api
        .saveHistory({
          subjectId: context.subject.id,
          title: context.subject.title,
          poster: context.subject.poster,
          episodeNumber: context.episodeNumber,
          episodeTitle: context.episodeTitle,
          positionSec: Math.floor(lastPosRef.current),
          durationSec: Math.floor(videoRef.current?.duration || 0),
          updatedAt: new Date().toISOString(),
        })
        .catch(() => {});
      if (plan.srSessionId) {
        api.stopSrSession(plan.srSessionId, plan.srHost).catch(() => {});
      }
    };
  }, []);

  const skipSeconds = (delta: number) => {
    const v = videoRef.current;
    if (!v) return;
    v.currentTime = Math.max(0, Math.min(v.duration || Infinity, v.currentTime + delta));
    lastPosRef.current = v.currentTime;
    setCurrentTime(v.currentTime);
  };

  // Kazumi keyboard shortcuts (Space play/pause, ←/→ ±5s, Shift+→ +85s OP, ↑/↓ vol, D danmaku, F fullscreen)
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const tag = (e.target as HTMLElement | null)?.tagName;
      if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT") return;
      const v = videoRef.current;
      if (!v) return;

      if (e.code === "Space" || e.key === " ") {
        e.preventDefault();
        if (v.paused) v.play().catch(() => {});
        else v.pause();
      } else if (e.key === "ArrowRight" && e.shiftKey) {
        e.preventDefault();
        skipSeconds(85);
        onToast("Skipped OP (+85s)");
      } else if (e.key === "ArrowRight") {
        e.preventDefault();
        skipSeconds(5);
      } else if (e.key === "ArrowLeft") {
        e.preventDefault();
        skipSeconds(-5);
      } else if (e.key === "ArrowUp") {
        e.preventDefault();
        v.volume = Math.min(1, v.volume + 0.1);
      } else if (e.key === "ArrowDown") {
        e.preventDefault();
        v.volume = Math.max(0, v.volume - 0.1);
      } else if (e.key === "d" || e.key === "D") {
        setDanmakuOn((prev) => !prev);
      } else if (e.key === "f" || e.key === "F") {
        if (document.fullscreenElement) {
          document.exitFullscreen().catch(() => {});
        } else {
          stageRef.current?.requestFullscreen?.().catch(() => {});
        }
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, []);

  const triggerFailover = (): boolean => {
    if (!plan.fallbackStreamUrl || plan.fallbackStreamUrl === plan.streamUrl) return false;
    setDidFailover(true);
    setPlaybackError("");
    setBuffering(true);
    onToast(dict.pcDroppedToast);
    setPlan({
      ...plan,
      streamUrl: plan.fallbackStreamUrl,
      origin: "online",
      srSessionId: "",
      srHost: "",
    });
    return true;
  };

  const togglePcSr = async () => {
    if (srBusy) return;
    setSrBusy(true);
    const pos = Math.floor(lastPosRef.current);
    try {
      if (plan.srSessionId) {
        onToast("Stopping PC Super-Resolution and switching to direct stream...");
        await api.stopSrSession(plan.srSessionId, plan.srHost);
        setPlan({
          ...plan,
          streamUrl: plan.fallbackStreamUrl || context.onlineRawUrl,
          origin: "online",
          srSessionId: "",
          srHost: "",
        });
        return;
      }
      onToast("Starting PC Anime4K Super-Resolution (3–8s)...");
      const nextPlan = await api.planPlayback({
        subjectId: context.subject.id,
        episodeNumber: context.episodeNumber,
        onlineStreamUrl: context.onlineRawUrl || plan.fallbackStreamUrl,
        target: "self",
        preferSr: true,
        skipPhonePrompt: true,
        resumeSec: pos,
      });
      setDidFailover(false);
      setPlan(nextPlan);
    } catch (err) {
      onToast(String(err));
    } finally {
      setSrBusy(false);
    }
  };

  const handoffToProjector = async () => {
    if (castingBusy) return;
    setCastingBusy(true);
    onToast("Waking Sharp TX-LJ222K and handing off stream...");
    try {
      const pos = Math.floor(lastPosRef.current);
      const res = await api.castToRoku({
        subjectId: context.subject.id,
        episodeNumber: context.episodeNumber,
        title: context.subject.title,
        episodeTitle: context.episodeTitle,
        streamUrl: plan.streamUrl,
        fallbackStreamUrl: plan.fallbackStreamUrl,
        streamFormat: plan.streamFormat,
        resumeSec: pos,
        danmakuId: 0,
        srSessionId: plan.srSessionId,
        srHost: plan.srHost,
        origin: plan.origin,
      });
      onToast(res.message);
    } catch (err) {
      onToast(String(err));
    } finally {
      setCastingBusy(false);
    }
  };

  return (
    <div className="space-y-4">
      <div data-ui-label="P03: TransportBar" className="flex flex-wrap items-center justify-between gap-2">
        <button
          onClick={onBack}
          className="inline-flex items-center gap-2 rounded-xl bg-[#161b26] px-3.5 py-2 text-sm text-slate-200 hover:bg-slate-800"
        >
          <ArrowLeft className="h-4 w-4" /> {context.subject.title} · EP {context.episodeNumber}
        </button>

        <div className="flex flex-wrap items-center gap-2">
          <span className="rounded-lg bg-slate-800 px-2.5 py-1 text-xs font-semibold text-amber-300">
            {plan.origin}
          </span>
          {didFailover && pcOnline && (
            <span className="rounded-lg bg-emerald-950/60 px-2.5 py-1 text-xs text-emerald-300">
              {dict.pcBackOnlineToast}
            </span>
          )}
          <button
            onClick={() => {
              skipSeconds(85);
              onToast("Skipped OP (+85s)");
            }}
            title="Skip OP (+85s · Shift+→)"
            className="rounded-xl bg-[#161b26] px-3 py-1.5 text-xs font-semibold text-sky-300 hover:bg-slate-800"
          >
            +85s OP
          </button>
          <button
            onClick={togglePcSr}
            disabled={srBusy || (!pcOnline && !plan.srSessionId)}
            className={`inline-flex items-center gap-1.5 rounded-xl px-3 py-1.5 text-xs font-semibold disabled:opacity-60 ${
              plan.srSessionId
                ? "bg-[var(--m3-accent)] text-white"
                : "bg-[#161b26] text-slate-300 hover:bg-slate-800"
            }`}
          >
            {srBusy ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Sparkles className="h-3.5 w-3.5" />}
            {srBusy ? "Switching SR..." : plan.srSessionId ? "SR ON" : dict.usePcSr}
          </button>
          <button
            onClick={() => setDanmakuOn((v) => !v)}
            className="rounded-xl bg-[#161b26] px-3 py-1.5 text-xs font-semibold text-slate-200 hover:bg-slate-800"
          >
            {danmakuOn ? dict.danmakuOn : dict.danmakuOff} ({context.danmaku.length})
          </button>
          <select
            value={rate}
            onChange={(e) => {
              const r = Number(e.target.value);
              setRate(r);
              if (videoRef.current) videoRef.current.playbackRate = r;
            }}
            className="rounded-xl bg-[#161b26] px-2.5 py-1.5 text-xs text-slate-200"
          >
            {[1, 1.25, 1.5, 2, 2.5].map((r) => (
              <option key={r} value={r}>
                {r}x
              </option>
            ))}
          </select>
          <button
            onClick={handoffToProjector}
            disabled={castingBusy}
            className="inline-flex items-center gap-1.5 rounded-xl bg-pink px-3.5 py-1.5 text-xs font-semibold text-white hover:opacity-90 disabled:opacity-60"
          >
            {castingBusy ? <Loader2 className="h-3.5 w-3.5 animate-spin" /> : <Tv className="h-3.5 w-3.5" />}{" "}
            {castingBusy ? "Casting..." : dict.handoffToProjector}
          </button>
        </div>
      </div>

      <div
        ref={stageRef}
        data-ui-label="P01: VideoStage"
        className="relative aspect-video w-full overflow-hidden rounded-2xl border border-slate-800 bg-black"
      >
        <video
          ref={videoRef}
          controls
          className="h-full w-full"
          onTimeUpdate={(e) => {
            const t = e.currentTarget.currentTime;
            lastPosRef.current = t;
            setCurrentTime(t);
          }}
          onCanPlay={() => setBuffering(false)}
          onWaiting={() => setBuffering(true)}
          onPlaying={() => {
            setPaused(false);
            setBuffering(false);
            setPlaybackError("");
          }}
          onPause={() => {
            setPaused(true);
            setBuffering(false);
          }}
          onPlay={() => setPaused(false)}
          onError={() => {
            if (!triggerFailover()) {
              setBuffering(false);
              setPlaybackError("Video player failed to decode this stream URL.");
            }
          }}
        />
        <div data-ui-label="P02: DanmakuLayer" className="pointer-events-none absolute inset-0">
          <DanmakuCanvas
            comments={context.danmaku}
            currentTime={currentTime}
            paused={paused}
            enabled={danmakuOn}
          />
        </div>

        {buffering && !playbackError && !paused && (
          <div className="pointer-events-none absolute inset-0 z-20 flex flex-col items-center justify-center gap-2 bg-black/55 backdrop-blur-sm">
            <Loader2 className="h-8 w-8 animate-spin text-[var(--m3-accent)]" />
            <div className="text-xs font-semibold text-slate-100">
              {plan.srSessionId
                ? "Connecting to PC Anime4K Super-Resolution HLS..."
                : "Buffering video stream..."}
            </div>
          </div>
        )}

        {playbackError && (
          <div className="absolute inset-0 z-30 flex flex-col items-center justify-center gap-3 bg-black/80 p-6 text-center backdrop-blur-sm">
            <AlertCircle className="h-9 w-9 text-rose-400" />
            <div className="max-w-md text-sm font-semibold text-slate-100">{playbackError}</div>
            <div className="flex flex-wrap gap-2">
              <button
                onClick={() => setRetryNonce((n) => n + 1)}
                className="inline-flex h-9 items-center gap-1.5 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white hover:opacity-90"
              >
                <RefreshCw className="h-3.5 w-3.5" /> Retry Stream
              </button>
              <button
                onClick={onBack}
                className="inline-flex h-9 items-center gap-1.5 rounded-full border border-slate-700 bg-slate-900 px-4 text-xs font-semibold text-slate-200 hover:border-slate-500"
              >
                <ArrowLeft className="h-3.5 w-3.5" /> Back to Sources
              </button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
