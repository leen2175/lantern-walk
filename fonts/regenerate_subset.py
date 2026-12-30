#!/usr/bin/env python3
"""从 Noto Sans SC 2.004 重新生成 fonts/NotoSansSC-Regular-subset.ttf。

用法：
    python3 fonts/regenerate_subset.py --source /path/to/NotoSansSC-Regular.otf
    python3 fonts/regenerate_subset.py --verify
    python3 fonts/regenerate_subset.py --print-strings

完整字体不在仓库里，来源见 fonts/README.md（noto-cjk Sans2.004 发布包）。
依赖：Python 3.9+ 与 fontTools（pip install fonttools）。
"""

from __future__ import annotations

import argparse
import re
import sys
import tempfile
from pathlib import Path

from fontTools import subset
from fontTools.ttLib import TTFont, newTable
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.ttGlyphPen import TTGlyphPen

PROJECT_ROOT = Path(__file__).resolve().parent.parent
SCENES_DIR = "scenes"
SCRIPTS_DIR = "scripts"
DEFAULT_OUTPUT = "fonts/NotoSansSC-Regular-subset.ttf"

EXPECTED_FAMILY = "Noto Sans SC"
EXPECTED_VERSION = "2.004"

# .tscn 里会显示成界面文字的属性；新增显示属性时在这里补上。
SCENE_TEXT_PROPERTIES = ("text", "level_name", "theme_line", "spot_title", "spot_text")
# 值会被拼进界面文字的数字属性（如「第 %d 关」的关卡号）。
SCENE_NUMBER_PROPERTIES = ("level_number",)

# GDScript 字符串里出现这些区间任意字符才算界面文字，避免把节点路径、
# 输入动作名等纯 ASCII 字面量也收进子集。
CJK_RANGES = (
    (0x2E80, 0x9FFF),    # CJK 部首、汉字
    (0x3000, 0x303F),    # CJK 标点（。等）
    (0xFF00, 0xFFEF),    # 全角形式（，等）
)

# GDScript 的 printf 占位符，如 %s、%d、%02d、%.1f。
PLACEHOLDER_RE = re.compile(r"%[-+ #0]*\d*(?:\.\d+)?[dsfxXeoc]")


def _contains_cjk(text: str) -> bool:
    return any(lo <= ord(ch) <= hi for ch in text for lo, hi in CJK_RANGES)


def _unescape(text: str) -> str:
    return re.sub(
        r"\\(u[0-9a-fA-F]{4}|.)",
        lambda m: chr(int(m.group(1)[1:], 16)) if m.group(1)[0] == "u" else {"n": "\n", "t": "\t", "r": "\r"}.get(m.group(1), m.group(1)),
        text,
    )


def collect_scene_strings(scene_path: Path) -> list[tuple[str, str]]:
    """收集一个 .tscn 里会显示出来的字符串，返回 (属性名, 值) 列表。"""
    found: list[tuple[str, str]] = []
    for line in scene_path.read_text(encoding="utf-8").splitlines():
        match = re.match(r"^\s*(\w+)\s*=\s*(.*)$", line)
        if not match:
            continue
        key, raw = match.groups()
        if key in SCENE_TEXT_PROPERTIES:
            string = re.match(r'"((?:[^"\\]|\\.)*)"', raw)
            if string:
                found.append((key, _unescape(string.group(1))))
        elif key in SCENE_NUMBER_PROPERTIES:
            number = re.match(r"(-?\d+)", raw)
            if number:
                found.append((key, number.group(1)))
    return found


def collect_script_strings(script_path: Path) -> list[str]:
    """收集一个 .gd 里含 CJK 的字符串字面量（跳过注释）。"""
    source = script_path.read_text(encoding="utf-8")
    literals: list[str] = []
    quote: str | None = None
    escaped = False
    buffer: list[str] = []
    i = 0
    while i < len(source):
        ch = source[i]
        if quote is None:
            if ch == "#":  # 行注释：跳到行尾
                newline = source.find("\n", i)
                i = len(source) if newline == -1 else newline
            elif ch in "\"'":
                quote = ch
                buffer = []
        elif escaped:
            buffer.append("\\" + ch)
            escaped = False
        elif ch == "\\":
            escaped = True
        elif ch == quote:
            text = _unescape("".join(buffer))
            if _contains_cjk(text):
                literals.append(text)
            quote = None
        else:
            buffer.append(ch)
        i += 1
    return literals


def collect_strings(project_root: Path) -> list[tuple[str, str, str]]:
    """收集整个项目会显示的界面文字，返回 (来源文件, 类别, 字符串) 列表。"""
    collected: list[tuple[str, str, str]] = []
    for scene in sorted((project_root / SCENES_DIR).glob("*.tscn")):
        for key, value in collect_scene_strings(scene):
            collected.append((str(scene.relative_to(project_root)), key, value))
    for script in sorted((project_root / SCRIPTS_DIR).glob("*.gd")):
        for literal in collect_script_strings(script):
            collected.append((str(script.relative_to(project_root)), "字符串字面量", literal))
    return collected


def charset_from_strings(strings: list[str]) -> set[str]:
    """把字符串列表变成字符集合；printf 占位符不算字符。"""
    chars: set[str] = set()
    for text in strings:
        chars |= set(PLACEHOLDER_RE.sub("", text).replace("%%", "%"))
    return chars


def check_source_font(font: TTFont) -> None:
    names = font["name"]
    family = names.getDebugName(1) or names.getDebugName(16) or ""
    version = names.getDebugName(5) or ""
    if EXPECTED_FAMILY not in family:
        sys.exit(f"错误：源字体的字体族是「{family}」，不是 {EXPECTED_FAMILY}。")
    if EXPECTED_VERSION not in version:
        print(f"警告：源字体版本是「{version}」，与 {EXPECTED_VERSION} 不一致，生成的子集可能与现有字体不同。")
    if "fvar" in font:
        sys.exit("错误：源字体是可变字体。请使用 Sans2.004 发布包里的静态 NotoSansSC-Regular.otf。")


