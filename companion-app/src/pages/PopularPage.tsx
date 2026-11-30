import { useEffect, useState } from "react";
import { RefreshCw, Search } from "lucide-react";
import { api } from "../api/tauri";
import { AnimeCard, AnimeCardSkeleton } from "../components/AnimeCard";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
  onQuickSearch: () => void;
}

const TAGS = ["", "奇幻", "校園", "戰鬥", "科幻", "日常", "懸疑", "戀愛", "搞笑", "治癒"];

export function PopularPage({ dict, onSelectAnime, onQuickSearch }: Props) {
  const [items, setItems] = useState<AnimeSubject[]>([]);
  const [activeTag, setActiveTag] = useState("");
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState("");

  const load = (tag: string) => {
    setLoading(true);
    const req = tag ? api.fetchByTag(tag) : api.fetchTrending();
    req
      .then((res) => {
        setItems(res);
        setError("");
      })
      .catch((e) => setError(String(e)))
      .finally(() => setLoading(false));
  };

  useEffect(() => {
    load(activeTag);
  }, [activeTag]);

  return (
    <div className="animate-kazumi-in">
      {/* Sticky Kazumi Sliver-like Header */}
      <div className="sticky top-0 z-20 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <div className="flex items-center justify-between gap-3">
          <div>
            <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">
              {activeTag ? `${dict.navPopular} · ${activeTag}` : dict.navPopular}
            </h1>
            <p className="text-xs text-[var(--m3-muted)]">Bangumi Direct · {items.length} titles</p>
          </div>
          <div className="flex items-center gap-2">
            <button
              onClick={onQuickSearch}
              className="inline-flex h-9 items-center gap-2 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-4 text-xs font-medium text-[var(--m3-muted)] transition hover:border-[var(--m3-accent)] hover:text-[var(--m3-text)]"
            >
              <Search className="h-3.5 w-3.5" />
              <span className="hidden sm:inline">{dict.searchBtn}</span>
            </button>
            <button
              onClick={() => load(activeTag)}
              className="flex h-9 w-9 items-center justify-center rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] transition hover:text-[var(--m3-text)]"
              title="Refresh"
            >
              <RefreshCw className={`h-4 w-4 ${loading ? "animate-spin text-[var(--m3-accent)]" : ""}`} />
            </button>
          </div>
        </div>

        {/* Genre / Tag Chips */}
        <div className="mt-3 flex gap-2 overflow-x-auto pb-1">
          {TAGS.map((tag) => {
            const active = activeTag === tag;
            return (
              <button
                key={tag || "all"}
                onClick={() => setActiveTag(tag)}
                className={`shrink-0 rounded-full px-3.5 py-1.5 text-xs font-semibold transition-all ${
                  active
                    ? "bg-[var(--m3-accent)] text-white shadow-sm"
                    : "border border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] hover:bg-[var(--m3-card-elev)] hover:text-[var(--m3-text)]"
                }`}
              >
                {tag || "Trending"}
              </button>
            );
          })}
        </div>
      </div>

      <div className="space-y-5 p-4 pb-24 md:p-6">
        {error && (
          <div className="rounded-2xl border border-amber-500/30 bg-amber-500/10 px-4 py-3 text-xs text-amber-300">
            Bangumi unreachable ({error}). Offline downloads remain playable in Downloads.
          </div>
        )}

        <div className="kazumi-grid">
          {loading
            ? Array.from({ length: 12 }).map((_, i) => <AnimeCardSkeleton key={i} />)
            : items.map((item) => (
                <AnimeCard key={item.id} item={item} onClick={() => onSelectAnime(item)} />
              ))}
        </div>
      </div>
    </div>
  );
}
