import { useState } from "react";
import { Search } from "lucide-react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
}

export function SearchPage({ dict, onSelectAnime }: Props) {
  const [query, setQuery] = useState("");
  const [results, setResults] = useState<AnimeSubject[]>([]);
  const [loading, setLoading] = useState(false);

  const runSearch = async (e: React.FormEvent) => {
    e.preventDefault();
    if (!query.trim()) return;
    setLoading(true);
    try {
      const res = await api.searchBangumi(query.trim());
      setResults(res);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="space-y-5">
      <h2 className="text-xl font-bold text-white">{dict.navSearch}</h2>
      <form onSubmit={runSearch} className="flex gap-2">
        <div className="relative flex-1">
          <Search className="absolute left-3.5 top-3 h-4 w-4 text-slate-400" />
          <input
            value={query}
            onChange={(e) => setQuery(e.target.value)}
            placeholder={dict.searchPlaceholder}
            className="w-full rounded-xl border border-slate-700 bg-[#161b26] py-2.5 pl-10 pr-4 text-sm text-white outline-none focus:border-accent"
          />
        </div>
        <button
          type="submit"
          className="rounded-xl bg-accent px-5 py-2.5 text-sm font-semibold text-white hover:opacity-90"
        >
          {dict.searchBtn}
        </button>
      </form>

      {loading && <div className="text-sm text-slate-400">Searching Bangumi...</div>}

      <div className="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
        {results.map((item) => (
          <button
            key={item.id}
            onClick={() => onSelectAnime(item)}
            className="flex flex-col overflow-hidden rounded-2xl border border-slate-800 bg-[#161b26] text-left hover:border-accent"
          >
            <div className="relative aspect-[3/4] w-full bg-slate-900">
              {item.poster && (
                <img src={item.poster} alt={item.title} className="h-full w-full object-cover" />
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
