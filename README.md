# 소인수 레이싱

중학교 1학년 소인수분해 레이싱 수업 게임. Godot 4.8, GDScript, 웹(HTML5) 단일 스레드 내보내기.
차 뒤 시점으로 자동차(운전자 뒷모습)를 몰다 갈림길에서 정답 코스(A~D 중 1개)로 들어가면 가속 발판, 오답 코스는 지하 던전 감속 구간에서 천천히 달리며 해설을 읽는다.
처음 들어오면 내 차 꾸미기(차 종류 3·차 색 8·헬멧 색 6, 이 기기에만 저장)가 한 번 나온다.
함께 달리기(3단계): 교사 콘솔에서 문제 세트를 골라 방을 만들면 QR·방 번호로 최대 30명이 들어와 같은 출발 격자에서 함께 달린다.
학생 로그인·이름 없음(Firebase 익명 인증 + 자동 별명). 레이스 뒤에는 교사가 전자칠판에서 한 문제씩 넘기고 학생 화면도 같은 문제를 따라간다.

## 수업 진행(3단계)
1. 교사: `teacher.html`을 전자칠판에서 연다 → 문제 세트 고르기(또는 CSV 올리기) → [이 문제로 방 만들기] → QR·방 번호가 뜬다.
2. 학생: QR을 찍거나 `index.html`에서 [함께 달리기] → 방 번호 4자리. 처음이면 차 꾸미기 먼저. 별명은 들어온 순서로 자동(예: 날쌘 캥거루).
3. 교사 [출발!] → 6초 뒤 모두 출발(서버 시각 기준이라 기기마다 같다). 교사 화면에 실시간 순위·거리.
4. 모두 결승하거나 교사가 [레이스 끝내기] → 못 들어온 학생은 "결승 못 함"과 그때까지 고른 답이 저장된다.
5. [전자칠판 복기 시작] → ◀ ▶(또는 키보드 ← →)로 한 문제씩. 교사 화면엔 보기별 인원·해설·가장 많이 고른 오답의 오개념, 학생 화면엔 내 답·정답·해설·내 오개념.
6. [한 판 더] → 학생은 대기실로(별명 그대로). [결과 CSV 받기]는 별명·기록·정답 수·문제별 고른 답(이름 없음). [방 닫기]는 방 기록을 모두 지운다.
- 서버에 저장되는 것: 출발 칸 번호, 차 모양 번호, 위치(0.2초마다), 기록·정답 수·고른 답. 이름·학번·사진·음성은 받지 않는다.
- 문제 세트 추가: `web/public/sets/`에 CSV를 넣고 `sets/index.json`에 `{ "name": "...", "file": "..." }` 한 줄.

## Firebase 설정(한 번만)
- 프로젝트 `primerace-b7df9`, Realtime Database(asia-southeast1), 익명 인증 켜기.
- 보안 규칙: `database.rules.json` 내용을 Firebase 콘솔 → Realtime Database → 규칙에 붙여 넣고 게시(또는 `npx firebase deploy --only database`).
  규칙 요약: 방 정보·문제·진행은 방을 만든 교사만 바꾼다. 학생은 칸 번호를 1씩만 받고, 자기 자리·위치·결과만 쓴다. 정해진 칸 밖의 값(이름 등)은 거부.
- 웹 설정값은 `web/src/config.js`(공개해도 되는 값. 보호는 보안 규칙이 한다).

## 웹 빌드·배포
```
GODOT=/경로/Godot_v4.8-stable tools/build_web.sh        # build/web (학생 index.html + 교사 teacher.html + primerace-net.js)
GODOT=/경로/Godot_v4.8-stable tools/build_web.sh docs   # 같은 것을 docs/에도(GitHub Pages: main 브랜치 /docs)
```
- 주소 세 곳(모두 같은 서버·같은 규칙):
  - `docs/` = 학생·교사 주소(새 디자인, 내보내기 설정 Web)
  - `docs/trial/` = 다음 변경을 먼저 보는 곳(설정 Trial, `tools/build_trial.sh`)
  - `docs/classic/` = 처음 디자인 보관(2026-12-26까지 학생 주소에 있던 파일 그대로, 교사 콘솔 포함). 다시 빌드하려면 설정 Classic
- 단일 스레드 내보내기라 COOP/COEP 헤더가 필요 없다(GitHub Pages·Firebase Hosting 그대로 됨).
- 에뮬레이터로 시험: `cd web && npx firebase emulators:start --only auth,database --project primerace-b7df9` 후 주소 끝에 `?emu=1`(교사·학생 모두).

## 해 보기(혼자)

