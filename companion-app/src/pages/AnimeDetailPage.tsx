import { useEffect, useState } from "react";
import { ArrowLeft, Download, Heart, Play, Sparkles, Star, Tv } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type {
  ActivePlayerContext,
  AnimeEpisode,
  AnimeSubject,
  DownloadRecord,
  LanInfo,
  SourceSearchRoad,
} from "../types";

interface Props {
  subject: AnimeSubject;
  dict: I18nDict;
  lanInfo: LanInfo | null;
  srDefault: boolean;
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

export function AnimeDetailPage({
  subject,
  dict,
  lanInfo,
  srDefault,
  onBack,
  onOpenPlayer,
  onNeedPhonePrompt,
  onProjectorUnreachable,
  onToast,
}: Props) {
  const [detail, setDetail] = useState<AnimeSubject>(subject);
  const [episodes, setEpisodes] = useState<AnimeEpisode[]>([]);
  const [roads, setRoads] = useState<SourceSearchRoad[]>([]);
  const [activeRoadIdx, setActiveRoadIdx] = useState(0);
  const [selectedEp, setSelectedEp] = useState(1);
  const [usePcSr, setUsePcSr] = useState(srDefault);
  const [isFav, setIsFav] = useState(false);
  const [downloads, setDownloads] = useState<DownloadRecord[]>([]);
  const [busyMsg, setBusyMsg] = useState("");

  useEffect(() => {
    api
      .fetchSubjectDetail(subject.id)
      .then(([s, eps]) => {
        setDetail(s);
        setEpisodes(eps);
      })
      .catch(() => {});

    api
      .searchSourcesForAnime(subject.title)
      .then((found) => {
        if (found.length === 0 && subject.originalTitle && subject.originalTitle !== subject.title) {
          return api.searchSourcesForAnime(subject.originalTitle);
        }
        return found;
      })
      .then(setRoads)
      .catch(() => {});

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

  const resolveOnlineForEp = async (epNum: number): Promise<string> => {
    const road = roads[activeRoadIdx];
    if (road) {
      const link = road.episodes.find((e) => e.episodeNumber === epNum) || road.episodes[epNum - 1];
      if (link) {
        try {
          return await api.resolveStreamUrl(road.sourceId, link.rawRef);
        } catch {
          // fallback
        }
      }
    }
    for (const r of roads) {
      const link = r.episodes.find((e) => e.episodeNumber === epNum) || r.episodes[epNum - 1];
      if (link) {
        try {
          return await api.resolveStreamUrl(r.sourceId, link.rawRef);
        } catch {
          continue;
        }
      }
    }
    return "";
  };

  const startAction = async (target: "self" | "roku", skipPhonePrompt = false) => {
    setBusyMsg(target === "roku" ? dict.wakingProjector : dict.resolvingStream);
    try {
      const onlineUrl = await resolveOnlineForEp(selectedEp);
      const plan = await api.planPlayback({
        subjectId: detail.id,
        episodeNumber: selectedEp,
        onlineStreamUrl: onlineUrl,
        target,
        preferSr: usePcSr && pcOnline,
        skipPhonePrompt,
        resumeSec: 0,
      });

      if (plan.status === "phone_offline_has_download") {
        setBusyMsg("");
        onNeedPhonePrompt(
          () => startAction(target, false),
          () => startAction(target, true)
        );
        return;
      }

      const danmaku = await api.fetchDanmaku(detail.id, selectedEp).catch(() => []);
      const epTitle = episodes.find((e) => e.sort === selectedEp)?.title || `Episode ${selectedEp}`;

      if (target === "self") {
        setBusyMsg("");
        onOpenPlayer({
          subject: detail,
          episodeNumber: selectedEp,
          episodeTitle: epTitle,
          plan,
          onlineRawUrl: onlineUrl,
          danmaku,
          resumeSec: 0,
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
      setBusyMsg("");
      if (res.ok) {
        onToast(`${res.message} (${plan.origin})`);
      } else if (res.unreachable) {
        onProjectorUnreachable(
          res.message,
          () => startAction("roku", skipPhonePrompt),
          async () => {
            await api.discoverRoku();
            startAction("roku", skipPhonePrompt);
          },
          () => startAction("self", skipPhonePrompt)
        );
      } else {
        onToast(res.message);
      }
    } catch (err) {
      setBusyMsg("");
      onToast(String(err));
    }
  };

  const handleDownload = async () => {
    const onlineUrl = await resolveOnlineForEp(selectedEp);
    if (!onlineUrl) {
      onToast(dict.noSourcesMatch);
      return;
    }
    const epTitle = episodes.find((e) => e.sort === selectedEp)?.title || `EP ${selectedEp}`;
    await api.queueLocalDownload({
      subjectId: detail.id,
      animeTitle: detail.title,
      episodeNumber: selectedEp,
      episodeTitle: epTitle,
      streamUrl: onlineUrl,
    });
    onToast(`Queued download: ${detail.title} EP ${selectedEp}`);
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

  const epList =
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

  return (
    <div className="animate-kazumi-in space-y-6 pb-8">
      {/* Atmospheric Blurred Banner Header */}
      <div className="relative overflow-hidden rounded-3xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-5 md:p-7">
        {detail.poster && (
          <>
            <img
              src={detail.poster}
              alt=""
              className="pointer-events-none absolute inset-0 h-full w-full scale-110 object-cover opacity-25 blur-2xl"
            />
            <div className="pointer-events-none absolute inset-0 bg-gradient-to-t from-[var(--m3-card)] via-[var(--m3-card)]/75 to-transparent" />
          </>
        )}

        <div className="relative z-10 space-y-5">
          <button
            onClick={onBack}
            className="inline-flex h-9 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)]/80 px-4 text-xs font-semibold text-[var(--m3-text)] backdrop-blur-md transition hover:border-[var(--m3-accent)]"
          >
            <ArrowLeft className="h-3.5 w-3.5" /> Back
          </button>

          <div className="flex flex-col gap-6 md:flex-row">
            {detail.poster && (
              <div className="relative aspect-[2/3] w-44 shrink-0 overflow-hidden rounded-2xl shadow-2xl">
                <img src={detail.poster} alt={detail.title} className="h-full w-full object-cover" />
                {detail.score && detail.score !== "0.0" && (
                  <span className="absolute bottom-2.5 left-2.5 inline-flex items-center gap-1 rounded-lg bg-black/70 px-2 py-0.5 text-xs font-bold tabular-nums text-amber-300 backdrop-blur-sm">
                    <Star className="h-3.5 w-3.5 fill-amber-400 text-amber-400" />
                    {detail.score}
                  </span>
                )}
              </div>
            )}

            <div className="flex-1 space-y-3">
              <div>
                <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)] md:text-3xl">
                  {detail.title}
                </h1>
                {detail.originalTitle && detail.originalTitle !== detail.title && (
                  <p className="mt-0.5 text-xs text-[var(--m3-muted)]">{detail.originalTitle}</p>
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
                    className="rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)]/70 px-3 py-1 text-[var(--m3-muted)]"
                  >
                    {tg}
                  </span>
                ))}
              </div>

              <p className="max-w-3xl text-sm leading-relaxed text-[var(--m3-muted)] line-clamp-4">
                {detail.summary}
              </p>

              <div className="flex flex-wrap items-center gap-2.5 pt-2">
                <button
                  onClick={() => startAction("roku")}
                  className="inline-flex h-10 items-center gap-2 rounded-full bg-[var(--m3-accent)] px-5 text-sm font-semibold text-white shadow-md transition hover:opacity-90"
                >
                  <Tv className="h-4 w-4" /> {dict.playOnProjector} · EP {selectedEp}
                </button>
                <button
                  onClick={() => startAction("self")}
                  className="inline-flex h-10 items-center gap-2 rounded-full bg-[var(--m3-pill-bg)] px-5 text-sm font-semibold text-[var(--m3-accent)] transition hover:opacity-90"
                >
                  <Play className="h-4 w-4 fill-current" /> {dict.playHere}
                </button>
                <button
                  onClick={handleDownload}
                  className="inline-flex h-10 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)] px-4 text-xs font-semibold text-[var(--m3-text)] hover:border-[var(--m3-accent)]"
                >
                  <Download className="h-4 w-4" /> {dict.downloadEp}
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
                <label
                  className={`inline-flex h-10 cursor-pointer items-center gap-2 rounded-full border px-4 text-xs font-semibold transition ${
                    pcOnline
                      ? "border-[var(--m3-accent)]/50 bg-[var(--m3-accent-soft)] text-[var(--m3-accent)]"
                      : "border-[var(--m3-border)] bg-[var(--m3-card-elev)] text-[var(--m3-muted)]"
                  }`}
                >
                  <input
                    type="checkbox"
                    checked={usePcSr && pcOnline}
                    disabled={!pcOnline}
                    onChange={(e) => setUsePcSr(e.target.checked)}
                    className="accent-[var(--m3-accent)]"
                  />
                  <Sparkles className="h-3.5 w-3.5" />
                  {dict.usePcSr} {!pcOnline ? `(${dict.pcOffline})` : ""}
                </label>
              </div>
              {busyMsg && <div className="text-xs font-semibold text-[var(--m3-accent)]">{busyMsg}</div>}
            </div>
          </div>
        </div>
      </div>

      {/* Matched Sources */}
      <div className="space-y-2.5">
        <h3 className="text-xs font-bold uppercase tracking-wider text-[var(--m3-muted)]">
          {dict.sourcesFound}
        </h3>
        {roads.length === 0 ? (
          <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-4 text-xs text-[var(--m3-muted)]">
            {dict.noSourcesMatch}
          </div>
        ) : (
          <div className="flex flex-wrap gap-2">
            {roads.map((r, i) => (
              <button
                key={`${r.sourceId}-${r.roadName}-${i}`}
                onClick={() => setActiveRoadIdx(i)}
                className={`rounded-full px-4 py-1.5 text-xs font-semibold transition ${
                  activeRoadIdx === i
                    ? "bg-[var(--m3-accent)] text-white"
                    : "border border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
                }`}
              >
                {r.sourceName} · {r.roadName} ({r.episodes.length})
              </button>
            ))}
          </div>
        )}
      </div>

      {/* Episodes Grid */}
      <div className="space-y-2.5">
        <h3 className="text-xs font-bold uppercase tracking-wider text-[var(--m3-muted)]">
          {dict.episodes}
        </h3>
        <div className="grid grid-cols-2 gap-2.5 sm:grid-cols-4 md:grid-cols-6 lg:grid-cols-8">
          {epList.map((ep) => {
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
                className={`flex flex-col rounded-2xl border p-3 text-left transition ${
                  selected
                    ? "border-[var(--m3-accent)] bg-[var(--m3-accent-soft)] text-[var(--m3-text)] shadow-sm"
                    : "border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] hover:border-[var(--m3-accent)]/40 hover:text-[var(--m3-text)]"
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
    </div>
  );
}
