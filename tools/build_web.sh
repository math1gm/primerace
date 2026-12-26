#!/usr/bin/env bash
# 웹 빌드 한 번에: Firebase 다리·교사 콘솔(web/) → Godot 웹 내보내기 → build/web 에 합치기.
# 쓰는 법: GODOT=/경로/Godot_v4.8-stable_linux.x86_64 tools/build_web.sh [docs]
#   docs 를 붙이면 GitHub Pages용으로 docs/ 폴더에도 복사한다.
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
(cd web && npm ci --no-audit --no-fund >/dev/null && npm run build)
rm -rf build/web   # 지난 빌드에 남은 Godot 가져오기 찌꺼기가 docs/에 섞이지 않게
mkdir -p build/web
touch build/web/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Web" build/web/index.html
cp -r web/dist/. build/web/
cp ASSETS.md build/web/ASSETS.md
touch build/web/.nojekyll
if [[ "${1:-}" == "docs" ]]; then
  mkdir -p docs
  # docs/trial(다음 변경을 먼저 보는 곳)과 docs/classic(처음 디자인 보관)은 남긴다
  find docs -mindepth 1 -maxdepth 1 ! -name trial ! -name classic -exec rm -rf {} +
  cp -r build/web/. docs/
  touch docs/.gdignore
  echo "docs/ 갱신"
fi
echo "build/web 완료: index.html(학생) · teacher.html(교사)"
