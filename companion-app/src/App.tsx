import { useEffect, useRef, useState } from "react";
import { Bug, Calendar, Download, Flame, Heart, History, Layers, Moon, Search, Settings, Sun, Tv, X } from "lucide-react";
import { api } from "./api/tauri";
import { PhoneOfflineModal } from "./components/PhoneOfflineModal";
import { ProjectorUnreachableModal } from "./components/ProjectorUnreachableModal";
import { en } from "./i18n/en";
import { zhTW } from "./i18n/zh-TW";
import { AnimeDetailPage } from "./pages/AnimeDetailPage";
import { CollectPage } from "./pages/CollectPage";
import { DownloadsPage } from "./pages/DownloadsPage";
import { HistoryPage } from "./pages/HistoryPage";
import { PlayerPage } from "./pages/PlayerPage";
import { PopularPage } from "./pages/PopularPage";
import { RemotePage } from "./pages/RemotePage";
import { SearchPage } from "./pages/SearchPage";
import { SettingsPage, type AccentScheme, type ThemeMode } from "./pages/SettingsPage";
import { SourcesPage } from "./pages/SourcesPage";
import { TimelinePage } from "./pages/TimelinePage";
import type { ActivePlayerContext, AnimeSubject, AppConfig, Language, LanInfo } from "./types";

type TabId = "popular" | "timeline" | "search" | "collect" | "history" | "downloads" | "remote" | "sources" | "settings";

