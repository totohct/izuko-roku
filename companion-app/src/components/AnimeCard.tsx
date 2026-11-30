import { Star } from "lucide-react";
import type { AnimeSubject } from "../types";

interface Props {
  item: AnimeSubject;
  onClick: () => void;
  bottomBadge?: string;
  progressRatio?: number;
}

export function AnimeCard({ item, onClick, bottomBadge, progressRatio }: Props) {
  const hasScore = Boolean(item.score && item.score !== "0.0" && item.score !== "0");
  const year = bottomBadge || (item.date ? item.date.slice(0, 4) : "");

  return (
    <button
      data-ui-label="C01: PosterCard"
      onClick={onClick}
      className="group relative isolate flex flex-col overflow-hidden rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] text-left transition-all duration-200 ease-out hover:-translate-y-1 hover:border-[var(--m3-accent)] hover:shadow-xl hover:shadow-black/35 focus:outline-none focus:ring-2 focus:ring-[var(--m3-accent)]"
    >
      <div className="relative aspect-[2/3] w-full overflow-hidden rounded-t-2xl bg-slate-900/60 [transform:translateZ(0)]">
        {/* Image and BottomScrim share one single scaling layer so scrim never lags */}
        <div className="relative h-full w-full transition-transform duration-300 ease-out group-hover:scale-[1.04]">
          {item.poster ? (
            <img
              src={item.poster}
              alt={item.title}
              loading="lazy"
              className="h-full w-full object-cover"
            />
          ) : (
            <div className="flex h-full w-full items-center justify-center text-xs text-slate-500">
              No Cover
            </div>
          )}

          <div
            data-ui-label="C03: BottomScrim"
            className="pointer-events-none absolute inset-0"
            style={{
              background:
                "linear-gradient(to top, rgba(0,0,0,0.92) 0%, rgba(0,0,0,0.45) 26%, transparent 56%)",
            }}
          />
        </div>

        <div className="pointer-events-none absolute inset-x-2.5 bottom-2 z-10 flex items-center justify-between gap-1.5">
          {hasScore ? (
            <span className="inline-flex items-center gap-1 rounded-md bg-black/75 px-1.5 py-0.5 text-[11px] font-semibold tabular-nums text-amber-300">
              <Star className="h-3 w-3 fill-amber-400 text-amber-400" />
              {item.score}
            </span>
          ) : (
            <span />
          )}

          {year && (
            <span className="rounded-md bg-black/75 px-1.5 py-0.5 text-[10px] font-medium tabular-nums text-slate-200">
              {year}
            </span>
          )}
        </div>

        {progressRatio !== undefined && progressRatio > 0 && (
          <div className="absolute inset-x-0 bottom-0 z-10 h-1 bg-black/60">
            <div
              className="h-full bg-[var(--m3-accent)]"
              style={{ width: `${Math.min(100, Math.max(4, progressRatio * 100))}%` }}
            />
          </div>
        )}
      </div>

      <div className="flex min-h-[52px] flex-col justify-center px-3 py-2">
        <div className="line-clamp-2 text-[13px] font-semibold leading-snug tracking-[0.01em] text-[var(--m3-text)] transition-colors group-hover:text-[var(--m3-accent)]">
          {item.title}
        </div>
      </div>
    </button>
  );
}

export function AnimeCardSkeleton() {
  return (
    <div className="flex flex-col overflow-hidden rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)]">
      <div className="aspect-[2/3] w-full animate-pulse bg-slate-700/30" />
      <div className="space-y-1.5 p-3">
        <div className="h-3.5 w-4/5 animate-pulse rounded bg-slate-700/35" />
        <div className="h-3 w-1/2 animate-pulse rounded bg-slate-700/25" />
      </div>
    </div>
  );
}
