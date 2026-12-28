class_name SelectScreen
extends Control
## 혼자 달리기 전에 코스 5종류와 테마 4가지를 고르는 화면. 오른쪽에 코스 지도 미리 보기.
## 함께 달리기에서는 선생님이 콘솔에서 고르므로 이 화면이 나오지 않는다.

signal go(course: int, theme: int)
signal back

var course := 0
var theme_no := 0
var course_buttons: Array[Button] = []
var theme_buttons: Array[Button] = []
var info: Label
var map: MiniMap
var _problems: Array[Dictionary]


func setup(problems: Array[Dictionary], course_: int, theme_: int) -> void:
	_problems = problems
	course = course_
	theme_no = theme_
	size = Vector2(640, 360)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.size = size
	add_child(bg)
	_text("코스 고르기", Vector2(24, 10), Pal.GOLD)
	for i in Track.COURSES.size():
		var c: Dictionary = Track.COURSES[i]
		var b := Ui.button("%s  (%s)" % [c["name"], c["level"]], Pal.PANEL_LIGHT)
		b.position = Vector2(24, 28 + i * 48)
		b.size = Vector2(196, 44)
		b.custom_minimum_size = Vector2(48, 44)
		b.pressed.connect(_pick_course.bind(i))
		add_child(b)
		course_buttons.append(b)
	_text("테마 고르기", Vector2(236, 10), Pal.GOLD)
	for i in Land.THEMES.size():
		var b := Ui.button(String(Land.THEMES[i]["name"]), Pal.PANEL_LIGHT)
		b.position = Vector2(236, 28 + i * 48)
		b.size = Vector2(150, 44)
		b.custom_minimum_size = Vector2(48, 44)
		b.pressed.connect(_pick_theme.bind(i))
		add_child(b)
		theme_buttons.append(b)
	_text("코스 지도", Vector2(402, 10), Pal.GOLD)
	info = _text("", Vector2(402, 28), Pal.TEXT)
	info.size = Vector2(222, 80)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	map = MiniMap.new()
	add_child(map)
	var out := Ui.button("뒤로", Pal.PANEL)
	out.position = Vector2(24, 292)
	out.size = Vector2(120, 48)
	out.pressed.connect(func() -> void: back.emit())
	add_child(out)
	var ok := Ui.button("이 코스로 출발", Pal.GOOD, Pal.BG)
	ok.position = Vector2(160, 292)
	ok.size = Vector2(456, 48)
	ok.pressed.connect(func() -> void: go.emit(course, theme_no))
	add_child(ok)
	_pick_course(course)
	_pick_theme(theme_no)


func _text(t: String, pos: Vector2, c: Color) -> Label:
	var l := Ui.label(t, c)
	l.position = pos
	add_child(l)
	return l


func _pick_course(i: int) -> void:
	course = i
	_mark(course_buttons, i)
	var t := Track.build(_problems, Kart.FASTEST, i)
	map.setup_track(t)
	map.set_cars(t.point_at(t.start_s), 0.0, [])  # 노란 네모 = 출발 자리
	map.position = Vector2(roundf(513.0 - map.size.x * 0.5), 150)
	_refresh()


func _pick_theme(i: int) -> void:
	theme_no = i
	_mark(theme_buttons, i)
	_refresh()


## 고른 단추: 색뿐 아니라 두꺼운 흰 테두리로도 알 수 있게
func _mark(list: Array[Button], pick: int) -> void:
	for k in list.size():
		var on := k == pick
		var st := Ui.box(Pal.GOLD if on else Pal.PANEL_LIGHT, Pal.TEXT if on else Pal.BG, 2)
		for key in ["normal", "hover", "pressed"]:
			list[k].add_theme_stylebox_override(key, st)
		for key in ["font_color", "font_hover_color", "font_pressed_color"]:
			list[k].add_theme_color_override(key, Pal.BG if on else Pal.TEXT)


func _refresh() -> void:
	var c: Dictionary = Track.COURSES[course]
	var t: Dictionary = Land.THEMES[theme_no]
	info.text = "%s\n%s\n\n%s\n%s" % [c["name"], c["note"], t["name"], t["note"]]