def otf_to_ttf(font: TTFont) -> None:
    """把 CFF 轮廓转成 TrueType 轮廓（cu2qu，与现有子集的生成方式一致）。"""
    glyph_order = font.getGlyphOrder()
    glyph_set = font.getGlyphSet()
    glyf = newTable("glyf")
    glyf.glyphOrder = glyph_order
    glyf.glyphs = {}
    for name in glyph_order:
        pen = TTGlyphPen(glyph_set)
        glyph_set[name].draw(Cu2QuPen(pen, 1.0, reverse_direction=True))
        glyf[name] = pen.glyph()
    del font["CFF "]  # VORG 保留，与现有子集一致
    font["glyf"] = glyf
    font["loca"] = newTable("loca")
    post = font["post"]
    post.formatType = 2.0
    post.extraNames = []
    post.mapping = {}
    maxp = font["maxp"]
    maxp.tableVersion = 0x00010000
    maxp.maxZones = 1
    for attr in ("maxTwilightPoints", "maxStorage", "maxFunctionDefs",
                 "maxInstructionDefs", "maxStackElements", "maxSizeOfInstructions"):
        setattr(maxp, attr, 0)
    font.sfntVersion = b"\x00\x01\x00\x00"


def build_subset(source_path: Path, chars: set[str], output_path: Path) -> None:
    font = TTFont(source_path)
    check_source_font(font)
    if "CFF " in font:
        with tempfile.TemporaryDirectory() as tmp:
            converted = Path(tmp) / "converted.ttf"
            otf_to_ttf(font)
            font.save(converted)
            font = TTFont(converted)
    elif "glyf" not in font:
        sys.exit(f"错误：{source_path} 既不是 CFF 也不是 TrueType 轮廓。")

    options = subset.Options()
    options.glyph_names = True
    options.name_languages = ["*"]
    options.layout_features = ["*"]
    options.recommended_glyphs = True
    options.notdef_outline = True
    subsetter = subset.Subsetter(options)
    subsetter.populate(text="".join(sorted(chars)))
    subsetter.subset(font)
    output_path.parent.mkdir(parents=True, exist_ok=True)
    font.save(output_path)


def coverage_report(font_path: Path, strings: list[str]) -> tuple[set[str], list[tuple[str, str]]]:
    """返回 (字体覆盖的字符集合, [(缺字形的字符串, 缺的字符)])。"""
    font = TTFont(font_path)
    cmap = font.getBestCmap()
    covered = {chr(cp) for cp in cmap}
    missing: list[tuple[str, str]] = []
    for text in strings:
        chars = set(PLACEHOLDER_RE.sub("", text).replace("%%", "%"))
        absent = "".join(sorted(chars - covered))
        if absent:
            missing.append((text, absent))
    return covered, missing


def main() -> int:
    parser = argparse.ArgumentParser(description="重新生成界面文字的字体子集（见 fonts/README.md）。")
    parser.add_argument("--source", type=Path, help="完整的 Noto Sans SC 2.004 字体文件路径（.otf 或 .ttf）")
    parser.add_argument("--project-root", type=Path, default=PROJECT_ROOT, help="项目根目录（默认：脚本所在仓库）")
    parser.add_argument("--output", type=Path, default=None, help="输出路径（默认：<项目根>/%s）" % DEFAULT_OUTPUT)
    parser.add_argument("--verify", action="store_true", help="只检查现有子集字体是否覆盖全部界面文字，不重新生成")
    parser.add_argument("--print-strings", action="store_true", help="打印收集到的界面文字后退出")
    args = parser.parse_args()

    root = args.project_root.resolve()
    output = (args.output or root / DEFAULT_OUTPUT).resolve()
    collected = collect_strings(root)
    strings = [text for _, _, text in collected]

    if args.print_strings:
        for source, kind, text in collected:
            print(f"{source}\t{kind}\t{text}")
        return 0

    if args.verify:
        if not output.exists():
            sys.exit(f"错误：找不到 {output}")
        covered, missing = coverage_report(output, strings)
        print(f"界面文字 {len(strings)} 条，去重后 {len(set(''.join(PLACEHOLDER_RE.sub('', s) for s in strings)))} 个字符；"
              f"{output.name} 覆盖 {len(covered)} 个字符。")
        for text, absent in missing:
            print(f"缺字形：{text!r} 缺 {absent}")
        print("全部覆盖。" if not missing else "存在缺失。")
        return 0 if not missing else 1

    if not args.source:
        sys.exit("错误：需要 --source 指定完整的 Noto Sans SC 2.004 字体（来源见 fonts/README.md）。")
    if not args.source.exists():
        sys.exit(f"错误：找不到源字体 {args.source}")

    chars = charset_from_strings(strings)
    source_cmap = TTFont(args.source).getBestCmap()
    absent_in_source = "".join(sorted(c for c in chars if ord(c) not in source_cmap))
    if absent_in_source:
        sys.exit(f"错误：源字体本身缺这些字符：{absent_in_source}")

    build_subset(args.source, chars, output)

    covered, missing = coverage_report(output, strings)
    print(f"已生成 {output}（覆盖 {len(covered)} 个字符，来自 {len(strings)} 条界面文字）。")
    for text, absent in missing:
        print(f"缺字形：{text!r} 缺 {absent}")
    if missing:
        sys.exit(1)
    print("全部界面文字都有字形。")
    return 0


if __name__ == "__main__":
    sys.exit(main())
