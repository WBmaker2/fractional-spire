#!/usr/bin/env python3
"""Build the Web version of fractional-spire (Godot 4.8, WebGL2 / no threads).

Steps:
  1. Copy runtime files to build/release-src (no editor tools, reference addons, docs, tests, tools, caches).
  2. Prune editor-only parts of Dialogue Manager and strip editor-only plugin/helper settings from project.godot.
  3. Subset Noto Sans KR to the glyphs actually used by scripts/scenes/data/dialogues.
  4. Run headless Web export (thread support off) into build/web.
  5. Add .nojekyll, font license, Korean HTML lang, and print size report.

Run: python3 tools/build_web.py
(Adapted from the prior fraction-gems project's tools/build_web.py.)
"""

from __future__ import annotations

import gzip
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
RELEASE = BUILD / "release-src"
WEB_OUT = BUILD / "web"
GODOT = Path("/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot")
UVX = Path("/Users/kimhongnyeon/.local/bin/uvx")
FONT_SOURCE = ROOT / "assets" / "fonts" / "NotoSansKR-Regular.ttf"
GLYPHS = BUILD / "glyphs.txt"

ROOT_IGNORE = {".godot", "build", "docs", "_original", "tools", "tests", ".git", ".DS_Store", "_editor.log",
               "README.md", "CHANGELOG.md", "CREDITS.md"}
ADDON_IGNORE = {"godot_ai", "deckbuilder_kit", "inventory_kit"}
# Dialogue Manager의 에디터 전용 부분(빌드 크기 절감). 런타임에는 dialogue_manager.gd·dialogue_resource.gd·
# dialogue_line.gd·dialogue_response.gd·constants.gd·settings.gd·compiler(DMCompiler/DMResolvedLineData)·
# utilities·l10n·test_scene.tscn만 필요하다. (components·views·nodes·assets 등은 에디터 UI 전용)
DM_PRUNE = [
    "views", "components", "assets", "example_balloon", "nodes",
    "DialogueManager.cs", "plugin.gd", "plugin.cfg", "import_plugin.gd", "export_plugin.gd",
    "inspector_plugin.gd", "debugger_plugin.gd", "editor_translation_parser_plugin.gd",
    "plugin.gd.uid", "import_plugin.gd.uid", "export_plugin.gd.uid", "inspector_plugin.gd.uid",
    "debugger_plugin.gd.uid", "editor_translation_parser_plugin.gd.uid", "DialogueManager.cs.uid",
]


def run(cmd: list[str], timeout: int = 300) -> None:
    print("$", " ".join(str(c) for c in cmd))
    result = subprocess.run(cmd, timeout=timeout, text=True, capture_output=True)
    if result.stdout.strip():
        print(result.stdout.strip()[-2000:])
    if result.stderr.strip():
        print(result.stderr.strip()[-2000:])
    if result.returncode != 0:
        raise SystemExit(f"command failed ({result.returncode}): {cmd[0]}")


def ignore_entries(directory: str, names: list[str]) -> set[str]:
    rel = Path(directory).resolve().relative_to(ROOT)
    ignored = {n for n in names if n in {".DS_Store", "_editor.log"}}
    if rel == Path("."):
        ignored.update(n for n in names if n in ROOT_IGNORE)
    elif rel == Path("addons"):
        ignored.update(n for n in names if n in ADDON_IGNORE)
    return ignored


def collect_glyphs() -> str:
    chars: set[str] = {chr(c) for c in range(0x20, 0x7F)}
    chars.update("★☆·—…“”‘’（）[]{}<>→←↑↓■◆◇♥♡×÷±•")
    exts = {".gd", ".tscn", ".tres", ".godot", ".cfg", ".json", ".dialogue"}
    for base in (ROOT / "scripts", ROOT / "scenes", ROOT / "data", ROOT / "dialogues"):
        if not base.exists():
            continue
        for path in base.rglob("*"):
            if path.is_file() and path.suffix in exts:
                chars.update(path.read_text(encoding="utf-8", errors="ignore"))
    chars.update((ROOT / "project.godot").read_text(encoding="utf-8", errors="ignore"))
    return "".join(sorted(c for c in chars if ord(c) >= 0x20 and c not in "\r\n"))


