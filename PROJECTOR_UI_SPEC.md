# HCT TV CINEMA OS — 10-Foot Projector UI Specification

**Canonical Baseline:** Extracted pixel-for-pixel from the approved `Explore` HTML (`d:\TV_app\.stitch\projector\canonical\01-explore.html`).  
**Target Hardware:** Sharp Roku TV Projector (`TX-LJ222K`, 1080p logical coordinate space `1920×1080`, 10-foot living-room viewing distance).  
**Rule of Consistency:** Every Projector view MUST inherit the exact viewport lock, color tokens, typography scale, Material Symbols icon set, border radii, elevation/glow rules, navigation rail geometry, and hardware remote footer legend defined below. Do **not** alter rail dimensions, invent new accent hues, restore white system focus frames, or introduce unsupported remote buttons.

---

## 1. Viewport, Shell & Grid Geometry

| Layer / Container | Exact Dimensions & Position | Spacing / Padding / Gap | Overflow / Z-Index |
| :--- | :--- | :--- | :--- |
| **Root Viewport (`<body>`)** | `width: 1920px; height: 1080px` (`max-width: 1920px; max-height: 1080px`) | `margin: 0; padding: 0` | `overflow: hidden`, `position: relative`, `::-webkit-scrollbar { display: none; }` |
| **Fixed Left Navigation Rail (`<aside>`)** | `fixed left-0 top-0`, `width: 280px`, `height: 1080px` (`h-full w-[280px]`) | `py-8 px-6` (`32px` top/bottom, `24px` left/right), `justify-between` | `z-50` |
| **Main 16:9 Stage Wrapper** | `pl-[280px]`, `width: 1920px; height: 1080px` (`1640×1080` usable stage) | `flex flex-col justify-between relative` | `overflow: hidden` |
| **Main Content Column (`<main>`)** | `width: 1640px; height: 1080px` (inner printable width **`1560px`** after padding) | `px-10` (`40px` L/R), `pt-5` (`20px` top), `pb-16` (`64px` bottom), `gap-6` (`24px` vertical stack) | `overflow: hidden` |
| **Full-Bleed Stage Views (`02 Details`, `08 Player OSD`)** | `width: 1920px; height: 1080px` (Left rail hidden to maximize cinema immersion) | Outer safe margin `px-12` (`48px`), `pt-6` (`24px`), `pb-20` (`80px`) | `overflow: hidden` |
| **Poster Grid (`grid-cols-5`)** | 5 equal columns inside `1560px` (`gap-5` = `20px` gutter → **`296px` card width**) | `gap-5 pt-1 pb-1` | `2:3` poster frame (`296×444px` per card) |
| **Floating Remote Footer Pill** | `fixed bottom-4 left-[280px] right-0` (full-width `left-0` on rail-less screens) | `px-6` container, pill `px-7 py-2.5 gap-5` | `z-50`, `pointer-events-none` wrapper / `pointer-events-auto` pill |

---

## 2. Color Palette & Surface Tokens

### 2.1 Core Canvas & Surfaces
| Token Name | Hex / Value | Tailwind / CSS Usage | Functional Role |
| :--- | :--- | :--- | :--- |
| `background-dark` | `#090B10` | `bg-[#090B10]` | Primary 10-foot cinema canvas background & gradient scrim stop (avoids pure `#000000` projector halation) |
| `rail-glass` | `rgba(9, 11, 16, 0.95)` | `bg-[#090B10]/95 backdrop-blur-2xl` | Fixed left navigation rail fill |
| `surface` | `#0E121B` | `bg-[#0E121B]` | Hero card base, unfocused poster card frame, footer/badge backdrop |
| `surface-overlay` | `rgba(14, 18, 27, 0.95)` | `bg-[#0E121B]/95` / `bg-[#0E121B]/90` | Floating remote legend pill (`95%`), poster rating badge (`90%`) |
| `surface-container` | `#151B28` | `bg-[#151B28]` / `bg-[#151B28]/80` / `/95` | Active nav item, machine status card, row counter pill, secondary CTA pills, keycaps |
| `surface-container-high` | `#1E2536` | `bg-[#1E2536]` | Focused/hover state for secondary buttons and elevated interactive containers |
| `keycap-return-bg` | `#1A202C` | `bg-[#1A202C]` | `[←]` Return keycap background inside remote legend |
| `modal-scrim` | `rgba(5, 7, 12, 0.85)` | `bg-[#05070C]/85 backdrop-blur-xl` | Full-viewport dim backdrop for `CjkKeyboardDialog` and modal overlays |

