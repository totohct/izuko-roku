import { useEffect, useState } from "react";
import { api } from "../api/tauri";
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
    <div className="space-y-4">
      <h2 className="text-xl font-bold text-white">{dict.navCollect}</h2>
      {items.length === 0 ? (
        <div className="rounded-xl border border-slate-800 bg-[#161b26] p-6 text-sm text-slate-400">
          No collected anime yet.
        </div>
      ) : (
        <div className="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
          {items.map((fav) => (
            <button
              key={fav.subjectId}
              onClick={() =>
                onSelectAnime({
                  id: fav.subjectId,
                  title: fav.title,
                  originalTitle: fav.originalTitle,
                  poster: fav.poster,
                  score: fav.score,
                  summary: fav.summary,
                  date: "",
                  eps: 0,
                  tags: [],
                })
              }
              className="flex flex-col overflow-hidden rounded-2xl border border-slate-800 bg-[#161b26] text-left hover:border-accent"
            >
              <div className="aspect-[3/4] w-full bg-slate-900">
                {fav.poster && <img src={fav.poster} alt={fav.title} className="h-full w-full object-cover" />}
              </div>
              <div className="p-2.5 text-sm font-semibold text-slate-100 line-clamp-2">{fav.title}</div>
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
