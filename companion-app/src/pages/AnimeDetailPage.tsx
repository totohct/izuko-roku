import { useEffect, useRef, useState } from "react";
import { ArrowDownUp, ArrowLeft, ChevronDown, ChevronRight, Download, Heart, Layers, Loader2, Play, RefreshCw, Search, Star, Tv } from "lucide-react";
import { api } from "../api/tauri";
import { SourcePickerSheet } from "../components/SourcePickerSheet";
import { SuperResControl } from "../components/SuperResControl";
import type { I18nDict } from "../i18n/en";
import type {
  ActivePlayerContext,
  AnimeCharacter,
  AnimeEpisode,
  AnimeSubject,
  AppConfig,
  DownloadRecord,
  LanInfo,
  SourceMatchedTitle,
  SourceSearchGroup,
  SourceSearchRoad,
} from "../types";

interface Props {
  subject: AnimeSubject;
  dict: I18nDict;
  lanInfo: LanInfo | null;
  srDefault: boolean;
  srPreset: AppConfig["srPreset"];
  srTargetHeight: AppConfig["srTargetHeight"];
  onSrConfigChange: (next: {
    enabled: boolean;
    preset: AppConfig["srPreset"];
    targetHeight: AppConfig["srTargetHeight"];
  }) => void;
  onBack: () => void;
  onOpenPlayer: (ctx: ActivePlayerContext) => void;
  onNeedPhonePrompt: (retryFn: () => void, onlineFn: () => void) => void;
  onProjectorUnreachable: (
    msg: string,
    retryFn: () => void,
    rescanFn: () => void,
    playHereFn: () => void
  ) => void;
  onToast: (msg: string) => void;
}

type DetailTab = "episodes" | "characters" | "overview";

function normalizeAnimeTitle(t: string): string {
  return t
    .toLowerCase()
    .replace(/[\s\-_:：·!！?？()（）【】\[\]「」『』.,。，]+/g, "");
}

function pickBestMatch(
  groups: SourceSearchGroup[],
  targetTitle: string
): { group: SourceSearchGroup; item: SourceMatchedTitle } | null {
  const normTarget = normalizeAnimeTitle(targetTitle);
  const targetLower = targetTitle.toLowerCase();
  const targetHasSpecial = /(ova|oad|sp|剧场版|劇場版)/i.test(targetTitle);
  const suffixTokens = ["完", "续", "續", "第二季", "第三季", "s2", "s3"];

  let best: { group: SourceSearchGroup; item: SourceMatchedTitle; score: number } | null = null;

  for (let groupIdx = 0; groupIdx < groups.length; groupIdx++) {
    const group = groups[groupIdx];
    for (const item of group.items) {
      const normItem = normalizeAnimeTitle(item.animeTitle);
      const itemLower = item.animeTitle.toLowerCase();
      let score = -groupIdx * 4;

      if (normTarget && normItem === normTarget) {
        score += 100;
      } else if (normTarget && (normItem.includes(normTarget) || normTarget.includes(normItem))) {
        score += 40;
      }

      for (const tok of suffixTokens) {
        if (targetLower.includes(tok) && itemLower.includes(tok)) {
          score += 40;
        }
      }

      if (!targetHasSpecial && /(ova|oad|sp|剧场版|劇場版)/i.test(item.animeTitle)) {
        score -= 35;
      }

      const maxEps = Math.max(0, ...item.roads.map((r) => r.episodes.length));
      if (maxEps >= 6) {
        score += 12;
      }

      if (!best || score > best.score) {
        best = { group, item, score };
      }
    }
  }

  return best ? { group: best.group, item: best.item } : null;
}

