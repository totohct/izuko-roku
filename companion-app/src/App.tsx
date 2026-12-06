import { useEffect, useRef, useState } from "react";
import {
  Bug,
  Calendar,
  Download,
  Flame,
  Heart,
  History,
  Layers,
  Moon,
  PanelLeftClose,
  PanelLeftOpen,
  Search,
  Settings,
  Sun,
  Tv,
  X,
} from "lucide-react";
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

type TabId =
  | "popular"
  | "timeline"
  | "search"
  | "collect"
  | "history"
  | "downloads"
  | "remote"
  | "sources"
  | "settings";

interface AndroidBridge {
  setImmersiveFullscreen?: (enable: boolean, lockLandscape: boolean) => void;
  setOrientationMode?: (landscape: boolean) => void;
  refreshInsets?: () => void;
}

declare global {
  interface Window {
    __IZUKO_ANDROID__?: AndroidBridge;
  }
}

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
  const [playerFullscreen, setPlayerFullscreen] = useState(false);
  const [navCollapsed, setNavCollapsed] = useState(false);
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
    window.__IZUKO_ANDROID__?.refreshInsets?.();
    const timer = setInterval(refreshLan, 8000);
    return () => clearInterval(timer);
  }, []);

  // Push history entries so Android hardware/gesture Back steps cleanly out of Player -> Detail -> Home
  const openAnime = (item: AnimeSubject) => {
    window.history.pushState({ view: "detail" }, "");
    setSelectedAnime(item);
  };

  const openPlayer = (ctx: ActivePlayerContext) => {
    window.history.pushState({ view: "player" }, "");
    setPlayerCtx(ctx);
  };

  useEffect(() => {
    const goBack = () => {
      if (playerCtx) {
        setPlayerCtx(null);
        setPlayerFullscreen(false);
        window.__IZUKO_ANDROID__?.setImmersiveFullscreen?.(false, false);
      } else if (selectedAnime) {
        setSelectedAnime(null);
      }
    };
    const onPopState = () => {
      goBack();
    };
    const onKeyDown = (e: KeyboardEvent) => {
      if ((e.ctrlKey || e.metaKey) && e.shiftKey && e.key.toLowerCase() === "d") {
        e.preventDefault();
        setDebugUi((v) => !v);
        return;
      }
      if (e.key === "Escape" && !document.fullscreenElement) goBack();
    };
    const onMouseUp = (e: MouseEvent) => {
      if (e.button === 3) {
        e.preventDefault();
        goBack();
      }
    };
    window.addEventListener("popstate", onPopState);
    window.addEventListener("keydown", onKeyDown);
    window.addEventListener("mouseup", onMouseUp);
    return () => {
      window.removeEventListener("popstate", onPopState);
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

  const handleSrConfigChange = (next: {
    enabled: boolean;
    preset: AppConfig["srPreset"];
    targetHeight: AppConfig["srTargetHeight"];
  }) => {
    setCfg((prev) => {
      if (!prev) return prev;
      const updated: AppConfig = {
        ...prev,
        srEnabled: next.enabled,
        srPreset: next.preset,
        srTargetHeight: next.targetHeight,
      };
      api.saveConfig(updated).catch(() => {});
      return updated;
    });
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

  // Hide left navigation panel while watching in fullscreen or Android player
  const hideLeftRail = Boolean(playerCtx && (playerFullscreen || lanInfo?.isAndroid));

  return (
    <div className="flex h-[100dvh] w-[100dvw] max-h-[100dvh] max-w-[100dvw] flex-row overflow-hidden bg-[var(--m3-rail)] text-[var(--m3-text)]">
      {/* Unified Left NavigationView Panel (Desktop + Android Portrait & Landscape, respects front camera cutout) */}
      {!hideLeftRail && (
        <aside
          data-ui-label="L01: NavRail"
          style={{
            paddingLeft: "max(0.25rem, var(--safe-left))",
            paddingTop: "max(0.5rem, var(--safe-top))",
            paddingBottom: "max(0.5rem, var(--safe-bottom))",
          }}
          className={`flex h-full shrink-0 flex-col items-center justify-between border-r border-[var(--m3-border)] bg-[var(--m3-rail)] pr-1 transition-all duration-200 ${
            navCollapsed ? "w-[48px]" : "w-[66px] sm:w-[78px]"
          }`}
        >
          {/* Brand + Collapse Toggle */}
          <div className="mb-1.5 flex shrink-0 flex-col items-center gap-1.5">
            <div
              className="flex h-9 w-9 items-center justify-center rounded-2xl bg-[var(--m3-accent)] text-xs font-black text-white shadow-md sm:h-10 sm:w-10 sm:text-sm"
              title={dict.appTitle}
            >
              IZ
            </div>
            <button
              onClick={() => setNavCollapsed((v) => !v)}
              className="flex h-7 w-7 items-center justify-center rounded-full text-[var(--m3-muted)] hover:bg-[var(--m3-card)] hover:text-[var(--m3-text)] md:hidden"
              title={navCollapsed ? "Expand Navigation" : "Compact Navigation"}
            >
              {navCollapsed ? (
                <PanelLeftOpen className="h-3.5 w-3.5" />
              ) : (
                <PanelLeftClose className="h-3.5 w-3.5" />
              )}
            </button>
          </div>

          {/* Vertically Scrollable Navigation Items (hidden scrollbar, fits 360px landscape height cleanly) */}
          <div className="flex min-h-0 w-full flex-1 flex-col items-center gap-1 overflow-y-auto py-1">
            {navItems.map((n) => {
              const active = tab === n.id && !selectedAnime && !playerCtx;
              return (
                <button
                  key={n.id}
                  onClick={() => {
                    setPlayerCtx(null);
                    setPlayerFullscreen(false);
                    setSelectedAnime(null);
                    setTab(n.id);
                  }}
                  title={n.label}
                  className="group flex w-full shrink-0 flex-col items-center gap-0.5 py-1 focus:outline-none"
                >
                  <div
                    className={`flex h-8 items-center justify-center rounded-full transition-all duration-200 ${
                      navCollapsed ? "w-9" : "w-11 sm:w-14"
                    } ${
                      active
                        ? "bg-[var(--m3-pill-bg)] text-[var(--m3-accent)] shadow-sm"
                        : "text-[var(--m3-muted)] group-hover:bg-[var(--m3-card)] group-hover:text-[var(--m3-text)]"
                    }`}
                  >
                    {n.icon}
                  </div>
                  {!navCollapsed && (
                    <span
                      className={`max-w-[60px] truncate text-[10px] font-medium tracking-tight sm:max-w-[72px] sm:text-[11px] ${
                        active ? "font-semibold text-[var(--m3-text)]" : "text-[var(--m3-muted)]"
                      }`}
                    >
                      {n.label}
                    </span>
                  )}
                </button>
              );
            })}
          </div>

          {/* Bottom Status Dots + Theme Toggle */}
          <div className="mt-1 flex shrink-0 flex-col items-center gap-1.5">
            {!navCollapsed && (
              <div className="flex flex-col items-center gap-0.5 text-[9px] text-[var(--m3-muted)] sm:text-[10px]">
                <span className="inline-flex items-center gap-1" title={pcOnline ? dict.pcOnline : dict.pcOffline}>
                  <span className={`h-1.5 w-1.5 rounded-full ${pcOnline ? "bg-emerald-400" : "bg-slate-600"}`} />
                  PC
                </span>
                <span className="inline-flex items-center gap-1" title={phoneOnline ? dict.phoneOnline : dict.phoneOffline}>
                  <span className={`h-1.5 w-1.5 rounded-full ${phoneOnline ? "bg-emerald-400" : "bg-slate-600"}`} />
                  PH
                </span>
              </div>
            )}
            <button
              data-ui-label="L03: DebugToggle"
              onClick={() => setDebugUi((v) => !v)}
              className={`hidden h-8 w-8 items-center justify-center rounded-full border transition md:flex ${
                debugUi
                  ? "border-sky-400 bg-sky-500/20 text-sky-300"
                  : "border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] hover:text-[var(--m3-text)]"
              }`}
              title="Toggle UI Element Labels (Ctrl+Shift+D)"
            >
              <Bug className="h-3.5 w-3.5" />
            </button>
            <button
              onClick={() => setThemeMode((m) => (m === "dark" ? "light" : "dark"))}
              className="flex h-8 w-8 items-center justify-center rounded-full border border-[var(--m3-border)] bg-[var(--m3-card)] text-[var(--m3-muted)] transition hover:text-[var(--m3-text)]"
              title="Toggle Dark / Light"
            >
              {themeMode === "dark" ? <Sun className="h-3.5 w-3.5" /> : <Moon className="h-3.5 w-3.5" />}
            </button>
          </div>
        </aside>
      )}

      {/* Main Content Surface (strictly bounded, respects right/top/bottom camera & gesture insets) */}
      <main
        data-ui-label="L02: MainSurface"
        style={
          playerCtx
            ? undefined
            : {
                paddingTop: "var(--safe-top)",
                paddingRight: "var(--safe-right)",
                paddingBottom: "var(--safe-bottom)",
              }
        }
        className={`relative min-h-0 min-w-0 flex-1 bg-[var(--m3-surface)] shadow-2xl ${
          playerCtx
            ? "flex h-full w-full flex-col overflow-hidden bg-black"
            : "overflow-y-auto md:mt-1.5 md:rounded-tl-[22px] md:border-l md:border-t md:border-[var(--m3-border)]"
        }`}
      >
        {playerCtx && (
          <div className="flex h-full w-full min-h-0 min-w-0 flex-1 overflow-hidden md:p-3 lg:p-4">
            <PlayerPage
              context={playerCtx}
              dict={dict}
              lanInfo={lanInfo}
              onBack={() => {
                setPlayerCtx(null);
                setPlayerFullscreen(false);
                window.__IZUKO_ANDROID__?.setImmersiveFullscreen?.(false, false);
              }}
              onUpdateContext={(nextCtx) => setPlayerCtx(nextCtx)}
              onFullscreenChange={setPlayerFullscreen}
              onSrConfigChange={handleSrConfigChange}
              onToast={showToast}
            />
          </div>
        )}
        {!playerCtx && selectedAnime && (
          <div className="p-3 pb-8 sm:p-4 md:p-6">
            <AnimeDetailPage
              subject={selectedAnime}
              dict={dict}
              lanInfo={lanInfo}
              srDefault={cfg?.srEnabled ?? true}
              srPreset={cfg?.srPreset ?? "heavy"}
              srTargetHeight={cfg?.srTargetHeight ?? 1080}
              onSrConfigChange={handleSrConfigChange}
              onBack={() => setSelectedAnime(null)}
              onOpenPlayer={openPlayer}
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
        <div className={playerCtx || selectedAnime ? "hidden" : "block pb-6"}>
          {tab === "popular" && (
            <PopularPage
              dict={dict}
              onSelectAnime={openAnime}
              onQuickSearch={() => setTab("search")}
            />
          )}
          {tab === "timeline" && <TimelinePage dict={dict} onSelectAnime={openAnime} />}
          {tab === "search" && <SearchPage dict={dict} onSelectAnime={openAnime} />}
          {tab === "collect" && <CollectPage dict={dict} onSelectAnime={openAnime} />}
          {tab === "history" && <HistoryPage dict={dict} onSelectAnime={openAnime} />}
          {tab === "downloads" && (
            <DownloadsPage
              dict={dict}
              lanInfo={lanInfo}
              srPreset={cfg?.srPreset ?? "heavy"}
              srTargetHeight={cfg?.srTargetHeight ?? 1080}
              onOpenPlayer={openPlayer}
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

      {/* Toast (respects top & right camera cutout safe insets) */}
      {toast && (
        <div
          role="status"
          style={{
            top: "max(0.75rem, var(--safe-top))",
            right: "max(0.75rem, var(--safe-right))",
          }}
          className="fixed z-50 flex max-w-[85vw] items-center gap-2.5 rounded-full border border-[var(--m3-border)] bg-[var(--m3-card-elev)] py-2 pl-4 pr-3 text-xs font-semibold text-[var(--m3-text)] shadow-2xl sm:max-w-md"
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
