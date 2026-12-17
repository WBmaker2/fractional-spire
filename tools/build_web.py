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
import hashlib
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / "build"
RELEASE = BUILD / "release-src"
WEB_OUT = BUILD / "web"
GODOT = Path(os.environ.get("GODOT_BIN", "/Volumes/ External Drive 256G/Download-Ex/Godot.app/Contents/MacOS/Godot"))
UVX = Path(os.environ.get("UVX_BIN", "/Users/kimhongnyeon/.local/bin/uvx"))
FONT_SOURCE = ROOT / "assets" / "fonts" / "NotoSansKR-Regular.ttf"
GLYPHS = BUILD / "glyphs.txt"

ROOT_IGNORE = {".godot", "build", "docs", "_original", "tools", "tests", ".git", ".github", ".DS_Store", "_editor.log",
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
    uvx_env: str = os.environ.get("UVX_BIN", "")
    if uvx_env:
        uvx = uvx_env if Path(uvx_env).exists() else shutil.which(uvx_env)
    else:
        uvx = str(UVX) if UVX.exists() else shutil.which("uvx")
    pyftsubset = shutil.which("pyftsubset")
    if not uvx and not pyftsubset:
        raise SystemExit("uvx 또는 pyftsubset(fonttools)이 필요합니다")
    GLYPHS.write_text(collect_glyphs(), encoding="utf-8")
    print(f"font subset glyphs: {len(GLYPHS.read_text(encoding='utf-8'))}")
    target = release / "assets" / "fonts" / "NotoSansKR-Regular.ttf"
    target.parent.mkdir(parents=True, exist_ok=True)
    subset_args = [
        str(FONT_SOURCE),
        f"--text-file={GLYPHS}",
        f"--output-file={target}",
        "--layout-features=*",
        "--no-hinting",
    ]
    if uvx:
        cmd = [str(uvx), "--from", "fonttools==4.55.0", "pyftsubset", *subset_args]
    else:
        cmd = [str(pyftsubset), *subset_args]
    run(cmd, timeout=180)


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


def write_pwa_files(web_out: Path) -> None:
    """PWA: manifest + service worker (오프라인 캐시·홈 화면 설치). index.html에 등록 스크립트 추가."""
    pck = web_out / "index.pck"
    build_id = hashlib.sha256(pck.read_bytes()).hexdigest()[:10] if pck.exists() else "dev"
    manifest = {
        "name": "분수 마법 카드 배틀: 균형의 탑",
        "short_name": "균형의 탑",
        "description": "적의 공격 분수와 정확히 같은 방패를 만드는 분수 카드 배틀 덱빌딩 로그라이크",
        "lang": "ko",
        "start_url": "./",
        "scope": "./",
        "display": "standalone",
        "orientation": "landscape",
        "background_color": "#171a35",
        "theme_color": "#171a35",
        "icons": [
            {"src": "index.icon.png", "sizes": "128x128", "type": "image/png", "purpose": "any"},
            {"src": "index.apple-touch-icon.png", "sizes": "180x180", "type": "image/png", "purpose": "any"},
        ],
    }
    (web_out / "manifest.webmanifest").write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    sw_js = f"""// 분수 마법 카드 배틀 — 서비스 워커 (오프라인 실행·홈 화면 설치)
const CACHE_NAME = 'fractional-spire-{build_id}';
const CORE_ASSETS = [
  './', './index.html', './index.js', './index.wasm', './index.pck',
  './index.icon.png', './index.apple-touch-icon.png', './index.png',
  './index.audio.worklet.js', './index.audio.position.worklet.js',
  './manifest.webmanifest'
];
self.addEventListener('install', (event) => {{
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(CORE_ASSETS).catch(() => undefined)).then(() => self.skipWaiting())
  );
}});
self.addEventListener('activate', (event) => {{
  event.waitUntil(
    caches.keys().then((keys) => Promise.all(keys.filter((key) => key !== CACHE_NAME).map((key) => caches.delete(key)))).then(() => self.clients.claim())
  );
}});
self.addEventListener('fetch', (event) => {{
  const request = event.request;
  if (request.method !== 'GET') return;
  const url = new URL(request.url);
  if (url.origin !== location.origin) return;
  if (request.mode === 'navigate') {{
    // 온라인이면 최신 index.html을 먼저 받고, 오프라인이면 캐시로 연다
    event.respondWith(
      fetch(request).then((response) => {{
        if (response && response.ok) {{
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put('./index.html', copy));
        }}
        return response;
      }}).catch(() => caches.match('./index.html', {{ ignoreSearch: true }}))
    );
    return;
  }}
  event.respondWith(
    caches.match(request, {{ ignoreSearch: true }}).then((cached) => {{
      if (cached) return cached;
      return fetch(request).then((response) => {{
        if (response && response.ok) {{
          const copy = response.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(request, copy));
        }}
        return response;
      }}).catch(() => caches.match('./index.html'));
    }})
  );
}});
"""
    (web_out / "sw.js").write_text(sw_js, encoding="utf-8")
    index = web_out / "index.html"
    html = index.read_text(encoding="utf-8")
    if 'rel="manifest"' not in html:
        html = html.replace("</head>", '\t\t<link rel="manifest" href="manifest.webmanifest" />\n\t\t<meta name="theme-color" content="#171a35" />\n\t</head>')
    if "serviceWorker.register('sw.js')" not in html:
        reg = """\t\t<script>
if ('serviceWorker' in navigator && location.protocol !== 'file:') {
\tvar hadController = !!navigator.serviceWorker.controller;
\tvar reloadedForSw = false;
\tnavigator.serviceWorker.addEventListener('controllerchange', function () {
\t\t// 새 빌드의 서비스 워커가 기존 캐시를 교체하면 새 자산으로 한 번만 다시 연다
\t\tif (hadController && !reloadedForSw) { reloadedForSw = true; location.reload(); }
\t});
\twindow.addEventListener('load', function () {
\t\tnavigator.serviceWorker.register('sw.js').catch(function (err) { console.warn('SW registration failed', err); });
\t});
}
\t\t</script>
"""
        html = html.replace("</body>", reg + "\t</body>")
    index.write_text(html, encoding="utf-8")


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
    write_pwa_files(WEB_OUT)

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
