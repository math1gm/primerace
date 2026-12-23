class_name Land
extends RefCounted
## 테마(숲·설원·사막·도심): 땅·하늘·먼 풍경의 색과 길가 물건만 바꾼다. 코스 모양·규칙·문제와는 관계없다.
## 레이스를 시작할 때 use()로 한 번 고른다. 색은 모두 팔레트 44색 안에서 바꾼다.
## 교사 콘솔(web/src/courses.js)도 같은 순서·이름을 쓴다(tests가 비교).

enum { FOREST, SNOW, DESERT, CITY }

const THEMES := [
	{"name": "숲", "note": "키 큰 나무 사이 빛줄기"},
	{"name": "설원", "note": "눈 내리는 침엽수 길"},
	{"name": "사막", "note": "선인장과 바위, 야자수"},
	{"name": "도심", "note": "빌딩 사이를 달리는 길"},
]

const SKY: Array[String] = ["8fd3ff", "8fd3ff", "4d9be6", "c7dcd0"]

## 땅 색 바꾸기(MeshKit으로 만든 땅·산비탈·강에 적용)
const GROUND := [
	{},
	{"1ebc73": "ffffff", "239063": "c7dcd0", "165a4c": "9babb2", "4d9be6": "8fd3ff", "e6904e": "9babb2"},
	{"1ebc73": "fbb954", "239063": "e6904e", "165a4c": "cd683d", "e6904e": "fdcbb0"},
	{"1ebc73": "9babb2", "239063": "9babb2", "165a4c": "625565", "e6904e": "7f708a"},
]

## Kenney 재질 이름별 색(없으면 원래대로)
const NAMED := [
	{},
	{"leafsDark": "c7dcd0", "leafsGreen": "165a4c", "grass": "ffffff", "dirt": "7f708a"},
	{"grass": "fbb954", "dirt": "cd683d"},
	{},
]

const TREES := [
	["nature/tree_pineTallA.glb", "nature/tree_pineRoundC.glb", "nature/tree_default.glb", "nature/tree_oak.glb", "nature/tree_detailed.glb", "nature/tree_cone.glb", "nature/tree_fat.glb"],
	["nature/tree_pineTallA.glb", "nature/tree_cone.glb", "nature/tree_pineRoundC.glb", "nature/tree_cone.glb", "nature/tree_pineTallA.glb"],
	["code/cactus", "code/cactus2", "nature/rock_largeC.glb", "code/cactus", "nature/rock_tallA.glb", "code/cactus2"],
	["nature/tree_default.glb", "nature/tree_oak.glb", "nature/tree_fat.glb"],
]
const SMALL := [
	["nature/rock_largeA.glb", "nature/rock_largeC.glb", "nature/plant_bushLarge.glb", "nature/flower_redA.glb", "nature/mushroom_redGroup.glb"],
	["nature/rock_largeA.glb", "nature/rock_largeC.glb", "code/snowman"],
	["nature/rock_largeA.glb", "nature/rock_largeC.glb", "code/barrel_cactus"],
	["nature/plant_bushLarge.glb"],
]
## 빛줄기가 지나는 키 큰 숲
const TALL := [
	["nature/tree_pineTallA.glb", "nature/tree_pineTallA.glb", "nature/tree_default.glb"],
	["nature/tree_pineTallA.glb", "nature/tree_cone.glb"],
	["code/palm"],
	["nature/tree_default.glb", "nature/tree_oak.glb"],
]

static var now := FOREST
static var raw := false      # 길가 물건을 만드는 동안: 색을 바꾸지 않는다(선인장의 초록이 모래색이 되지 않게)


static func use(theme: int) -> void:
	theme = clampi(theme, 0, THEMES.size() - 1)
	if theme == now:
		return
	now = theme
	Kenney.forget()
	RealTree.forget()


static func tint(c: Color) -> Color:
	if raw or now == FOREST:
		return c
	var to: String = (GROUND[now] as Dictionary).get(c.to_html(false), "")
	return Color("#" + to) if to != "" else c


static func sky() -> Color:
	return Color("#" + SKY[now])
