class_name Pal
extends RefCounted
## 팔레트 44색(Resurrect 64에서 고름, 소인수분해 슬라임과 같은 색). 3D 물체도 이 색만 쓴다.
## 3D는 빛 계산 없는 단색(unshaded) 재질이라 화면에 찍히는 색이 팔레트 그대로다.

const PALETTE: Array[String] = ["2e222f", "3e3546", "625565", "7f708a", "9babb2", "c7dcd0", "ffffff", "165a4c", "239063", "1ebc73", "91db69", "cddf6c", "45293f", "7a3045", "9e4539", "cd683d", "e6904e", "fbb954", "fca790", "fdcbb0", "323353", "484a77", "4d65b4", "4d9be6", "8fd3ff", "0b5e65", "0b8a8f", "0eaf9b", "30e1b9", "8ff8e2", "6e2727", "b33831", "e83b3b", "f68181", "f79617", "f9c22b", "fbff86", "6b3e75", "905ea9", "a884f3", "eaaded", "a24b6f", "cf657f", "ed8099"]

const BG := Color("#2e222f")
const PANEL := Color("#3e3546")
const PANEL_LIGHT := Color("#625565")
const LINE := Color("#7f708a")
const TEXT := Color("#ffffff")
const TEXT_QUIET := Color("#c7dcd0")
const GOOD := Color("#1ebc73")
const BAD := Color("#e83b3b")
const GOLD := Color("#f9c22b")
const SKY := Color("#8fd3ff")

# 트랙
const ROAD := Color("#7f708a")
const ROAD_DARK := Color("#625565")
const LINE_WHITE := Color("#c7dcd0")
const CURB_RED := Color("#e83b3b")
const CURB_WHITE := Color("#ffffff")
const WALL_TOP := Color("#c7dcd0")
const WALL_SIDE := Color("#9babb2")
const GRASS_A := Color("#1ebc73")
const GRASS_B := Color("#239063")
const GROUND_FAR := Color("#239063")
const TREE_DARK := Color("#165a4c")
const TREE_LIGHT := Color("#239063")
const TRUNK := Color("#7a3045")
const MOUNTAIN := Color("#4d65b4")
const MOUNTAIN_SNOW := Color("#c7dcd0")
const TUNNEL_WALL := Color("#484a77")
const TUNNEL_ROOF := Color("#323353")
const TUNNEL_STRIPE := Color("#0eaf9b")
const SAND := Color("#e6904e")
const PAD := Color("#f9c22b")
const PAD_ARROW := Color("#fbff86")
const WATER_TOP := Color("#4d9be6")
const WATER_DEEP := Color("#4d65b4")
const WATER_DITHER := Color("#323353")
const BUBBLE := Color("#8ff8e2")
# 오답 던전(Kenney Dungeon 키트 색과 맞춤)
const DUST := Color("#9babb2")
const DUNGEON_DOT := Color("#2e222f")
const DUNGEON_FLOOR := Color("#9e4539")
const DUNGEON_FLOOR_2 := Color("#cd683d")
const DUNGEON_ROOF := Color("#2e222f")
const TORCH_STICK := Color("#7a3045")
const WOOD_TOP := Color("#cd683d")
const WOOD_SIDE := Color("#9e4539")
const FLAME_OUT := Color("#e83b3b")
const FLAME_MID := Color("#f79617")
const FLAME_IN := Color("#fbff86")
const TORCH_RING_OUT := Color("#6b3e75")
const TORCH_RING_IN := Color("#a24b6f")
const GAUGE := Color("#f9c22b")
const GAUGE_SUPER := Color("#30e1b9")
const KART_BODY := Color("#e83b3b")
const KART_DARK := Color("#b33831")
const TIRE := Color("#2e222f")

## 코스 A·B·C·D 색. 색만으로 구분하지 않도록 글자를 늘 함께 쓴다.
const LANES: Array[Color] = [Color("#e83b3b"), Color("#4d65b4"), Color("#f79617"), Color("#905ea9")]
const LANE_LETTERS: Array[String] = ["A", "B", "C", "D"]

## 성능 확인용 차 색(내 차 빨강과 겹치지 않게)
const BOT_COLORS: Array[Color] = [Color("#4d9be6"), Color("#f9c22b"), Color("#30e1b9"), Color("#a884f3"), Color("#f68181"), Color("#91db69"), Color("#fbb954"), Color("#eaaded")]


static func in_palette(c: Color) -> bool:
	return PALETTE.has(c.to_html(false))
