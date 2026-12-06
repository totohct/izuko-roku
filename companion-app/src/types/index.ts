export type Language = "en" | "zh-TW";

export interface AppConfig {
  lang: Language;
  deviceId: string;
  deviceName: string;
  role: "pc" | "phone";
  lanPort: number;
  bgmToken: string;
  dandanAppId: string;
  dandanAppSecret: string;
  savedRokuIp: string;
  savedRokuMac: string;
  savedRokuName: string;
  peerPcUrl: string;
  peerPhoneUrl: string;
  srEnabled: boolean;
  srPreset: "fast" | "balanced" | "heavy" | "ultra" | "fsr" | "fsrcnnx" | "soft" | "sharpen";
  srTargetHeight: 720 | 1080 | 1440 | 2160;
  autoUpdateSources: boolean;
}

export interface AnimeSubject {
  id: number;
  title: string;
  originalTitle: string;
  poster: string;
  score: string;
  summary: string;
  date: string;
  eps: number;
  tags: string[];
}

export interface AnimeEpisode {
  id: number;
  sort: number;
  title: string;
  airdate: string;
  duration: string;
  desc: string;
}

export interface AnimeCharacter {
  id: number;
  name: string;
  relation: string;
  image: string;
  actors: string[];
}

export interface CalendarDay {
  weekdayId: number;
  items: AnimeSubject[];
}

export interface DanmakuItem {
  time: number;
  mode: number;
  color: string;
  text: string;
}

export interface VideoSource {
  id: string;
  name: string;
  kind:
    | "maccms_json"
    | "jellyfin"
    | "webdav"
    | "kazumi_rule"
    | "direct_hls"
    | "ani_rss"
    | "izuko_rule"
    | "izuko_json_api"
    | "izuko_web_selector";
  baseUrl: string;
  enabled: boolean;
  priority: number;
  apiKey: string;
  username: string;
  password: string;
  subscriptionUrl: string;
  kazumiRule?: unknown;
  lastCheckedMs?: number | null;
  lastLatencyMs?: number | null;
  lastOk?: boolean | null;
  lastMessage?: string | null;
}

export interface SourceSubscription {
  id: string;
  name: string;
  url: string;
  enabled: boolean;
  lastUpdated?: string;
  sourceCount: number;
}

export interface SourceSearchRoad {
  sourceId: string;
  sourceName: string;
  animeTitle: string;
  animeRef: string;
  roadName: string;
  episodes: { episodeNumber: number; label: string; rawRef: string }[];
}

export interface SourceMatchedTitle {
  animeTitle: string;
  animeRef: string;
  roads: SourceSearchRoad[];
}

export interface SourceSearchGroup {
  sourceId: string;
  sourceName: string;
  sourceKind: string;
  keyword: string;
  status: "success" | "no_result" | "error" | "captcha";
  message: string;
  items: SourceMatchedTitle[];
}

export interface DownloadRecord {
  id: string;
  subjectId: number;
  animeTitle: string;
  episodeNumber: number;
  episodeTitle: string;
  status: "queued" | "downloading" | "completed" | "failed";
  progress: number;
  format: string;
  fileSize: number;
  localPath: string;
  mediaUrl: string;
  deviceId: string;
  deviceName: string;
  deviceRole: string;
  error?: string;
  updatedAt: string;
}

export interface PeerInfo {
  deviceId: string;
  deviceName: string;
  role: "pc" | "phone";
  baseUrl: string;
  superRes: boolean;
  online: boolean;
  lastSeen: string;
}

export interface GpuDeviceInfo {
  name: string;
  vendor: string;
  backend: string;
  vramMb: number;
  vulkanIndex?: number | null;
  vendorDeviceIndex?: number | null;
  encoder: string;
  rocmAvailable: boolean;
  arch?: string | null;
  computeApi?: string | null;
  runtimeVersion?: string | null;
  computeSupported?: boolean;
  hsaOverrideGfxVersion?: string | null;
}

export interface SrCapabilities {
  supportedOnThisDevice: boolean;
  ffmpegAvailable: boolean;
  libplaceboAvailable: boolean;
  gpuEncoder: string;
  availableEncoders: string[];
  rocmAvailable?: boolean;
  cudaAvailable?: boolean;
  hipAvailable?: boolean;
  cudaFiltersAvailable?: boolean;
  amfSrAvailable?: boolean;
  selectedGpu?: GpuDeviceInfo | null;
  detectedGpus?: GpuDeviceInfo[];
}

export interface LanInfo {
  lanBaseUrl: string;
  peers: PeerInfo[];
  srCapabilities: SrCapabilities;
  isAndroid: boolean;
}

export interface PlaybackPlan {
  status: "ready" | "phone_offline_has_download";
  streamUrl: string;
  fallbackStreamUrl: string;
  streamFormat: string;
  origin: "pc_download" | "phone_download" | "pc_sr" | "phone_pc_sr" | "online";
  srSessionId: string;
  srHost: string;
  note: string;
}

export interface RokuDevice {
  ip: string;
  port: number;
  friendlyName: string;
  modelName: string;
  modelNumber: string;
  serialNumber: string;
  wifiMac: string;
  ethernetMac: string;
  powerMode: string;
  supportsWakeOnWlan: boolean;
  developerEnabled: boolean;
}

export interface RokuCastResult {
  ok: boolean;
  usedIp: string;
  method: string;
  message: string;
  unreachable: boolean;
}

export interface FavoriteItem {
  subjectId: number;
  title: string;
  originalTitle: string;
  poster: string;
  score: string;
  summary: string;
  addedAt: string;
}

export interface HistoryItem {
  subjectId: number;
  title: string;
  poster: string;
  episodeNumber: number;
  episodeTitle: string;
  positionSec: number;
  durationSec: number;
  updatedAt: string;
}

export interface ActivePlayerContext {
  subject: AnimeSubject;
  episodeNumber: number;
  episodeTitle: string;
  plan: PlaybackPlan;
  onlineRawUrl: string;
  danmaku: DanmakuItem[];
  resumeSec: number;
  episodes?: AnimeEpisode[];
  srPreset?: AppConfig["srPreset"];
  srTargetHeight?: AppConfig["srTargetHeight"];
  onSelectEpisode?: (
    epNumber: number,
    srOverride?: {
      enabled: boolean;
      preset: AppConfig["srPreset"];
      targetHeight: AppConfig["srTargetHeight"];
    }
  ) => Promise<ActivePlayerContext | null>;
}
