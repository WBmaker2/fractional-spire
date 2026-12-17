#!/bin/bash
# ego-browser 웹 스모크 테스트: 타이틀 → 도감 → 설정 → 전투 시작 화면을 캡처한다.
# 사용법: bash tools/qa_smoke.sh [URL]
#   URL 기본값: https://wbmaker2.github.io/fractional-spire/
# 사전 조건: ego-browser(ego lite) 설치, 네트워크 또는 로컬 서버.
set -euo pipefail

URL="${1:-https://wbmaker2.github.io/fractional-spire/}"
STAMP="$(date +%s)"
SPACE="fractional spire smoke ${STAMP}"
OUT_DIR="${QA_OUT_DIR:-/tmp}"

if ! command -v ego-browser >/dev/null 2>&1; then
  echo "ego-browser가 없습니다. ego-browser 스킬의 references/install.md를 참고해 설치하세요." >&2
  exit 1
fi
if [ -z "${QA_SKIP_SKILL:-}" ]; then
  ego-browser skill >/dev/null 2>&1 || true
fi

TITLE_SHOT="${OUT_DIR}/fs_qa_title_${STAMP}.png"
COMP_SHOT="${OUT_DIR}/fs_qa_compendium_${STAMP}.png"
BATTLE_SHOT="${OUT_DIR}/fs_qa_battle_${STAMP}.png"

ego-browser nodejs <<EOF
const task = await createTaskSpace("${SPACE}");
const page = task.page("p1");
await page.cdp("Emulation.setDeviceMetricsOverride", { width: 1280, height: 720, deviceScaleFactor: 1, mobile: false });
await page.goto("${URL}${URL.includes("?") ? "&" : "?"}qa=${STAMP}");
await page.waitForFunction(() => {
  const c = document.getElementById("canvas");
  return !!c && c.width > 100;
}, undefined, { timeout: 30000 });
await page.waitForTimeout(2200);
await page.screenshot({ path: "${TITLE_SHOT}" });
// 분수 도감 버튼 (타이틀 1280x720 기준)
await page.mouse.click(512, 415, { label: "분수 도감 열기" });
await page.waitForTimeout(500);
await page.screenshot({ path: "${COMP_SHOT}" });
await page.keyboard.press("Escape");
await page.waitForTimeout(350);
// 탑에 오르기
await page.mouse.click(640, 265, { label: "탑에 오르기" });
await page.waitForTimeout(2400);
await page.screenshot({ path: "${BATTLE_SHOT}" });
// 턴 종료 버튼을 눌러 마우스 입력이 동작하는지 확인
await page.mouse.click(1188, 570, { label: "턴 종료 버튼" });
await page.waitForTimeout(500);
const state = await page.evaluate(() => ({ w: window.innerWidth, h: window.innerHeight, sw: !!(navigator.serviceWorker), manifest: !!document.querySelector('link[rel="manifest"]') }));
console.log(JSON.stringify({ url: "${URL}", title: "${TITLE_SHOT}", compendium: "${COMP_SHOT}", battle: "${BATTLE_SHOT}", state }));
await task.finish({ keep: [] });
EOF
echo "스모크 스크린샷: ${TITLE_SHOT}, ${COMP_SHOT}, ${BATTLE_SHOT}"
