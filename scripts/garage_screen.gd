class_name GarageScreen
extends Control
## 내 차 꾸미기: 차 종류·차 색·헬멧 색 고르기. 처음 들어올 때 한 번 나오고, 시작 화면에서 다시 열 수 있다.
## 고른 값은 이 기기에만 저장한다(이름·사진 같은 개인정보 없음).

signal done(look: Look)

const SWATCH := 34
const STAT_NAMES := {"speed": "최고 속도", "accel": "가속", "corner": "코너링"}

var look: Look
var preview_holder: Node3D
var car: Node3D
var car_shadow: CarShadow
var type_buttons: Array[Button] = []
var body_buttons: Array[Button] = []
var helmet_buttons: Array[Button] = []
var stat_cells := {}      # 능력치 이름 → 막대 칸 다섯 개
var stat_labels := {}     # 능력치 이름 → 점수 글자
var type_note: Label
var body_title: Label
var helmet_title: Label
var _spin := 2.4   # 처음에는 앞 비스듬히(운전자 얼굴과 차 앞이 보이게)


func setup(current: Look, first_time: bool) -> void:
	look = Look.make(current.kind, current.body, current.helmet)
	size = Vector2(640, 360)
	_build_world()
	# 오른쪽 고르기 판
	var panel := Ui.panel(Pal.PANEL, Pal.LINE)
	panel.position = Vector2(320, 12)
	panel.custom_minimum_size = Vector2(308, 336)
	add_child(panel)
	var title := Ui.label("내 차 꾸미기" if not first_time else "처음 왔어요! 내 차 꾸미기", Pal.GOLD)
	title.position = Vector2(336, 22)
	add_child(title)
	var note := Ui.label("이 기기에만 저장돼요", Pal.TEXT_QUIET)
	note.position = Vector2(500, 22)
	add_child(note)

	var t1 := Ui.label("차 종류", Pal.TEXT)
	t1.position = Vector2(336, 40)
	add_child(t1)
	for i in Look.TYPES.size():
		var b := Ui.button(String(Look.TYPES[i]["name"]), Pal.PANEL_LIGHT)
		b.position = Vector2(336 + i * 94, 58)
		b.size = Vector2(88, 48)
		b.pressed.connect(_pick_type.bind(i))
		add_child(b)
		type_buttons.append(b)

	_build_stats()

	body_title = Ui.label("", Pal.TEXT)
	body_title.position = Vector2(336, 162)
	add_child(body_title)
	for i in Look.BODY_COLORS.size():
		var b := _swatch(Color("#" + Look.BODY_COLORS[i]), Vector2(336 + i * (SWATCH + 2), 178))
		b.pressed.connect(_pick_body.bind(i))
		body_buttons.append(b)

	helmet_title = Ui.label("", Pal.TEXT)
	helmet_title.position = Vector2(336, 218)
	add_child(helmet_title)
	for i in Look.HELMET_COLORS.size():
		var b := _swatch(Color("#" + Look.HELMET_COLORS[i]), Vector2(336 + i * (SWATCH + 2), 234))
		b.pressed.connect(_pick_helmet.bind(i))
		helmet_buttons.append(b)

	var ok := Ui.button("이 차로 출발 준비", Pal.GOOD, Pal.BG)
	ok.position = Vector2(336, 280)
	ok.size = Vector2(276, 56)
	ok.pressed.connect(finish)
	add_child(ok)
	_refresh()


## 능력치 막대: 다섯 칸 + 점수 글자(색만으로 알리지 않게). 아래 한 줄은 고른 차의 장단점
func _build_stats() -> void:
	var y := 112
	for key: String in STAT_NAMES:
		var name_label := Ui.label(String(STAT_NAMES[key]), Pal.TEXT)
		name_label.position = Vector2(336, y)
		add_child(name_label)
		var cells: Array[ColorRect] = []
		for k in 5:
			var c := ColorRect.new()
			c.position = Vector2(400 + k * 34, y + 3)
			c.size = Vector2(30, 9)
			c.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(c)
			cells.append(c)
		stat_cells[key] = cells
		var v := Ui.label("", Pal.GOLD)
		v.position = Vector2(576, y)
		add_child(v)
		stat_labels[key] = v
		y += 16
	var box := Ui.panel(Pal.PANEL, Pal.LINE)
	box.position = Vector2(12, 296)
	box.custom_minimum_size = Vector2(296, 52)
	add_child(box)
	type_note = Ui.label("", Pal.TEXT)
	type_note.position = Vector2(22, 302)
	type_note.size = Vector2(276, 40)
	add_child(type_note)


func _show_stats() -> void:
	var st: Dictionary = Kart.STATS[look.kind]
	for key: String in STAT_NAMES:
		var cells: Array[ColorRect] = stat_cells[key]
		for k in cells.size():
			cells[k].color = Pal.GOLD if k < int(st[key]) else Pal.BG
		(stat_labels[key] as Label).text = str(st[key])
	type_note.text = String(Look.TYPES[look.kind]["note"])