### 2.2 Borders & Dividers
| Token | Value | Usage |
| :--- | :--- | :--- |
| `border-shell` | `#1B2232` | `border-r border-[#1B2232]` (left rail edge), `border-[#1B2232]` (hero panel border) |
| `border-card` | `#232B3E` | `border-[#232B3E]` (rail status cards, active nav box, poster frames, pills, keycaps) |
| `border-footer` | `#1F273A` | `border-[#1F273A]` (floating bottom remote legend pill) |
| `border-keycap` | `#2D3748` | `border-[#2D3748]` (`[←]` keycap border) |
| `border-glass` | `rgba(255, 255, 255, 0.10)` | `border-white/10` (poster rating glass badge) |
| `divider-pipe` | `#475569` | `text-slate-600` (`|` separators in remote legend) |

### 2.3 Brand, Accents & Status
| Token | Value | Usage |
| :--- | :--- | :--- |
| `primary` | `#6C8CFF` | Active nav bar & icon, focused ring (`ring-2 ring-[#6C8CFF]`), primary CTA fill, Row 1 indicator pill bar, centered Play circle, `OK` keycap, `4K 120Hz` / `FLAC 24-bit` labels, `wifi` icon |
| `primary-focus` | `#85A1FF` | Primary CTA hover/focus tint |
| `brand-rose-from` | `#E11D48` (`rose-600`) | Brand TV square gradient start + Admin user avatar circle (`28×28px`) |
| `brand-rose-to` | `#F43F5E` (`rose-500`) | Brand TV square gradient end |
| `status-online` | `#34D399` (`emerald-400`) | PC Online pulsing dot, `memory` icon, Row 2 `Airing Today` bar, `4K HDR` & NVMe cache highlights |
| `rating-amber` | `#FFD166` | Filled `star` icon inside Hero MAL pill and poster card rating badges |

### 2.4 Text Colors
| Token | Hex | Usage |
| :--- | :--- | :--- |
| `text-primary` | `#FFFFFF` (`text-white`) | Brand lockup, Hero `h1`, card `h3` titles, active nav text, status values, rating numbers |
| `text-slate-100` | `#F8FAFC` / `#F1F5F9` | Base body text, `OK Select` legend text |
| `text-slate-200` | `#E2E8F0` | Hero synopsis, telemetry (`HIP 99.4%`), keycap labels, `"View All"` / `"View schedule"` links |
| `text-slate-300` | `#CBD5E1` | Subtitles (`薬屋のひとりごと · Ep 24`), `SEASON 1 COMPLETED`, `10GbE Connected`, `ROW 1 OF 5` |
| `text-slate-400` | `#94A3B8` | Unfocused nav items, machine subline (`RX 9070 XT HIP Ready`), `MAL` label |
| `text-slate-500` | `#64748B` | Metadata bullet dot separators (`•`) |
| `text-on-primary` | `#090B10` | Text/icon color inside solid `#6C8CFF` pills (`Play`, `FOCUSED`, centered Play button, `OK` keycap) |

---

## 3. Typography Rules & Exact Font Sizes

### 3.1 Font Sources
- **HTML / Stitch Mockups:**
  - `https://fonts.googleapis.com/css2?family=Public+Sans:ital,wght@0,300..900;1,300..900&family=Inter:wght@300;400;500;600;700;800;900&display=swap`
  - **Headline / Display / Body Stack:** `'Public Sans', sans-serif` (with clean CJK fallback when rendered on browser/Roku).
  - **Monospace Stack (`font-mono`):** Technical badges, telemetry (`HIP 99.4%`), episode/season counters, timestamps (`tabular-nums`), and hardware remote legend.
- **Roku SceneGraph Runtime Mapping:**
  - Every rendered Roku text node uses **`pkg:/fonts/cjk.ttf`** (`wqy-microhei` SC + TC + JP + Latin + `★▼▶` subset) so Traditional Chinese, Simplified Chinese, and Japanese glyphs never degrade to `□□` tofu squares. Native Roku system `StandardKeyboardDialog` is strictly banned; use custom `CjkKeyboardDialog`.