**브라우저(웹 빌드)**
1. `primerace-web.zip`을 풀고 그 폴더에서 `python -m http.server 8000`을 실행한다.
2. 크롬에서 http://localhost:8000 을 연다. (index.html 더블클릭은 브라우저 보안 때문에 열리지 않는다.)
3. 처음이면 내 차 꾸미기 → "이 차로 출발 준비". 다시 바꾸려면 시작 화면의 "내 차 꾸미기".
4. 학교 기기 성능 확인: 시작 화면 → "성능 확인: 차 30대와 달리기" → 결승 뒤 복기 화면 위쪽에 평균 FPS와 느린 5% FPS가 나온다.

**Godot 에디터**: Godot 4.8로 `project.godot`을 열고 F5.

## 조작
- PC: ← → 조향, ↓ 브레이크(생각할 시간 늘리기), Shift 드리프트(오래 꺾으면 자동), Space·↑ 부스트, Esc 멈춤, F FPS 표시 끄고 켜기
- 태블릿: 화면 왼쪽 절반·오른쪽 절반 누르기, 양쪽 동시에 누르면 브레이크, 게이지가 차면 가운데 [부스트!] 버튼. 가속은 자동.
- 부스트 게이지: 드리프트하는 동안 찬다(모두 10초). 가득 차면 부스트 = 기본 최고 속도의 2배로 5초. 부스트 중 다른 차와 부딪히면 바로 멈춘다. 칸막이·갈림길 터널 안에서는 쓸 수 없다.

## 테스트
```
godot --headless --path . -s res://tests/run_tests.gd                         # 문제 파일·트랙·주행·판정·터치·레이스 흐름 검사
xvfb-run godot --path . --resolution 1280x720 -s res://tests/screenshots.gd -- out   # 화면 캡처 21장(꾸미기·출발 격자·던전·부스트 포함)
python3 tools/check_palette.py out/*.png                                       # 색 검사
godot --headless --path . --export-release "Web" build/web/index.html          # 웹 내보내기(템플릿 4.8 필요)
```

## 문제 파일 `data/problems_example.csv`
열: `번호,문제,A,B,C,D,정답,해설,생각시간,오개념A,오개념B,오개념C,오개념D`
- 정답은 A~D 하나. 생각시간(초, 4~40, 비우면 15)은 문제가 뜬 뒤 칸막이까지 최고 속도로 걸리는 시간이며, 볼거리 구간이 그보다 길면 더 길어진다.
- 오개념 칸은 비워도 된다. 쉼표가 든 보기는 큰따옴표로 감싼다(예: "2, 3").
- 지금 파일은 예시 6문제다. 교사 문제가 오면 이 파일만 바꾸면 된다.

## 코스(문제마다 볼거리 구간 하나)
문제가 뜬 뒤 칸막이까지: 볼거리 구간 → (남으면 완만한 S자) → 곧은 접근로 90m. 6가지가 차례로 돈다.
1. S자 곡선 2. 산 터널 3. 입체 교차(길이 고리 모양으로 돌아 자기 위를 고가도로로 지나감) 4. 좌우 갈래길(가운데 섬) 5. 강 위 고가도로 6. 급커브
- 도로 폭 48m(코스 하나 12m = 차 3대가 나란히). 다리 높이 10m, 오르막 110m.
- 출발: 모든 차가 출발선 뒤 격자(한 줄 6칸 × 5줄 = 30칸, 줄 간격 8m)에 선다. 혼자 달리기는 앞줄, 성능 확인은 셋째 줄. 실제 참가(3단계)도 들어온 순서대로 이 칸에 선다.
- 오답 코스: 터널 안 감속 구간이 지하 던전(Kenney Modular Dungeon Kit·Mini Dungeon의 돌벽·기둥·깃발·바닥·통·상자, 코드로 만든 갱도 지지대·횃불, 떨어지는 돌가루). 던전 모델은 빛 계산 없이 한 단계 어두운 팔레트 색 지도(colormap_dark.png)로 그려 팔레트를 지킨다.
- 길이 자기 위를 지나면 트랙 생성기가 자동으로 나중 쪽을 다리로 올린다(tests가 의도한 1곳만 생기는지 검사).
- 예시 문제 기준 생각 시간(최고 속도로 달릴 때) 18~26초.

