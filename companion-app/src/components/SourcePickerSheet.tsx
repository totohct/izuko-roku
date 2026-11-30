import { useEffect, useState } from "react";
import { ChevronDown, ChevronUp, MoreVertical, Play, RefreshCw, Search, ShieldAlert, X } from "lucide-react";
import type { SourceMatchedTitle, SourceSearchGroup, SourceSearchRoad } from "../types";

interface Props {
  open: boolean;
  keyword: string;
  groups: SourceSearchGroup[];
  loading: boolean;
  selectedMatch: { sourceName: string; animeTitle: string; animeRef: string } | null;
  onClose: () => void;
  onSearchAll: (keyword: string) => void;
  onRetrySource: (sourceId: string, aliasKeyword: string) => Promise<void> | void;
  onSelectMatch: (sourceName: string, item: SourceMatchedTitle, roads: SourceSearchRoad[]) => void;
}

export function SourcePickerSheet({
  open,
  keyword,
  groups,
  loading,
  selectedMatch,
  onClose,
  onSearchAll,
  onRetrySource,
  onSelectMatch,
}: Props) {
  const [globalKw, setGlobalKw] = useState(keyword);
  const [expanded, setExpanded] = useState<Record<string, "preview" | "all" | "closed">>({});
  const [menuOpenId, setMenuOpenId] = useState<string | null>(null);
  const [aliasEditId, setAliasEditId] = useState<string | null>(null);
  const [aliasInput, setAliasInput] = useState("");
  const [retryingId, setRetryingId] = useState<string | null>(null);

  useEffect(() => {
    setGlobalKw(keyword);
  }, [keyword]);

  useEffect(() => {
    const withHits = groups.filter((g) => g.items.length > 0);
    if (withHits.length > 0) {
      setExpanded((prev) => {
        const next = { ...prev };
        for (const g of withHits) {
          if (!next[g.sourceId]) {
            next[g.sourceId] = "preview";
          }
        }
        return next;
      });
    }
  }, [groups, open]);

  if (!open) return null;

  const totalResults = groups.reduce((acc, g) => acc + g.items.length, 0);
  const hitGroups = groups.filter((g) => g.items.length > 0);
  const allHitsExpanded =
    hitGroups.length > 0 && hitGroups.every((g) => expanded[g.sourceId] && expanded[g.sourceId] !== "closed");

  const toggleAllHits = () => {
    setExpanded((prev) => {
      const next = { ...prev };
      const targetMode = allHitsExpanded ? "closed" : "preview";
      for (const g of hitGroups) {
        next[g.sourceId] = targetMode;
      }
      return next;
    });
  };

  return (
    <div
      className="fixed inset-0 z-50 flex items-end justify-center bg-black/70 p-0 backdrop-blur-sm md:items-center md:p-6"
      onClick={onClose}
    >
      <div
        data-ui-label="M01: SourceSheetModal"
        onClick={(e) => e.stopPropagation()}
        className="flex max-h-[86vh] w-full max-w-2xl flex-col overflow-hidden rounded-t-3xl border border-[var(--m3-border)] bg-[var(--m3-surface)] shadow-2xl md:rounded-3xl"
      >
        {/* Drag handle + Header */}
        <div className="flex flex-col border-b border-[var(--m3-border)] px-5 pb-4 pt-3">
          <div className="mx-auto mb-3 h-1 w-10 rounded-full bg-[var(--m3-border)]" />
          <div className="flex items-start justify-between gap-3">
            <div>
              <h2 className="text-lg font-bold text-[var(--m3-text)]">
                播放来源 · Verify Matched Anime
              </h2>
              <div className="mt-0.5 flex flex-wrap items-center gap-2 text-xs text-[var(--m3-muted)]">
                <span>
                  {groups.length} 个来源 · {totalResults} 个结果{" "}
                  {loading ? "· Searching..." : "· Pick exact season/title"}
                </span>
                {hitGroups.length > 0 && (
                  <button
                    onClick={toggleAllHits}
                    className="rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] px-2.5 py-0.5 text-[11px] font-semibold text-[var(--m3-accent)] hover:border-[var(--m3-accent)]"
                  >
                    {allHitsExpanded ? "Collapse All" : "Expand All"}
                  </button>
                )}
              </div>
            </div>
            <button
              onClick={onClose}
              className="flex h-8 w-8 items-center justify-center rounded-full bg-[var(--m3-card)] text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
            >
              <X className="h-4 w-4" />
            </button>
          </div>

          <form
            onSubmit={(e) => {
              e.preventDefault();
              if (globalKw.trim()) onSearchAll(globalKw.trim());
            }}
            className="mt-3 flex gap-2"
          >
            <div className="relative flex-1">
              <Search className="absolute left-3.5 top-2.5 h-3.5 w-3.5 text-[var(--m3-muted)]" />
              <input
                value={globalKw}
                onChange={(e) => setGlobalKw(e.target.value)}
                placeholder="Re-search across all sources..."
                className="h-9 w-full rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] pl-9 pr-3 text-xs text-[var(--m3-text)] outline-none focus:border-[var(--m3-accent)]"
              />
            </div>
            <button
              type="submit"
              className="h-9 rounded-full bg-[var(--m3-accent)] px-4 text-xs font-semibold text-white hover:opacity-90"
            >
              Search All
            </button>
          </form>
        </div>

        {/* Grouped Source Accordions */}
        <div className="flex-1 space-y-2.5 overflow-y-auto p-4">
          {groups.length === 0 && !loading && (
            <div className="rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)] p-6 text-center text-xs text-[var(--m3-muted)]">
              No enabled sources returned matches yet. Check Sources tab or try another alias.
            </div>
          )}

          {groups.map((g) => {
            const mode = expanded[g.sourceId] || "closed";
            const isOpen = mode !== "closed";
            const visibleItems = mode === "all" ? g.items : g.items.slice(0, 3);
            const hasMore = g.items.length > 3;

            const badgeCls =
              g.status === "success"
                ? "bg-emerald-500/15 text-emerald-300"
                : g.status === "captcha"
                ? "bg-amber-500/15 text-amber-300"
                : g.status === "error"
                ? "bg-rose-500/15 text-rose-300"
                : "bg-[var(--m3-card-elev)] text-[var(--m3-muted)]";

            return (
              <div
                key={g.sourceId}
                className="overflow-visible rounded-2xl border border-[var(--m3-border)] bg-[var(--m3-card)]"
              >
                <div
                  data-ui-label="M02: SourceGroupHeader"
                  className="flex items-center justify-between gap-2 px-4 py-3"
                >
                  <button
                    onClick={() =>
                      setExpanded((prev) => ({
                        ...prev,
                        [g.sourceId]: isOpen ? "closed" : "preview",
                      }))
                    }
                    className="flex min-w-0 flex-1 items-center gap-2 text-left"
                  >
                    <span className="truncate text-sm font-semibold text-[var(--m3-text)]">
                      {g.sourceName}
                    </span>
                    <span className="rounded-full bg-[var(--m3-card-elev)] px-2 py-0.5 text-[10px] text-[var(--m3-muted)]">
                      {g.sourceKind}
                    </span>
                  </button>

                  <div className="relative flex shrink-0 items-center gap-2">
                    <span
                      data-ui-label="M03: SourceStatusPill"
                      className={`inline-flex items-center gap-1 rounded-full px-2.5 py-0.5 text-[11px] font-semibold ${badgeCls}`}
                    >
                      {g.status === "captcha" && <ShieldAlert className="h-3 w-3" />}
                      {retryingId === g.sourceId ? "检索中…" : g.message}
                    </span>

                    {g.items.length > 0 && (
                      <button
                        onClick={() =>
                          setExpanded((prev) => ({
                            ...prev,
                            [g.sourceId]: isOpen ? "closed" : "preview",
                          }))
                        }
                        className="flex h-7 w-7 items-center justify-center rounded-full text-[var(--m3-muted)] hover:bg-[var(--m3-card-elev)] hover:text-[var(--m3-text)]"
                      >
                        {isOpen ? (
                          <ChevronUp className="h-4 w-4" />
                        ) : (
                          <ChevronDown className="h-4 w-4" />
                        )}
                      </button>
                    )}

                    <button
                      data-ui-label="M05: SourceMenuActions"
                      onClick={() =>
                        setMenuOpenId((cur) => (cur === g.sourceId ? null : g.sourceId))
                      }
                      className="flex h-7 w-7 items-center justify-center rounded-full text-[var(--m3-muted)] hover:bg-[var(--m3-card-elev)] hover:text-[var(--m3-text)]"
                      title="Source actions"
                    >
                      <MoreVertical className="h-4 w-4" />
                    </button>

                    {menuOpenId === g.sourceId && (
                      <div className="absolute right-0 top-9 z-20 w-44 rounded-xl border border-[var(--m3-border)] bg-[var(--m3-card-elev)] p-1.5 text-xs shadow-xl">
                        <button
                          onClick={async () => {
                            setMenuOpenId(null);
                            setRetryingId(g.sourceId);
                            await onRetrySource(g.sourceId, g.keyword || globalKw);
                            setRetryingId(null);
                          }}
                          className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-[var(--m3-text)] hover:bg-[var(--m3-card)]"
                        >
                          <RefreshCw className="h-3.5 w-3.5" /> Retry Search
                        </button>
                        <button
                          onClick={() => {
                            setMenuOpenId(null);
                            setAliasEditId(g.sourceId);
                            setAliasInput(g.keyword || globalKw);
                          }}
                          className="flex w-full items-center gap-2 rounded-lg px-3 py-2 text-left text-[var(--m3-text)] hover:bg-[var(--m3-card)]"
                        >
                          <Search className="h-3.5 w-3.5" /> Custom Alias...
                        </button>
                      </div>
                    )}
                  </div>
                </div>

                {aliasEditId === g.sourceId && (
                  <form
                    onSubmit={async (e) => {
                      e.preventDefault();
                      if (!aliasInput.trim()) return;
                      setAliasEditId(null);
                      setRetryingId(g.sourceId);
                      await onRetrySource(g.sourceId, aliasInput.trim());
                      setRetryingId(null);
                      setExpanded((prev) => ({ ...prev, [g.sourceId]: "preview" }));
                    }}
                    className="flex gap-2 border-t border-[var(--m3-border)] px-4 py-2.5"
                  >
                    <input
                      value={aliasInput}
                      onChange={(e) => setAliasInput(e.target.value)}
                      placeholder={`Custom keyword for ${g.sourceName}...`}
                      autoFocus
                      className="h-8 flex-1 rounded-full border border-[var(--m3-border)] bg-[var(--m3-surface)] px-3 text-xs text-[var(--m3-text)] outline-none focus:border-[var(--m3-accent)]"
                    />
                    <button
                      type="submit"
                      className="h-8 rounded-full bg-[var(--m3-accent)] px-3.5 text-xs font-semibold text-white"
                    >
                      Search
                    </button>
                  </form>
                )}

                {isOpen && visibleItems.length > 0 && (
                  <div className="space-y-2 border-t border-[var(--m3-border)] px-3 pb-3 pt-2.5">
                    {visibleItems.map((it) => {
                      const epMax = Math.max(0, ...it.roads.map((r) => r.episodes.length));
                      const isCurrent =
                        selectedMatch &&
                        selectedMatch.sourceName === g.sourceName &&
                        selectedMatch.animeTitle === it.animeTitle &&
                        selectedMatch.animeRef === it.animeRef;

                      return (
                        <button
                          key={`${it.animeTitle}-${it.animeRef}`}
                          data-ui-label="M04: MatchedTitleRow"
                          onClick={() => {
                            onSelectMatch(g.sourceName, it, it.roads);
                            onClose();
                          }}
                          className={`flex w-full items-center justify-between gap-3 rounded-xl px-4 py-3 text-left transition ${
                            isCurrent
                              ? "border border-emerald-400/50 bg-emerald-500/15"
                              : "bg-[var(--m3-card-elev)] hover:bg-[var(--m3-accent-soft)]"
                          }`}
                        >
                          <div className="min-w-0 flex-1">
                            <div className="truncate text-sm font-medium text-[var(--m3-text)]">
                              {it.animeTitle}
                            </div>
                            <div className="text-[11px] text-[var(--m3-muted)]">
                              {it.roads.length} lines · up to {epMax} eps
                            </div>
                          </div>
                          <Play className="h-4 w-4 shrink-0 fill-emerald-400 text-emerald-400" />
                        </button>
                      );
                    })}

                    {hasMore && (
                      <button
                        onClick={() =>
                          setExpanded((prev) => ({
                            ...prev,
                            [g.sourceId]: mode === "all" ? "closed" : "all",
                          }))
                        }
                        className="flex w-full items-center justify-center gap-1 rounded-xl bg-[var(--m3-surface)] py-2 text-xs font-semibold text-emerald-300 hover:opacity-90"
                      >
                        {mode === "all" ? (
                          <>
                            收起全部条目 <ChevronUp className="h-3.5 w-3.5" />
                          </>
                        ) : (
                          <>
                            展开全部 ({g.items.length}) <ChevronDown className="h-3.5 w-3.5" />
                          </>
                        )}
                      </button>
                    )}
                  </div>
                )}
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
}