### 3.2 Element-by-Element Font Scale (1920×1080 Canvas, `2xl` Breakpoint Active)
| UI Element | Font Role | Size | Weight | Tracking / Leading | Color |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Hero Title (`h1`) | Headline | **`48px`** (`2xl:text-5xl`) | `900` (`font-black`) | `tracking-tight`, `leading-tight` | `#FFFFFF` (`drop-shadow-[0_4px_16px_rgba(0,0,0,0.9)]`) |
| Row 1 Heading (`h2`) | Headline | **`30px`** (`xl:text-3xl`) | `900` (`font-black`) | `tracking-tight` | `#FFFFFF` (`span` CJK `font-bold`) |
| Brand Wordmark (`HCT TV`) | Headline | **`24px`** (`text-2xl`) | `900` (`font-black`) | `tracking-wider`, `uppercase`, `leading-none` | `#FFFFFF` |
| Row 2 Heading (`h2`) | Headline | **`24px`** (`xl:text-2xl`) | `900` (`font-black`) | `tracking-tight` | `#FFFFFF` (CJK `text-slate-300 font-bold`) |
| Hero Synopsis (`p`) | Body | **`18px`** (`xl:text-lg`) | `500` (`font-medium`) | `leading-relaxed`, `line-clamp-2` | `#E2E8F0` |
| Hero Primary CTA (`Play ...`) | Headline | **`18px`** (`xl:text-lg`) | `900` (`font-black`) | default | `#090B10` |
| Poster Card Title (`h3`) | Headline | **`18px`** (`xl:text-lg`) | `900` focused / `700` idle | `truncate` (single line) | `#FFFFFF` |
| Left Rail Nav Item (`<a>`) | Body | **`17px`** (`text-[17px]`) | `700` active / `500` idle | `tracking-wide` | `#FFFFFF` active / `#94A3B8` idle |
| Hero Secondary CTA | Headline | **`16px`** (`text-base`) | `700` (`font-bold`) | default | `#FFFFFF` / `#E2E8F0` |
| Action Link (`View schedule`) | Mono | **`16px`** | `600` (`font-semibold`) | default | `#E2E8F0` |
| Hero JP & NVMe Subline | Mono/Body | **`15px`** (`xl:text-[15px]`) | `700` (`font-bold`, NVMe `400`) | `tracking-wider` | `#6C8CFF` / `#CBD5E1` / `#34D399` |
| Hero Score (`8.8`) | Headline | **`14px`** (`text-sm`) | `800` (`font-extrabold`) | default | `#FFFFFF` |
| Hero Tech Specs (`2023 • ...`) | Mono | **`14px`** (`xl:text-sm`) | `500`–`800` | default | `#E2E8F0` (`4K HDR` `#34D399`, `FLAC` `#6C8CFF`) |
| Section Pill (`ROW 1 OF 5`) | Mono | **`14px`** (`text-sm`) | `700` (`font-bold`) | default | `#CBD5E1` |
| Card Subtitle & Rating Number | Body / Mono | **`14px`** (`text-sm`) | `500` subtitle / `900` rating | `truncate` on subtitle | `#CBD5E1` sub, `#FFFFFF` score, `#6C8CFF` badge |
| Machine Title (`PC Online ...`) | Body | **`14px`** (`text-sm`) | `700` (`font-bold`) | `tracking-wide`, `truncate` | `#FFFFFF` |
| Brand Subtitle (`CINEMA OS`) | Body | **`12px`** (`text-xs`) | `700` (`font-bold`) | `tracking-widest`, `uppercase` | `#6C8CFF` |
| Machine Subline (`RX 9070 XT...`) | Mono | **`12px`** (`text-xs`) | `500` (`font-medium`) | `truncate` | `#94A3B8` |
| Telemetry (`HIP 99.4%`) / `Admin` | Mono / Body | **`12px`** (`text-xs`) | `600` / `700` | `tracking-wide` | `#E2E8F0` / `#FFFFFF` |
| `10GbE Connected` | Mono | **`12px`** (`text-xs`) | `600` (`font-semibold`) | `tracking-wider`, `uppercase` | `#CBD5E1` |
| `FOCUSED` Badge / Remote Keycaps | Headline / Mono | **`12px`** (`text-xs`) | `900` (`OK`/`FOCUSED`), `600`–`700` others | `tracking-wider` (`FOCUSED`) | `#090B10` on primary / `#E2E8F0` on dark |

---

## 4. Icon System (Google Material Symbols Outlined)

