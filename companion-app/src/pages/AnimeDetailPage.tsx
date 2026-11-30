import { useEffect, useState } from "react";
import { ArrowLeft, Download, Heart, Play, Sparkles, Tv } from "lucide-react";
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
    lanInfo && (!lanInfo.isAndroid ? lanInfo.srCapabilities.ffmpegAvailable : lanInfo.peers.some((p) => p.online && p.role === "pc" && p.superRes))
  );

  const resolveOnlineForEp = async (epNum: number): Promise<string> => {
    const road = roads[activeRoadIdx];
    if (road) {
      const link = road.episodes.find((e) => e.episodeNumber === epNum) || road.episodes[epNum - 1];
      if (link) {
        try {
          return await api.resolveStreamUrl(road.sourceId, link.rawRef);
        } catch {
          // Try fallback across remaining roads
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
      const epTitle =
        episodes.find((e) => e.sort === selectedEp)?.title || `Episode ${selectedEp}`;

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
    <div className="space-y-6">
      <button
        onClick={onBack}
        className="inline-flex items-center gap-2 rounded-xl bg-[#161b26] px-3.5 py-2 text-sm text-slate-200 hover:bg-slate-800"
      >
        <ArrowLeft className="h-4 w-4" /> Back
      </button>

      <div className="flex flex-col gap-6 rounded-2xl border border-slate-800 bg-[#161b26] p-5 md:flex-row">
        {detail.poster && (
          <img
            src={detail.poster}
            alt={detail.title}
            className="h-64 w-44 shrink-0 rounded-xl object-cover shadow-lg"
          />
        )}
        <div className="flex-1 space-y-3">
          <h1 className="text-2xl font-bold text-white">{detail.title}</h1>
          <div className="flex flex-wrap items-center gap-2 text-xs text-slate-300">
            {detail.score && <span className="rounded bg-amber-500/20 px-2 py-0.5 text-amber-300">★ {detail.score}</span>}
            {detail.date && <span>{detail.date}</span>}
            {detail.tags.map((tg) => (
              <span key={tg} className="rounded-full bg-slate-800 px-2.5 py-0.5 text-slate-300">
                {tg}
              </span>
            ))}
          </div>
          <p className="text-sm leading-relaxed text-slate-300 line-clamp-4">{detail.summary}</p>

          <div className="flex flex-wrap items-center gap-2.5 pt-2">
            <button
              onClick={() => startAction("roku")}
              className="inline-flex items-center gap-2 rounded-xl bg-accent px-4 py-2.5 text-sm font-semibold text-white hover:opacity-90"
            >
              <Tv className="h-4 w-4" /> {dict.playOnProjector} (EP {selectedEp})
            </button>
            <button
              onClick={() => startAction("self")}
              className="inline-flex items-center gap-2 rounded-xl bg-slate-800 px-4 py-2.5 text-sm font-semibold text-white hover:bg-slate-700"
            >
              <Play className="h-4 w-4" /> {dict.playHere}
            </button>
            <button
              onClick={handleDownload}
              className="inline-flex items-center gap-2 rounded-xl bg-slate-800 px-3.5 py-2.5 text-sm text-slate-200 hover:bg-slate-700"
            >
              <Download className="h-4 w-4" /> {dict.downloadEp}
            </button>
            <button
              onClick={handleToggleFav}
              className={`inline-flex items-center gap-2 rounded-xl px-3.5 py-2.5 text-sm ${
                isFav ? "bg-pink text-white" : "bg-slate-800 text-slate-200"
              }`}
            >
              <Heart className="h-4 w-4" /> {isFav ? dict.favoriteRemove : dict.favoriteAdd}
            </button>
            <label
              className={`inline-flex cursor-pointer items-center gap-2 rounded-xl border px-3 py-2 text-xs font-semibold ${
                pcOnline
                  ? "border-accent/60 bg-accent/10 text-accent"
                  : "border-slate-700 bg-slate-900 text-slate-500"
              }`}
            >
              <input
                type="checkbox"
                checked={usePcSr && pcOnline}
                disabled={!pcOnline}
                onChange={(e) => setUsePcSr(e.target.checked)}
              />
              <Sparkles className="h-3.5 w-3.5" />
              {dict.usePcSr} {!pcOnline ? `(${dict.pcOffline})` : ""}
            </label>
          </div>
          {busyMsg && <div className="text-xs font-medium text-accent">{busyMsg}</div>}
        </div>
      </div>

      {/* Matched Sources */}
      <div className="space-y-2">
        <h3 className="text-sm font-bold uppercase tracking-wider text-slate-400">
          {dict.sourcesFound}
        </h3>
        {roads.length === 0 ? (
          <div className="rounded-xl border border-slate-800 bg-[#161b26] p-3 text-xs text-slate-400">
            {dict.noSourcesMatch}
          </div>
        ) : (
          <div className="flex flex-wrap gap-2">
            {roads.map((r, i) => (
              <button
                key={`${r.sourceId}-${r.roadName}-${i}`}
                onClick={() => setActiveRoadIdx(i)}
                className={`rounded-xl px-3.5 py-1.5 text-xs font-semibold ${
                  activeRoadIdx === i
                    ? "bg-accent text-white"
                    : "bg-[#161b26] text-slate-300 hover:bg-slate-800"
                }`}
              >
                {r.sourceName} · {r.roadName} ({r.episodes.length})
              </button>
            ))}
          </div>
        )}
      </div>

      {/* Episodes Grid */}
      <div className="space-y-2">
        <h3 className="text-sm font-bold uppercase tracking-wider text-slate-400">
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
                className={`flex flex-col rounded-xl border p-2.5 text-left transition ${
                  selected
                    ? "border-accent bg-accent/15 text-white"
                    : "border-slate-800 bg-[#161b26] text-slate-300 hover:border-slate-600"
                }`}
              >
                <div className="flex items-center justify-between text-xs font-bold">
                  <span>EP {ep.sort}</span>
                  {dl && (
                    <span className="rounded bg-emerald-500/20 px-1.5 py-0.5 text-[10px] text-emerald-300">
                      {dl.deviceRole.toUpperCase()}
                    </span>
                  )}
                </div>
                <div className="mt-1 truncate text-xs text-slate-400">{ep.title}</div>
              </button>
            );
          })}
        </div>
      </div>
    </div>
  );
}