export function AnimeDetailPage({
  subject,
  dict,
  lanInfo,
  srDefault,
  srPreset,
  srTargetHeight,
  onSrConfigChange,
  onBack,
  onOpenPlayer,
  onNeedPhonePrompt,
  onProjectorUnreachable,
  onToast,
}: Props) {
  const [detail, setDetail] = useState<AnimeSubject>(subject);
  const [episodes, setEpisodes] = useState<AnimeEpisode[]>([]);
  const [characters, setCharacters] = useState<AnimeCharacter[]>([]);
  const [sourceGroups, setSourceGroups] = useState<SourceSearchGroup[]>([]);
  const [sheetOpen, setSheetOpen] = useState(false);
  const [sourcesExpanded, setSourcesExpanded] = useState(true);
  const [episodesExpanded, setEpisodesExpanded] = useState(true);
  const [selectedMatch, setSelectedMatch] = useState<{
    sourceName: string;
    animeTitle: string;
    animeRef: string;
  } | null>(null);
  const [roads, setRoads] = useState<SourceSearchRoad[]>([]);
  const [searchingSources, setSearchingSources] = useState(true);
  const [aliasKeyword, setAliasKeyword] = useState(subject.title);
  const [activeRoadIdx, setActiveRoadIdx] = useState(0);
  const [selectedEp, setSelectedEp] = useState(1);
  const [epRangeIdx, setEpRangeIdx] = useState(0);
  const [sortDesc, setSortDesc] = useState(false);
  const [detailTab, setDetailTab] = useState<DetailTab>("episodes");
  const [usePcSr, setUsePcSr] = useState(srDefault);
  const [isFav, setIsFav] = useState(false);
  const [downloads, setDownloads] = useState<DownloadRecord[]>([]);
  const [actionState, setActionState] = useState<{
    kind: "self" | "roku" | "download";
    step: string;
    detail: string;
  } | null>(null);
  const cancelTokenRef = useRef(0);

  const runSourceLookup = async (kw: string, fallbackKw?: string) => {
    setSearchingSources(true);
    try {
      let groups = await api.searchSourcesGrouped(kw);
      const hasAny = groups.some((g) => g.items.length > 0);
      if (!hasAny && fallbackKw && fallbackKw !== kw) {
        const fb = await api.searchSourcesGrouped(fallbackKw);
        if (fb.some((g) => g.items.length > 0)) groups = fb;
      }
      setSourceGroups(groups);
      const best = pickBestMatch(groups, kw || detail.title || subject.title);
      if (best) {
        setSelectedMatch({
          sourceName: best.group.sourceName,
          animeTitle: best.item.animeTitle,
          animeRef: best.item.animeRef,
        });
        setRoads(best.item.roads);
      } else {
        setSelectedMatch(null);
        setRoads([]);
      }
      setActiveRoadIdx(0);
    } catch {
      // ignore
    } finally {
      setSearchingSources(false);
    }
  };

  const retrySingleSource = async (sourceId: string, aliasKw: string) => {
    try {
      const res = await api.searchSourcesGrouped(aliasKw, sourceId);
      const updated = res[0];
      if (!updated) return;
      setSourceGroups((prev) =>
        prev.map((g) => (g.sourceId === sourceId ? updated : g))
      );
      if (updated.items.length > 0) {
        const firstItem = updated.items[0];
        setSelectedMatch({
          sourceName: updated.sourceName,
          animeTitle: firstItem.animeTitle,
          animeRef: firstItem.animeRef,
        });
        setRoads(firstItem.roads);
        setActiveRoadIdx(0);
      }
    } catch (err) {
      onToast(String(err));
    }
  };

  useEffect(() => {
    setUsePcSr(srDefault);
  }, [srDefault]);

  useEffect(() => {
    setAliasKeyword(subject.title);
    setSelectedEp(1);
    setEpRangeIdx(0);
    setDetailTab("episodes");

    api
      .fetchSubjectDetail(subject.id)
      .then(([s, eps]) => {
        setDetail(s);
        setEpisodes(eps);
      })
      .catch(() => {});

    api.fetchSubjectCharacters(subject.id).then(setCharacters).catch(() => {});
    runSourceLookup(subject.title, subject.originalTitle);

    api.listFavorites().then((favs) => {
      setIsFav(favs.some((f) => f.subjectId === subject.id));
    });

    api.listAllDownloads().then(setDownloads).catch(() => {});
  }, [subject.id, subject.title, subject.originalTitle]);

  const pcOnline = Boolean(
    lanInfo &&
      (!lanInfo.isAndroid
        ? lanInfo.srCapabilities.ffmpegAvailable
        : lanInfo.peers.some((p) => p.online && p.role === "pc" && p.superRes))
  );

  const resolveOnlineForEp = async (
    epNum: number,
    onStep: (detail: string) => void
  ): Promise<string> => {
    // 1. Try active selected match roads in priority order without repeating activeRoadIdx
    const orderedRoads: SourceSearchRoad[] = [];
    if (roads[activeRoadIdx]) orderedRoads.push(roads[activeRoadIdx]);
    roads.forEach((r, idx) => {
      if (idx !== activeRoadIdx) orderedRoads.push(r);
    });

    for (const r of orderedRoads) {
      const link = r.episodes.find((e) => e.episodeNumber === epNum) || r.episodes[epNum - 1];
      if (!link) continue;
      onStep(`Verifying ${r.sourceName} · ${r.roadName} (1s virtual play)...`);
      try {
        const u = await api.resolveStreamUrl(r.sourceId, link.rawRef);
        if (u) return u;
      } catch {
        continue;
      }
    }

    // 2. Fallback across other matched sources/seasons found in sourceGroups
    for (const g of sourceGroups) {
      for (const it of g.items) {
        if (
          selectedMatch &&
          g.sourceName === selectedMatch.sourceName &&
          it.animeRef === selectedMatch.animeRef
        ) {
          continue;
        }
        for (const r of it.roads) {
          const link = r.episodes.find((e) => e.episodeNumber === epNum) || r.episodes[epNum - 1];
          if (!link) continue;
          onStep(`Fallback · Verifying ${g.sourceName} (${it.animeTitle})...`);
          try {
            const u = await api.resolveStreamUrl(r.sourceId, link.rawRef);
            if (u) return u;
          } catch {
            continue;
          }
        }
      }
    }
    return "";
  };

  const cancelAction = () => {
    cancelTokenRef.current += 1;
    setActionState(null);
    onToast("Cancelled playback preparation");
  };

  const startAction = async (
    target: "self" | "roku",
    skipPhonePrompt = false,
    bypassBusy = false
  ) => {
    if (actionState && !bypassBusy) return;
    const token = ++cancelTokenRef.current;
    const isCancelled = () => cancelTokenRef.current !== token;

    const hasLocalCompleted = downloads.some(
      (d) =>
        d.subjectId === detail.id &&
        d.episodeNumber === selectedEp &&
        d.status === "completed"
    );

    if (!hasLocalCompleted && searchingSources && roads.length === 0) {
      setActionState({
        kind: target,
        step: "Step 1/3 · Searching anime sources",
        detail: "Still searching sources — try again in a moment or click 播放来源 to inspect live results.",
      });
      setTimeout(() => {
        if (cancelTokenRef.current === token) setActionState(null);
      }, 2800);
      return;
    }

    setActionState({
      kind: target,
      step: hasLocalCompleted
        ? "Step 1/3 · Offline download detected"
        : "Step 1/3 · Verifying playable stream (1s virtual check)",
      detail: hasLocalCompleted
        ? `Preparing local file for EP ${selectedEp}...`
        : "Checking matched source links...",
    });

    try {
      const onlineUrl = hasLocalCompleted
        ? ""
        : await resolveOnlineForEp(selectedEp, (msg) => {
            if (!isCancelled()) {
              setActionState({
                kind: target,
                step: "Step 1/3 · Verifying playable stream (1s virtual check)",
                detail: msg,
              });
            }
          });
      if (isCancelled()) return;

      const srActive = usePcSr && pcOnline;
      setActionState({
        kind: target,
        step: srActive
          ? "Step 2/3 · Starting PC Anime4K Super-Resolution"
          : "Step 2/3 · Planning playback",
        detail: srActive
          ? "Warming up GPU libplacebo HLS pipeline (3–8s)..."
          : "Selecting fastest playable source (downloaded-first)...",
      });

      const plan = await api.planPlayback({
        subjectId: detail.id,
        episodeNumber: selectedEp,
        onlineStreamUrl: onlineUrl,
        target,
        preferSr: srActive,
        srPreset,
        srTargetHeight,
        skipPhonePrompt,
        resumeSec: 0,
      });
      if (isCancelled()) return;

      if (plan.status === "phone_offline_has_download") {
        setActionState(null);
        onNeedPhonePrompt(
          () => startAction(target, false, true),
          () => startAction(target, true, true)
        );
        return;
      }

      if (!plan.streamUrl) {
        setActionState(null);
        onToast(`No playable stream found for EP ${selectedEp} — pick another source or alias in 播放来源`);
        setSheetOpen(true);
        return;
      }

      if (srActive && !plan.srSessionId && plan.note) {
        onToast(plan.note);
      }

      setActionState({
        kind: target,
        step:
          target === "roku"
            ? "Step 3/3 · Waking Sharp TX-LJ222K & casting"
            : "Step 3/3 · Loading Danmaku & opening player",
        detail:
          target === "roku"
            ? `Sending ${plan.origin} (${plan.streamFormat.toUpperCase()}) stream to projector...`
            : `Fetched stream (${plan.origin}), fetching Danmaku comments...`,
      });

      const danmaku = await api.fetchDanmaku(detail.id, selectedEp).catch(() => []);
      if (isCancelled()) return;
      const epTitle = episodes.find((e) => e.sort === selectedEp)?.title || `Episode ${selectedEp}`;

      if (target === "self") {
        setActionState(null);
        const switchToEpisode = async (
          nextEp: number,
          srOverride?: {
            enabled: boolean;
            preset: AppConfig["srPreset"];
            targetHeight: AppConfig["srTargetHeight"];
          }
        ): Promise<ActivePlayerContext | null> => {
          const effEnabled = srOverride ? srOverride.enabled && pcOnline : srActive;
          const effPreset = srOverride ? srOverride.preset : srPreset;
          const effHeight = srOverride ? srOverride.targetHeight : srTargetHeight;
          const nextOnline = await resolveOnlineForEp(nextEp, () => {});
          const nextPlan = await api.planPlayback({
            subjectId: detail.id,
            episodeNumber: nextEp,
            onlineStreamUrl: nextOnline,
            target: "self",
            preferSr: effEnabled,
            srPreset: effPreset,
            srTargetHeight: effHeight,
            skipPhonePrompt: true,
            resumeSec: 0,
          });
          if (!nextPlan.streamUrl) return null;
          if (effEnabled && !nextPlan.srSessionId && nextPlan.note) {
            onToast(nextPlan.note);
          }
          const nextDmk = await api.fetchDanmaku(detail.id, nextEp).catch(() => []);
          const nextTitle =
            episodes.find((e) => e.sort === nextEp)?.title || `Episode ${nextEp}`;
          setSelectedEp(nextEp);
          return {
            subject: detail,
            episodeNumber: nextEp,
            episodeTitle: nextTitle,
            plan: nextPlan,
            onlineRawUrl: nextOnline,
            danmaku: nextDmk,
            resumeSec: 0,
            episodes: baseEpList,
            srPreset: effPreset,
            srTargetHeight: effHeight,
            onSelectEpisode: switchToEpisode,
          };
        };

        onOpenPlayer({
          subject: detail,
          episodeNumber: selectedEp,
          episodeTitle: epTitle,
          plan,
          onlineRawUrl: onlineUrl,
          danmaku,
          resumeSec: 0,
          episodes: baseEpList,
          srPreset,
          srTargetHeight,
          onSelectEpisode: switchToEpisode,
        });
        return;
      }

      const res = await api.castToRoku({
        subjectId: detail.id,
        episodeNumber: selectedEp,
        title: detail.title,
        episodeTitle: epTitle,
        streamUrl: plan.streamUrl,
        fallbackStreamUrl: plan.fallbackStreamUrl,
        streamFormat: plan.streamFormat,
        resumeSec: 0,
        danmakuId: 0,
        srSessionId: plan.srSessionId,
        srHost: plan.srHost,
        origin: plan.origin,
      });
      if (isCancelled()) return;
      setActionState(null);
      if (res.ok) {
        onToast(`${res.message} (${plan.origin})`);
      } else if (res.unreachable) {
        onProjectorUnreachable(
          res.message,
          () => startAction("roku", skipPhonePrompt, true),
          async () => {
            await api.discoverRoku();
            startAction("roku", skipPhonePrompt, true);
          },
          () => startAction("self", skipPhonePrompt, true)
        );
      } else {
        onToast(res.message);
      }
    } catch (err) {
      if (!isCancelled()) {
        setActionState(null);
        onToast(String(err));
      }
    }
  };

  const handleDownload = async () => {
    if (actionState) return;
    const token = ++cancelTokenRef.current;
    const isCancelled = () => cancelTokenRef.current !== token;
    setActionState({
      kind: "download",
      step: "Step 1/2 · Verifying downloadable stream",
      detail: `Checking sources for EP ${selectedEp}...`,
    });
    try {
      const onlineUrl = await resolveOnlineForEp(selectedEp, (msg) => {
        if (!isCancelled()) {
          setActionState({
            kind: "download",
            step: "Step 1/2 · Verifying downloadable stream",
            detail: msg,
          });
        }
      });
      if (isCancelled()) return;
      if (!onlineUrl) {
        setActionState(null);
        onToast(`No playable stream found for EP ${selectedEp} — check 播放来源`);
        setSheetOpen(true);
        return;
      }
      setActionState({
        kind: "download",
        step: "Step 2/2 · Queuing local download",
        detail: `${detail.title} EP ${selectedEp}`,
      });
      const epTitle = episodes.find((e) => e.sort === selectedEp)?.title || `EP ${selectedEp}`;
      await api.queueLocalDownload({
        subjectId: detail.id,
        animeTitle: detail.title,
        episodeNumber: selectedEp,
        episodeTitle: epTitle,
        streamUrl: onlineUrl,
      });
      await api.listAllDownloads().then(setDownloads).catch(() => {});
      onToast(`Queued download: ${detail.title} EP ${selectedEp}`);
    } catch (err) {
      onToast(String(err));
    } finally {
      if (!isCancelled()) setActionState(null);
    }
  };

  const handleToggleFav = async () => {
    const added = await api.toggleFavorite({
      subjectId: detail.id,
      title: detail.title,
      originalTitle: detail.originalTitle,
      poster: detail.poster,
      score: detail.score,
      summary: detail.summary,
      addedAt: new Date().toISOString(),
    });
    setIsFav(added);
  };

  const baseEpList =
    episodes.length > 0
      ? episodes
      : Array.from({ length: Math.max(detail.eps || 12, 1) }, (_, i) => ({
          id: i + 1,
          sort: i + 1,
          title: `EP ${i + 1}`,
          airdate: "",
          duration: "",
          desc: "",
        }));
  const epList = sortDesc ? [...baseEpList].reverse() : baseEpList;
  const CHUNK_SIZE = 24;
  const totalChunks = Math.ceil(epList.length / CHUNK_SIZE);
  const safeRangeIdx = Math.min(epRangeIdx, Math.max(0, totalChunks - 1));
  const pagedEpList =
    epList.length > CHUNK_SIZE
      ? epList.slice(safeRangeIdx * CHUNK_SIZE, (safeRangeIdx + 1) * CHUNK_SIZE)
      : epList;
  const matchedGroups = sourceGroups.filter((g) => g.items.length > 0);
  const totalMatchedTitles = sourceGroups.reduce((acc, g) => acc + g.items.length, 0);

  return (
    <div className="animate-kazumi-in space-y-6">
      {/* Atmospheric Blurred Banner Header (concentric corners + uniform 24px padding) */}
      <div
        data-ui-label="D01: HeroBanner"
        className="relative overflow-hidden rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5 md:p-6"
      >
        {detail.poster && (
          <>
            <img
              src={detail.poster}
              alt=""
              className="pointer-events-none absolute inset-0 h-full w-full scale-110 object-cover opacity-20 blur-2xl"
            />
            <div
              className="pointer-events-none absolute inset-0"
              style={{
                background:
                  "linear-gradient(to top, var(--m3-card) 0%, var(--m3-surface-glass) 55%, transparent 100%)",
              }}
            />
          </>
        )}

        <div className="relative z-10 space-y-5">
          <button
            data-ui-label="D02: BackPill"
            onClick={onBack}
            className="inline-flex h-9 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)] px-4 text-xs font-semibold text-[var(--m3-text)] transition hover:border-[var(--m3-accent)]"
          >
            <ArrowLeft className="h-3.5 w-3.5" /> Back
          </button>

          <div className="flex flex-col gap-5 sm:gap-6 md:flex-row">
            {detail.poster && (
              <div className="relative mx-auto aspect-[2/3] w-36 shrink-0 overflow-hidden rounded-xl shadow-2xl sm:w-44 md:mx-0">
                <img src={detail.poster} alt={detail.title} className="h-full w-full object-cover" />
                {detail.score && detail.score !== "0.0" && (
                  <span className="absolute bottom-2 left-2 inline-flex items-center gap-1 rounded-md bg-black/75 px-2 py-0.5 text-xs font-bold tabular-nums text-amber-300">
                    <Star className="h-3.5 w-3.5 fill-amber-400 text-amber-400" />
                    {detail.score}
                  </span>
                )}
              </div>
            )}

            <div className="min-w-0 flex-1 space-y-3">
              <div>
                <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)] md:text-3xl">
                  {detail.title}
                </h1>
                {detail.originalTitle && detail.originalTitle !== detail.title && (
                  <p className="mt-1 text-xs text-[var(--m3-muted)]">{detail.originalTitle}</p>
                )}
              </div>

              <div className="flex flex-wrap items-center gap-2 text-xs">
                {detail.date && (
                  <span className="rounded-full bg-[var(--m3-card-elev)] px-3 py-1 font-medium text-[var(--m3-text)]">
                    {detail.date}
                  </span>
                )}
                {detail.tags.map((tg) => (
                  <span
                    key={tg}
                    className="rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-3 py-1 text-[var(--m3-muted)]"
                  >
                    {tg}
                  </span>
                ))}
              </div>

              <p className="max-w-3xl text-sm leading-relaxed text-[var(--m3-muted)] line-clamp-4">
                {detail.summary}
              </p>

              <div data-ui-label="D03: ActionBar" className="flex flex-wrap items-center gap-2.5 pt-2">
                <button
                  disabled={Boolean(actionState)}
                  onClick={() => startAction("roku")}
                  className="inline-flex h-10 items-center gap-2 rounded-full bg-[var(--m3-accent)] px-5 text-sm font-semibold text-white shadow-md transition hover:opacity-90 disabled:cursor-wait disabled:opacity-65"
                >
                  {actionState?.kind === "roku" ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <Tv className="h-4 w-4" />
                  )}{" "}
                  {actionState?.kind === "roku"
                    ? "Connecting Projector..."
                    : `${dict.playOnProjector} · EP ${selectedEp}`}
                </button>
                <button
                  disabled={Boolean(actionState)}
                  onClick={() => startAction("self")}
                  className="inline-flex h-10 items-center gap-2 rounded-full bg-[var(--m3-pill-bg)] px-5 text-sm font-semibold text-[var(--m3-accent)] transition hover:opacity-90 disabled:cursor-wait disabled:opacity-65"
                >
                  {actionState?.kind === "self" ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <Play className="h-4 w-4 fill-current" />
                  )}{" "}
                  {actionState?.kind === "self" ? "Preparing Stream..." : dict.playHere}
                </button>
                <button
                  data-ui-label="D04: SourcePickerTrigger"
                  onClick={() => setSheetOpen(true)}
                  className="inline-flex h-10 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)] px-4 text-xs font-semibold text-[var(--m3-text)] hover:border-[var(--m3-accent)]"
                >
                  <Layers className="h-4 w-4 text-[var(--m3-accent)]" />
                  播放来源 ({sourceGroups.length} · {totalMatchedTitles})
                </button>
                <button
                  disabled={Boolean(actionState)}
                  onClick={handleDownload}
                  className="inline-flex h-10 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)] px-4 text-xs font-semibold text-[var(--m3-text)] hover:border-[var(--m3-accent)] disabled:cursor-wait disabled:opacity-65"
                >
                  {actionState?.kind === "download" ? (
                    <Loader2 className="h-4 w-4 animate-spin" />
                  ) : (
                    <Download className="h-4 w-4" />
                  )}{" "}
                  {actionState?.kind === "download" ? "Queuing..." : dict.downloadEp}
                </button>
                <button
                  onClick={handleToggleFav}
                  className={`inline-flex h-10 items-center gap-2 rounded-full px-4 text-xs font-semibold transition ${
                    isFav
                      ? "bg-pink text-white"
                      : "border border-[var(--m3-border)] bg-[var(--m3-card-elev)] text-[var(--m3-text)]"
                  }`}
                >
                  <Heart className={`h-4 w-4 ${isFav ? "fill-current" : ""}`} />
                  {isFav ? dict.favoriteRemove : dict.favoriteAdd}
                </button>
                <SuperResControl
                  enabled={usePcSr}
                  preset={srPreset}
                  targetHeight={srTargetHeight}
                  pcOnline={pcOnline}
                  onChange={(next) => {
                    setUsePcSr(next.enabled);
                    onSrConfigChange(next);
                  }}
                />
              </div>
              {actionState && (
                <div
                  role="status"
                  className="flex flex-wrap items-center justify-between gap-3 rounded-2xl border border-[var(--m3-accent)] bg-[var(--m3-accent-soft)] px-4 py-2.5 text-xs"
                >
                  <div className="flex items-center gap-2.5">
                    <Loader2 className="h-4 w-4 shrink-0 animate-spin text-[var(--m3-accent)]" />
                    <div>
                      <div className="font-bold text-[var(--m3-text)]">{actionState.step}</div>
                      <div className="text-[11px] text-[var(--m3-muted)]">{actionState.detail}</div>
                    </div>
                  </div>
                  <button
                    onClick={cancelAction}
                    className="rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-3 py-1 text-[11px] font-semibold text-[var(--m3-text)] hover:border-rose-400"
                  >
                    Cancel
                  </button>
                </div>
              )}
            </div>
          </div>
        </div>
      </div>

      {/* Kazumi Detail Sub-Tabs */}
      <div className="flex items-center gap-2 border-b border-[var(--m3-border)] pb-3">
        {(
          [
            { id: "episodes", label: `${dict.episodes} & ${dict.sourcesFound}` },
            { id: "characters", label: `Cast & CV (${characters.length})` },
            { id: "overview", label: "Overview" },
          ] as { id: DetailTab; label: string }[]
        ).map((tb) => (
          <button
            key={tb.id}
            onClick={() => setDetailTab(tb.id)}
            className={`rounded-full px-4 py-1.5 text-xs font-semibold transition ${
              detailTab === tb.id
                ? "bg-[var(--m3-accent)] text-white"
                : "bg-[var(--m3-card)] text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
            }`}
          >
            {tb.label}
          </button>
        ))}
      </div>

      {detailTab === "episodes" && (
        <div className="space-y-4">
          {/* Collapsible Matched Sources & Playback Lines */}
          <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)]/60 p-3 sm:p-4">
            <div className="flex flex-wrap items-center justify-between gap-2.5">
              <div className="flex min-w-0 flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={() => setSourcesExpanded((v) => !v)}
                  className="inline-flex items-center gap-1.5 rounded-full bg-[var(--m3-card-elev)] px-3 py-1.5 text-xs font-bold uppercase tracking-wider text-[var(--m3-text)] hover:border hover:border-[var(--m3-accent)]"
                >
                  {sourcesExpanded ? (
                    <ChevronDown className="h-3.5 w-3.5 text-[var(--m3-accent)]" />
                  ) : (
                    <ChevronRight className="h-3.5 w-3.5 text-[var(--m3-accent)]" />
                  )}
                  {dict.sourcesFound}{" "}
                  {searchingSources
                    ? "(...)"
                    : `(${matchedGroups.length} · ${totalMatchedTitles})`}
                </button>
                {selectedMatch && (
                  <span className="max-w-full truncate rounded-full bg-emerald-500/15 px-2.5 py-0.5 text-[11px] font-semibold text-emerald-300">
                    Active: {selectedMatch.sourceName} · {selectedMatch.animeTitle}
                    {roads[activeRoadIdx]?.roadName ? ` · ${roads[activeRoadIdx].roadName}` : ""}
                  </span>
                )}
                <button
                  onClick={() => setSheetOpen(true)}
                  className="inline-flex h-7 items-center gap-1 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-3 text-[11px] font-semibold text-[var(--m3-accent)] hover:border-[var(--m3-accent)]"
                >
                  播放来源 ({sourceGroups.length})
                </button>
              </div>
              <form
                onSubmit={(e) => {
                  e.preventDefault();
                  if (aliasKeyword.trim()) runSourceLookup(aliasKeyword.trim());
                }}
                className="flex w-full items-center gap-2 sm:w-auto"
              >
                <div className="relative flex-1 sm:flex-initial">
                  <Search className="absolute left-3 top-2.5 h-3.5 w-3.5 text-[var(--m3-muted)]" />
                  <input
                    value={aliasKeyword}
                    onChange={(e) => setAliasKeyword(e.target.value)}
                    placeholder="Source search alias..."
                    className="h-8 w-full rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] pl-8 pr-3 text-xs text-[var(--m3-text)] outline-none focus:border-[var(--m3-accent)] sm:w-52"
                  />
                </div>
                <button
                  type="submit"
                  className="inline-flex h-8 shrink-0 items-center gap-1.5 rounded-full bg-[var(--m3-card-elev)] px-3.5 text-xs font-semibold text-[var(--m3-text)] hover:opacity-90"
                >
                  <RefreshCw className={`h-3 w-3 ${searchingSources ? "animate-spin" : ""}`} />
                  Re-search
                </button>
              </form>
            </div>

            {sourcesExpanded && (
              <div className="mt-3">
                {matchedGroups.length === 0 ? (
                  <div className="rounded-xl border border-[var(--m3-border)] bg-[var(--m3-surface)] p-4 text-xs text-[var(--m3-muted)]">
                    {searchingSources
                      ? "Searching ANi, girigiri, xifan, Kazumi rules, and configured sources..."
                      : dict.noSourcesMatch}
                  </div>
                ) : (
                  <div className="space-y-2.5">
                    {matchedGroups.map((g) => (
                      <div
                        key={g.sourceId}
                        className="space-y-2 rounded-xl border border-[var(--m3-border)] bg-[var(--m3-surface)] p-3"
                      >
                        <div className="flex flex-wrap items-center justify-between gap-2">
                          <div className="flex items-center gap-2">
                            <span className="text-sm font-bold text-[var(--m3-text)]">{g.sourceName}</span>
                            <span className="rounded-full bg-[var(--m3-card-elev)] px-2 py-0.5 text-[10px] text-[var(--m3-muted)]">
                              {g.sourceKind}
                            </span>
                          </div>
                          <span className="rounded-full bg-emerald-500/15 px-2.5 py-0.5 text-[11px] font-semibold text-emerald-300">
                            {g.items.length} titles
                          </span>
                        </div>

                        <div className="space-y-2">
                          {g.items.map((it) => {
                            const isMatchedTitle =
                              selectedMatch?.sourceName === g.sourceName &&
                              selectedMatch?.animeRef === it.animeRef;
                            return (
                              <div
                                key={`${it.animeTitle}-${it.animeRef}`}
                                className={`flex flex-wrap items-center justify-between gap-2 rounded-xl border px-3 py-2 ${
                                  isMatchedTitle
                                    ? "border-[var(--m3-accent)] bg-[var(--m3-accent-soft)]"
                                    : "border-[var(--m3-border)] bg-[var(--m3-card)]"
                                }`}
                              >
                                <span className="text-xs font-semibold text-[var(--m3-text)]">
                                  {it.animeTitle}
                                </span>
                                <div className="flex flex-wrap gap-1.5">
                                  {it.roads.map((r, rIdx) => {
                                    const isActivePill = isMatchedTitle && activeRoadIdx === rIdx;
                                    return (
                                      <button
                                        key={`${r.sourceId}-${r.roadName}-${rIdx}`}
                                        onClick={() => {
                                          setSelectedMatch({
                                            sourceName: g.sourceName,
                                            animeTitle: it.animeTitle,
                                            animeRef: it.animeRef,
                                          });
                                          setRoads(it.roads);
                                          setActiveRoadIdx(rIdx);
                                        }}
                                        className={`rounded-full px-3 py-1 text-xs font-semibold transition ${
                                          isActivePill
                                            ? "bg-[var(--m3-accent)] text-white shadow-sm"
                                            : "border border-[var(--m3-border)] bg-[var(--m3-card-elev)] text-[var(--m3-muted)] hover:border-[var(--m3-accent)] hover:text-[var(--m3-text)]"
                                        }`}
                                      >
                                        {r.roadName} ({r.episodes.length})
                                      </button>
                                    );
                                  })}
                                </div>
                              </div>
                            );
                          })}
                        </div>
                      </div>
                    ))}
                  </div>
                )}
              </div>
            )}
          </div>

          {/* Collapsible Episodes Grid with Sort Toggle */}
          <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)]/60 p-3 sm:p-4">
            <div className="flex flex-wrap items-center justify-between gap-2">
              <div className="flex flex-wrap items-center gap-2">
                <button
                  type="button"
                  onClick={() => setEpisodesExpanded((v) => !v)}
                  className="inline-flex items-center gap-1.5 rounded-full bg-[var(--m3-card-elev)] px-3 py-1.5 text-xs font-bold uppercase tracking-wider text-[var(--m3-text)]"
                >
                  {episodesExpanded ? (
                    <ChevronDown className="h-3.5 w-3.5 text-[var(--m3-accent)]" />
                  ) : (
                    <ChevronRight className="h-3.5 w-3.5 text-[var(--m3-accent)]" />
                  )}
                  {dict.episodes} ({epList.length})
                </button>
                <span className="rounded-full bg-[var(--m3-accent-soft)] px-2.5 py-0.5 text-[11px] font-semibold text-[var(--m3-accent)]">
                  Selected: EP {selectedEp}
                </span>
              </div>
              <button
                onClick={() => setSortDesc((v) => !v)}
                className="inline-flex h-8 items-center gap-1.5 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-xs font-semibold text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
              >
                <ArrowDownUp className="h-3.5 w-3.5" />
                {sortDesc ? "N → 1" : "1 → N"}
              </button>
            </div>

            {episodesExpanded && (
              <div className="mt-3 space-y-3">
                {totalChunks > 1 && (
                  <div data-ui-label="E01: EpisodeRangeStrip" className="flex flex-wrap gap-2">
                    {Array.from({ length: totalChunks }).map((_, idx) => {
                      const firstEp = epList[idx * CHUNK_SIZE]?.sort ?? idx * CHUNK_SIZE + 1;
                      const lastIdx = Math.min((idx + 1) * CHUNK_SIZE - 1, epList.length - 1);
                      const lastEp = epList[lastIdx]?.sort ?? lastIdx + 1;
                      return (
                        <button
                          key={idx}
                          onClick={() => setEpRangeIdx(idx)}
                          className={`rounded-full px-3.5 py-1 text-xs font-semibold transition ${
                            safeRangeIdx === idx
                              ? "bg-[var(--m3-accent)] text-white"
                              : "border border-[var(--m3-border)] bg-[var(--m3-surface)] text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
                          }`}
                        >
                          {firstEp}–{lastEp}
                        </button>
                      );
                    })}
                  </div>
                )}

                <div
                  data-ui-label="E02: EpisodeGrid"
                  className="grid grid-cols-2 gap-2.5 sm:grid-cols-4 md:grid-cols-6 lg:grid-cols-8"
                >
                  {pagedEpList.map((ep) => {
                    const dl = downloads.find(
                      (d) =>
                        d.subjectId === detail.id &&
                        d.episodeNumber === ep.sort &&
                        d.status === "completed"
                    );
                    const selected = selectedEp === ep.sort;
                    return (
                      <button
                        key={ep.sort}
                        onClick={() => setSelectedEp(ep.sort)}
                        className={`flex flex-col rounded-xl border p-2.5 text-left transition ${
                          selected
                            ? "border-[var(--m3-accent)] bg-[var(--m3-accent-soft)] text-[var(--m3-text)] shadow-sm"
                            : "border-[var(--m3-border)] bg-[var(--m3-surface)] text-[var(--m3-muted)] hover:border-[var(--m3-accent)] hover:text-[var(--m3-text)]"
                        }`}
                      >
                        <div className="flex items-center justify-between text-xs font-bold">
                          <span className="tabular-nums">EP {ep.sort}</span>
                          {dl && (
                            <span className="rounded-md bg-emerald-500/20 px-1.5 py-0.5 text-[10px] font-bold text-emerald-400">
                              {dl.deviceRole.toUpperCase()}
                            </span>
                          )}
                        </div>
                        <div className="mt-1 truncate text-[11px] opacity-80">{ep.title}</div>
                      </button>
                    );
                  })}
                </div>
              </div>
            )}
          </div>
        </div>
      )}

      {detailTab === "characters" && (
        <div className="grid grid-cols-1 gap-3 sm:grid-cols-2 md:grid-cols-3 lg:grid-cols-4">
          {characters.length === 0 ? (
            <div className="col-span-full rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-6 text-center text-xs text-[var(--m3-muted)]">
              No character data from Bangumi.
            </div>
          ) : (
            characters.map((c) => (
              <div
                key={c.id}
                className="flex items-center gap-3 rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-3"
              >
                {c.image ? (
                  <img src={c.image} alt={c.name} className="h-14 w-14 shrink-0 rounded-xl object-cover" />
                ) : (
                  <div className="h-14 w-14 shrink-0 rounded-xl bg-[var(--m3-card-elev)]" />
                )}
                <div className="min-w-0 flex-1">
                  <div className="truncate text-sm font-bold text-[var(--m3-text)]">{c.name}</div>
                  <div className="text-[11px] text-[var(--m3-accent)]">{c.relation}</div>
                  {c.actors.length > 0 && (
                    <div className="truncate text-[11px] text-[var(--m3-muted)]">
                      CV: {c.actors.join(", ")}
                    </div>
                  )}
                </div>
              </div>
            ))
          )}
        </div>
      )}

      {detailTab === "overview" && (
        <div className="space-y-3 rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-6 text-sm leading-relaxed text-[var(--m3-text)]">
          <div className="text-xs text-[var(--m3-muted)]">
            Bangumi ID: {detail.id} · Original: {detail.originalTitle} · Air Date: {detail.date || "N/A"}
          </div>
          <p className="whitespace-pre-line">{detail.summary || "No synopsis available."}</p>
        </div>
      )}

      <SourcePickerSheet
        open={sheetOpen}
        keyword={aliasKeyword}
        groups={sourceGroups}
        loading={searchingSources}
        selectedMatch={selectedMatch}
        onClose={() => setSheetOpen(false)}
        onSearchAll={(kw) => {
          setAliasKeyword(kw);
          runSourceLookup(kw);
        }}
        onRetrySource={retrySingleSource}
        onSelectMatch={(sourceName: string, item: SourceMatchedTitle, pickedRoads: SourceSearchRoad[]) => {
          setSelectedMatch({
            sourceName,
            animeTitle: item.animeTitle,
            animeRef: item.animeRef,
          });
          setRoads(pickedRoads);
          setActiveRoadIdx(0);
          onToast(`Locked source: ${sourceName} · ${item.animeTitle}`);
        }}
      />

      {actionState && (
        <div
          role="status"
          className="fixed bottom-6 right-6 z-40 flex max-w-sm items-center gap-3 rounded-2xl border border-[var(--m3-accent)] bg-[var(--m3-card-elev)] px-4 py-3 text-xs shadow-2xl"
        >
          <Loader2 className="h-4 w-4 shrink-0 animate-spin text-[var(--m3-accent)]" />
          <div className="min-w-0 flex-1">
            <div className="truncate font-bold text-[var(--m3-text)]">{actionState.step}</div>
            <div className="truncate text-[11px] text-[var(--m3-muted)]">{actionState.detail}</div>
          </div>
          <button
            onClick={cancelAction}
            className="shrink-0 rounded-full bg-[var(--m3-card)] px-2.5 py-1 text-[11px] font-semibold text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
          >
            Cancel
          </button>
        </div>
      )}
    </div>
  );
}