def subset_font(release: Path) -> None:
    if not FONT_SOURCE.exists():
        raise SystemExit(f"font not found: {FONT_SOURCE}")
    uvx = str(UVX) if UVX.exists() else shutil.which("uvx")
    if not uvx:
        raise SystemExit("uvx not found (needed for fonttools pyftsubset)")
    GLYPHS.write_text(collect_glyphs(), encoding="utf-8")
    print(f"font subset glyphs: {len(GLYPHS.read_text(encoding='utf-8'))}")
    target = release / "assets" / "fonts" / "NotoSansKR-Regular.ttf"
    target.parent.mkdir(parents=True, exist_ok=True)
    run(
        [
            uvx,
            "--from",
            "fonttools==4.55.0",
            "pyftsubset",
            str(FONT_SOURCE),
            f"--text-file={GLYPHS}",
            f"--output-file={target}",
            "--layout-features=*",
            "--no-hinting",
        ],
        timeout=180,
    )


def prune_dialogue_manager(release: Path) -> None:
    dm = release / "addons" / "dialogue_manager"
    if not dm.exists():
        return
    for name in DM_PRUNE:
        target = dm / name
        if target.is_dir():
            shutil.rmtree(target)
        elif target.exists():
            target.unlink()
    # 런타임에 쓰지 않는 .uid 사이드카 정리(있어도 무해하지만 크기 절감)
    for uid in dm.rglob("*.uid"):
        uid.unlink()


def strip_editor_only_settings(path: Path) -> None:
    out: list[str] = []
    skip_section = False
    for line in path.read_text(encoding="utf-8").splitlines():
        stripped = line.strip()
        if stripped == "[editor_plugins]":
            skip_section = True
            continue
        if stripped.startswith("[") and stripped.endswith("]"):
            skip_section = False
        if skip_section or stripped.startswith("_mcp_game_helper="):
            continue
        out.append(line)
    path.write_text("\n".join(out).rstrip() + "\n", encoding="utf-8")


def main() -> None:
    if not GODOT.exists():
        raise SystemExit(f"Godot not found: {GODOT}")

    BUILD.mkdir(parents=True, exist_ok=True)
    (BUILD / ".gdignore").touch()
    for path in (RELEASE, WEB_OUT):
        if path.exists():
            shutil.rmtree(path)

    shutil.copytree(ROOT, RELEASE, ignore=ignore_entries)
    shutil.copy2(ROOT / "export_presets.cfg", RELEASE / "export_presets.cfg")
    strip_editor_only_settings(RELEASE / "project.godot")
    prune_dialogue_manager(RELEASE)
    subset_font(RELEASE)

    run([str(GODOT), "--headless", "--path", str(RELEASE), "--import"], timeout=300)
    # 첫 import 때 프로젝트 기본 글꼴(Noto Sans KR)을 먼저 읽어 경고가 날 수 있어 한 번 더 import해 캐시를 안정화한다.
    run([str(GODOT), "--headless", "--path", str(RELEASE), "--import"], timeout=300)
    (RELEASE / "build" / "web").mkdir(parents=True, exist_ok=True)
    run(
        [
            str(GODOT),
            "--headless",
            "--path",
            str(RELEASE),
            "--export-release",
            "Web",
            "build/web/index.html",
        ],
        timeout=300,
    )

    exported = RELEASE / "build" / "web"
    if not (exported / "index.html").exists():
        raise SystemExit("export finished without build/web/index.html")
    shutil.copytree(exported, WEB_OUT)

    (WEB_OUT / ".nojekyll").touch()
    shutil.copy2(ROOT / "assets" / "fonts" / "NotoSansKR-OFL.txt", WEB_OUT / "NotoSansKR-OFL.txt")
    index = WEB_OUT / "index.html"
    html = index.read_text(encoding="utf-8")
    index.write_text(html.replace('<html lang="en">', '<html lang="ko">'), encoding="utf-8")

    print("\nWeb build:")
    total = 0
    gzip_total = 0
    for path in sorted(WEB_OUT.iterdir()):
        if not path.is_file() or path.name.startswith("."):
            continue
        size = path.stat().st_size
        total += size
        gz = len(gzip.compress(path.read_bytes(), compresslevel=9)) if size > 50000 else 0
        gzip_total += gz
        extra = f"  gzip {gz / 1024 / 1024:5.2f} MB" if gz else ""
        print(f"  {path.name:28s} {size / 1024:9.1f} KB{extra}")
    print(f"  {'TOTAL':28s} {total / 1024 / 1024:9.2f} MB  gzip {gzip_total / 1024 / 1024:.2f} MB")


if __name__ == "__main__":
    try:
        main()
    except subprocess.TimeoutExpired as exc:
        print(f"timeout: {exc}", file=sys.stderr)
        raise SystemExit(1)