export function App() {
  const [tab, setTab] = useState<TabId>("popular");
  const [lang, setLang] = useState<Language>("en");
  const [themeMode, setThemeMode] = useState<ThemeMode>(
    () => (localStorage.getItem("izuko_theme") as ThemeMode) || "dark"
  );
  const [accentScheme, setAccentScheme] = useState<AccentScheme>(
    () => (localStorage.getItem("izuko_accent") as AccentScheme) || "indigo"
  );
  const [cfg, setCfg] = useState<AppConfig | null>(null);
  const [lanInfo, setLanInfo] = useState<LanInfo | null>(null);
  const [selectedAnime, setSelectedAnime] = useState<AnimeSubject | null>(null);
  const [playerCtx, setPlayerCtx] = useState<ActivePlayerContext | null>(null);
  const [toast, setToast] = useState("");
  const toastTimerRef = useRef<number | null>(null);
  const [debugUi, setDebugUi] = useState(false);

  const [phoneModal, setPhoneModal] = useState<{
    open: boolean;
    onRetry: () => void;
    onOnline: () => void;
  }>({ open: false, onRetry: () => {}, onOnline: () => {} });

  const [projModal, setProjModal] = useState<{
    open: boolean;
    msg: string;
    onRetry: () => void;
    onRescan: () => void;
    onPlayHere: () => void;
  }>({ open: false, msg: "", onRetry: () => {}, onRescan: () => {}, onPlayHere: () => {} });

  const dict = lang === "zh-TW" ? zhTW : en;

  useEffect(() => {
    document.documentElement.setAttribute("data-theme", themeMode);
    localStorage.setItem("izuko_theme", themeMode);
  }, [themeMode]);

  useEffect(() => {
    document.documentElement.setAttribute("data-accent", accentScheme);
    localStorage.setItem("izuko_accent", accentScheme);
  }, [accentScheme]);

  useEffect(() => {
    document.documentElement.setAttribute("data-debug-ui", debugUi ? "on" : "off");
  }, [debugUi]);

  const refreshLan = () => {
    api.getLanInfo().then(setLanInfo).catch(() => {});
  };

  useEffect(() => {
    api.getConfig().then((c) => {
      setCfg(c);
      setLang(c.lang);
    });
    refreshLan();
    const timer = setInterval(refreshLan, 8000);
    return () => clearInterval(timer);
  }, []);

  // Global Back navigation (Escape or Mouse Back button)
  useEffect(() => {
    const goBack = () => {
      if (playerCtx) {
        setPlayerCtx(null);
      } else if (selectedAnime) {
        setSelectedAnime(null);
      }
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.shiftKey && e.key.toLowerCase() === "d") {
        e.preventDefault();
        setDebugUi((v) => !v);
        return;
      }
      if (e.key === "Escape") goBack();
    };
    const onMouseUp = (e: MouseEvent) => {
      if (e.button === 3) {
        e.preventDefault();
        goBack();
      }
    };
    window.addEventListener("keydown", onKeyDown);
    window.addEventListener("mouseup", onMouseUp);
    return () => {
      window.removeEventListener("keydown", onKeyDown);
      window.removeEventListener("mouseup", onMouseUp);
    };
  }, [playerCtx, selectedAnime]);

  const showToast = (msg: string) => {
    setToast(msg);
    if (toastTimerRef.current !== null) {
      window.clearTimeout(toastTimerRef.current);
    }
    toastTimerRef.current = window.setTimeout(() => {
      setToast("");
      toastTimerRef.current = null;
    }, 4500);
  };

  const navItems: { id: TabId; label: string; icon: React.ReactNode }[] = [
    { id: "popular", label: dict.navPopular, icon: <Flame className="h-[18px] w-[18px]" /> },
    { id: "timeline", label: dict.navTimeline, icon: <Calendar className="h-[18px] w-[18px]" /> },
    { id: "search", label: dict.navSearch, icon: <Search className="h-[18px] w-[18px]" /> },
    { id: "collect", label: dict.navCollect, icon: <Heart className="h-[18px] w-[18px]" /> },
    { id: "history", label: dict.navHistory, icon: <History className="h-[18px] w-[18px]" /> },
    { id: "downloads", label: dict.navDownloads, icon: <Download className="h-[18px] w-[18px]" /> },
    { id: "remote", label: dict.navRemote, icon: <Tv className="h-[18px] w-[18px]" /> },
    { id: "sources", label: dict.navSources, icon: <Layers className="h-[18px] w-[18px]" /> },
    { id: "settings", label: dict.navSettings, icon: <Settings className="h-[18px] w-[18px]" /> },
  ];

  const pcOnline = Boolean(
    lanInfo &&
      (!lanInfo.isAndroid
        ? lanInfo.srCapabilities.ffmpegAvailable
        : lanInfo.peers.some((p) => p.online && p.role === "pc"))
  );
  const phoneOnline = Boolean(
    lanInfo && (lanInfo.isAndroid || lanInfo.peers.some((p) => p.online && p.role === "phone"))
  );

  return (
    <div className="flex h-screen w-screen flex-col overflow-hidden bg-[var(--m3-rail)] text-[var(--m3-text)] md:flex-row">
      {/* Slim Kazumi Material 3 NavigationRail (Desktop) */}
      <aside data-ui-label="L01: NavRail" className="hidden w-[82px] shrink-0 flex-col items-center justify-between py-4 md:flex">
        <div className="flex w-full flex-col items-center gap-1.5">
          <div
            className="mb-3 flex h-10 w-10 items-center justify-center rounded-2xl bg-[var(--m3-accent)] text-sm font-black text-white shadow-md"
            title={dict.appTitle}
          >
            IZ
          </div>

          {navItems.map((n) => {
            const active = tab === n.id && !selectedAnime && !playerCtx;
            return (
              <button
                key={n.id}
                onClick={() => {
                  setPlayerCtx(null);
                  setSelectedAnime(null);
                  setTab(n.id);
                }}
                className="group flex w-full flex-col items-center gap-1 py-1 focus:outline-none"
              >
                <div
                  className={`flex h-8 w-14 items-center justify-center rounded-full transition-all duration-200 ${
                    active
                      ? "bg-[var(--m3-pill-bg)] text-[var(--m3-accent)] shadow-sm"
                      : "text-[var(--m3-muted)] group-hover:bg-[var(--m3-card)] group-hover:text-[var(--m3-text)]"
                  }`}
                >
                  {n.icon}
                </div>
                <span
                  className={`max-w-[74px] truncate text-[11px] font-medium tracking-tight ${
                    active ? "font-semibold text-[var(--m3-text)]" : "text-[var(--m3-muted)]"
                  }`}
                >
                  {n.label}
                </span>
              </button>
            );
          })}
        </div>

        {/* Bottom Status Dots + Quick Theme Toggle */}
        <div className="flex flex-col items-center gap-2.5">
          <div className="flex flex-col items-center gap-1 text-[10px] text-[var(--m3-muted)]">
            <span className="inline-flex items-center gap-1" title={pcOnline ? dict.pcOnline : dict.pcOffline}>
              <span className={`h-2 w-2 rounded-full ${pcOnline ? "bg-emerald-400" : "bg-slate-600"}`} />
              PC
            </span>
            <span className="inline-flex items-center gap-1" title={phoneOnline ? dict.phoneOnline : dict.phoneOffline}>
              <span className={`h-2 w-2 rounded-full ${phoneOnline ? "bg-emerald-400" : "bg-slate-600"}`} />
              PH
            </span>
          </div>
          <button
            data-ui-label="L03: DebugToggle"
            onClick={() => setDebugUi((v) => !v)}
            className={`flex h-9 w-9 items-center justify-center rounded-full border transition ${
              debugUi
                ? "border-sky-400 bg-sky-500/20 text-sky-300"
                : "border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
            }`}
            title="Toggle UI Element Labels (Ctrl+Shift+D) · Live Demo at :19800/demo"
          >
            <Bug className="h-4 w-4" />
          </button>
          <button
            onClick={() => setThemeMode((m) => (m === "dark" ? "light" : "dark"))}
            className="flex h-9 w-9 items-center justify-center rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] transition hover:text-[var(--m3-text)]"
            title="Toggle Dark / Light"
          >
            {themeMode === "dark" ? <Sun className="h-4 w-4" /> : <Moon className="h-4 w-4" />}
          </button>
        </div>
      </aside>

      {/* Main Rounded Elevated Kazumi Content Surface */}
      <main data-ui-label="L02: MainSurface" className="relative flex-1 overflow-y-auto bg-[var(--m3-surface)] shadow-2xl md:mt-2 md:rounded-tl-[24px] md:border-l md:border-t md:border-[var(--m3-border)]">
        {playerCtx && (
          <div className="p-4 pb-24 md:p-6">
            <PlayerPage
              context={playerCtx}
              dict={dict}
              lanInfo={lanInfo}
              onBack={() => setPlayerCtx(null)}
              onToast={showToast}
            />
          </div>
        )}
        {!playerCtx && selectedAnime && (
          <div className="p-4 pb-24 md:p-6">
            <AnimeDetailPage
              subject={selectedAnime}
              dict={dict}
              lanInfo={lanInfo}
              srDefault={cfg?.srEnabled ?? true}
              onBack={() => setSelectedAnime(null)}
              onOpenPlayer={(ctx) => setPlayerCtx(ctx)}
              onNeedPhonePrompt={(onRetry, onOnline) =>
                setPhoneModal({ open: true, onRetry, onOnline })
              }
              onProjectorUnreachable={(msg, onRetry, onRescan, onPlayHere) =>
                setProjModal({ open: true, msg, onRetry, onRescan, onPlayHere })
              }
              onToast={showToast}
            />
          </div>
        )}
        {/* Keep active tab mounted so Back preserves Search query, results & scroll */}
        <div className={playerCtx || selectedAnime ? "hidden" : "block"}>
          {tab === "popular" && (
            <PopularPage
              dict={dict}
              onSelectAnime={setSelectedAnime}
              onQuickSearch={() => setTab("search")}
            />
          )}
          {tab === "timeline" && <TimelinePage dict={dict} onSelectAnime={setSelectedAnime} />}
          {tab === "search" && <SearchPage dict={dict} onSelectAnime={setSelectedAnime} />}
          {tab === "collect" && <CollectPage dict={dict} onSelectAnime={setSelectedAnime} />}
          {tab === "history" && <HistoryPage dict={dict} onSelectAnime={setSelectedAnime} />}
          {tab === "downloads" && (
            <DownloadsPage
              dict={dict}
              lanInfo={lanInfo}
              onOpenPlayer={(ctx) => setPlayerCtx(ctx)}
              onToast={showToast}
            />
          )}
          {tab === "remote" && <RemotePage dict={dict} lanInfo={lanInfo} onToast={showToast} />}
          {tab === "sources" && <SourcesPage dict={dict} onToast={showToast} />}
          {tab === "settings" && (
            <SettingsPage
              dict={dict}
              lanInfo={lanInfo}
              themeMode={themeMode}
              accentScheme={accentScheme}
              onThemeChange={setThemeMode}
              onAccentChange={setAccentScheme}
              onConfigSaved={(next) => {
                setCfg(next);
                setLang(next.lang);
                refreshLan();
              }}
              onToast={showToast}
            />
          )}
        </div>
      </main>

      {/* Mobile Material 3 Bottom NavigationBar */}
      <nav className="fixed bottom-0 left-0 right-0 z-30 flex justify-around border-t border-[var(--m3-border)] bg-[var(--m3-surface-glass)] py-2 backdrop-blur-lg md:hidden">
        {navItems.slice(0, 5).map((n) => {
          const active = tab === n.id;
          return (
            <button
              key={n.id}
              onClick={() => {
                setPlayerCtx(null);
                setSelectedAnime(null);
                setTab(n.id);
              }}
              className="flex flex-col items-center gap-1 px-2 py-0.5 text-[10px]"
            >
              <div
                className={`flex h-7 w-12 items-center justify-center rounded-full ${
                  active ? "bg-[var(--m3-pill-bg)] text-[var(--m3-accent)]" : "text-[var(--m3-muted)]"
                }`}
              >
                {n.icon}
              </div>
              <span className={active ? "font-semibold text-[var(--m3-text)]" : "text-[var(--m3-muted)]"}>
                {n.label}
              </span>
            </button>
          );
        })}
        <button
          onClick={() => {
            setPlayerCtx(null);
            setSelectedAnime(null);
            setTab(tab === "remote" ? "settings" : "remote");
          }}
          className="flex flex-col items-center gap-1 px-2 py-0.5 text-[10px]"
        >
          <div
            className={`flex h-7 w-12 items-center justify-center rounded-full ${
              tab === "remote" || tab === "settings"
                ? "bg-[var(--m3-pill-bg)] text-[var(--m3-accent)]"
                : "text-[var(--m3-muted)]"
            }`}
          >
            <Tv className="h-[18px] w-[18px]" />
          </div>
          <span className="text-[var(--m3-muted)]">{dict.navRemote}</span>
        </button>
      </nav>

      {/* Toast */}
      {toast && (
        <div
          role="status"
          className="fixed right-5 top-5 z-50 flex max-w-md items-center gap-2.5 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)] py-2 pl-4 pr-3 text-xs font-semibold text-[var(--m3-text)] shadow-2xl"
        >
          <span className="h-2 w-2 shrink-0 rounded-full bg-[var(--m3-accent)]" />
          <span className="truncate">{toast}</span>
          <button
            onClick={() => setToast("")}
            className="ml-1 rounded-full p-0.5 text-[var(--m3-muted)] hover:bg-[var(--m3-card)] hover:text-[var(--m3-text)]"
            title="Dismiss"
          >
            <X className="h-3.5 w-3.5" />
          </button>
        </div>
      )}

      <PhoneOfflineModal
        open={phoneModal.open}
        dict={dict}
        onRetry={() => {
          setPhoneModal((p) => ({ ...p, open: false }));
          phoneModal.onRetry();
        }}
        onStreamOnline={() => {
          setPhoneModal((p) => ({ ...p, open: false }));
          phoneModal.onOnline();
        }}
        onCancel={() => setPhoneModal((p) => ({ ...p, open: false }))}
      />

      <ProjectorUnreachableModal
        open={projModal.open}
        dict={dict}
        detailMessage={projModal.msg}
        onRetry={() => {
          setProjModal((p) => ({ ...p, open: false }));
          projModal.onRetry();
        }}
        onRescan={() => {
          setProjModal((p) => ({ ...p, open: false }));
          projModal.onRescan();
        }}
        onPlayHere={() => {
          setProjModal((p) => ({ ...p, open: false }));
          projModal.onPlayHere();
        }}
        onCancel={() => setProjModal((p) => ({ ...p, open: false }))}
      />
    </div>
  );
}
export default App;
