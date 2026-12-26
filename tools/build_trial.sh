#!/usr/bin/env bash
# 다음 변경을 먼저 보여 주는 시험판 웹 빌드 → docs/trial/. 학생 주소(docs/)는 건드리지 않는다.
# 쓰는 법: GODOT=/경로/Godot_v4.8-stable_linux.x86_64 tools/build_trial.sh
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
mkdir -p build/trial docs/trial
touch build/trial/.gdignore
"$GODOT" --headless --path . --import >/dev/null 2>&1 || true
"$GODOT" --headless --path . --export-release "Trial" build/trial/index.html
cp docs/primerace-net.js build/trial/
cp ASSETS.md build/trial/ASSETS.md
cp build/trial/* docs/trial/
echo "docs/trial/ 갱신"
