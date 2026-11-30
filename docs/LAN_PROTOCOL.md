# Izuko Roku + Kazumi Companion LAN Protocol (v1)

This document defines the local area network (LAN) communication protocol shared between:
- **Sharp TX-LJ222K Projector** (`roku-channel/`, Roku BrightScript / SceneGraph)
- **PC Companion** (`companion-app/`, Windows Tauri v2, supports Anime4K GPU Super-Resolution)
- **Phone Companion** (`companion-app/`, Android Tauri v2)

All services bind cleanly on LAN without requiring cloud relay servers or Chinese mirrors.

---

## 1. Ports & Discovery

| Service | Transport | Port | Purpose |
|---|---|---|---|
| Companion LAN HTTP API & Media Server | TCP/HTTP | `19800` | Health, downloads, media streaming, source resolution, PC SR HLS |
| Companion UDP Peer Auto-Beacon | UDP Broadcast | `19801` | PC ↔ Phone auto-discovery, DHCP IP change healing, index sync |
| Roku External Control Protocol (ECP) | TCP/HTTP | `8060` | Wake/PowerOn, `/launch/dev`, `/input`, D-pad, keyboard |
| Roku SSDP Discovery | UDP Multicast | `1900` | `239.255.255.250` `ST: roku:ecp` |
| Wake-on-LAN | UDP Broadcast | `9` | Magic packet (`6x 0xFF` + `16x MAC`) |

### UDP Peer Beacon (`:19801`)
Broadcast every 10s (and immediately on startup) to `255.255.255.255:19801`:
```json
{
  "magic": "IZUKO_PEER_V1",
  "deviceId": "uuid-v4",
  "deviceName": "My-PC",
  "role": "pc",
  "httpPort": 19800,
  "superRes": true
}
```
When a peer transitions `offline -> online`, the receiver updates its `PeerRegistry` with the packet's source IP (healing DHCP IP changes) and immediately calls `POST /api/downloads/index/sync` to exchange download metadata.

---

## 2. Companion HTTP API (`http://<host>:19800`)

### `GET /api/health`
Returns capabilities and LAN identity:
```json
{
  "deviceId": "pc-01",
  "deviceName": "Workstation",
  "role": "pc",
  "version": "1.0.0",
  "capabilities": {
    "superRes": true,
    "ffmpegAvailable": true,
    "gpuEncoder": "h264_nvenc",
    "libplaceboAvailable": true,
    "downloads": true
  },
  "lanBaseUrl": "http://192.168.1.50:19800"
}
```

### `GET /api/downloads`
Returns all download records on this device:
```json
[
  {
    "id": "dl-12345",
    "subjectId": 424883,
    "animeTitle": "Frieren",
    "episodeNumber": 1,
    "episodeTitle": "The Journey's End",
    "status": "completed",
    "progress": 1.0,
    "format": "hls",
    "fileSize": 314572800,
    "mediaUrl": "http://192.168.1.50:19800/media/dl-12345/index.m3u8",
    "deviceId": "pc-01",
    "deviceName": "Workstation",
    "deviceRole": "pc",
    "updatedAt": "2026-11-30T20:00:00Z"
  }
]
```

### `POST /api/downloads`
Queues an offline download (called by Roku or a peer):
```json
{
  "subjectId": 424883,
  "animeTitle": "Frieren",
  "episodeNumber": 1,
  "episodeTitle": "The Journey's End",
  "streamUrl": "https://cdn.example.com/ep1/index.m3u8",
  "headers": { "Referer": "https://example.com" },
  "sourceId": "maccms-1"
}
```

### `DELETE /api/downloads/:id`
Deletes a local download and cleans its files.

### `GET /api/downloads/index` & `POST /api/downloads/index/sync`
Lightweight metadata index `{ deviceId, deviceName, role, items: [{ subjectId, episodeNumber, animeTitle, episodeTitle, updatedAt }] }`.
Cached locally in `peer_index.json` (and `knownPhoneDownloadsJson` on Roku) so PC & Roku still know when an episode is downloaded on the Phone even while the Phone app is closed.

### `GET /media/:id/video` & `GET /media/:id/index.m3u8` & `GET /media/:id/:segment`
Serves downloaded MP4/MKV (with HTTP `Range` support) and rewritten offline HLS playlists + `.ts`/`.m4s` segments.

