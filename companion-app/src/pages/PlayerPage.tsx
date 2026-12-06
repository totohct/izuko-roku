import { useEffect, useMemo, useRef, useState } from "react";
import Hls from "hls.js";
import {
  Activity,
  AlertCircle,
  ArrowLeft,
  FastForward,
  ListVideo,
  Loader2,
  Lock,
  Maximize,
  MessageSquare,
  MessageSquareOff,
  Minimize,
  Pause,
  Play,
  RefreshCw,
  RotateCw,
  SkipForward,
  SlidersHorizontal,
  Tv,
  Unlock,
  Volume2,
  VolumeX,
  X,
} from "lucide-react";
import { api } from "../api/tauri";
import { DanmakuCanvas } from "../components/DanmakuCanvas";
import { SuperResControl } from "../components/SuperResControl";
import type { I18nDict } from "../i18n/en";
import type { ActivePlayerContext, AppConfig, LanInfo } from "../types";

interface Props {
  context: ActivePlayerContext;
  dict: I18nDict;
  lanInfo: LanInfo | null;
  onBack: () => void;
  onUpdateContext?: (next: ActivePlayerContext) => void;
  onFullscreenChange?: (fullscreen: boolean) => void;
  onSrConfigChange?: (next: {
    enabled: boolean;
    preset: AppConfig["srPreset"];
    targetHeight: AppConfig["srTargetHeight"];
  }) => void;
  onToast: (msg: string) => void;
}

function formatTime(sec: number): string {
  if (!Number.isFinite(sec) || sec < 0) return "00:00";
  const total = Math.floor(sec);
  const h = Math.floor(total / 3600);
  const m = Math.floor((total % 3600) / 60);
  const s = total % 60;
  const mm = String(m).padStart(2, "0");
  const ss = String(s).padStart(2, "0");
  return h > 0 ? `${h}:${mm}:${ss}` : `${mm}:${ss}`;
}

