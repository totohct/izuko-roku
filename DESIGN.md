# Design System: HCT TV CINEMA OS (10-Foot Projector)

## 1. Visual Theme & Atmosphere
- **Vibe:** Precision cinema-dark anime theater built strictly for a native `1920×1080` 10-foot projector canvas. High-contrast obsidian void panels, razor-thin slate hairlines, luminous indigo focus glows, and zero harsh white system focus wireframes.
- **Spatial Architecture:** Fixed `280px` left frosted-glass navigation rail (`1080px` tall) paired with a `1640×1080` main canvas (`px-10` = `1560px` inner width) on all browse views (`Explore`, `Schedule`, `Search`, `Watchlist`, `LAN Downloads`, `Settings`); full-bleed `1920×1080` cinema stage on `Details` and `Video Player OSD`.
- **Density & Rhythm:** Breathable 10-foot theater spacing (`gap-6` vertical rhythm, `grid-cols-5 gap-5` producing `296×444px` `2:3` anime poster frames), grounded by a fixed floating hardware remote legend pill centered at `bottom-4`.

## 2. Color Palette & Roles
- **Deep Obsidian Void (`#090B10`):** Primary `1920×1080` canvas fill, multi-stop hero left/bottom scrim anchor, and left rail base (`rgba(9,11,16,0.95)` + `backdrop-blur-2xl`).
- **Midnight Cinema Surface (`#0E121B`):** Hero banner base panel, poster card containers, poster glass rating badges (`90%` opacity), and floating remote legend pill (`95%` opacity).
- **Elevated Slate Container (`#151B28` / `#1E2536` high):** Active rail card, machine status (`PC Online · DESKTOP-IZUKO`) & `HIP 99.4%` badges, `10GbE Connected` footer card, row count pills, secondary hero buttons, and hardware directional keycaps.
- **Hairline Borders (`#1B2232`, `#232B3E`, `#1F273A`, `#2D3748`):** `1px` crisp structural separators along the left rail edge (`#1B2232`), card frames (`#232B3E`), remote legend pill (`#1F273A`), and Return keycap (`#2D3748`).
- **Cinema Indigo Accent (`#6C8CFF` / focus `#85A1FF`):** Sole primary interactive color — focused `ring-2` poster frame, `4px` active left-rail bar, primary `Play` pill button, Row 1 header bar, centered `56×56px` Play button, `FOCUSED` badge, `OK` keycap, and technical highlights (`FLAC 24-bit`, `4K 120Hz`).
- **Brand Rose Gradient (`#E11D48` -> `#F43F5E`):** `56×56px` `HCT TV` logo tile glow and `28×28px` `Admin` user badge.
- **Emerald Live Telemetry (`#34D399`):** Pulsing PC Online indicator, `memory` icon, Row 2 `Airing Today` accent bar, `4K HDR`, and local NVMe cache indicators.
- **Amber Rating Gold (`#FFD166`):** Filled `star` glyphs (`FILL 1`) in hero MAL pills and top-right poster rating badges.
- **Text Hierarchy:** Ice white `#FFFFFF` (Hero `48px` headline, card `18px` titles, active nav), Ice Slate `#E2E8F0` (Hero `18px` synopsis, metadata, keycaps), Cool Silver `#CBD5E1` (subtitles, `10GbE`, row badges), Muted Slate `#94A3B8` (idle nav items, GPU subline).

## 3. Typography Rules
- **Font Family:** `Public Sans` (primary headline, UI, and body; `https://fonts.googleapis.com/css2?family=Public+Sans:ital,wght@0,300..900;1,300..900&family=Inter:wght@300;400;500;600;700;800;900&display=swap`) paired with monospace (`font-mono`) for GPU metrics, season/episode counts, ratings, and remote keycaps.
- **Exact Scale:**
  - Hero `h1`: `48px` (`font-black`, tight tracking, drop shadow)
  - Row 1 `h2`: `30px` (`font-black`); Row 2 `h2`: `24px` (`font-black`)
  - Brand Wordmark (`HCT TV`): `24px` (`font-black`, wider tracking, uppercase); Subtitle `CINEMA OS`: `12px` (`font-bold`, widest tracking)
  - Hero Synopsis & Primary CTA & Poster Card `h3`: `18px` (`font-medium` body, `font-black` CTA, `font-bold`/`font-black` single-line `truncate` card titles)
  - Left Rail Navigation Items: `17px` (`font-bold` active / `font-medium` idle)
  - Secondary CTA & Action Links: `16px`; Subline: `15px`
  - Telemetry / Score / Section Pills / Card Subtitles: `14px`; Small Badges / Keycaps / Status Subtext: `12px`
- **Roku Runtime Font & CJK Safety:** Production Roku SceneGraph binds `pkg:/fonts/cjk.ttf` across every label and custom `CjkKeyboardDialog` (no native `StandardKeyboardDialog` `□□` tofu).

## 4. Iconography (Material Symbols Outlined)
- **Source:** `Material Symbols Outlined` (`wght,FILL@100..700,0..1`).
- **Sizing & Weights:** Outline (`FILL 0`) for navigation (`26px`), brand `tv_gen` (`32px`), `wifi` (`22px`), `memory` (`20px`), `person` (`16px`), `movie_filter` (`22px`), `bookmark_add` (`24px`), `arrow_back` (`16px`); Solid (`FILL 1`) exclusively for `star` (`20px` hero / `18px` card) and `play_arrow` (`26px` CTA / `32px` card focus).

## 5. Geometry, Depth & Focus Mechanics
- **Radii:** `24px` (`rounded-3xl`) hero & overlays; `16px` (`rounded-2xl`) left rail logo, status/nav boxes, poster cards, and settings panels; `9999px` (`rounded-full`) badges, CTAs, rating pills, remote bar, and Return pill; `4px` (`rounded`) keycaps (`OK`, `◀ ▶`, `▲ / ▼`).
- **Focus State (Zero White Borders):** Focused poster cards scale `1.03x` (`z-20`) with a `2px` `#6C8CFF` ring (`ring-2`), `0 0 30px rgba(108,140,255,0.45)` outer glow, top-left `FOCUSED` pill, and centered `56×56px` `#6C8CFF` `play_arrow` circle.
- **Persistent Left Rail (`280×1080px`):** `HCT TV / CINEMA OS` lockup -> `PC Online · DESKTOP-IZUKO` card -> `HIP 99.4%` + `Admin` row -> 6 nav links (`Explore`, `Schedule`, `Search`, `Watchlist`, `LAN Downloads`, `Settings`) -> `10GbE Connected` footer card.
- **Floating Hardware Remote Legend (`bottom-4`):** `[arrow_back] Return | OK Select | ◀ ▶ Browse | ▲ / ▼ Rows` — strictly no `'Y'` or `'Details'` buttons.
