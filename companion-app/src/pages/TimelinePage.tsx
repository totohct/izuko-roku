import { useEffect, useState } from "react";
import { api } from "../api/tauri";
import type { I18nDict } from "../i18n/en";
import type { AnimeSubject, CalendarDay } from "../types";

interface Props {
  dict: I18nDict;
  onSelectAnime: (item: AnimeSubject) => void;
}

export function TimelinePage({ dict, onSelectAnime }: Props) {
  const [days, setDays] = useState<CalendarDay[]>([]);
  const [activeDay, setActiveDay] = useState(0);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    api
      .fetchCalendar()
      .then((res) => {
        setDays(res);
        const jsDay = (new Date().getDay() + 6) % 7;
        if (jsDay < res.length) setActiveDay(jsDay);
      })
      .finally(() => setLoading(false));
  }, []);

  const currentItems = days[activeDay]?.items || [];

  return (
    <div className="space-y-4">
      <h2 className="text-xl font-bold text-white">{dict.navTimeline}</h2>
      <div className="flex flex-wrap gap-2">
        {dict.weekdays.map((label, idx) => (
          <button
            key={label}
            onClick={() => setActiveDay(idx)}
            className={`rounded-xl px-4 py-2 text-sm font-semibold transition ${
              activeDay === idx
                ? "bg-accent text-white"
                : "bg-[#161b26] text-slate-300 hover:bg-slate-800"
            }`}
          >
            {label}
          </button>
        ))}
      </div>

      {loading && <div className="text-sm text-slate-400">Loading...</div>}

      <div className="grid grid-cols-2 gap-4 sm:grid-cols-3 md:grid-cols-4 lg:grid-cols-6">
        {currentItems.map((item) => (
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
            <div className="p-2.5 text-sm font-semibold text-slate-100 line-clamp-2">
              {item.title}
            </div>
          </button>
        ))}
      </div>
    </div>
  );
}
