"""Build a compact pan-CJK static TTF for Roku SceneGraph (pkg:/fonts/cjk.ttf).

Covers Basic Latin, Latin-1, symbols (including stars/arrows/chevrons),
Hiragana, Katakana, Halfwidth/Fullwidth forms, and CJK Unified Ideographs
for Simplified Chinese, Traditional Chinese, and Japanese.
"""

from pathlib import Path
import sys
import urllib.request

from fontTools.subset import Options, Subsetter, load_font, save_font


ROOT = Path(__file__).resolve().parent.parent
BUILD_DIR = ROOT / "build"
OUT_TTF = ROOT / "roku-channel" / "fonts" / "cjk.ttf"

WQY_URL = "https://raw.githubusercontent.com/anthonyfok/fonts-wqy-microhei/master/wqy-microhei.ttc"
WQY_LOCAL = BUILD_DIR / "wqy-microhei.ttc"
WIN_MSYH = Path(r"C:\Windows\Fonts\msyh.ttc")

UNICODE_RANGES = [
    (0x0020, 0x007E),  # Basic Latin
    (0x00A0, 0x00FF),  # Latin-1 Supplement
    (0x2000, 0x206F),  # General Punctuation (— … · etc.)
    (0x2190, 0x21FF),  # Arrows
    (0x25A0, 0x26FF),  # Geometric Shapes + Misc Symbols (★ ☆ ▾ ▸)
    (0x3000, 0x303F),  # CJK Symbols and Punctuation (「 」 【 】 、 。)
    (0x3040, 0x309F),  # Hiragana
    (0x30A0, 0x30FF),  # Katakana
    (0x3400, 0x4DBF),  # CJK Extension A (common TC/JP extras)
    (0x4E00, 0x9FFF),  # CJK Unified Ideographs (SC + TC + JP Kanji)
    (0xFF00, 0xFFEF),  # Halfwidth & Fullwidth Forms
]


def ensure_source_font() -> tuple[Path, int]:
    BUILD_DIR.mkdir(parents=True, exist_ok=True)
    if WQY_LOCAL.exists() and WQY_LOCAL.stat().st_size > 1_000_000:
        return WQY_LOCAL, 0

    try:
        print(f"Downloading {WQY_URL} ...")
        req = urllib.request.Request(
            WQY_URL, headers={"User-Agent": "IzukoRokuFontBuilder/1.0"}
        )
        with urllib.request.urlopen(req, timeout=30) as resp:
            data = resp.read()
        if len(data) > 1_000_000:
            WQY_LOCAL.write_bytes(data)
            return WQY_LOCAL, 0
    except Exception as exc:
        print(f"Download skipped ({exc}); trying Windows msyh.ttc...")

    if WIN_MSYH.exists():
        return WIN_MSYH, 0

    raise FileNotFoundError("No CJK source font available.")


def build_font() -> None:
    src_path, font_idx = ensure_source_font()
    print(f"Loading font: {src_path} (index {font_idx})")
    opts = Options()
    opts.font_number = font_idx
    opts.layout_features = ["*"]
    opts.name_IDs = [0, 1, 2, 3, 4, 5, 6]
    opts.drop_tables = ["EBDT", "EBLC", "EBSC", "CBDT", "CBLC", "sbix", "COLR", "CPAL"]
    opts.hinting = True

    font = load_font(str(src_path), opts)
    unicodes: set[int] = set()
    for lo, hi in UNICODE_RANGES:
        unicodes.update(range(lo, hi + 1))

    subsetter = Subsetter(opts)
    subsetter.populate(unicodes=list(unicodes))
    subsetter.subset(font)

    OUT_TTF.parent.mkdir(parents=True, exist_ok=True)
    save_font(font, str(OUT_TTF), opts)

    # Verify essential CJK + symbol codepoints are present in cmap
    cmap = font.getBestCmap() or {}
    samples = {
        "ASCII A": ord("A"),
        "Star ★": ord("★"),
        "Triangle ▼": ord("▼"),
        "Triangle ▶": ord("▶"),
        "SC 简": ord("简"),
        "TC 繁": ord("繁"),
        "JP あ": ord("あ"),
        "JP ア": ord("ア"),
        "Kanji 運命": ord("運"),
    }
    missing = [name for name, cp in samples.items() if cp not in cmap]
    size_mb = OUT_TTF.stat().st_size / (1024 * 1024)
    print(f"Built {OUT_TTF} ({size_mb:.2f} MB), total glyphs mapped: {len(cmap)}")
    if missing:
        print(f"WARNING: Missing sample glyphs: {missing}", file=sys.stderr)
        sys.exit(2)


if __name__ == "__main__":
    build_font()