- **Stylesheet Source:**  
  `https://fonts.googleapis.com/css2?family=Material+Symbols+Outlined:wght,FILL@100..700,0..1&display=swap`
- **Usage Rule:** Outline (`FILL 0`) for navigation, secondary buttons, utility actions, and footer arrows; Solid (`FILL 1`, `font-variation-settings: 'FILL' 1`) strictly for `star` rating badges and `play_arrow` playback buttons.

### 4.1 Complete Icon Inventory
| Surface / Component | Glyph Name | Size | `FILL` | Color | Container / Backdrop |
| :--- | :--- | :--- | :--- | :--- | :--- |
| Brand Logo | `tv_gen` | `32px` | `0` | `#FFFFFF` | `56×56px` `rounded-2xl` `rose-600→rose-500` glow box |
| Rail: Telemetry | `memory` | `20px` | `0` | `#34D399` | Inline left of `HIP 99.4%` |
| Rail: User Avatar | `person` | `16px` | `0` | `#FFFFFF` | `28×28px` `rounded-full` `#E11D48` circle |
| Rail: Explore | `explore` | `26px` | `0` | `#6C8CFF` (active) / `#94A3B8` (idle) | Left rail `nav > a` |
| Rail: Schedule | `calendar_today` | `26px` | `0` | `#6C8CFF` (active) / `#94A3B8` (idle) | Left rail `nav > a` |
| Rail: Search | `search` | `26px` | `0` | `#6C8CFF` (active) / `#94A3B8` (idle) | Left rail `nav > a` |
| Rail: Watchlist | `bookmark` | `26px` | `0` | `#6C8CFF` (active) / `#94A3B8` (idle) | Left rail `nav > a` |
| Rail: LAN Downloads | `download` | `26px` | `0` | `#6C8CFF` (active) / `#94A3B8` (idle) | Left rail `nav > a` |
| Rail: Settings | `settings` | `26px` | `0` | `#6C8CFF` (active) / `#94A3B8` (idle) | Left rail `nav > a` |
| Rail Footer Network | `wifi` | `22px` | `0` | `#6C8CFF` | Left of `10GbE Connected` |
| Hero Star Rating | `star` | `20px` | **`1`** | `#FFD166` | Rating pill `bg-[#151B28]/95 border-[#232B3E]` |
| Hero Play CTA | `play_arrow` | `26px` | **`1`** | `#090B10` | Inside `bg-[#6C8CFF]` primary button |
| Hero Details CTA | `movie_filter` | `22px` | `0` | `#94A3B8` | Inside `bg-[#151B28]/95` secondary pill |
| Hero Bookmark CTA | `bookmark_add` | `24px` | `0` | `#FFFFFF` | `44×44px` circular icon button |
| Poster Card Star | `star` | `18px` | **`1`** | `#FFD166` | Top-right glass pill (`bg-[#0E121B]/90`) |
| Poster Card Center Play | `play_arrow` | `32px` | **`1`** | `#090B10` | Centered `56×56px` `rounded-full bg-[#6C8CFF]` on focused card |
| Remote `[←]` Keycap | `arrow_back` | `16px` | `0` | `#E2E8F0` | Inside `px-3 py-1 rounded-full bg-[#1A202C] border-[#2D3748]` |
| Sub-Page Contextual Icons | `arrow_back`, `backspace`, `keyboard`, `language`, `hard_drive`, `folder_open`, `pause`, `skip_next`, `skip_previous`, `subtitles`, `auto_awesome`, `hd`, `check_circle`, `schedule`, `tune`, `delete` | `18px–26px` | `0` (`1` on active checks/play) | `#6C8CFF` / `#FFFFFF` / `#94A3B8` / `#34D399` | Same `Material Symbols Outlined` font & container tokens |

---

## 5. Radius, Borders, Shadows, Scrims & Focus FX

### 5.1 Corner Radii
- `24px` (`rounded-3xl`): Hero Banner container, major modal & player OSD containers.
- `16px` (`rounded-2xl`): Brand logo tile, all rail status/telemetry/network cards, rail nav items, all `2:3` poster card containers, sub-page panel & settings cards, `CjkKeyboardDialog` surface.
- `9999px` (`rounded-full`): Status badges, section indicator bars (`w-3 h-7`), primary & secondary hero CTA buttons, watchlist circle, star rating badges, `FOCUSED` pill, centered play circle, bottom floating remote legend pill, `[←]` Return keycap.
- `4px` (`rounded`): Compact `OK`, `◀ ▶`, and `▲ / ▼` hardware keycaps inside the remote footer pill.

