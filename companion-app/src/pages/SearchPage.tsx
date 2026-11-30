import { useState } from "react";
import { Search, X } from "lucide-react";
import { api } from "../api/tauri";
import { AnimeCard, AnimeCardSkeleton } from "../components/AnimeCard";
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
  const [searched, setSearched] = useState(false);

  const runSearch = async (e?: React.FormEvent) => {
    e?.preventDefault();
    if (!query.trim()) return;
    setLoading(true);
    setSearched(true);
    try {
      const res = await api.searchBangumi(query.trim());
      setResults(res);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="animate-kazumi-in">
      <div
        data-ui-label="H01: StickyHeader"
        className="sticky top-0 z-20 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5"
      >
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">{dict.navSearch}</h1>
        <form onSubmit={runSearch} className="mt-3 flex gap-2.5">
          <div className="relative flex-1">
            <Search className="absolute left-4 top-3 h-4 w-4 text-[var(--m3-muted)]" />
            <input
              value={query}
              onChange={(e) => setQuery(e.target.value)}
              placeholder={dict.searchPlaceholder}
              autoFocus
              className="h-10 w-full rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] pl-11 pr-10 text-sm text-[var(--m3-text)] outline-none transition focus:border-[var(--m3-accent)] focus:ring-2 focus:ring-[var(--m3-accent-soft)]"
            />
            {query && (
              <button
                type="button"
                onClick={() => setQuery("")}
                className="absolute right-3.5 top-2.5 text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
              >
                <X className="h-4 w-4" />
              </button>
            )}
          </div>
          <button
            type="submit"
            className="h-10 rounded-full bg-[var(--m3-accent)] px-6 text-sm font-semibold text-white shadow-sm transition hover:opacity-90"
          >
            {dict.searchBtn}
          </button>
        </form>
      </div>

      <div className="space-y-5 p-4 pb-24 md:p-6">
        {!loading && searched && results.length === 0 && (
          <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-8 text-center text-sm text-[var(--m3-muted)]">
            No matching anime found on Bangumi.
          </div>
        )}

        <div className="kazumi-grid">
          {loading
            ? Array.from({ length: 12 }).map((_, i) => <AnimeCardSkeleton key={i} />)
            : results.map((item) => (
                <AnimeCard key={item.id} item={item} onClick={() => onSelectAnime(item)} />
              ))}
        </div>
      </div>
    </div>
  );
}
