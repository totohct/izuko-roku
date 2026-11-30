import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import { AnimeCard } from "../components/AnimeCard";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject, FavoriteItem } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
}

export function CollectPage({ dict, onSelectAnime }: Props) {
  const [items, setItems] = useState<FavoriteItem[]>([]);

  useEffect(() => {
    api.listFavorites().then(setItems).catch(() => {});
  }, []);

  return (
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navCollect}</h1>
      </div>

      <div className="space-y-5 p-4 pb-24 md:p-6">
        {items.length === 0 ? (
          <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-8 text-center text-sm text-[var(--m3-muted)]">
            No collected anime yet.
          </div>
        ) : (
          <div className="kazumi-grid">
            {items.map((fav) => {
              const sub: AnimeSubject = {
                id: fav.subjectId,
                title: fav.title,
                originalTitle: fav.originalTitle,
                poster: fav.poster,
                score: fav.score,
                summary: fav.summary,
                date: "",
                eps: 0,
                tags: [],
              };
              return <AnimeCard key={fav.subjectId} item={sub} onClick={() => onSelectAnime(sub)} />;
            })}
          </div>
        )}
      </div>
    </div>
  );
}
