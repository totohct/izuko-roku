#!/usr/bin/env python3
"""Build compact Simplified Chinese Pinyin dictionary for HCT TV Roku.

Uses pure Python 3 stdlib only:
1. Parses `roku-channel/fonts/cjk.ttf` cmap (Format 4 + Format 12) to guarantee zero tofu.
2. Downloads (in-memory) `iDvel/rime-ice` `8105.dict.yaml` + `base.dict.yaml`
   (or reads local paths via `--input-8105` / `--input-base`).
3. Extracts frequency-ordered Standard SC characters + top 2-4 char words,
   merges curated anime/UI overrides at index 0, validates constraints, and
   writes compact UTF-8 JSON to `roku-channel/source/pinyin_dict.json`.
"""

import argparse
import json
from pathlib import Path
import re
import struct
import sys
import urllib.request

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_FONT = ROOT / "roku-channel" / "fonts" / "cjk.ttf"
DEFAULT_OUT = ROOT / "roku-channel" / "source" / "pinyin_dict.json"

URL_8105 = "https://raw.githubusercontent.com/iDvel/rime-ice/main/cn_dicts/8105.dict.yaml"
URL_BASE = "https://raw.githubusercontent.com/iDvel/rime-ice/main/cn_dicts/base.dict.yaml"

SYLL_RE = re.compile(r"^[a-z]+$")