### 5.2 Elevation, Shadows & Glows
- **Left Rail:** `shadow-[6px_0_30px_rgba(0,0,0,0.8)]`
- **Brand Rose Emblem:** `shadow-[0_0_24px_rgba(225,29,72,0.5)]`
- **Online Green Dot:** `shadow-[0_0_8px_#34D399]`
- **Active Nav Item Box:** `shadow-[0_0_24px_rgba(108,140,255,0.22)]`; **Left Indicator Pill (`4px` wide):** `shadow-[0_0_12px_#6C8CFF]`
- **Hero Panel:** `shadow-2xl`; **Primary Play CTA:** `shadow-[0_0_24px_rgba(108,140,255,0.7)]`
- **Row Indicator Bars:** Row 1 `shadow-[0_0_14px_#6C8CFF]`; Row 2 `shadow-[0_0_12px_#34D399]`
- **Focused Poster Card (`drawFocusFeedback="false"` — NO white system wireframe):**
  - Card scale: `scale-[1.03] z-20`
  - Poster frame: `ring-2 ring-[#6C8CFF] shadow-[0_0_30px_rgba(108,140,255,0.45)]` (replaces idle `border border-[#232B3E] shadow-lg`)
  - `FOCUSED` pill shadow: `shadow-[0_0_12px_rgba(108,140,255,0.6)]`
  - Center Play circle shadow: `shadow-[0_0_24px_rgba(108,140,255,0.9)]`

### 5.3 Multi-Stop Gradient Scrims
- **Hero Backdrop Scrims (3 layers):**
  1. Left horizontal scrim: `bg-gradient-to-r from-[#090B10] via-[#090B10]/85 via-45% to-transparent`
  2. Bottom vertical scrim: `bg-gradient-to-t from-[#090B10] via-[#090B10]/60 via-30% to-transparent`
  3. Top-right ambient indigo glow: `bg-[radial-gradient(ellipse_at_top_right,rgba(108,140,255,0.22),transparent_70%)]`
- **Poster Card Vignette:** `bg-gradient-to-t from-[#090B10]/90 via-transparent to-black/40` (`to-black/50` when focused)

---

## 6. Component Dimensions & Structure Summary

1. **Left Navigation Rail (`280×1080px`):**
   - Header Lockup (`56×56px` rose emblem + `HCT TV` / `CINEMA OS`)
   - Machine Status Card (`px-4 py-3 rounded-2xl`): `PC Online · DESKTOP-IZUKO` / `RX 9070 XT HIP Ready`
   - GPU & Profile Card (`px-4 py-2.5 rounded-2xl`): `HIP 99.4%` + `Admin` (`28×28px` rose avatar)
   - Nav List (`gap-2.5 mt-2`): 6 vertical items (`px-4 py-3.5 rounded-2xl`), active item gets `4px` `#6C8CFF` left bar + `bg-[#151B28] border-[#232B3E]` + ambient glow
   - Footer Network Card (`px-4 py-3.5 rounded-2xl`): `wifi` icon + `10GbE Connected`
2. **Hero Panel (`1560px` wide, `rounded-3xl`, `py-5 px-9`, `gap-3.5`):**
   - Metadata row (`gap-3`), Title + Subline (`gap-1`), 2-line Synopsis (`max-w-4xl`), Action CTA row (`gap-3.5 pt-1`, buttons `py-3 rounded-full` + `44×44px` bookmark circle).
3. **Content Row Header:**
   - Left: `12×28px` (`w-3 h-7`) or `12×24px` (`w-3 h-6`) vertical rounded pill + `h2` (`30px` / `24px`) + `ROW X OF Y` counter pill (`px-3.5 py-1 rounded-full`).
   - Right: `View All (N) →` or `View schedule (N) →` action link (`16px font-mono #E2E8F0`).
4. **Poster Card (`296px` wide × ~`508px` total height):**
   - Image container: `296×444px` (`aspect-[2/3] rounded-2xl`), top-right Star pill (`px-3 py-1.5 rounded-full`), optional top-left `FOCUSED` pill + centered `56×56px` Play circle.
   - Caption (`mt-2.5 px-0.5`): `h3` (`18px`) + `p` (`14px` with `mt-1`).
