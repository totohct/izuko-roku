import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import { AnimeCard } from "../components/AnimeCard";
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
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navHistory}</h1>
      </div>

      <div className="space-y-5 p-4 pb-24 md:p-6">
        {items.length === 0 ? (
          <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-8 text-center text-sm text-[var(--m3-muted)]">
            No watch history yet.
          </div>
        ) : (
          <div className="kazumi-grid">
            {items.map((h) => {
              const sub: AnimeSubject = {
                id: h.subjectId,
                title: h.title,
                originalTitle: h.title,
                poster: h.poster,
                score: "",
                summary: "",
                date: "",
                eps: 0,
                tags: [],
              };
              const ratio = h.durationSec > 0 ? h.positionSec / h.durationSec : 0.08;
              return (
                <AnimeCard
                  key={`${h.subjectId}-${h.episodeNumber}`}
                  item={sub}
                  bottomBadge={`EP ${h.episodeNumber} · ${fmtTime(h.positionSec)}`}
                  progressRatio={ratio}
                  onClick={() => onSelectAnime(sub)}
                />
              );
            })}
          </div>
        )}
      </div>
    </div>
  );
}
