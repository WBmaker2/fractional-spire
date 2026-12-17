#!/usr/bin/env bash
# (선택) Build fractional-spire and publish build/web to this repository's gh-pages branch.
# 사용 전에 GitHub에 저장소를 만들고 `git remote add origin <URL>`을 설정해야 합니다.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
python3 "$ROOT/tools/build_web.py"

REMOTE="$(git -C "$ROOT" remote get-url origin)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
cp -R "$ROOT/build/web/." "$TMP/"
touch "$TMP/.nojekyll"

cd "$TMP"
git init -b gh-pages >/dev/null
git add .
git -c user.name="WBmaker2" -c user.email="wbmaker2@users.noreply.github.com" \
    commit -m "Deploy fractional-spire" >/dev/null
git remote add origin "$REMOTE"
git push --force origin gh-pages

echo "Deployed. GitHub Pages URL을 저장소 Settings → Pages에서 확인하세요."
