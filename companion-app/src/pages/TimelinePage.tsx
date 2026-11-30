import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import { AnimeCard, AnimeCardSkeleton } from "../components/AnimeCard";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject, CalendarDay } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
}

export function TimelinePage({ dict, onSelectAnime }: Props) {
  const [days, setDays] = useState<CalendarDay[]>([]);
  const [activeDay, setActiveDay] = useState((new Date().getDay() + 6) % 7);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    api
      .fetchCalendar()
      .then((res) => {
        setDays(res);
      })
      .finally(() => setLoading(false));
  }, []);

  const currentItems = days[activeDay]?.items || [];

  return (
    <div className="animate-kazumi-in">
      <div className="sticky top-0 z-20 border-b border-[var(--m3-border)] bg-[var(--m3-surface-glass)] px-4 py-4 backdrop-blur-xl md:px-6 md:py-5">
        <h1 className="text-2xl font-bold tracking-tight text-[var(--m3-text)]">
          {dict.navTimeline}
        </h1>
        <div className="mt-3 flex flex-wrap gap-2">
          {dict.weekdays.map((label, idx) => (
            <button
              key={label}
              onClick={() => setActiveDay(idx)}
              className={`rounded-full px-4 py-1.5 text-xs font-semibold transition-all ${
                activeDay === idx
                  ? "bg-[var(--m3-accent)] text-white shadow-sm"
                  : "border border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] hover:bg-[var(--m3-card-elev)] hover:text-[var(--m3-text)]"
              }`}
            >
              {label}
            </button>
          ))}
        </div>
      </div>

      <div className="space-y-5 p-4 pb-24 md:p-6">
        <div className="kazumi-grid">
          {loading
            ? Array.from({ length: 12 }).map((_, i) => <AnimeCardSkeleton key={i} />)
            : currentItems.map((item) => (
                <AnimeCard key={item.id} item={item} onClick={() => onSelectAnime(item)} />
              ))}
        </div>
      </div>
    </div>
  );
}
