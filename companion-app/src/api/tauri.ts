import { invoke } from "@tauri-apps/api/core";
import type {
  AnimeCharacter,
  AnimeEpisode,
  AnimeSubject,
  AppConfig,
  CalendarDay,
  DanmakuItem,
  DownloadRecord,
  FavoriteItem,
  HistoryItem,
  LanInfo,
  PlaybackPlan,
  RokuCastResult,
  RokuDevice,
  SourceSearchGroup,
  SourceSearchRoad,
  SourceSubscription,
  SrCapabilities,
  VideoSource,
} from "../types";

export const api = {
  getConfig: () => invoke<AppConfig>("get_config"),
  saveConfig: (config: AppConfig) => invoke<void>("save_config", { config }),
  getLanInfo: () => invoke<LanInfo>("get_lan_info"),
  getSrCapabilities: () => invoke<SrCapabilities>("get_sr_capabilities"),

  fetchTrending: () => invoke<AnimeSubject[]>("fetch_trending"),
  fetchByTag: (tag: string) => invoke<AnimeSubject[]>("fetch_by_tag", { tag }),
  fetchCalendar: () => invoke<CalendarDay[]>("fetch_calendar"),
  searchBangumi: (keyword: string) => invoke<AnimeSubject[]>("search_bangumi", { keyword }),
  fetchSubjectDetail: (subjectId: number) =>
    invoke<[AnimeSubject, AnimeEpisode[]]>("fetch_subject_detail", { subjectId }),
  fetchSubjectCharacters: (subjectId: number) =>
    invoke<AnimeCharacter[]>("fetch_subject_characters", { subjectId }),
  fetchDanmaku: (subjectId: number, episodeNumber: number) =>
    invoke<DanmakuItem[]>("fetch_danmaku", { subjectId, episodeNumber }),

  listSources: () => invoke<VideoSource[]>("list_sources"),
  saveSource: (source: VideoSource) => invoke<void>("save_source", { source }),
  deleteSource: (id: string) => invoke<void>("delete_source", { id }),
  importKazumiRule: (ruleJson: string) =>
    invoke<VideoSource>("import_kazumi_rule", { ruleJson }),

  listSubscriptions: () => invoke<SourceSubscription[]>("list_subscriptions"),
  addSubscription: (name: string, url: string) =>
    invoke<SourceSubscription>("add_subscription", { name, url }),
  deleteSubscription: (id: string) => invoke<void>("delete_subscription", { id }),
  updateAllSubscriptions: () => invoke<number>("update_all_subscriptions"),
  testAllSources: () =>
    invoke<{ sourceId: string; ok: boolean; latencyMs: number; message: string }[]>("test_all_sources"),
  searchSourcesForAnime: (keyword: string) =>
    invoke<SourceSearchRoad[]>("search_sources_for_anime", { keyword }),
  searchSourcesGrouped: (keyword: string, sourceId?: string) =>
    invoke<SourceSearchGroup[]>("search_sources_grouped", { keyword, sourceId }),
  resolveStreamUrl: (sourceId: string, rawRef: string) =>
    invoke<string>("resolve_stream_url", { sourceId, rawRef }),

  planPlayback: (request: {
    subjectId: number;
    episodeNumber: number;
    onlineStreamUrl: string;
    headers?: Record<string, string>;
    target: "self" | "roku";
    preferSr: boolean;
    srPreset?: AppConfig["srPreset"];
    srTargetHeight?: AppConfig["srTargetHeight"];
    skipPhonePrompt?: boolean;
    resumeSec?: number;
  }) => invoke<PlaybackPlan>("plan_playback", { request }),

  stopSrSession: (sessionId: string, srHost: string) =>
    invoke<void>("stop_sr_session", { sessionId, srHost }),

  listFavorites: () => invoke<FavoriteItem[]>("list_favorites"),
  toggleFavorite: (item: FavoriteItem) => invoke<boolean>("toggle_favorite", { item }),
  listHistory: () => invoke<HistoryItem[]>("list_history"),
  saveHistory: (item: HistoryItem) => invoke<void>("save_history", { item }),

  listAllDownloads: () => invoke<DownloadRecord[]>("list_all_downloads"),
  queueLocalDownload: (request: {
    subjectId: number;
    animeTitle: string;
    episodeNumber: number;
    episodeTitle: string;
    streamUrl: string;
    headers?: Record<string, string>;
    sourceId?: string;
  }) => invoke<DownloadRecord>("queue_local_download", { request }),
  deleteLocalDownload: (id: string) => invoke<void>("delete_local_download", { id }),

  discoverRoku: () => invoke<RokuDevice[]>("discover_roku"),
  castToRoku: (payload: {
    subjectId: number;
    episodeNumber: number;
    title: string;
    episodeTitle: string;
    streamUrl: string;
    fallbackStreamUrl: string;
    streamFormat: string;
    resumeSec: number;
    danmakuId: number;
    srSessionId: string;
    srHost: string;
    origin: string;
  }) => invoke<RokuCastResult>("cast_to_roku", { payload }),
  rokuKeypress: (ip: string, key: string) => invoke<void>("roku_keypress", { ip, key }),
  rokuSendText: (ip: string, text: string) => invoke<void>("roku_send_text", { ip, text }),
  rokuSyncConfig: (ip: string) => invoke<void>("roku_sync_config", { ip }),
  rokuDeployChannel: (ip: string, password: string, channelDir?: string) =>
    invoke<string>("roku_deploy_channel", { ip, password, channelDir }),
};
