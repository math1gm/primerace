class_name RealTitle
extends TitleScreen
## 시험판(Real) 첫 화면: 실제로 달리는 장면을 뒤에 깔고, 큰 제목과 버튼을 왼쪽에 모은다.
## 달리는 장면은 레이스 화면을 자동 주행으로 돌린 것이라 게임과 똑같이 보인다. 문제 2개짜리 짧은 코스만 만들어 금방 뜬다.

const DEMO_PROBLEMS := 2
const DEMO_BOTS := 9
const LOOP_FROM := 30.0      # 출발선을 지난 뒤부터
const FADE := 0.35           # 처음으로 되감을 때 어두워졌다 밝아지는 시간
const CAR_RIGHT := 2.3       # 제목을 가리지 않게 차를 화면 오른쪽으로 밀기(m)
const FOV := 50.0            # 게임보다 좁게 잡아 차가 크게 보이게
const TITLE_LINES := ["소인수", "레이싱"]
const TITLE_PX := 84.0       # 640×360 기준 제목 글자 크기

var demo: RaceScreen
var art: Control             # 제목과 어두운 바탕(3D와 같은 높은 해상도에 그린다)
var curtain: ColorRect
var quality_btn: Button
var quality_changed := Callable()
var loop_to := 0.0
var _title: Array[Label] = []
var _shade: Array[TextureRect] = []
var _drawn_for := 0.0
var _fade := 0.0


## 달리는 장면에서는 소리를 내지 않는다
class Quiet extends Sfx:
	func _ready() -> void:
		pass

	func play(_key: String) -> void:
		pass

	func set_engine(_speed_ratio: float, _on: bool) -> void:
		pass

	func set_gravel(_speed_ratio: float, _on: bool) -> void:
		pass

	func thud(_strength: float) -> void:
		pass


func setup(_problem_count: int, errors: Array[String], online_ok: bool = false) -> void:
	size = Vector2(640, 360)
	var sub := Ui.label("문제를 읽고, 정답 코스로 달려요!", Pal.TEXT)
	sub.position = Vector2(30, 160)
	add_child(sub)
	var on := _button("함께 달리기" if online_ok else "함께 달리기는 웹 주소에서만", Rect2(28, 180, 232, 52), Pal.GOLD, Pal.BG, online.emit)
	on.disabled = not online_ok
	var solo := _button("혼자 연습하기", Rect2(28, 238, 232, 48), Pal.PANEL, Pal.TEXT, start.emit.bind(0))
	for b: Button in ([on, solo] if online_ok else [solo]):
		b.add_theme_font_size_override("font_size", Ui.FONT_SIZE * 2)
	# 가끔 쓰는 것은 아래에 작게
	_button("차 30대와 달리기", Rect2(28, 304, 136, 44), Pal.PANEL, Pal.TEXT, start.emit.bind(29))
	_button("내 차 꾸미기", Rect2(170, 304, 100, 44), Pal.PANEL, Pal.TEXT, garage.emit)
	sound_btn = _button("", Rect2(276, 304, 76, 44), Pal.PANEL, Pal.TEXT, func() -> void:
		Sfx.muted = not Sfx.muted
		_sound_text())
	_sound_text()
	quality_btn = _button("", Rect2(358, 304, 92, 44), Pal.PANEL, Pal.TEXT, func() -> void:
		Real.low = not Real.low
		_quality_text()
		if quality_changed.is_valid():
			quality_changed.call())
	_quality_text()
	var tag := Ui.label("디자인 시험판", Pal.TEXT)
	add_child(tag)
	tag.position = Vector2(632 - tag.get_minimum_size().x, 8)
	if not errors.is_empty():
		var e := Ui.label("문제 파일 확인: " + errors[0], Pal.BAD)
		e.position = Vector2(8, 4)
		e.size = Vector2(530, 14)
		e.clip_text = true
		add_child(e)
	_make_art()


## 달리는 장면 만들기. 제목·버튼이 먼저 보이도록 한 프레임 뒤에 부른다.
func start_demo(items: Array[Dictionary], look: Look, theme_no: int) -> void:
	var quiet := Quiet.new()
	add_child(quiet)
	demo = RaceScreen.new()
	add_child(demo)
	move_child(demo, 0)
	demo.setup(items.slice(0, DEMO_PROBLEMS), DEMO_BOTS, quiet, look, 0, theme_no)
	demo.set_process(false)
	demo.set_process_input(false)
	demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	demo.hud.visible = false
	demo.autopilot = -1
	var last: Dictionary = demo.track.sections[demo.track.sections.size() - 1]
	loop_to = float(last["commit"]) - 60.0
	demo.cam.h_offset = -CAR_RIGHT
	_rewind()
	_fade = FADE


