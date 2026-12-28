# ASSETS

| 파일 | 출처 | 작가 | 라이선스 |
| --- | --- | --- | --- |
| assets/fonts/Galmuri11.ttf (한글·영문·기호 서브셋) | https://github.com/quiple/galmuri (npm galmuri 2.40.3) | Minseo Lee (quiple) | SIL OFL 1.1 (assets/fonts/Galmuri-OFL.txt) |
| 색 팔레트 44색 (Resurrect 64에서 고름) | https://lospec.com/palette-list/resurrect-64 | Kerrie Lake | 무료 팔레트 (색 값만 사용) |
| assets/kenney/car/*.glb (카트 5종·운전자, 포뮬러 race·미래형 race-future, 콘) + Textures/colormap.png(팔레트 44색으로 바꿈) | https://kenney.nl/assets/car-kit (Car Kit 3.1) | Kenney | CC0 (assets/kenney/car/License.txt) |
| assets/kenney/dungeon/*.glb (돌벽 2종, 기둥, 바닥 2종) + Textures/colormap.png·colormap_dark.png(팔레트 44색, 어두운 쪽 한 단계) | https://kenney.nl/assets/modular-dungeon-kit (Modular Dungeon Kit 2.1) | Kenney | CC0 (assets/kenney/dungeon/License.txt) |
| assets/kenney/minidungeon/*.glb (깃발, 통, 상자, 항아리, 돌무더기, 돌) + Textures(위와 같이 바꿈) | https://kenney.nl/assets/mini-dungeon | Kenney | CC0 (assets/kenney/minidungeon/License.txt) |
| assets/kenney/racing/*.glb (관중석, 깃발, 배너 탑, 조명탑, 텐트) | https://kenney.nl/assets/racing-kit | Kenney | CC0 (assets/kenney/racing/License.txt) |
| assets/kenney/nature/*.glb (나무 7종, 바위, 풀, 꽃, 버섯) | https://kenney.nl/assets/nature-kit | Kenney | CC0 (assets/kenney/nature/License.txt) |
| 트랙·터널·다리·강·먼 산·던전 횃불·갱도 지지대 3D | scripts/track_view.gd, mesh_kit.gd 코드로 생성 | 이 프로젝트 | 프로젝트 자체 제작 |
| assets/real/BlackHanSans-title.ttf (시험판 첫 화면 제목과 결승 순위, 쓰는 글자만) | https://github.com/zesstype/Black-Han-Sans (Google Fonts) | Zess Type | SIL OFL 1.1 (assets/real/BlackHanSans-OFL.txt) |
| assets/real/* (디자인 시험판의 아스팔트·잔디·콘크리트·껍질 질감, 잎·풀, 하늘) | tools/real_art.py 코드로 생성 | 이 프로젝트 | 프로젝트 자체 제작 |
| 선인장·야자수·눈사람·빌딩, 테마별 먼 풍경(설산·바위산·고층 빌딩), 눈 | scripts/land_props.gd, track_view.gd, race_screen.gd 코드로 생성 | 이 프로젝트 | 프로젝트 자체 제작 |
| 운전자 목도리(디자인 시험판) | scripts/scarf.gd 코드로 생성 | 이 프로젝트 | 프로젝트 자체 제작 |
| 드리프트 먼지·바퀴 자국, 부스트 바람 줄(디자인 시험판) | scripts/drive_fx.gd 코드로 생성(먼지 무늬는 assets/real/concrete.webp) | 이 프로젝트 | 프로젝트 자체 제작 |
| 사실적인 차 3종·운전자(assets/real/cars: 모형과 질감) | tools/cars/ 코드로 모델링하고 질감을 구움(Blender 5.3.1), 색·움직임은 scripts/real_car.gd | 이 프로젝트 | 프로젝트 자체 제작 |
| 소리 | scripts/sfx.gd 코드로 생성 | 이 프로젝트 | 프로젝트 자체 제작 |
| primerace-net.js·teacher.js에 묶인 Firebase JS SDK 13.5.1 | https://github.com/firebase/firebase-js-sdk (npm firebase) | Google | Apache-2.0 |
| teacher.js에 묶인 QR 코드 그리기 | https://github.com/soldair/node-qrcode (npm qrcode 1.5.4) | Ryan Day | MIT |

- Toy Car Kit(https://kenney.nl/assets/toy-car-kit, CC0)은 받아 두었지만 지금은 쓰지 않는다(차에 운전자가 없어 Car Kit 카트를 씀).
- Kenney 모델 색은 불러올 때 팔레트 44색 중 가까운 색으로 바꾸고, 툰(2단) 명암으로 그린다(scripts/kenney.gd).
- 포뮬러·스포츠카(race-future)에는 원래 운전자가 없어 Car Kit 카트의 운전자(character)를 태운다. 차 색·헬멧 색은 색 지도 칸을 팔레트 색으로 바꿔 칠한다(scripts/look.gd).