# Curated multi-character anime titles & UI terms prioritized at index 0.
ANIME_AND_UI_OVERRIDES: dict[str, list[str]] = {
    "fulilian": ["芙莉莲"],
    "zangsong": ["葬送"],
    "zangsongdefulilian": ["葬送的芙莉莲"],
    "yaoshi": ["药师", "钥匙"],
    "yaowu": ["药物", "药屋"],
    "yaoshishaonv": ["药师少女"],
    "yaoshishaonvdeduyu": ["药师少女的独语"],
    "yaowushaonv": ["药屋少女"],
    "yaowushaonvdeninan": ["药屋少女的呢喃"],
    "guimie": ["鬼灭"],
    "guimiezhiren": ["鬼灭之刃"],
    "zhoushu": ["咒术"],
    "zhoushuhuizhan": ["咒术回战"],
    "huoying": ["火影"],
    "huoyingrenzhe": ["火影忍者"],
    "haizei": ["海贼"],
    "haizeiwang": ["海贼王"],
    "juren": ["巨人"],
    "jinjidejuren": ["进击的巨人"],
    "migong": ["迷宫"],
    "migongfan": ["迷宫饭"],
    "dandadang": ["胆大党"],
    "wotui": ["我推"],
    "wotuidehaizi": ["我推的孩子"],
    "guaiwu": ["怪物"],
    "guaishou": ["怪兽"],
    "guaishoubahao": ["怪兽8号"],
    "jiandie": ["间谍"],
    "jiandieguojiajia": ["间谍过家家"],
    "dianjuren": ["电锯人"],
    "gudu": ["孤独"],
    "guduyaogun": ["孤独摇滚"],
    "daojian": ["刀剑"],
    "daojianshenyu": ["刀剑神域"],
    "gangzhi": ["钢之"],
    "gangzhilianjinshushi": ["钢之炼金术师"],
    "mingyun": ["命运"],
    "mingyunshizhimen": ["命运石之门"],
    "yinhun": ["银魂"],
    "siwangbiji": ["死亡笔记"],
    "dongjing": ["东京"],
    "dongjingshishigui": ["东京食尸鬼"],
    "lingneng": ["灵能"],
    "lingnengbaifenzhibai": ["灵能百分百"],
    "yiquan": ["一拳"],
    "yiquanchaoren": ["一拳超人"],
    "paimeng": ["派蒙"],
    "xiamu": ["夏目"],
    "xiamuyourenzhang": ["夏目友人帐"],
    "ziwei": ["紫薇"],
    "ziluolan": ["紫罗兰"],
    "ziluolanyonghenghuayuan": ["紫罗兰永恒花园"],
    "nide": ["你的"],
    "nidemingzi": ["你的名字"],
    "lingya": ["铃芽"],
    "lingyazhilv": ["铃芽之旅"],
    "qianyuqianxun": ["千与千寻"],
    "longmao": ["龙猫"],
    "tiankongzhicheng": ["天空之城"],
    "paojie": ["炮姐"],
    "chaodiancipao": ["超电磁炮"],
    "moukexuedechaodiancipao": ["某科学的超电磁炮"],
    "wuyuan": ["无缘"],
    "wuzhi": ["无职"],
    "wuzhizhuansheng": ["无职转生"],
    "shilaimu": ["史莱姆"],
    "duoluo": ["斗罗"],
    "woshuo": ["我说"],
    "wojia": ["我家"],
    "women": ["我们"],
    "zhuifan": ["追番"],
    "dongman": ["动漫"],
    "donghua": ["动画"],
    "xinfan": ["新番"],
    "fanju": ["番剧"],
    "diyiji": ["第一季"],
    "dierji": ["第二季"],
    "disanji": ["第三季"],
    "disiji": ["第四季"],
    "juchangban": ["剧场版"],
    "tebiepian": ["特别篇"],
    "wanjie": ["完结"],
    "lianzai": ["连载"],
    "gengxin": ["更新"],
    "sousuo": ["搜索"],
    "bofang": ["播放"],
    "xiazai": ["下载"],
    "shoucang": ["收藏"],
    "shezhi": ["设置"],
    "zimu": ["字幕"],
    "danmu": ["弹幕"],
    "gaoqing": ["高清"],
    "chaoqing": ["超清"],
    "yugao": ["预告"],
    "shaonv": ["少女"],
    "shaonian": ["少年"],
    "shijie": ["世界"],
    "yishijie": ["异世界"],
    "mofa": ["魔法"],
    "maoxian": ["冒险"],
    "rexue": ["热血"],
    "gaoxiao": ["搞笑"],
    "lianai": ["恋爱"],
    "richang": ["日常"],
    "xuanyi": ["悬疑"],
    "kehuan": ["科幻"],
    "qihuan": ["奇幻"],
    "zhiyu": ["治愈"],
    "yinyue": ["音乐"],
    "chuanyue": ["穿越"],
    "tianyu": ["天域"],
    "xinyue": ["新月"],
    "hanyu": ["汉语"],
    "tiyu": ["体育"],
    "xiaoyuan": ["校园"],
    "qingchun": ["青春"],
    "shenhua": ["神话"],
    "jizhan": ["机战"],
    "chongsheng": ["重生"],
    "zhuansheng": ["转生"],
    "yongzhe": ["勇者"],
    "mowang": ["魔王"],
    "jingling": ["精灵"],
    "tianshi": ["天使"],
    "emo": ["恶魔"],
    "renzhe": ["忍者"],
    "wushi": ["武士"],
    "jianke": ["剑客"],
    "zhandou": ["战斗"],
    "huizhan": ["回战"],
    "jinji": ["进击"],
    "duyu": ["独语"],
    "haizi": ["孩子"],
    "mingzi": ["名字"],
    "lvxing": ["旅行"],
    "yongheng": ["永恒"],
    "wudao": ["武道"],
    "zhongwen": ["中文"],
    "riben": ["日本"],
    "riyu": ["日语"],
    "guoyu": ["国语"],
    "yingyu": ["英语"],
    "shijian": ["时间"],
    "renwu": ["人物"],
    "gushi": ["故事"],
    "kaishi": ["开始"],
    "jieshu": ["结束"],
    "xihuan": ["喜欢"],
    "zenme": ["怎么"],
    "shenme": ["什么"],
    "weishenme": ["为什么"],
    "keyi": ["可以"],
    "meiyou": ["没有"],
    "zhidao": ["知道"],
    "kandao": ["看到"],
    "xianzai": ["现在"],
    "jintian": ["今天"],
    "mingtian": ["明天"],
    "zuotian": ["昨天"],
    "zuixin": ["最新"],
    "remen": ["热门"],
    "tuijian": ["推荐"],
    "paihang": ["排行"],
    "pingfen": ["评分"],
}


