import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject, HistoryItem } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
}

export function HistoryPage({ dict, onSelectAnime }: Props) {
  const [items, setItems] = useState<HistoryItem[]>([]);

  useEffect(() => {
    api.listHistory().then(setItems).catch(() => {});
  }, []);

  const fmtTime = (sec: number) => {
    const m = Math.floor(sec / 60);
    const s = sec % 60;
    return `${String(m).padStart(2, "0")}:${String(s).padStart(2, "0")}`;
  };

  return (
    <div className="space-y-4">
      <h2 className="text-xl font-bold text-white">{dict.navHistory}</h2>
      {items.length === 0 ? (
        <div className="rounded-xl border border-slate-800 bg-[#161b26] p-6 text-sm text-slate-400">
          No watch history yet.
        </div>
      ) : (
        <div className="grid grid-cols-1 gap-3 md:grid-cols-2 lg:grid-cols-3">
          {items.map((h) => (
            <button
              key={`${h.subjectId}-${h.episodeNumber}`}
              onClick={() =>
                onSelectAnime({
                  id: h.subjectId,
                  title: h.title,
                  originalTitle: h.title,
                  poster: h.poster,
                  score: "",
                  summary: "",
                  date: "",
                  eps: 0,
                  tags: [],
                })
              }
              className="flex items-center gap-3 rounded-2xl border border-slate-800 bg-[#161b26] p-3 text-left hover:border-accent"
            >
              {h.poster && (
                <img src={h.poster} alt={h.title} className="h-20 w-14 rounded-lg object-cover" />
              )}
              <div className="min-w-0 flex-1">
                <div className="truncate text-sm font-bold text-white">{h.title}</div>
                <div className="mt-1 text-xs text-accent">
                  EP {h.episodeNumber} · {h.episodeTitle}
                </div>
                <div className="mt-1 text-xs text-slate-400">
                  {fmtTime(h.positionSec)} / {fmtTime(h.durationSec)}
                </div>
              </div>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
