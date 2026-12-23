// 코스 5종류와 테마 4가지. scripts/track.gd의 COURSES, scripts/land.gd의 THEMES와 이름·순서가 같아야 한다(tests가 비교).
export const COURSES = [
  { name: "모둠 코스", note: "곡선·터널·다리 골고루", level: "보통" },
  { name: "질주 코스", note: "크고 완만한 곡선, 갈래길", level: "쉬움" },
  { name: "구불 코스", note: "급커브와 지그재그", level: "어려움" },
  { name: "하늘 코스", note: "고가도로와 입체 교차", level: "보통" },
  { name: "터널 코스", note: "산속 터널이 이어지는 길", level: "보통" },
];
export const THEMES = [
  { name: "숲", note: "키 큰 나무 사이 빛줄기" },
  { name: "설원", note: "눈 내리는 침엽수 길" },
  { name: "사막", note: "선인장과 바위, 야자수" },
  { name: "도심", note: "빌딩 사이를 달리는 길" },
];

// 방 숫자 seed = 별명 번호(0~999) + 1000 × 코스 + 10000 × 테마.
// 서버 규칙(database.rules.json)에 새 칸을 만들지 않으려고 이미 있는 숫자 칸에 함께 담는다.
export const packSeed = (nick, course, theme) => (nick % 1000) + 1000 * course + 10000 * theme;
export const courseOf = (seed) => Math.min(Math.floor((seed || 0) / 1000) % 10, COURSES.length - 1);
export const themeOf = (seed) => Math.min(Math.floor((seed || 0) / 10000) % 10, THEMES.length - 1);