def pinyin_normalize(raw: str) -> str:
    """Mirror PinyinIme.brs PinyinNormalize(raw) exactly."""
    out = "".join(ch for ch in raw.lower() if "a" <= ch <= "z")
    out = out.replace("lue", "lve").replace("nue", "nve").replace("lyu", "lv")
    out = out.replace("jv", "ju").replace("qv", "qu").replace("xv", "xu").replace("yv", "yu")
    fixed: list[str] = []
    idx = 0
    out_len = len(out)
    while idx < out_len:
        if idx + 2 < out_len and out[idx:idx + 3] == "nyu":
            can_be_coda = idx > 0 and out[idx - 1] in ("a", "e", "i", "u")
            if not can_be_coda:
                fixed.append("nv")
                idx += 3
            else:
                fixed.append("n")
                idx += 1
        else:
            fixed.append(out[idx])
            idx += 1
    return "".join(fixed)


def load_ttf_codepoints(ttf_path: Path) -> set[int]:
    """Parse SFNT cmap Format 4 & Format 12 subtables using pure stdlib struct."""
    data = ttf_path.read_bytes()
    if len(data) < 12:
        raise ValueError(f"Invalid TTF file: {ttf_path}")
    num_tables = struct.unpack_from(">H", data, 4)[0]
    cmap_off = None
    for i in range(num_tables):
        rec_off = 12 + i * 16
        tag = data[rec_off:rec_off + 4]
        if tag == b"cmap":
            cmap_off = struct.unpack_from(">I", data, rec_off + 8)[0]
            break
    if cmap_off is None:
        raise ValueError(f"No cmap table found in {ttf_path}")

    _, num_subtables = struct.unpack_from(">HH", data, cmap_off)
    cps: set[int] = set()
    for i in range(num_subtables):
        _, _, sub_off = struct.unpack_from(">HHI", data, cmap_off + 4 + i * 8)
        abs_off = cmap_off + sub_off
        fmt = struct.unpack_from(">H", data, abs_off)[0]
        if fmt == 4:
            seg_count_x2 = struct.unpack_from(">H", data, abs_off + 6)[0]
            seg_count = seg_count_x2 // 2
            end_codes = struct.unpack_from(f">{seg_count}H", data, abs_off + 14)
            start_off = abs_off + 14 + seg_count * 2 + 2
            start_codes = struct.unpack_from(f">{seg_count}H", data, start_off)
            delta_off = start_off + seg_count * 2
            id_deltas = struct.unpack_from(f">{seg_count}h", data, delta_off)
            range_off = delta_off + seg_count * 2
            id_range_offs = struct.unpack_from(f">{seg_count}H", data, range_off)
            for seg_i in range(seg_count):
                start = start_codes[seg_i]
                end = end_codes[seg_i]
                if start == 0xFFFF and end == 0xFFFF:
                    continue
                delta = id_deltas[seg_i]
                ro = id_range_offs[seg_i]
                for cp in range(start, end + 1):
                    if ro == 0:
                        gid = (cp + delta) & 0xFFFF
                    else:
                        g_off = range_off + seg_i * 2 + ro + (cp - start) * 2
                        gid = struct.unpack_from(">H", data, g_off)[0]
                        if gid != 0:
                            gid = (gid + delta) & 0xFFFF
                    if gid != 0:
                        cps.add(cp)
        elif fmt == 12:
            num_groups = struct.unpack_from(">I", data, abs_off + 12)[0]
            for g in range(num_groups):
                start_cp, end_cp, start_gid = struct.unpack_from(">III", data, abs_off + 16 + g * 12)
                for cp in range(start_cp, end_cp + 1):
                    if start_gid + (cp - start_cp) != 0:
                        cps.add(cp)
    if len(cps) < 20000:
        raise ValueError(f"Expected >= 20000 glyphs in {ttf_path}, found {len(cps)}")
    return cps


