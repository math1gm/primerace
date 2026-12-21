class_name PixelText
extends Control
## 큰 숫자와 지수를 1px 격자 그림으로 그린다(글꼴 확대 없이 같은 픽셀 크기).
## 큰 숫자 8x12, 작은 숫자(지수) 3x5, 기호 ×와 =. 1px 테두리를 두른다.

const BIG := {
	"0": [" XXXXXX ", "XXXXXXXX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XXXXXXXX", " XXXXXX "],
	"1": ["   XX   ", "  XXX   ", " XXXX   ", "   XX   ", "   XX   ", "   XX   ", "   XX   ", "   XX   ", "   XX   ", "   XX   ", " XXXXXX ", " XXXXXX "],
	"2": [" XXXXXX ", "XXXXXXXX", "XX    XX", "      XX", "      XX", " XXXXXXX", "XXXXXXX ", "XX      ", "XX      ", "XX      ", "XXXXXXXX", "XXXXXXXX"],
	"3": [" XXXXXX ", "XXXXXXXX", "XX    XX", "      XX", "      XX", "   XXXX ", "   XXXX ", "      XX", "      XX", "XX    XX", "XXXXXXXX", " XXXXXX "],
	"4": ["XX    XX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XXXXXXXX", "XXXXXXXX", "      XX", "      XX", "      XX", "      XX", "      XX"],
	"5": ["XXXXXXXX", "XXXXXXXX", "XX      ", "XX      ", "XXXXXXX ", "XXXXXXXX", "      XX", "      XX", "      XX", "XX    XX", "XXXXXXXX", " XXXXXX "],
	"6": [" XXXXXX ", "XXXXXXXX", "XX      ", "XX      ", "XXXXXXX ", "XXXXXXXX", "XX    XX", "XX    XX", "XX    XX", "XX    XX", "XXXXXXXX", " XXXXXX "],
	"7": ["XXXXXXXX", "XXXXXXXX", "      XX", "      XX", "     XX ", "     XX ", "    XX  ", "    XX  ", "   XX   ", "   XX   ", "   XX   ", "   XX   "],
	"8": [" XXXXXX ", "XXXXXXXX", "XX    XX", "XX    XX", "XX    XX", " XXXXXX ", " XXXXXX ", "XX    XX", "XX    XX", "XX    XX", "XXXXXXXX", " XXXXXX "],
	"9": [" XXXXXX ", "XXXXXXXX", "XX    XX", "XX    XX", "XX    XX", "XXXXXXXX", " XXXXXXX", "      XX", "      XX", "      XX", "XXXXXXXX", " XXXXXX "],
	"×": ["        ", "        ", "        ", "XX    XX", " XX  XX ", "  XXXX  ", "   XX   ", "  XXXX  ", " XX  XX ", "XX    XX", "        ", "        "],
	"=": ["        ", "        ", "        ", "        ", "XXXXXXXX", "XXXXXXXX", "        ", "XXXXXXXX", "XXXXXXXX", "        ", "        ", "        "],
}
const SMALL := {
	"0": ["XXX", "X X", "X X", "X X", "XXX"],
	"1": [" X ", "XX ", " X ", " X ", "XXX"],
	"2": ["XXX", "  X", "XXX", "X  ", "XXX"],
	"3": ["XXX", "  X", " XX", "  X", "XXX"],
	"4": ["X X", "X X", "XXX", "  X", "  X"],
	"5": ["XXX", "X  ", "XXX", "  X", "XXX"],
	"6": ["XXX", "X  ", "XXX", "X X", "XXX"],
	"7": ["XXX", "  X", "  X", " X ", " X "],
	"8": ["XXX", "X X", "XXX", "X X", "XXX"],
	"9": ["XXX", "X X", "XXX", "  X", "XXX"],
}
const BIG_H := 12
const GAP := 2  # 글자 사이(테두리 포함 1px씩 남김)

## 조각: {"text": String, "small": bool, "color": Color}
var _parts: Array[Dictionary] = []
var outline_color: Color = Pal.BG
var _cells: Array = []  # [x, y, color] 미리 계산한 픽셀


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_parts(parts: Array[Dictionary]) -> void:
	_parts = parts
	_layout()


## 숫자 하나(큰 글자)
func set_number(n: int, color: Color) -> void:
	set_parts([{"text": str(n), "small": false, "color": color}])


func _layout() -> void:
	_cells.clear()
	var x: int = 1
	for part in _parts:
		var small: bool = bool(part.get("small", false))
		var col: Color = part["color"]
		var text: String = String(part["text"])
		for ch in text:
			if ch == " ":
				x += 4
				continue
			var glyph: Array = (SMALL if small else BIG).get(ch, [])
			if glyph.is_empty():
				continue
			var y0: int = 1
			for gy in glyph.size():
				var row: String = glyph[gy]
				for gx in row.length():
					if row[gx] == "X":
						_cells.append([x + gx, y0 + gy, col])
			x += String(glyph[0]).length() + (1 if small else GAP)
	custom_minimum_size = Vector2(x + 1, BIG_H + 2)
	size = custom_minimum_size
	queue_redraw()


func text_width() -> int:
	return int(custom_minimum_size.x)


func _draw() -> void:
	var filled := {}
	for c in _cells:
		filled[Vector2i(c[0], c[1])] = true
	# 1px 테두리(글자 바깥 4방향)
	for c in _cells:
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q: Vector2i = Vector2i(c[0], c[1]) + d
			if not filled.has(q):
				draw_rect(Rect2(q.x, q.y, 1, 1), outline_color)
	for c in _cells:
		draw_rect(Rect2(c[0], c[1], 1, 1), c[2])