5. **Floating Hardware Remote Legend (`bottom-4`, `px-7 py-2.5 rounded-full`):**
   - Strictly 4 controls separated by `|` (`#475569`):
     1. `[arrow_back] Return`
     2. `OK Select`
     3. `◀ ▶ Browse`
     4. `▲ / ▼ Rows`
   - **Prohibited Buttons:** Never render `'Y'` Search or `'Details'` / `'*'` shortcuts.

---

## 7. Multi-Screen Blueprint (All 8 Projector Screens)

All screens maintain identical typography, Material Symbols icons, colors, border radii, poster dimensions, and remote legend pill:

| # | Screen | Left Rail (`280px`) | Main Stage Structure (`1560px` or `1920px` full-bleed) |
| :- | :--- | :--- | :--- |
| **01** | **Explore** *(Canonical)* | Visible (`Explore` active) | Hero Banner (`Frieren`) + Row 1 (`Trending Anime 本季熱門` 5-col) + Row 2 (`Airing Today 今日更新` 5-col) |
| **02** | **Details & Episodes** | Hidden (Full-bleed `1920×1080`) | Hero Backdrop + 2:3 Poster + Metadata + CTA Pills (`Play S1:E28`, `Anime4K: ON`, `Download All`, `In Watchlist`) + Collapsible `Matched Sources` Pill Strip + Paginated Episode Grid (`1–14` / `15–28`, 7-col cells `rounded-2xl`) |
| **03** | **Weekly Schedule** | Visible (`Schedule` active) | Header + 7-Day Weekday Pill Strip (`Mon 月`–`Sun 日`) + 5-col Airing Poster Grid (`296×444px` cards with countdown & NVMe queue badges) |
| **04** | **Search & CJK Keyboard** | Visible (`Search` active) | Search Bar + Filter Pills + Dimmed 5-col Results Behind Centered `1360×820px` `rounded-2xl` `CjkKeyboardDialog` (CJK Live Input, Quick CJK/EN Candidate Pills, 10-Foot Key Grid, Confirm/Clear/Cancel Pills) |
| **05** | **Watchlist & History** | Visible (`Watchlist` active) | Header + Segmented Tabs (`Watching`, `Plan to Watch`, `Completed`, `Recently Watched`) + Wide `16:9` Continue Watching Resume Row (4 cards with progress bars) + 5-col Watchlist Poster Grid |
| **06** | **LAN Downloads** | Visible (`LAN Downloads` active) | `DESKTOP-IZUKO NVMe` Storage Telemetry Card (`rounded-2xl`) + Active Download Transfer Cards (progress bars, `118 MB/s`, Pause/Cancel pills) + 5-col Cached Offline Series Grid (`28/28 Cached` badges) |
| **07** | **Settings & System** | Visible (`Settings` active) | Page Header + `2×2` Grid of `rounded-2xl` Settings Cards: (1) Companion PC LAN, (2) RX 9070 XT ROCm HIP Anime4K & FLAC Audio, (3) Kazumi + Standalone Sources Sync, (4) Language / Font / Danmaku |
| **08** | **Cinema Video Player OSD** | Hidden (Full-bleed `1920×1080`) | 16:9 Anime Frame + Floating CJK/EN Danmaku + Top Translucent OSD Header (`rounded-2xl`) + Right Slide-Over Source Picker Drawer (`380px` wide `rounded-3xl`) + Bottom Scrubber OSD (`rounded-3xl`) |

---

## 8. 10-Foot Remote Navigation & Sublist Escape Rules

1. **Zero White Wireframes:** All `RowList` / `MarkupGrid` widgets use custom focus scaling, `#6C8CFF` `ring-2`, and ambient glow — never native white focus borders.
2. **Layered `Back` Sublist Escape:**
   - **Explore / Schedule / Watchlist / Search / Downloads / Settings:** Single `Back` from content rows/grids returns directly to the left `280px` Navigation Rail (or parent filter/input first if inside Search/Schedule grid, then rail). `Back` on any non-Explore rail tab returns to `Explore`; double-`Back` within 3s on `Explore` rail triggers exit confirmation toast.
   - **Details (`02`):** `Left` never leaks to the hidden rail. Pressing `Back` from `Matched Sources` or `Episode Grid` jumps straight up to the `Actions` CTA toolbar; pressing `Back` on `Actions` returns cleanly to the previous browse view.
   - **Player (`08`):** `Back` closes the right-side Source Picker Drawer first, dismisses OSD scrubber second, and exits playback cleanly on third press.