def read_text_source(local_path: str | None, url: str, timeout: int = 60) -> str:
    """Read UTF-8 text from local file or fetch in-memory via urllib.request."""
    if local_path:
        return Path(local_path).read_text(encoding="utf-8")
    req = urllib.request.Request(
        url,
        headers={"User-Agent": "HCT-TV-Roku-Pinyin-Builder/1.0"},
    )
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            return resp.read().decode("utf-8")
    except Exception as exc:
        raise RuntimeError(f"Failed to download {url}: {exc}") from exc


def iter_dict_rows(text: str):
    """Yield tab-delimited data rows after the Rime YAML header (`...`)."""
    in_body = False
    for raw_line in text.splitlines():
        line = raw_line.strip()
        if not in_body:
            if line == "...":
                in_body = True
            continue
        if not line or line.startswith("#"):
            continue
        yield line.split("\t")


def build_syllables(text_8105: str, cps: set[int]) -> dict[str, str]:
    """Build frequency-ordered single-character map from 8105.dict.yaml."""
    buckets: dict[str, dict[str, int]] = {}
    for parts in iter_dict_rows(text_8105):
        if len(parts) < 2:
            continue
        word = parts[0]
        syl = parts[1].strip()
        if len(word) != 1 or not SYLL_RE.fullmatch(syl):
            continue
        if ord(word) not in cps:
            continue
        weight = 1
        if len(parts) >= 3 and parts[2].strip():
            try:
                weight = int(parts[2].strip())
            except ValueError:
                weight = 1
        char_weights = buckets.setdefault(syl, {})
        if word not in char_weights or weight > char_weights[word]:
            char_weights[word] = weight

    s_map: dict[str, str] = {}
    for syl in sorted(buckets.keys()):
        ranked = sorted(buckets[syl].items(), key=lambda kv: (-kv[1], kv[0]))
        s_map[syl] = "".join(ch for ch, _ in ranked)

    if not s_map.get("cei") and ord("蠀") in cps:
        s_map["cei"] = "蠀"

    for alias, target in (("lue", "lve"), ("nue", "nve"), ("nyu", "nv"), ("nyue", "nve")):
        if s_map.get(target):
            s_map[alias] = s_map[target]

    return s_map


def build_phrases(
    text_base: str,
    cps: set[int],
    max_phrases: int,
    max_per_key: int,
) -> dict[str, list[str]]:
    """Extract top frequency-ordered 2-4 char words + curated anime/UI overrides."""
    best_entries: dict[tuple[str, str], int] = {}
    for parts in iter_dict_rows(text_base):
        if len(parts) < 3:
            continue
        word = parts[0]
        if not (2 <= len(word) <= 4):
            continue
        if not all(ord(ch) in cps for ch in word):
            continue
        py_parts = parts[1].strip().split()
        if len(py_parts) != len(word) or not all(SYLL_RE.fullmatch(p) for p in py_parts):
            continue
        try:
            weight = int(parts[2].strip())
        except ValueError:
            continue
        pk = pinyin_normalize("".join(py_parts))
        if not pk:
            continue
        pair = (pk, word)
        prev_w = best_entries.get(pair)
        if prev_w is None or weight > prev_w:
            best_entries[pair] = weight

    top_pairs = sorted(best_entries.items(), key=lambda kv: (-kv[1], kv[0][0], kv[0][1]))[:max_phrases]

    p_map: dict[str, list[str]] = {}
    for key, words in ANIME_AND_UI_OVERRIDES.items():
        norm_key = pinyin_normalize(key)
        if norm_key != key:
            raise ValueError(f"Override key {key!r} is not normalized ({norm_key!r})")
        for word in words:
            missing = [ch for ch in word if ord(ch) not in cps]
            if missing:
                raise ValueError(f"Override {key!r}={word!r} has missing glyphs: {missing}")
        p_map[key] = list(dict.fromkeys(words))

    for (pk, word), _weight in top_pairs:
        arr = p_map.setdefault(pk, [])
        if word in arr:
            continue
        if len(arr) < max_per_key:
            arr.append(word)

    return dict(sorted(p_map.items(), key=lambda kv: kv[0]))