## 숫자 근거(운·실력 균형)
- 최고 속도 28m/s(100km/h). 터널 120m: 정답(가속 발판) 약 2.9초, 오답(던전) 약 9.3초 → 문제당 약 6.5초 차이.
- 부스트 한 번 이득 약 4.5초(오답 한 번 손해보다 작다). 한 판 곡선은 최고 속도로 약 48초라, 드리프트를 많이 해도 부스트는 3~4번 정도. 갈림길 안에서는 못 써서 오답 손해를 부스트로 지울 수 없다.
- 정답만 고른 주행 160초, A만 고른 주행(오답 5개) 197초(테스트 측정).
- 다른 차와 부딪히면 내 차만 밀려나고 느려진다. 손을 떼면 차가 트랙 방향으로 돌아오는 조향 도우미가 있다.

## 구조
| 파일 | 하는 일 |
| --- | --- |
| scripts/problem_set.gd | 문제 파일 읽기·검사, 정답/오답 피드백 문장 |
| scripts/track.gd | 트랙 모양(가운데 선·높이, 문제 구간, 볼거리 구간 6가지, 입체 교차 자동 다리, 갈래길 섬, 코스 범위), 좌표 변환 |
| scripts/track_view.gd | 트랙 3D 만들기(100m 조각, 칸막이·정답 터널·커튼·발판, 던전 횃불·갱도 지지대, 출발 격자, 다리·기둥·강, 산 터널, 갈래길 섬, 나무·산) |
| scripts/dungeon.gd | 오답 코스 던전(Kenney 던전 키트 MultiMesh, 가까운 구간만 그림) |
| scripts/real.gd, real_tree.gd | 현실적인 디자인(지금 학생 주소의 기본). 그림은 `tools/real_art.py`. 처음 디자인은 `godot --path . -- --classic`으로 볼 수 있다 |
| scripts/land.gd, land_props.gd, select_screen.gd | 테마 4가지(숲·설원·사막·도심)와 길가 물건, 혼자 달릴 때 코스·테마 고르는 화면. 코스 5종류는 track.gd의 `COURSES`. 이름을 바꿀 때는 web/src/courses.js도 함께 |
| scripts/sun_rays.gd | 빛줄기(해 쪽에서 키 큰 나무 사이로 갈라져 내려옴, 지나는 자리의 색을 팔레트의 밝은 색으로 바꿈). 키 큰 나무 숲은 scenery.gd의 `_groves` |
| scripts/shadow_kit.gd, car_shadow.gd | 바닥 그림자(해·횃불 반대쪽으로 납작하게 눌러 그림, 바닥색을 팔레트의 어두운 색으로 바꿈. 고정 물체는 100m 칸마다 메시 하나) |
| scripts/look.gd | 내 차 꾸미기 값(차 종류·색·헬멧), 기기 저장, 색 지도 칸을 꼭짓점 색으로 바꿔 칠하기 |
| scripts/garage_screen.gd | 내 차 꾸미기 화면(돌아가는 미리보기) |
| scripts/kart.gd | 직접 만든 아케이드 주행(자동 가속, 드리프트, 부스트 게이지, 가속 발판, 던전 감속, 부딪힘) |
| scripts/race_screen.gd | 레이스 진행, 입력(키보드·터치), 판정, 출발 격자, 부스트 켜기, 성능 확인용 차 29대 |
| scripts/race_hud.gd | 문제·보기·해설·속도·시간·FPS·부스트 게이지·터치 버튼 |
| scripts/avatar.gd | 내 차(꾸민 모양+운전자), 바퀴·기울기 움직임 |
| scripts/kenney.gd | Kenney 모델 불러오기, 재질을 팔레트·툰 명암으로 고치기, MultiMesh용 메시 합치기 |
| scripts/scenery.gd | Kenney 나무·바위·관중석·깃발·조명탑 배치 |
| scripts/review_screen.gd | 복기(내 답·정답·해설·오개념) |
| scripts/net_link.gd, web_link.gd | 함께 달리기 연결(게임 쪽). 웹에서는 window.PrimeNet을 부른다 |
| scripts/nick.gd | 자동 별명(web/src/nicknames.js와 같은 목록, tests가 비교) |
| scripts/join_screen.gd, lobby_screen.gd, online_review_screen.gd | 방 번호 입장, 대기실, 선생님 복기 따라가기 |
| web/src/bridge.js | Firebase(익명 인증·Realtime Database)와 게임을 잇는 다리 |
| web/src/teacher.js, web/public/teacher.html | 교사 콘솔(세트 고르기, 방·QR, 출발, 실시간 순위, 복기, CSV, 방 닫기) |
| database.rules.json | Realtime Database 보안 규칙 |
| tests/fake_link.gd | 시험용 가짜 서버(시계·방 상태를 테스트가 조종) |
| scripts/sfx.gd | 코드로 만든 소리 |
| scripts/mesh_kit.gd | 단색 도형, 덩어리 명암(빛 왼쪽 위) |