func _rewind() -> void:
	var from := demo.track.start_s + LOOP_FROM
	demo.kart.place(demo.track.world(from, 0.0), demo.track.yaw_at(from))
	demo.kart.speed = Kart.TOP * 0.8
	demo.proj = demo.track.project(demo.kart.pos)
	demo.prev_s = from
	demo.cam_yaw = demo.kart.yaw
	demo.state = "race"
	demo.pads_hit.clear()
	for i in demo.judged.size():
		demo.judged[i] = false
	for i in demo.bots.size():
		var b := demo.bots[i]
		b["s"] = from - 8.0 + i * 9.0
		b["d"] = clampf(float(b["wander"]) * 3.0, -18.0, 18.0)
		b["speed"] = Kart.TOP * float(b["skill"])
		b["turn"] = 0.0
	demo.hud.show_count(0)


func _process(delta: float) -> void:
	_fit_art()
	if demo == null:
		return
	advance(minf(delta, 1.0 / 20.0))


func advance(dt: float) -> void:
	demo.step(dt)
	demo.cam.fov = FOV
	var left := (loop_to - float(demo.proj["s"])) / maxf(demo.kart.speed, 1.0)
	if left <= 0.0:
		_rewind()
		_fade = FADE
	_fade = maxf(0.0, _fade - dt)
	curtain.color.a = clampf(maxf(_fade / FADE, 1.0 - left / FADE), 0.0, 1.0)


func _button(text: String, at: Rect2, fill: Color, ink: Color, act: Callable) -> Button:
	var b := Ui.button(text, fill, ink)
	b.custom_minimum_size = Vector2(44, 44)
	b.position = at.position
	b.size = at.size
	b.pressed.connect(act)
	add_child(b)
	return b


func _sound_text() -> void:
	sound_btn.text = "소리: 끔" if Sfx.muted else "소리: 켬"


func _quality_text() -> void:
	quality_btn.text = "화질: 낮음" if Real.low else "화질: 높음"


## 제목·어두운 바탕은 3D와 같은 화면에 그려 글자 가장자리가 매끈하다
func _make_art() -> void:
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain = ColorRect.new()
	curtain.color = Color(Pal.BG, 1.0)
	art.add_child(curtain)
	_shade.append(_gradient(Vector2(0, 0), Vector2(1, 0), 0.86))  # 왼쪽(제목·버튼 자리)
	_shade.append(_gradient(Vector2(0, 1), Vector2(0, 0), 0.55))  # 아래쪽(작은 버튼 자리)
	var f := FontVariation.new()
	f.base_font = load(Real.DIR + "BlackHanSans-title.ttf")
	f.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.16, 1), Vector2.ZERO)  # 달리는 느낌으로 기울이기
	for i in TITLE_LINES.size():
		var l := Label.new()
		l.text = TITLE_LINES[i]
		l.add_theme_font_override("font", f)
		l.add_theme_color_override("font_color", Pal.TEXT if i == 0 else Pal.GOLD)
		l.add_theme_color_override("font_shadow_color", Color(Pal.BG, 0.75))
		art.add_child(l)
		_title.append(l)
	if Real.stage3d != null:
		Real.stage3d.add_child(art)
		tree_exiting.connect(art.queue_free)
	else:
		add_child(art)
	_fit_art()


func _gradient(from: Vector2, to: Vector2, strength: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(Pal.BG, strength))
	g.set_color(1, Color(Pal.BG, 0.0))
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	art.add_child(r)
	return r


## 창 크기가 바뀌면 제목 크기를 다시 맞춘다
func _fit_art() -> void:
	var w: float = Real.stage3d.size.x if Real.stage3d != null else 640.0
	if w == _drawn_for:
		return
	_drawn_for = w
	var k := w / 640.0
	curtain.size = Vector2(640, 360) * k
	_shade[0].size = Vector2(400, 360) * k
	_shade[1].position = Vector2(0, 250) * k
	_shade[1].size = Vector2(640, 110) * k
	for i in _title.size():
		var l := _title[i]
		l.add_theme_font_size_override("font_size", roundi(TITLE_PX * k))
		l.add_theme_constant_override("shadow_offset_x", roundi(2 * k))
		l.add_theme_constant_override("shadow_offset_y", roundi(2 * k))
		l.reset_size()
		l.position = Vector2(24, i * 72 + 13) * k
