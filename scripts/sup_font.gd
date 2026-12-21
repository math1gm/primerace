class_name SupFont
extends RefCounted
## 지수(위 첨자) 글자를 픽셀로 직접 그린 작은 비트맵 글꼴. 갈무리11의 대체 글꼴로 붙인다.
## 갈무리 서브셋에는 ⁴~⁹, 빈칸 지수(□) 같은 위 첨자가 없어서, 문제 글의 지수를 모두 이 글꼴의
## 사용자 영역 글자(U+E000~)로 바꿔 같은 모양으로 그린다. 12px 1배, 1px 격자 그대로.

const BASE := 0xE000
const SIZE := 12
const TOP := -10   # 글자 윗줄 위치(기준선 기준). 보통 숫자 위쪽에 붙는다.

## 그림(1 = 칠함). 순서: 0~9, □(빈칸), n, a, b, x, m, +, -
const KEYS := "0123456789□nabxm+-"
const GLYPHS: Array = [
	["111", "101", "101", "101", "111"],
	["010", "110", "010", "010", "111"],
	["111", "001", "111", "100", "111"],
	["111", "001", "111", "001", "111"],
	["101", "101", "111", "001", "001"],
	["111", "100", "111", "001", "111"],
	["111", "100", "111", "101", "111"],
	["111", "001", "001", "010", "010"],
	["111", "101", "111", "101", "111"],
	["111", "101", "111", "001", "111"],
	["11111", "10001", "10001", "10001", "11111"],
	["000", "110", "101", "101", "101"],
	["000", "011", "101", "101", "011"],
	["100", "110", "101", "101", "110"],
	["000", "101", "010", "101", "101"],
	["00000", "11110", "10101", "10101", "10101"],
	["000", "010", "111", "010", "000"],
	["000", "000", "111", "000", "000"],
]

static var _font: FontFile


## 위 첨자로 바꿀 수 있는 글자인지(KEYS 중 하나)
static func supports(ch: String) -> bool:
	return ch.length() == 1 and KEYS.contains(ch)


static func char_for(ch: String) -> String:
	return String.chr(BASE + KEYS.find(ch))


static func font() -> FontFile:
	if _font != null:
		return _font
	var f := FontFile.new()
	f.fixed_size = SIZE
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var cache := Vector2i(SIZE, 0)
	var width := 0
	for g in GLYPHS:
		width += String((g as Array)[0]).length() + 1
	var img := Image.create(width, 5, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var x := 0
	for i in GLYPHS.size():
		var rows: Array = GLYPHS[i]
		var w := String(rows[0]).length()
		for y in rows.size():
			var row := String(rows[y])
			for c in w:
				if row[c] == "1":
					img.set_pixel(x + c, y, Color(1, 1, 1, 1))
		var gid := BASE + i
		f.set_glyph_advance(0, SIZE, gid, Vector2(w + 1, 0))
		f.set_glyph_offset(0, cache, gid, Vector2(0, TOP))
		f.set_glyph_size(0, cache, gid, Vector2(w, 5))
		f.set_glyph_uv_rect(0, cache, gid, Rect2(x, 0, w, 5))
		f.set_glyph_texture_idx(0, cache, gid, 0)
		x += w + 1
	f.set_texture_image(0, cache, 0, img)
	f.set_cache_ascent(0, SIZE, 12.0)
	f.set_cache_descent(0, SIZE, 2.0)
	_font = f
	return f


## 문제 글의 지수 표기를 위 첨자 글자로 바꾼다.
## - "2^3", "2^12", "2^□", "2^?", "2^n" → 위 첨자(?는 빈칸 □로)
## - 이미 쓴 ⁰~⁹ 위 첨자도 같은 모양으로 바꾼다(글꼴마다 모양이 달라 보이지 않게)
static func normalize(text: String) -> String:
	var out := ""
	var i := 0
	var plain := "⁰¹²³⁴⁵⁶⁷⁸⁹"
	while i < text.length():
		var ch := text[i]
		var k := plain.find(ch)
		if k >= 0:
			out += char_for(str(k))
			i += 1
			continue
		if ch == "^" and i + 1 < text.length():
			var j := i + 1
			if text[j] == "(":
				var close := text.find(")", j)
				if close > j:
					var inner := text.substr(j + 1, close - j - 1).replace(" ", "")
					var ok := inner != ""
					for c in inner:
						if not supports(c if c != "?" else "□"):
							ok = false
					if ok:
						for c in inner:
							out += char_for(c if c != "?" else "□")
						i = close + 1
						continue
			if text[j].is_valid_int():
				while j < text.length() and text[j].is_valid_int():
					out += char_for(text[j])
					j += 1
				i = j
				continue
			var one := "□" if text[j] == "?" else text[j]
			if supports(one):
				out += char_for(one)
				i = j + 1
				continue
		out += ch
		i += 1
	return out