### `GET /api/sources` & `POST /api/sources/resolve`
- `GET /api/sources`: Returns active dynamic source definitions so Roku stays synced with updated source subscriptions.
- `POST /api/sources/resolve`: Allows Roku to ask PC/Phone to resolve complex Kazumi XPath/API rules into direct playable stream URLs (`{ keyword, subjectId, episodeNumber }`).

### `POST /api/sr/start` (PC-Only)
Starts an FFmpeg + Anime4K GLSL 1080p HLS relay session:
```json
{
  "streamUrl": "http://192.168.1.77:19800/media/dl-99/index.m3u8",
  "fallbackStreamUrl": "https://cdn.example.com/ep1/index.m3u8",
  "headers": {},
  "preset": "cosy",
  "targetHeight": 1080,
  "resumeSec": 0
}
```
Response:
```json
{
  "sessionId": "sr-abc123",
  "hlsUrl": "http://192.168.1.50:19800/sr/sr-abc123/index.m3u8",
  "encoder": "h264_nvenc",
  "preset": "cosy",
  "usedLibplacebo": true
}
```

### `POST /api/sr/heartbeat/:sessionId` & `DELETE /api/sr/:sessionId`
- Heartbeat keeps the FFmpeg session alive (reaper terminates sessions idle > 90s) and returns:
  `{ "status": "ok" | "fallback", "fallbackStreamUrl": "...", "positionOffset": 0 }`.
- `DELETE` stops FFmpeg immediately and removes temporary HLS segments.

### `GET /sr/:sessionId/index.m3u8` & `GET /sr/:sessionId/:segment`
Serves the upscaled 1080p H.264 High@4.1 + AAC stereo HLS stream.

---

## 3. Roku ECP Deep-Link & `roInput` Payloads (`http://<roku-ip>:8060`)

- Cold launch: `POST /launch/dev?<query>`
- Hot switch while running: `POST /input?<query>`

### Action `play`
Query parameters:
- `action=play`
- `mediaType=episode`
- `contentId=<subjectId>`
- `episode=<episodeNumber>`
- `title=<animeTitle>`
- `episodeTitle=<episodeTitle>`
- `streamUrl=<encodedStreamUrl>`
- `fallbackStreamUrl=<encodedDirectUrl>`
- `streamFormat=hls|mp4|dash|mkv`
- `resumeSec=<integer>`
- `danmakuId=<integer>`
- `srSessionId=<string>`
- `srHost=<encodedPcBaseUrl>`
- `origin=pc_download|phone_download|pc_sr|online`

### Action `syncConfig`
Query parameters:
- `action=syncConfig`
- `pcUrl=<encoded>`
- `phoneUrl=<encoded>`
- `bgmToken=<encoded>`
- `dandanAppId=<encoded>`
- `dandanAppSecret=<encoded>`
- `lang=en|zh-TW`
- `sourcesJson=<encoded>`

---

## 4. Disconnection & Failover State Machine

1. **Downloaded-First Hierarchy**:
   1. Local device download
   2. Peer LAN download (PC ↔ Phone)
   3. Known-on-Phone offline index hit → prompt *"Open Phone app on Wi-Fi to stream/upscale, or Stream Online"*
   4. Dynamic online source (on-demand resolution with automatic fallback)
2. **PC Disconnect Mid-Playback (during Anime4K SR)**:
   - Roku / Phone detects video error / stall (>10s) or 2 missed `/api/sr/heartbeat` calls.
   - Immediately switches `Video` source to `fallbackStreamUrl` at `lastKnownPosition` and clears `srSessionId`.
   - Polls PC `/api/health` every 30s so user can optionally re-enable SR if PC returns.
3. **Phone Disconnect Mid-Playback (during Phone Download Streaming)**:
   - **On Roku**: Switches to `fallbackStreamUrl` at `lastKnownPosition` (or shows Retry / Exit dialog if offline-only).
   - **On PC**: If FFmpeg fails reading the Phone LAN URL and `fallbackStreamUrl` is present, PC respawns FFmpeg with `-ss <lastKnownPosition>` on `fallbackStreamUrl` or notifies heartbeat with `status: "fallback"`.
4. **PC Offline Before Playback**:
   - Roku and Phone run 100% independently in Direct Mode.
   - Roku queues download requests in `pendingDownloadsJson` if both PC and Phone are offline and auto-flushes them when either reconnects.
5. **Projector Unreachable on Cast**:
   - Companion sends WoL + ECP `PowerOn`, polls `/query/device-info` up to 12s, performs an SSDP re-scan for DHCP IP changes, and if still unreachable offers **Retry / Re-scan / Play on This Device Instead**.
