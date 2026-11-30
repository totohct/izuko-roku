import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
}

export function PopularPage({ dict, onSelectAnime }: Props) {
  const [items, setItems] = useState<AnimeSubject[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  useEffect(() => {
    setLoading(true);
    api
      .fetchTrending()
      .then((res) => {
        setItems(res);
        setError("");
      })
      .catch((e) => setError(String(e)))
      .finally(() => setLoading(false));
  }, []);

  return (
    <div className="space-y-4">
      <div className="flex items-center justify-between">
        <h2 className="text-xl font-bold text-white">{dict.navPopular}</h2>
        <span className="text-xs text-slate-400">Bangumi Direct API</span>
      </div>

      {loading && <div className="text-sm text-slate-400">Loading...</div>}
      {error && (
        <div className="rounded-xl border border-amber-700/50 bg-amber-950/30 p-3 text-xs text-amber-200">
          Offline or Bangumi unreachable ({error}). Check Downloads tab for LAN offline anime!
        </div>
      )}

      <div className="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
        {items.map((item) => (
          <button
            key={item.id}
            onClick={() => onSelectAnime(item)}
            className="group flex flex-col overflow-hidden rounded-2xl border border-slate-800 bg-[#161b26] text-left transition hover:border-accent"
          >
            <div className="relative aspect-[3/4] w-full overflow-hidden bg-slate-900">
              {item.poster && (
                <img
                  src={item.poster}
                  alt={item.title}
                  loading="lazy"
                  className="h-full w-full object-cover transition duration-300 group-hover:scale-105"
                />
              )}
              {item.score && item.score !== "0.0" && (
                <span className="absolute right-2 top-2 rounded-lg bg-black/75 px-2 py-0.5 text-xs font-bold text-amber-300">
                  ★ {item.score}
                </span>
              )}
            </div>
            <div className="p-2.5">
              <div className="line-clamp-2 text-sm font-semibold text-slate-100">{item.title}</div>
              {item.date && <div className="mt-1 text-xs text-slate-400">{item.date}</div>}
            </div>
          </button>
        ))}
      </div>
    </div>
  );
}
