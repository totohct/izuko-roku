import { useEffect, useState } from "react";
import { Calendar, Download, Flame, Heart, History, Layers, Search, Settings, Tv } from "lucide-react";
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
import { SettingsPage } from "./pages/SettingsPage";
import { SourcesPage } from "./pages/SourcesPage";
import { TimelinePage } from "./pages/TimelinePage";
import type { ActivePlayerContext, AnimeSubject, AppConfig, Language, LanInfo } from "./types";

type TabId = "popular" | "timeline" | "search" | "collect" | "history" | "downloads" | "remote" | "sources" | "settings";

export function App() {
  const [tab, setTab] = useState<TabId>("popular");
  const [lang, setLang] = useState<Language>("en");
  const [cfg, setCfg] = useState<AppConfig | null>(null);
  const [lanInfo, setLanInfo] = useState<LanInfo | null>(null);
  const [selectedAnime, setSelectedAnime] = useState<AnimeSubject | null>(null);
  const [playerCtx, setPlayerCtx] = useState<ActivePlayerContext | null>(null);
  const [toast, setToast] = useState("");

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

  const showToast = (msg: string) => {
    setToast(msg);
    setTimeout(() => setToast((cur) => (cur === msg ? "" : cur)), 4000);
  };

  const navItems: { id: TabId; label: string; icon: React.ReactNode }[] = [
    { id: "popular", label: dict.navPopular, icon: <Flame className="h-4 w-4" /> },
    { id: "timeline", label: dict.navTimeline, icon: <Calendar className="h-4 w-4" /> },
    { id: "search", label: dict.navSearch, icon: <Search className="h-4 w-4" /> },
    { id: "collect", label: dict.navCollect, icon: <Heart className="h-4 w-4" /> },
    { id: "history", label: dict.navHistory, icon: <History className="h-4 w-4" /> },
    { id: "downloads", label: dict.navDownloads, icon: <Download className="h-4 w-4" /> },
    { id: "remote", label: dict.navRemote, icon: <Tv className="h-4 w-4" /> },
    { id: "sources", label: dict.navSources, icon: <Layers className="h-4 w-4" /> },
    { id: "settings", label: dict.navSettings, icon: <Settings className="h-4 w-4" /> },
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
    <div className="flex min-h-screen flex-col bg-[#0e1117] text-slate-100 md:flex-row">
      {/* Desktop Kazumi Side Rail */}
      <aside className="hidden w-56 shrink-0 flex-col border-r border-slate-800 bg-[#121620] p-4 md:flex">
        <div className="mb-6 px-2">
          <div className="text-lg font-extrabold tracking-tight text-accent">{dict.appTitle}</div>
          <div className="mt-2 flex flex-wrap gap-1.5 text-[10px]">
            <span className={`rounded px-2 py-0.5 ${pcOnline ? "bg-emerald-500/20 text-emerald-300" : "bg-slate-800 text-slate-400"}`}>
              {pcOnline ? dict.pcOnline : dict.pcOffline}
            </span>
            <span className={`rounded px-2 py-0.5 ${phoneOnline ? "bg-emerald-500/20 text-emerald-300" : "bg-slate-800 text-slate-400"}`}>
              {phoneOnline ? dict.phoneOnline : dict.phoneOffline}
            </span>
          </div>
        </div>
        <nav className="flex-1 space-y-1">
          {navItems.map((n) => (
            <button
              key={n.id}
              onClick={() => {
                setPlayerCtx(null);
                setSelectedAnime(null);
                setTab(n.id);
              }}
              className={`flex w-full items-center gap-3 rounded-xl px-3 py-2.5 text-sm font-medium transition ${
                tab === n.id && !selectedAnime && !playerCtx
                  ? "bg-accent text-white"
                  : "text-slate-300 hover:bg-slate-800"
              }`}
            >
              {n.icon}
              <span>{n.label}</span>
            </button>
          ))}
        </nav>
      </aside>

      {/* Main Content */}
      <main className="flex-1 overflow-y-auto p-4 pb-24 md:p-6 md:pb-6">
        {playerCtx ? (
          <PlayerPage
            context={playerCtx}
            dict={dict}
            lanInfo={lanInfo}
            onBack={() => setPlayerCtx(null)}
            onToast={showToast}
          />
        ) : selectedAnime ? (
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
        ) : (
          <>
            {tab === "popular" && <PopularPage dict={dict} onSelectAnime={setSelectedAnime} />}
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
                onConfigSaved={(next) => {
                  setCfg(next);
                  setLang(next.lang);
                  refreshLan();
                }}
                onToast={showToast}
              />
            )}
          </>
        )}
      </main>

      {/* Mobile Bottom Nav (Android) */}
      <nav className="fixed bottom-0 left-0 right-0 z-30 flex justify-around border-t border-slate-800 bg-[#121620] py-2 md:hidden">
        {navItems.slice(0, 6).map((n) => (
          <button
            key={n.id}
            onClick={() => {
              setPlayerCtx(null);
              setSelectedAnime(null);
              setTab(n.id);
            }}
            className={`flex flex-col items-center gap-0.5 px-2 py-1 text-[10px] ${
              tab === n.id ? "text-accent" : "text-slate-400"
            }`}
          >
            {n.icon}
            <span>{n.label}</span>
          </button>
        ))}
        <button
          onClick={() => {
            setPlayerCtx(null);
            setSelectedAnime(null);
            setTab(tab === "remote" ? "settings" : "remote");
          }}
          className={`flex flex-col items-center gap-0.5 px-2 py-1 text-[10px] ${
            tab === "remote" || tab === "settings" ? "text-accent" : "text-slate-400"
          }`}
        >
          <Tv className="h-4 w-4" />
          <span>{dict.navRemote}</span>
        </button>
      </nav>

      {/* Toast */}
      {toast && (
        <div className="fixed right-4 top-4 z-50 rounded-xl border border-slate-700 bg-[#1c2333] px-4 py-2.5 text-sm font-medium text-white shadow-xl">
          {toast}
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
