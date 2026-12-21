class_name Ui
extends RefCounted
## 글꼴은 갈무리11(OFL) 한 가지, 12px 1배로만 쓴다. 큰 숫자는 PixelText(1px 격자 그림).

const FONT_SIZE := 12

static var _font: FontFile


static func font() -> FontFile:
	if _font == null:
		_font = load("res://assets/fonts/Galmuri11.ttf")
		_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
		_font.hinting = TextServer.HINTING_NONE
		_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		_font.fallbacks = [SupFont.font()]  # 지수(위 첨자) 글자
	return _font


## 글꼴(대체 글꼴 포함)에 이 글자가 있는지
static func has_char(ch: String) -> bool:
	var code := ch.unicode_at(0)
	return font().has_char(code) or SupFont.font().has_char(code)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = FONT_SIZE
	return t


static func box(bg: Color, border: Color, border_px: int = 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_px)
	s.set_corner_radius_all(0)
	s.anti_aliasing = false
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s


static func label(text: String, c: Color = Pal.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font())
	l.add_theme_font_size_override("font_size", FONT_SIZE)
	l.add_theme_color_override("font_color", c)
	return l


## 큰 터치 영역 버튼(최소 48x48, 전자칠판 3배 확대 시 144px)
static func button(text: String, fill: Color = Pal.PANEL_LIGHT, text_color: Color = Pal.TEXT) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(48, 48)
	b.add_theme_font_override("font", font())
	b.add_theme_font_size_override("font_size", FONT_SIZE)
	for key in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(key, text_color)
	b.add_theme_color_override("font_disabled_color", Pal.LINE)
	b.add_theme_stylebox_override("normal", box(fill, Pal.BG, 2))
	b.add_theme_stylebox_override("hover", box(fill, Pal.TEXT_QUIET, 2))
	b.add_theme_stylebox_override("pressed", box(fill, Pal.TEXT, 2))
	b.add_theme_stylebox_override("disabled", box(Pal.PANEL, Pal.BG, 2))
	return b


static func panel(fill: Color = Pal.PANEL, border: Color = Pal.LINE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(fill, border, 2))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## 밝은 바탕에는 어두운 글자
static func text_on(fill: Color) -> Color:
	return Pal.BG if fill.get_luminance() > 0.5 else Pal.TEXT