export function PlayerPage({
  context,
  dict,
  lanInfo,
  onBack,
  onUpdateContext,
  onFullscreenChange,
  onSrConfigChange,
  onToast,
}: Props) {
  const videoRef = useRef<HTMLVideoElement | null>(null);
  const stageRef = useRef<HTMLDivElement | null>(null);

  const [plan, setPlan] = useState(context.plan);
  const [currentTime, setCurrentTime] = useState(context.resumeSec || 0);
  const [duration, setDuration] = useState(0);
  const [bufferedEnd, setBufferedEnd] = useState(0);
  const [paused, setPaused] = useState(false);
  const [volume, setVolume] = useState(1);
  const [muted, setMuted] = useState(false);
  const [danmakuOn, setDanmakuOn] = useState(true);
  const [rate, setRate] = useState(1);
  const [longPressBoost, setLongPressBoost] = useState(false);
  const [hudVisible, setHudVisible] = useState(true);
  const [locked, setLocked] = useState(false);
  const [isFullscreen, setIsFullscreen] = useState(Boolean(lanInfo?.isAndroid));
  const [landscapeLocked, setLandscapeLocked] = useState(false);
  const [showStatsF2, setShowStatsF2] = useState(false);
  const [epDrawerOpen, setEpDrawerOpen] = useState(false);
  const [moreDrawerOpen, setMoreDrawerOpen] = useState(false);
  const [epSwitching, setEpSwitching] = useState(false);
  const [videoRes, setVideoRes] = useState({ w: 0, h: 0 });
  const [seekFeedback, setSeekFeedback] = useState<string>("");

  const [didFailover, setDidFailover] = useState(false);
  const [buffering, setBuffering] = useState(true);
  const [playbackError, setPlaybackError] = useState("");
  const [srBusy, setSrBusy] = useState(false);
  const [srEnabled, setSrEnabled] = useState(Boolean(context.plan.srSessionId));
  const [activeSrPreset, setActiveSrPreset] = useState<AppConfig["srPreset"]>(
    context.srPreset || "heavy"
  );
  const [activeSrHeight, setActiveSrHeight] = useState<AppConfig["srTargetHeight"]>(
    context.srTargetHeight || 1080
  );
  const [castingBusy, setCastingBusy] = useState(false);
  const [retryNonce, setRetryNonce] = useState(0);

  const lastPosRef = useRef(context.resumeSec || 0);
  const missedHbRef = useRef(0);
  const hudTimerRef = useRef<number | null>(null);
  const seekFeedbackTimerRef = useRef<number | null>(null);
  const longPressTimerRef = useRef<number | null>(null);
  const longPressEngagedRef = useRef(false);
  const savedRateBeforeBoostRef = useRef(1);
  const lastPointerTypeRef = useRef<string>("mouse");
  const lastTapRef = useRef<{ time: number; zone: "left" | "center" | "right" }>({
    time: 0,
    zone: "center",
  });

  // Sync plan when parent switches episode
  useEffect(() => {
    setPlan(context.plan);
    setSrEnabled(Boolean(context.plan.srSessionId));
    setActiveSrPreset(context.srPreset || "heavy");
    setActiveSrHeight(context.srTargetHeight || 1080);
    lastPosRef.current = context.resumeSec || 0;
    setCurrentTime(context.resumeSec || 0);
    setDidFailover(false);
    setPlaybackError("");
  }, [context.episodeNumber, context.plan.streamUrl]);

  // Engage Android native immersive fullscreen automatically when opening player on Android, and restore on exit
  useEffect(() => {
    onFullscreenChange?.(isFullscreen);
    if (lanInfo?.isAndroid) {
      window.__IZUKO_ANDROID__?.setImmersiveFullscreen?.(isFullscreen, landscapeLocked);
    }
  }, [isFullscreen, landscapeLocked, lanInfo?.isAndroid]);

  useEffect(() => {
    return () => {
      onFullscreenChange?.(false);
      window.__IZUKO_ANDROID__?.setImmersiveFullscreen?.(false, false);
    };
  }, []);

  const pcOnline = Boolean(
    lanInfo &&
      (!lanInfo.isAndroid
        ? lanInfo.srCapabilities.ffmpegAvailable
        : lanInfo.peers.some((p) => p.online && p.role === "pc" && p.superRes))
  );

  const resetHudTimer = (keepOpen = false) => {
    setHudVisible(true);
    if (hudTimerRef.current !== null) {
      window.clearTimeout(hudTimerRef.current);
      hudTimerRef.current = null;
    }
    if (!keepOpen && !paused && !epDrawerOpen && !moreDrawerOpen) {
      hudTimerRef.current = window.setTimeout(() => {
        setHudVisible(false);
      }, 2800);
    }
  };

  useEffect(() => {
    resetHudTimer(paused || epDrawerOpen || moreDrawerOpen);
    return () => {
      if (hudTimerRef.current !== null) window.clearTimeout(hudTimerRef.current);
    };
  }, [paused, epDrawerOpen, moreDrawerOpen]);

  useEffect(() => {
    const onFsChange = () => {
      if (!lanInfo?.isAndroid) {
        setIsFullscreen(Boolean(document.fullscreenElement));
      }
    };
    document.addEventListener("fullscreenchange", onFsChange);
    return () => document.removeEventListener("fullscreenchange", onFsChange);
  }, [lanInfo?.isAndroid]);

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
        setDuration(Number.isFinite(video.duration) ? video.duration : 0);
        setVideoRes({ w: video.videoWidth || 0, h: video.videoHeight || 0 });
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

  // Save watch history every 15s & on unmount, plus clean up SR session
  useEffect(() => {
    const persistProgress = () => {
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
    };
    const interval = window.setInterval(persistProgress, 15000);
    return () => {
      window.clearInterval(interval);
      persistProgress();
      if (plan.srSessionId) {
        api.stopSrSession(plan.srSessionId, plan.srHost).catch(() => {});
      }
    };
  }, [context.episodeNumber, plan.srSessionId, plan.srHost]);

  const showSeekBadge = (label: string) => {
    setSeekFeedback(label);
    if (seekFeedbackTimerRef.current !== null) {
      window.clearTimeout(seekFeedbackTimerRef.current);
    }
    seekFeedbackTimerRef.current = window.setTimeout(() => setSeekFeedback(""), 850);
  };

  const skipSeconds = (delta: number, badge?: string) => {
    const v = videoRef.current;
    if (!v) return;
    v.currentTime = Math.max(0, Math.min(v.duration || Infinity, v.currentTime + delta));
    lastPosRef.current = v.currentTime;
    setCurrentTime(v.currentTime);
    if (badge) showSeekBadge(badge);
  };

  const togglePlayPause = () => {
    const v = videoRef.current;
    if (!v) return;
    if (v.paused) v.play().catch(() => {});
    else v.pause();
    resetHudTimer();
  };

  const toggleMute = () => {
    const v = videoRef.current;
    if (!v) return;
    v.muted = !v.muted;
    setMuted(v.muted);
  };

  const applyVolume = (vol: number) => {
    const clamped = Math.max(0, Math.min(1, vol));
    const v = videoRef.current;
    if (v) {
      v.volume = clamped;
      v.muted = clamped === 0;
    }
    setVolume(clamped);
    setMuted(clamped === 0);
  };

  const toggleFullscreen = async () => {
    if (lanInfo?.isAndroid) {
      const nextFs = !isFullscreen;
      setIsFullscreen(nextFs);
      if (!nextFs) setLandscapeLocked(false);
      window.__IZUKO_ANDROID__?.setImmersiveFullscreen?.(nextFs, nextFs ? landscapeLocked : false);
      return;
    }

    const stage = stageRef.current;
    if (!stage) return;
    try {
      if (document.fullscreenElement) {
        await document.exitFullscreen();
        setIsFullscreen(false);
      } else {
        await stage.requestFullscreen();
        setIsFullscreen(true);
      }
    } catch {
      setIsFullscreen((f) => !f);
    }
  };

  const toggleLandscapeLock = () => {
    const next = !landscapeLocked;
    setLandscapeLocked(next);
    if (next && !isFullscreen) {
      setIsFullscreen(true);
    }
    if (lanInfo?.isAndroid) {
      window.__IZUKO_ANDROID__?.setImmersiveFullscreen?.(true, next);
      window.__IZUKO_ANDROID__?.setOrientationMode?.(next);
    } else {
      try {
        const orient = screen.orientation as {
          lock?: (m: string) => Promise<void>;
          unlock?: () => void;
        };
        if (next) orient?.lock?.("landscape")?.catch(() => {});
        else orient?.unlock?.();
      } catch {
        // ignore on desktop
      }
    }
  };

  // Kazumi keyboard shortcuts
  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      const tag = (e.target as HTMLElement | null)?.tagName;
      if (tag === "INPUT" || tag === "TEXTAREA" || tag === "SELECT") return;
      const v = videoRef.current;
      if (!v) return;

      if (e.key === "F2") {
        e.preventDefault();
        setShowStatsF2((s) => !s);
        return;
      }
      if (locked) return;

      if (e.code === "Space" || e.key === " ") {
        e.preventDefault();
        togglePlayPause();
      } else if (e.key === "ArrowRight" && e.shiftKey) {
        e.preventDefault();
        skipSeconds(85, "+85s OP");
      } else if (e.key === "ArrowRight") {
        e.preventDefault();
        skipSeconds(5, "+5s");
      } else if (e.key === "ArrowLeft") {
        e.preventDefault();
        skipSeconds(-5, "-5s");
      } else if (e.key === "ArrowUp") {
        e.preventDefault();
        const nextVol = Math.min(1, v.volume + 0.1);
        v.volume = nextVol;
        v.muted = false;
        setVolume(nextVol);
        setMuted(false);
      } else if (e.key === "ArrowDown") {
        e.preventDefault();
        const nextVol = Math.max(0, v.volume - 0.1);
        v.volume = nextVol;
        setVolume(nextVol);
      } else if (e.key === "m" || e.key === "M") {
        v.muted = !v.muted;
        setMuted(v.muted);
      } else if (e.key === "d" || e.key === "D") {
        setDanmakuOn((prev) => !prev);
      } else if (e.key === "f" || e.key === "F") {
        toggleFullscreen();
      }
    };
    window.addEventListener("keydown", onKey);
    return () => window.removeEventListener("keydown", onKey);
  }, [locked, isFullscreen, landscapeLocked, lanInfo?.isAndroid]);

  const triggerFailover = (): boolean => {
    if (!plan.fallbackStreamUrl || plan.fallbackStreamUrl === plan.streamUrl) return false;
    setDidFailover(true);
    setPlaybackError("");
    setBuffering(true);
    setSrEnabled(false);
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

  const applySrSettings = async (next: {
    enabled: boolean;
    preset: AppConfig["srPreset"];
    targetHeight: AppConfig["srTargetHeight"];
  }) => {
    if (srBusy) return;
    setActiveSrPreset(next.preset);
    setActiveSrHeight(next.targetHeight);
    onSrConfigChange?.(next);

    if (!pcOnline && next.enabled) {
      setSrEnabled(false);
      onToast("PC GPU is offline — Super-Resolution defaults saved.");
      return;
    }

    setSrBusy(true);
    const pos = Math.floor(lastPosRef.current);
    try {
      if (plan.srSessionId) {
        await api.stopSrSession(plan.srSessionId, plan.srHost).catch(() => {});
      }
      if (!next.enabled) {
        setSrEnabled(false);
        onToast("Switched to direct stream (Super-Resolution OFF)");
        setPlan({
          ...plan,
          streamUrl: plan.fallbackStreamUrl || context.onlineRawUrl || plan.streamUrl,
          origin: "online",
          srSessionId: "",
          srHost: "",
        });
        return;
      }

      onToast(`Starting PC Anime4K ${next.targetHeight}p (${next.preset.toUpperCase()})...`);
      const nextPlan = await api.planPlayback({
        subjectId: context.subject.id,
        episodeNumber: context.episodeNumber,
        onlineStreamUrl: context.onlineRawUrl || plan.fallbackStreamUrl || plan.streamUrl,
        target: "self",
        preferSr: true,
        srPreset: next.preset,
        srTargetHeight: next.targetHeight,
        skipPhonePrompt: true,
        resumeSec: pos,
      });
      setDidFailover(false);
      setPlan(nextPlan);
      if (nextPlan.srSessionId) {
        setSrEnabled(true);
        onToast(nextPlan.note || `PC Anime4K ${next.targetHeight}p active`);
      } else {
        setSrEnabled(false);
        onToast(nextPlan.note || "PC Anime4K could not start; using direct stream");
      }
    } catch (err) {
      onToast(String(err));
    } finally {
      setSrBusy(false);
    }
  };

  const handleEpisodeJump = async (epNum: number) => {
    if (epSwitching || !context.onSelectEpisode) return;
    setEpSwitching(true);
    onToast(`Loading EP ${epNum}...`);
    try {
      const nextCtx = await context.onSelectEpisode(epNum, {
        enabled: srEnabled,
        preset: activeSrPreset,
        targetHeight: activeSrHeight,
      });
      if (nextCtx && onUpdateContext) {
        setEpDrawerOpen(false);
        onUpdateContext(nextCtx);
      } else {
        onToast(`No playable stream found for EP ${epNum}`);
      }
    } catch (err) {
      onToast(String(err));
    } finally {
      setEpSwitching(false);
    }
  };

  const nextEpisodeNumber = useMemo(() => {
    const eps = context.episodes || [];
    const idx = eps.findIndex((e) => e.sort === context.episodeNumber);
    if (idx >= 0 && idx + 1 < eps.length) return eps[idx + 1].sort;
    return context.onSelectEpisode ? context.episodeNumber + 1 : null;
  }, [context.episodes, context.episodeNumber, context.onSelectEpisode]);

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

  // Gesture handling on video stage (Tap toggle HUD, Double-tap ±10s, Long-press 2.0x)
  const handleStagePointerDown = (e: React.PointerEvent<HTMLDivElement>) => {
    lastPointerTypeRef.current = e.pointerType || "mouse";
    if (locked || playbackError) return;
    longPressEngagedRef.current = false;
    if (longPressTimerRef.current !== null) window.clearTimeout(longPressTimerRef.current);
    longPressTimerRef.current = window.setTimeout(() => {
      const v = videoRef.current;
      if (!v || v.paused) return;
      savedRateBeforeBoostRef.current = v.playbackRate || 1;
      v.playbackRate = 2.0;
      longPressEngagedRef.current = true;
      setLongPressBoost(true);
    }, 450);
  };

  const clearLongPress = () => {
    if (longPressTimerRef.current !== null) {
      window.clearTimeout(longPressTimerRef.current);
      longPressTimerRef.current = null;
    }
    if (longPressEngagedRef.current) {
      const v = videoRef.current;
      if (v) v.playbackRate = savedRateBeforeBoostRef.current;
      longPressEngagedRef.current = false;
      setLongPressBoost(false);
      return true;
    }
    return false;
  };

  const handleStageClick = (e: React.MouseEvent<HTMLDivElement>) => {
    if (clearLongPress()) return;
    if (locked) {
      resetHudTimer();
      return;
    }
    const rect = e.currentTarget.getBoundingClientRect();
    const relX = (e.clientX - rect.left) / Math.max(rect.width, 1);
    const zone: "left" | "center" | "right" =
      relX < 0.28 ? "left" : relX > 0.72 ? "right" : "center";

    const now = Date.now();
    if (now - lastTapRef.current.time < 280 && lastTapRef.current.zone === zone) {
      lastTapRef.current.time = 0;
      if (zone === "left") {
        skipSeconds(-10, "« -10s");
      } else if (zone === "right") {
        skipSeconds(10, "+10s »");
      } else if (lastPointerTypeRef.current !== "touch") {
        toggleFullscreen();
      } else {
        togglePlayPause();
      }
      return;
    }

    lastTapRef.current = { time: now, zone };
    if (hudVisible && !paused) {
      setHudVisible(false);
    } else {
      resetHudTimer();
    }
  };

  const progressPct = duration > 0 ? Math.min(100, (currentTime / duration) * 100) : 0;
  const bufferedPct = duration > 0 ? Math.min(100, (bufferedEnd / duration) * 100) : 0;
  const hideCursor =
    !hudVisible &&
    !paused &&
    !playbackError &&
    !epDrawerOpen &&
    !moreDrawerOpen &&
    !showStatsF2;

  return (
    <div className="flex h-full w-full max-h-full max-w-full min-h-0 min-w-0 flex-1 flex-col overflow-hidden">
      {/* Strictly Bounded Kazumi Player Stage (NEVER exceeds viewport width/height in portrait, landscape, or desktop) */}
      <div
        ref={stageRef}
        data-ui-label="P01: KazumiStage"
        onMouseMove={() => resetHudTimer()}
        onPointerDown={handleStagePointerDown}
        onPointerUp={() => clearLongPress()}
        onPointerCancel={() => clearLongPress()}
        onClick={handleStageClick}
        className={`flex items-center justify-center overflow-hidden bg-black select-none ${
          hideCursor ? "cursor-none" : "cursor-auto"
        } ${
          isFullscreen
            ? "fixed inset-0 z-50 h-[100dvh] w-[100dvw] max-h-[100dvh] max-w-[100dvw]"
            : "relative h-full w-full max-h-full max-w-full min-h-0 min-w-0 flex-1 md:rounded-2xl md:border md:border-[var(--m3-border)]"
        }`}
      >
        <video
          ref={videoRef}
          playsInline
          controlsList="nodownload noplaybackrate"
          disablePictureInPicture
          className={`block h-full w-full max-h-full max-w-full object-contain ${
            hideCursor ? "cursor-none" : "cursor-auto"
          }`}
          onTimeUpdate={(e) => {
            const v = e.currentTarget;
            lastPosRef.current = v.currentTime;
            setCurrentTime(v.currentTime);
            if (Number.isFinite(v.duration)) setDuration(v.duration);
            if (v.buffered.length > 0) {
              setBufferedEnd(v.buffered.end(v.buffered.length - 1));
            }
          }}
          onLoadedMetadata={(e) => {
            const v = e.currentTarget;
            if (Number.isFinite(v.duration)) setDuration(v.duration);
            setVideoRes({ w: v.videoWidth || 0, h: v.videoHeight || 0 });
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

        {/* Danmaku Layer */}
        <div data-ui-label="P02: DanmakuLayer" className="pointer-events-none absolute inset-0">
          <DanmakuCanvas
            comments={context.danmaku}
            currentTime={currentTime}
            paused={paused}
            enabled={danmakuOn}
          />
        </div>

        {/* Center Transient Badges (2x Long Press / Double-Tap Seek) */}
        {longPressBoost && (
          <div
            style={{ top: "max(3.25rem, calc(var(--safe-top) + 2.5rem))" }}
            className="pointer-events-none absolute left-1/2 z-30 -translate-x-1/2 rounded-full bg-black/75 px-4 py-1.5 text-xs font-bold text-[var(--m3-accent)] backdrop-blur-md"
          >
            <span className="inline-flex items-center gap-1.5">
              <FastForward className="h-3.5 w-3.5 animate-pulse" />
              倍速播放中 2.0x
            </span>
          </div>
        )}
        {seekFeedback && (
          <div className="pointer-events-none absolute left-1/2 top-1/2 z-30 -translate-x-1/2 -translate-y-1/2 rounded-full bg-black/75 px-4 py-2 text-sm font-bold text-white backdrop-blur-md">
            {seekFeedback}
          </div>
        )}

        {/* Lightweight F2 Stream Stats Overlay (front-camera & short-landscape safe inset) */}
        {showStatsF2 && (
          <div
            onClick={(e) => e.stopPropagation()}
            style={{
              left: "max(0.75rem, var(--safe-left))",
              top: "max(3.25rem, calc(var(--safe-top) + 2.75rem))",
              maxWidth: "calc(100% - max(1.5rem, var(--safe-left) + var(--safe-right)))",
            }}
            className="absolute z-30 max-h-[calc(100%-7.5rem)] w-72 space-y-1 overflow-y-auto rounded-xl border border-white/15 bg-black/80 p-3 text-[11px] text-slate-200 backdrop-blur-md sm:w-80"
          >
            <div className="flex items-center justify-between gap-4 border-b border-white/10 pb-1 font-bold text-[var(--m3-accent)]">
              <span>Stream Stats (F2)</span>
              <button onClick={() => setShowStatsF2(false)} className="text-slate-400 hover:text-white">
                <X className="h-3.5 w-3.5" />
              </button>
            </div>
            <div>Resolution: {videoRes.w && videoRes.h ? `${videoRes.w}×${videoRes.h}` : "Detecting..."}</div>
            <div>Origin: {plan.origin} ({plan.streamFormat.toUpperCase()})</div>
            <div>
              Super-Res:{" "}
              {plan.srSessionId ? `${activeSrHeight}p · ${activeSrPreset.toUpperCase()}` : "OFF"}
            </div>
            <div>Buffered: {Math.max(0, Math.round(bufferedEnd - currentTime))}s ahead</div>
            <div className="truncate text-slate-400" title={plan.streamUrl}>
              Source: {plan.streamUrl}
            </div>
          </div>
        )}

        {/* Lock Button (left edge, avoids front camera punch-hole via --safe-left) */}
        <button
          onClick={(e) => {
            e.stopPropagation();
            setLocked((l) => {
              const next = !l;
              if (next) {
                setEpDrawerOpen(false);
                setMoreDrawerOpen(false);
              }
              return next;
            });
            resetHudTimer(true);
          }}
          style={{ left: "max(0.75rem, var(--safe-left))" }}
          className={`absolute top-1/2 z-30 flex h-8 w-8 -translate-y-1/2 items-center justify-center rounded-full bg-black/55 text-white/90 backdrop-blur-md transition hover:bg-black/80 sm:h-9 sm:w-9 ${
            hudVisible || locked ? "opacity-100" : "pointer-events-none opacity-0"
          }`}
          title={locked ? "Unlock HUD" : "Lock HUD"}
        >
          {locked ? <Lock className="h-4 w-4 text-[var(--m3-accent)]" /> : <Unlock className="h-4 w-4" />}
        </button>

        {/* Top Kazumi Overlay Bar (strictly single-row, safe-area padded, mobile More drawer) */}
        {!locked && (
          <div
            data-ui-label="P03: KazumiTopBar"
            onClick={(e) => e.stopPropagation()}
            style={{
              paddingTop: "max(0.45rem, var(--safe-top))",
              paddingLeft: "max(0.625rem, var(--safe-left))",
              paddingRight: "max(0.625rem, var(--safe-right))",
            }}
            className={`absolute inset-x-0 top-0 z-20 flex min-w-0 flex-nowrap items-center justify-between gap-1.5 bg-gradient-to-b from-black/85 via-black/45 to-transparent pb-3 transition-opacity duration-200 sm:gap-2 sm:pb-4 ${
              hudVisible ? "opacity-100" : "pointer-events-none opacity-0"
            }`}
          >
            <div className="flex min-w-0 flex-1 items-center gap-1.5 sm:gap-2">
              <button
                onClick={onBack}
                className="inline-flex h-8 w-8 shrink-0 items-center justify-center rounded-full bg-white/10 text-white hover:bg-white/20 sm:h-9 sm:w-9"
                title="Back"
              >
                <ArrowLeft className="h-4 w-4" />
              </button>
              <div className="min-w-0 flex-1">
                <div className="truncate text-xs font-bold leading-tight text-white sm:text-sm">
                  {context.subject.title} · EP {context.episodeNumber}
                </div>
                <div className="truncate text-[10px] leading-tight text-slate-300">
                  {plan.origin}
                  {didFailover && pcOnline ? ` · ${dict.pcBackOnlineToast}` : ""}
                </div>
              </div>
            </div>

            {/* Compact Mobile Top-Right Actions (<640px): 选集 + More/更多 */}
            <div className="flex shrink-0 flex-nowrap items-center gap-1 sm:hidden">
              {(context.episodes?.length ?? 0) > 0 && context.onSelectEpisode && (
                <button
                  onClick={() => {
                    setMoreDrawerOpen(false);
                    setEpDrawerOpen((o) => !o);
                  }}
                  className={`inline-flex h-8 shrink-0 items-center gap-1 rounded-full px-2.5 text-[11px] font-semibold backdrop-blur-md transition ${
                    epDrawerOpen
                      ? "bg-[var(--m3-accent)] text-white"
                      : "bg-black/55 text-white hover:bg-black/80"
                  }`}
                  title="选集"
                >
                  <ListVideo className="h-3.5 w-3.5" />
                  <span>选集</span>
                </button>
              )}

              <button
                onClick={() => {
                  setEpDrawerOpen(false);
                  setMoreDrawerOpen((o) => !o);
                }}
                className={`inline-flex h-8 shrink-0 items-center gap-1 rounded-full px-2.5 text-[11px] font-semibold backdrop-blur-md transition ${
                  moreDrawerOpen
                    ? "bg-[var(--m3-accent)] text-white"
                    : "bg-black/55 text-white hover:bg-black/80"
                }`}
                title="More / 更多"
                aria-label="More controls"
                aria-expanded={moreDrawerOpen}
              >
                <SlidersHorizontal className="h-3.5 w-3.5" />
                <span className="hidden min-[360px]:inline">更多</span>
              </button>
            </div>

            {/* Desktop / Tablet Full Top-Right Pills (sm:+) */}
            <div className="hidden shrink-0 flex-nowrap items-center gap-1.5 sm:flex">
              {/* Unified Super-Resolution Resolution + Preset Popover */}
              <SuperResControl
                compact
                align="right"
                enabled={srEnabled}
                preset={activeSrPreset}
                targetHeight={activeSrHeight}
                pcOnline={pcOnline}
                busy={srBusy}
                onChange={applySrSettings}
              />

              <button
                onClick={() => setDanmakuOn((v) => !v)}
                className={`inline-flex h-9 shrink-0 items-center gap-1 rounded-full px-2.5 text-[11px] font-semibold backdrop-blur-md transition ${
                  danmakuOn ? "bg-[var(--m3-accent)] text-white" : "bg-black/55 text-slate-300"
                }`}
                title="Danmaku (D)"
              >
                {danmakuOn ? (
                  <MessageSquare className="h-3.5 w-3.5" />
                ) : (
                  <MessageSquareOff className="h-3.5 w-3.5" />
                )}
                <span>{context.danmaku.length}</span>
              </button>

              <button
                onClick={() => setShowStatsF2((s) => !s)}
                className={`inline-flex h-9 shrink-0 items-center gap-1 rounded-full px-2.5 text-[11px] font-semibold backdrop-blur-md ${
                  showStatsF2 ? "bg-[var(--m3-accent)] text-white" : "bg-black/55 text-slate-200"
                }`}
                title="Stream Stats (F2)"
              >
                <Activity className="h-3.5 w-3.5" />
                <span>F2</span>
              </button>

              {(context.episodes?.length ?? 0) > 0 && context.onSelectEpisode && (
                <button
                  onClick={() => setEpDrawerOpen((o) => !o)}
                  className={`inline-flex h-9 shrink-0 items-center gap-1 rounded-full px-2.5 text-[11px] font-semibold backdrop-blur-md transition ${
                    epDrawerOpen
                      ? "bg-[var(--m3-accent)] text-white"
                      : "bg-black/55 text-white hover:bg-black/80"
                  }`}
                >
                  <ListVideo className="h-3.5 w-3.5" />
                  <span>选集</span>
                </button>
              )}

              <button
                onClick={handoffToProjector}
                disabled={castingBusy}
                className="inline-flex h-9 shrink-0 items-center gap-1 rounded-full bg-pink px-3 text-[11px] font-semibold text-white hover:opacity-90 disabled:opacity-60"
              >
                {castingBusy ? (
                  <Loader2 className="h-3.5 w-3.5 animate-spin" />
                ) : (
                  <Tv className="h-3.5 w-3.5" />
                )}
                <span>{castingBusy ? "Casting..." : dict.handoffToProjector}</span>
              </button>
            </div>
          </div>
        )}

        {/* Bottom Kazumi Control Bar (strictly single-row, safe-area padded, NO ⋮ button) */}
        {!locked && (
          <div
            data-ui-label="P04: KazumiBottomBar"
            onClick={(e) => e.stopPropagation()}
            style={{
              paddingBottom: "max(0.5rem, var(--safe-bottom))",
              paddingLeft: "max(0.5rem, var(--safe-left))",
              paddingRight: "max(0.5rem, var(--safe-right))",
            }}
            className={`absolute inset-x-0 bottom-0 z-20 space-y-1 bg-gradient-to-t from-black/90 via-black/60 to-transparent pt-4 transition-opacity duration-200 sm:space-y-2 sm:px-3 sm:pt-7 ${
              hudVisible ? "opacity-100" : "pointer-events-none opacity-0"
            }`}
          >
            {/* Interactive Progress & Buffer Bar */}
            <div className="flex items-center gap-2 text-[11px] tabular-nums text-slate-200 sm:gap-2.5">
              <span className="w-10 shrink-0 text-right sm:w-11">{formatTime(currentTime)}</span>
              <div className="relative flex h-5 min-w-0 flex-1 items-center">
                <div className="h-1.5 w-full overflow-hidden rounded-full bg-white/20">
                  <div
                    className="h-full bg-white/35 transition-all"
                    style={{ width: `${bufferedPct}%` }}
                  />
                </div>
                <div
                  className="pointer-events-none absolute left-0 h-1.5 rounded-full bg-[var(--m3-accent)]"
                  style={{ width: `${progressPct}%` }}
                />
                <input
                  type="range"
                  aria-label="Seek timeline"
                  min={0}
                  max={duration || 100}
                  step={0.5}
                  value={Math.min(currentTime, duration || 100)}
                  onChange={(e) => {
                    const next = Number(e.target.value);
                    const v = videoRef.current;
                    if (v) v.currentTime = next;
                    lastPosRef.current = next;
                    setCurrentTime(next);
                    resetHudTimer();
                  }}
                  className="absolute inset-0 h-full w-full cursor-pointer opacity-0"
                />
              </div>
              <span className="w-10 shrink-0 sm:w-11">{formatTime(duration)}</span>
            </div>

            {/* Bottom Button Strip (strictly single-row on 320px-360px+ & desktop) */}
            <div className="flex min-w-0 flex-nowrap items-center justify-between gap-1 sm:gap-2">
              <div className="flex shrink-0 flex-nowrap items-center gap-1 sm:gap-2">
                <button
                  onClick={togglePlayPause}
                  className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-white/15 text-white hover:bg-white/25 min-[380px]:h-8 min-[380px]:w-8 sm:h-9 sm:w-9"
                  title={paused ? "Play (Space)" : "Pause (Space)"}
                >
                  {paused ? <Play className="h-3.5 w-3.5 fill-current sm:h-4 sm:w-4" /> : <Pause className="h-3.5 w-3.5 sm:h-4 sm:w-4" />}
                </button>

                {nextEpisodeNumber !== null && context.onSelectEpisode && (
                  <button
                    disabled={epSwitching}
                    onClick={() => handleEpisodeJump(nextEpisodeNumber)}
                    className="inline-flex h-7 w-7 shrink-0 items-center justify-center gap-1 rounded-full bg-white/10 text-[11px] font-semibold text-white hover:bg-white/20 disabled:opacity-50 min-[380px]:h-8 min-[380px]:w-8 sm:h-9 sm:w-auto sm:px-2.5"
                    title={`Next Episode (EP ${nextEpisodeNumber})`}
                  >
                    <SkipForward className="h-3.5 w-3.5" />
                    <span className="hidden sm:inline">下一集</span>
                  </button>
                )}

                <button
                  onClick={() => {
                    skipSeconds(85, "+85s OP");
                    onToast("Skipped OP (+85s)");
                  }}
                  className="inline-flex h-7 shrink-0 items-center rounded-full bg-white/10 px-2 text-[11px] font-semibold text-sky-300 hover:bg-white/20 min-[380px]:h-8 sm:h-9 sm:px-2.5"
                  title="Skip OP (+85s · Shift+→)"
                >
                  +85s<span className="hidden sm:inline">&nbsp;OP</span>
                </button>
              </div>

              <div className="flex shrink-0 flex-nowrap items-center gap-1 sm:gap-2">
                {/* Compact Mute on mobile, full Mute + Volume slider on sm:+ */}
                <div className="flex shrink-0 items-center gap-1.5">
                  <button
                    onClick={toggleMute}
                    className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-white/10 text-slate-200 hover:bg-white/20 hover:text-white min-[380px]:h-8 min-[380px]:w-8 sm:h-9 sm:w-9 sm:bg-transparent sm:hover:bg-white/10"
                    title="Mute (M)"
                  >
                    {muted || volume === 0 ? (
                      <VolumeX className="h-3.5 w-3.5 sm:h-4 sm:w-4" />
                    ) : (
                      <Volume2 className="h-3.5 w-3.5 sm:h-4 sm:w-4" />
                    )}
                  </button>
                  <input
                    type="range"
                    aria-label="Volume"
                    min={0}
                    max={1}
                    step={0.05}
                    value={muted ? 0 : volume}
                    onChange={(e) => applyVolume(Number(e.target.value))}
                    className="hidden w-16 accent-[var(--m3-accent)] sm:block"
                  />
                </div>

                {/* Playback Rate */}
                <select
                  aria-label="Playback speed"
                  value={rate}
                  onChange={(e) => {
                    const r = Number(e.target.value);
                    setRate(r);
                    if (videoRef.current) videoRef.current.playbackRate = r;
                  }}
                  className="h-7 shrink-0 appearance-none rounded-full bg-white/10 px-2 text-center text-[11px] font-semibold tabular-nums text-white outline-none hover:bg-white/20 min-[380px]:h-8 sm:h-9 sm:px-2.5"
                >
                  {[0.5, 0.75, 1, 1.25, 1.5, 2].map((r) => (
                    <option key={r} value={r} className="bg-[#141721] text-slate-100">
                      {Number.isInteger(r) ? `${r}.0x` : `${r}x`}
                    </option>
                  ))}
                </select>

                {/* Android Landscape Lock Button */}
                {lanInfo?.isAndroid && (
                  <button
                    onClick={toggleLandscapeLock}
                    className={`inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full text-white transition min-[380px]:h-8 min-[380px]:w-8 sm:h-9 sm:w-9 ${
                      landscapeLocked
                        ? "bg-[var(--m3-accent)]"
                        : "bg-white/10 hover:bg-white/20"
                    }`}
                    title={landscapeLocked ? "Unlock Auto-Rotate" : "Lock Landscape"}
                  >
                    <RotateCw className="h-3.5 w-3.5 sm:h-4 sm:w-4" />
                  </button>
                )}

                {/* True Fullscreen Toggle (Android Immersive + PC Fullscreen) */}
                <button
                  onClick={toggleFullscreen}
                  className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-white/10 text-white hover:bg-white/20 min-[380px]:h-8 min-[380px]:w-8 sm:h-9 sm:w-9"
                  title={isFullscreen ? "Exit Fullscreen (F)" : "Fullscreen (F)"}
                >
                  {isFullscreen ? (
                    <Minimize className="h-3.5 w-3.5 sm:h-4 sm:w-4" />
                  ) : (
                    <Maximize className="h-3.5 w-3.5 sm:h-4 sm:w-4" />
                  )}
                </button>
              </div>
            </div>
          </div>
        )}

        {/* Mobile "More / 更多" Scrollable Overlay Drawer (<640px) */}
        {moreDrawerOpen && !locked && (
          <div className="sm:hidden">
            <div
              onClick={(e) => {
                e.stopPropagation();
                setMoreDrawerOpen(false);
              }}
              className="absolute inset-0 z-30 bg-black/45"
            />
            <div
              onClick={(e) => e.stopPropagation()}
              style={{
                paddingTop: "max(0.75rem, var(--safe-top))",
                paddingRight: "max(0.75rem, var(--safe-right))",
                paddingBottom: "max(0.75rem, var(--safe-bottom))",
              }}
              className="absolute inset-y-0 right-0 z-30 flex w-[min(18rem,calc(100vw-2rem))] flex-col border-l border-white/10 bg-[#0d1018]/95 pl-3 backdrop-blur-xl"
            >
              <div className="mb-3 flex shrink-0 items-center justify-between border-b border-white/10 pb-2">
                <span className="text-xs font-bold text-white">更多设置 · Controls</span>
                <button
                  onClick={() => setMoreDrawerOpen(false)}
                  className="rounded-full p-1 text-slate-400 hover:bg-white/10 hover:text-white"
                  aria-label="Close menu"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>

              <div className="min-h-0 flex-1 space-y-2.5 overflow-y-auto pr-1">
                {/* Danmaku Toggle */}
                <button
                  onClick={() => setDanmakuOn((v) => !v)}
                  className={`flex h-10 w-full items-center justify-between rounded-xl border px-3 text-xs font-semibold transition ${
                    danmakuOn
                      ? "border-[var(--m3-accent)] bg-[var(--m3-accent)]/20 text-white"
                      : "border-white/10 bg-white/5 text-slate-300"
                  }`}
                >
                  <span className="inline-flex items-center gap-2">
                    {danmakuOn ? (
                      <MessageSquare className="h-4 w-4 text-[var(--m3-accent)]" />
                    ) : (
                      <MessageSquareOff className="h-4 w-4" />
                    )}
                    <span>弹幕 · Danmaku ({context.danmaku.length})</span>
                  </span>
                  <span className="text-[11px] font-bold">{danmakuOn ? "ON" : "OFF"}</span>
                </button>

                {/* PC GPU Super-Resolution */}
                <div className="space-y-1">
                  <div className="px-0.5 text-[10px] font-semibold uppercase tracking-wider text-slate-400">
                    Super-Resolution
                  </div>
                  <SuperResControl
                    compact
                    fullWidth
                    align="right"
                    enabled={srEnabled}
                    preset={activeSrPreset}
                    targetHeight={activeSrHeight}
                    pcOnline={pcOnline}
                    busy={srBusy}
                    onChange={applySrSettings}
                  />
                </div>

                {/* Cast to TV */}
                <button
                  onClick={() => {
                    setMoreDrawerOpen(false);
                    handoffToProjector();
                  }}
                  disabled={castingBusy}
                  className="flex h-10 w-full items-center justify-between rounded-xl bg-pink px-3 text-xs font-semibold text-white hover:opacity-90 disabled:opacity-60"
                >
                  <span className="inline-flex items-center gap-2">
                    {castingBusy ? (
                      <Loader2 className="h-4 w-4 animate-spin" />
                    ) : (
                      <Tv className="h-4 w-4" />
                    )}
                    <span>{castingBusy ? "Casting..." : dict.handoffToProjector}</span>
                  </span>
                </button>

                {/* F2 Stream Stats */}
                <button
                  onClick={() => {
                    const next = !showStatsF2;
                    setShowStatsF2(next);
                    if (next) setMoreDrawerOpen(false);
                  }}
                  className={`flex h-10 w-full items-center justify-between rounded-xl border px-3 text-xs font-semibold transition ${
                    showStatsF2
                      ? "border-[var(--m3-accent)] bg-[var(--m3-accent)]/20 text-white"
                      : "border-white/10 bg-white/5 text-slate-200"
                  }`}
                >
                  <span className="inline-flex items-center gap-2">
                    <Activity className="h-4 w-4 text-[var(--m3-accent)]" />
                    <span>Stream Stats (F2)</span>
                  </span>
                  <span className="text-[11px] font-bold">{showStatsF2 ? "ON" : "OFF"}</span>
                </button>

                {/* Volume Slider */}
                <div className="rounded-xl border border-white/10 bg-white/5 px-3 py-2.5">
                  <div className="mb-1.5 flex items-center justify-between text-[11px] font-semibold text-slate-300">
                    <span>Volume</span>
                    <span className="tabular-nums text-slate-400">
                      {muted || volume === 0 ? "Muted" : `${Math.round(volume * 100)}%`}
                    </span>
                  </div>
                  <div className="flex items-center gap-2.5">
                    <button
                      onClick={toggleMute}
                      className="inline-flex h-7 w-7 shrink-0 items-center justify-center rounded-full bg-white/10 text-slate-200 hover:bg-white/20"
                      title="Mute"
                    >
                      {muted || volume === 0 ? (
                        <VolumeX className="h-3.5 w-3.5" />
                      ) : (
                        <Volume2 className="h-3.5 w-3.5" />
                      )}
                    </button>
                    <input
                      type="range"
                      aria-label="Mobile Volume"
                      min={0}
                      max={1}
                      step={0.05}
                      value={muted ? 0 : volume}
                      onChange={(e) => applyVolume(Number(e.target.value))}
                      className="h-2 min-w-0 flex-1 accent-[var(--m3-accent)]"
                    />
                  </div>
                </div>
              </div>
            </div>
          </div>
        )}

        {/* Right Slide-Over Kazumi Episode Drawer (选集, safe-area padded) */}
        {epDrawerOpen && (
          <>
            <div
              onClick={(e) => {
                e.stopPropagation();
                setEpDrawerOpen(false);
              }}
              className="absolute inset-0 z-30 bg-black/40"
            />
            <div
              onClick={(e) => e.stopPropagation()}
              style={{
                paddingTop: "max(0.75rem, var(--safe-top))",
                paddingRight: "max(0.75rem, var(--safe-right))",
                paddingBottom: "max(0.75rem, var(--safe-bottom))",
              }}
              className="absolute inset-y-0 right-0 z-30 flex w-[min(17rem,calc(100vw-2rem))] flex-col border-l border-white/10 bg-[#0d1018]/95 pl-3 backdrop-blur-xl sm:w-72"
            >
              <div className="mb-3 flex shrink-0 items-center justify-between border-b border-white/10 pb-2">
                <span className="text-xs font-bold text-white">
                  选集 · Episodes ({context.episodes?.length || 0})
                </span>
                <button
                  onClick={() => setEpDrawerOpen(false)}
                  className="rounded-full p-1 text-slate-400 hover:bg-white/10 hover:text-white"
                >
                  <X className="h-4 w-4" />
                </button>
              </div>
              <div className="grid min-h-0 flex-1 grid-cols-3 content-start gap-2 overflow-y-auto pr-1">
                {(context.episodes || []).map((ep) => {
                  const active = ep.sort === context.episodeNumber;
                  return (
                    <button
                      key={ep.sort}
                      disabled={epSwitching}
                      onClick={() => handleEpisodeJump(ep.sort)}
                      className={`rounded-xl border px-2 py-2 text-xs font-semibold transition ${
                        active
                          ? "border-[var(--m3-accent)] bg-[var(--m3-accent)] text-white"
                          : "border-white/10 bg-white/5 text-slate-200 hover:border-[var(--m3-accent)]"
                      }`}
                    >
                      EP {ep.sort}
                    </button>
                  );
                })}
              </div>
            </div>
          </>
        )}

        {/* Buffering Spinner */}
        {buffering && !playbackError && !paused && (
          <div className="pointer-events-none absolute inset-0 z-10 flex flex-col items-center justify-center gap-2 bg-black/45 backdrop-blur-[2px]">
            <Loader2 className="h-8 w-8 animate-spin text-[var(--m3-accent)]" />
            <div className="text-xs font-semibold text-slate-100">
              {plan.srSessionId
                ? `Connecting to PC Anime4K ${activeSrHeight}p HLS...`
                : "Buffering video stream..."}
            </div>
          </div>
        )}

        {/* Fatal Playback Error Overlay */}
        {playbackError && (
          <div
            onClick={(e) => e.stopPropagation()}
            className="absolute inset-0 z-40 flex flex-col items-center justify-center gap-3 bg-black/85 p-6 text-center backdrop-blur-sm"
          >
            <AlertCircle className="h-9 w-9 text-rose-400" />
            <div className="max-w-md text-sm font-semibold text-slate-100">{playbackError}</div>
            <div className="flex flex-wrap justify-center gap-2">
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