func _swatch(c: Color, pos: Vector2) -> Button:
	var b := Button.new()
	b.position = pos
	b.size = Vector2(SWATCH, SWATCH)
	b.custom_minimum_size = Vector2(SWATCH, SWATCH)
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, Ui.box(c, Pal.BG, 2))
	b.set_meta("color", c)
	add_child(b)
	return b


func _build_world() -> void:
	# 배경은 3D 환경 색(Pal.BG). 2D 배경을 깔면 3D 차를 덮어 버린다.
	var world := Node3D.new()
	Real.host(self, world)
	var sun := DirectionalLight3D.new()
	sun.rotation = ShadowKit.SUN_ROTATION  # 빛은 왼쪽 위 하나
	sun.light_energy = 0.75
	world.add_child(sun)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Pal.BG
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#c7dcd0")
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if Real.on:
		Real.light(sun, e, false)
	env.environment = e
	world.add_child(env)
	# 바닥 원판(팔레트 색 두 겹)
	var st := MeshKit.begin()
	for ring in 2:
		var r := 4.2 if ring == 0 else 3.4
		var col := Pal.PANEL_LIGHT if ring == 0 else Pal.LINE
		for k in 24:
			var a0 := TAU * k / 24.0
			var a1 := TAU * (k + 1) / 24.0
			var y := 0.0 if ring == 0 else 0.01
			MeshKit.tri(st, Vector3(0, y, 0), Vector3(cos(a1) * r, y, sin(a1) * r), Vector3(cos(a0) * r, y, sin(a0) * r), col)
	var floor_mi := MeshInstance3D.new()
	floor_mi.mesh = MeshKit.finish(st)
	world.add_child(floor_mi)
	preview_holder = Node3D.new()
	world.add_child(preview_holder)
	var cam := Camera3D.new()
	cam.fov = 40.0
	world.add_child(cam)
	cam.current = true
	# 차를 화면 왼쪽 절반에 보이게(카메라를 오른쪽으로 비켜 둔다)
	cam.look_at_from_position(Vector3(2.9, 4.4, 10.5), Vector3(2.9, 1.3, 0.0))


func _process(delta: float) -> void:
	_spin += delta * 0.6
	if preview_holder != null:
		preview_holder.rotation.y = _spin
		_turn_shadow()


## 차가 돌아도 그림자는 늘 빛 반대쪽으로
func _turn_shadow() -> void:
	if car_shadow != null:
		car_shadow.global_transform = ShadowKit.flatten(ShadowKit.sun_lean(), Vector3(0, ShadowKit.PLANE_Y, 0)) * preview_holder.global_transform


func _pick_type(i: int) -> void:
	look.kind = i
	_refresh()


func _pick_body(i: int) -> void:
	look.body = i
	_refresh()


func _pick_helmet(i: int) -> void:
	look.helmet = i
	_refresh()


func _refresh() -> void:
	if car != null:
		car.queue_free()
	car = look.build()
	preview_holder.add_child(car)
	if car_shadow != null:
		car_shadow.queue_free()
	car_shadow = CarShadow.make(look)
	preview_holder.add_child(car_shadow)
	_turn_shadow()
	for i in type_buttons.size():
		var on := i == look.kind
		var fill := Pal.GOLD if on else Pal.PANEL_LIGHT
		for st in ["normal", "hover", "pressed", "focus"]:
			type_buttons[i].add_theme_stylebox_override(st, Ui.box(fill, Pal.TEXT if on else Pal.BG, 3 if on else 2))
		type_buttons[i].add_theme_color_override("font_color", Ui.text_on(fill))
		type_buttons[i].add_theme_color_override("font_hover_color", Ui.text_on(fill))
		type_buttons[i].add_theme_color_override("font_pressed_color", Ui.text_on(fill))
	_mark(body_buttons, look.body)
	_mark(helmet_buttons, look.helmet)
	_show_stats()
	# 색만으로 구분하지 않도록 고른 색 이름을 글자로
	body_title.text = "차 색: " + Look.BODY_NAMES[look.body]
	helmet_title.text = "헬멧 색: " + Look.HELMET_NAMES[look.helmet]


func _mark(buttons: Array[Button], chosen: int) -> void:
	for i in buttons.size():
		var c: Color = buttons[i].get_meta("color")
		var on := i == chosen
		for st in ["normal", "hover", "pressed", "focus"]:
			buttons[i].add_theme_stylebox_override(st, Ui.box(c, Pal.TEXT if on else Pal.BG, 4 if on else 2))
		buttons[i].text = "○" if on else ""  # 글꼴에 있는 글자만(웹에는 대체 글꼴이 없다)
		buttons[i].add_theme_color_override("font_color", Ui.text_on(c))
		buttons[i].add_theme_color_override("font_hover_color", Ui.text_on(c))
		buttons[i].add_theme_color_override("font_pressed_color", Ui.text_on(c))


func finish() -> void:
	look.save()
	done.emit(look)