def validate_payload(
    payload: dict,
    serialized: str,
    cps: set[int],
) -> tuple[int, int]:
    """Run strict self-validation before writing output."""
    s_map: dict[str, str] = payload["syllables"]
    p_map: dict[str, list[str]] = payload["phrases"]

    unique_chars: set[str] = set()
    for syl, chars in s_map.items():
        if not chars:
            raise ValueError(f"Empty syllable string for {syl!r}")
        for ch in chars:
            if ord(ch) not in cps:
                raise ValueError(f"Missing glyph in cjk.ttf for syllable {syl!r}: {ch!r}")
            unique_chars.add(ch)

    phrase_entries = 0
    for pk, words in p_map.items():
        if pinyin_normalize(pk) != pk:
            raise ValueError(f"Phrase key {pk!r} failed PinyinNormalize invariance")
        if not words:
            raise ValueError(f"Empty phrase list for {pk!r}")
        for word in words:
            phrase_entries += 1
            for ch in word:
                if ord(ch) not in cps:
                    raise ValueError(f"Missing glyph in cjk.ttf for phrase {pk!r}={word!r}: {ch!r}")

    forbidden = "".join(["i", "zu", "ko"])
    if forbidden in serialized.lower():
        raise ValueError("Forbidden legacy brand substring found in generated JSON")
    if len(unique_chars) < 6500:
        raise ValueError(f"Unique SC char count {len(unique_chars)} < 6500")
    if len(s_map) < 410:
        raise ValueError(f"Syllable key count {len(s_map)} < 410")

    byte_len = len(serialized.encode("utf-8"))
    if not (150_000 <= byte_len <= 450_000):
        raise ValueError(f"Serialized byte size {byte_len} outside 150,000..450,000")

    return len(unique_chars), phrase_entries


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Build Roku Pinyin JSON dictionary from Rime rime-ice.")
    parser.add_argument("--font", default=str(DEFAULT_FONT), help="Path to cjk.ttf")
    parser.add_argument("--out", default=str(DEFAULT_OUT), help="Output JSON path")
    parser.add_argument("--input-8105", default=None, help="Optional local path to 8105.dict.yaml")
    parser.add_argument("--input-base", default=None, help="Optional local path to base.dict.yaml")
    parser.add_argument("--max-phrases", type=int, default=12000, help="Top N phrases from base.dict.yaml")
    parser.add_argument("--max-per-key", type=int, default=6, help="Max phrases per pinyin key")
    args = parser.parse_args(argv)

    font_path = Path(args.font)
    out_path = Path(args.out)

    cps = load_ttf_codepoints(font_path)
    text_8105 = read_text_source(args.input_8105, URL_8105)
    text_base = read_text_source(args.input_base, URL_BASE)

    syllables = build_syllables(text_8105, cps)
    phrases = build_phrases(text_base, cps, args.max_phrases, args.max_per_key)

    payload = {
        "version": 1,
        "syllables": syllables,
        "phrases": phrases,
    }
    serialized = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    unique_chars, phrase_entries = validate_payload(payload, serialized, cps)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text(serialized, encoding="utf-8")
    byte_len = len(serialized.encode("utf-8"))

    print(
        f"Generated {out_path} cleanly: "
        f"bytes={byte_len}, cmap_glyphs={len(cps)}, syllables={len(syllables)}, "
        f"unique_chars={unique_chars}, phrase_keys={len(phrases)}, phrase_entries={phrase_entries}"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
