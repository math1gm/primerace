class_name RaceHud
extends Control
## 레이스 화면 글자·패널(640×360 격자, 갈무리11 12px 1배, 큰 숫자는 PixelText).

const W := 640
const H := 360

var q_panel: PanelContainer
var q_label: Label
var opt_boxes: Array[PanelContainer] = []
var opt_labels: Array[Label] = []
var fb_panel: PanelContainer
var fb_title: Label
var fb_explain: Label
var fb_miscon: Label
var time_label: Label
var fps_label: Label
var rank_label: Label
var hint_label: Label
var hint_panel: PanelContainer
var speed_text: PixelText
var count_text: PixelText
var flash_label: Label
var dungeon_overlay: TextureRect
var touch_l: PanelContainer
var touch_r: PanelContainer
var touch_boost: PanelContainer
var gauge_back: ColorRect
var gauge_fill: ColorRect
var gauge_label: Label
var _touch_on := false
var _blink := 0.0
var pause_btn: PanelContainer
var pause_panel: PanelContainer
var finish_panel: PanelContainer
var finish_label: Label
var total := 0
var _flash_t := 0.0
var _fps_acc := 0.0
var _fps_n := 0
var name_label: Label
var minimap: MiniMap    # 처음 디자인: 전체 코스 지도
var near_map: NearMap    # 새 디자인: 내 차 주변을 확대한 반투명 지도
var tags: Array[PanelContainer] = []
const MAX_TAGS := 8   # 별명은 가까운 친구 8명까지만(화면이 복잡하지 않게)

## 시험판: 문제에 눈이 가도록 FPS는 숨기고, 게이지·안내 글은 필요할 때만 잠깐 보여 준다
const GAUGE_STAY := 1.5     # 게이지가 차오르기를 멈춘 뒤 남아 있는 시간
const HINT_STAY := 5.0      # 안내 글 하나를 보여 주는 시간(레이스에서 처음 한 번만)
var calm := Real.on
var _gauge_was := 0.0
var _gauge_t := 0.0
var _hint_now := ""
var _hint_t := 0.0
var _hints_seen: Dictionary = {}


func setup(problem_total: int, perf_mode: bool) -> void:
	total = problem_total
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = Ui.theme()

	dungeon_overlay = TextureRect.new()
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if not Real.on:
		img.set_pixel(0, 0, Pal.DUNGEON_DOT)  # 시험판은 던전을 조명으로 어둡게 한다
	dungeon_overlay.texture = ImageTexture.create_from_image(img)
	dungeon_overlay.stretch_mode = TextureRect.STRETCH_TILE
	dungeon_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	dungeon_overlay.size = Vector2(W, H)
	dungeon_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dungeon_overlay.visible = false
	add_child(dungeon_overlay)
	# 던전 안은 4×4 칸마다 어두운 팔레트 색 점 하나(반투명 대신 점 무늬로 살짝 어둡게)

	# 문제
	q_panel = Ui.panel(Pal.PANEL, Pal.GOLD)
	q_panel.position = Vector2(60, 6)
	q_panel.custom_minimum_size = Vector2(520, 0)
	q_label = Ui.label("")
	q_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	q_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	q_label.custom_minimum_size = Vector2(504, 0)
	q_panel.add_child(q_label)
	add_child(q_panel)
	# 보기 4칸(코스 위치와 같은 순서: 왼쪽부터 A B C D)
	for i in 4:
		var p := Ui.panel(Pal.LANES[i], Pal.BG)
		p.position = Vector2(62 + i * 130, 40)
		p.custom_minimum_size = Vector2(124, 30)
		var l := Ui.label("", Ui.text_on(Pal.LANES[i]))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.custom_minimum_size = Vector2(108, 18)
		l.clip_text = true
		p.add_child(l)
		add_child(p)
		opt_boxes.append(p)
		opt_labels.append(l)

	# 지도(오른쪽, 보기 칸 아래). 해설 패널이 뜨면 그 아래에 가려진다.
	if calm:
		near_map = NearMap.new()
		near_map.position = Vector2(W - 8 - NearMap.MAP_SIZE.x, 128)
		add_child(near_map)
	else:
		minimap = MiniMap.new()
		minimap.position = Vector2(W - 8 - MiniMap.SIZE, 140)
		add_child(minimap)

	# 피드백
	fb_panel = Ui.panel(Pal.BG, Pal.GOOD)
	fb_panel.position = Vector2(40, 80)
	fb_panel.custom_minimum_size = Vector2(560, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	fb_title = Ui.label("")
	fb_explain = Ui.label("", Pal.TEXT)
	fb_miscon = Ui.label("", Pal.TEXT_QUIET)
	for l in [fb_title, fb_explain, fb_miscon]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(544, 0)
		vb.add_child(l)
	fb_panel.add_child(vb)
	fb_panel.visible = false
	add_child(fb_panel)

	time_label = Ui.label("0:00.0")
	time_label.position = Vector2(8, 340)
	add_child(time_label)
	rank_label = Ui.label("", Pal.GOLD)
	rank_label.position = Vector2(8, 324)
	rank_label.visible = perf_mode
	add_child(rank_label)
	fps_label = Ui.label("FPS --", Pal.TEXT_QUIET)
	fps_label.position = Vector2(560, 340)
	fps_label.size = Vector2(72, 14)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	fps_label.visible = not calm  # 시험판은 F 키를 누르면 보인다
	add_child(fps_label)
	hint_panel = Ui.panel(Pal.BG, Pal.BG)
	hint_label = Ui.label("", Pal.TEXT)
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_panel.add_child(hint_label)
	hint_panel.visible = false
	add_child(hint_panel)

	speed_text = PixelText.new()
	speed_text.position = Vector2(8, 300)
	add_child(speed_text)
	var kmh := Ui.label("km/h", Pal.TEXT_QUIET)
	kmh.position = Vector2(48, 302)
	add_child(kmh)
	count_text = PixelText.new()
	add_child(count_text)
	flash_label = Ui.label("", Pal.GOLD)
	flash_label.size = Vector2(W, 14)
	flash_label.position = Vector2(0, 230)
	flash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(flash_label)

	# 터치 버튼(화면 왼쪽 절반·오른쪽 절반 어디를 눌러도 되지만, 위치를 보여 준다)
	touch_l = _touch_box("◀ 왼쪽", Vector2(8, 250))
	touch_r = _touch_box("오른쪽 ▶", Vector2(W - 8 - 120, 250))
	touch_boost = _touch_box("부스트!", Vector2(floorf(W * 0.5) - 60, 250))
	touch_boost.add_theme_stylebox_override("panel", Ui.box(Pal.GAUGE, Pal.TEXT, 3))
	(touch_boost.get_child(0) as Label).add_theme_color_override("font_color", Pal.BG)
	# 부스트 게이지(드리프트로 채움)
	gauge_label = Ui.label("부스트", Pal.TEXT_QUIET)
	gauge_label.position = Vector2(232, 290)
	gauge_label.size = Vector2(176, 14)
	gauge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if calm:  # 목도리와 겹쳐도 글자가 읽히게
		gauge_label.add_theme_color_override("font_outline_color", Pal.BG)
		gauge_label.add_theme_constant_override("outline_size", 4)
	add_child(gauge_label)
	gauge_back = ColorRect.new()
	gauge_back.color = Pal.BG
	gauge_back.position = Vector2(232, 306)
	gauge_back.size = Vector2(176, 12)
	gauge_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(gauge_back)
	var inner := ColorRect.new()
	inner.color = Pal.PANEL_LIGHT
	inner.position = Vector2(2, 2)
	inner.size = Vector2(172, 8)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_back.add_child(inner)
	gauge_fill = ColorRect.new()
	gauge_fill.color = Pal.GAUGE
	gauge_fill.position = Vector2(2, 2)
	gauge_fill.size = Vector2(0, 8)
	gauge_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_back.add_child(gauge_fill)
	show_touch(DisplayServer.is_touchscreen_available())
	pause_btn = Ui.panel(Pal.PANEL, Pal.LINE)
	pause_btn.position = Vector2(W - 58, 6)
	pause_btn.custom_minimum_size = Vector2(52, 28)
	var pl := Ui.label("멈춤")
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_btn.add_child(pl)
	add_child(pause_btn)

	pause_panel = Ui.panel(Pal.PANEL, Pal.TEXT)
	var pp := Ui.label("잠깐 멈춤\n\nEsc 또는 [멈춤]을 다시 누르면 계속 달려요")
	pp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_panel.add_child(pp)
	pause_panel.position = Vector2(170, 150)
	pause_panel.custom_minimum_size = Vector2(300, 60)
	pause_panel.visible = false
	add_child(pause_panel)

	finish_panel = Ui.panel(Pal.PANEL, Pal.GOLD)
	finish_label = Ui.label("")
	finish_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	finish_panel.add_child(finish_label)
	finish_panel.position = Vector2(170, 140)
	finish_panel.custom_minimum_size = Vector2(300, 70)
	finish_panel.visible = false
	add_child(finish_panel)


func setup_map(track: Track) -> void:
	if near_map != null:
		near_map.setup_track(track)
		return
	minimap.setup_track(track)
	minimap.position.x = W - 8 - minimap.size.x  # 오른쪽 끝에 붙이기


func update_map(my_pos: Vector3, my_s: float, cars: Array[Vector3], yaw: float, look_yaw: float) -> void:
	if near_map != null:
		near_map.set_cars(my_pos, my_s, cars, yaw, look_yaw)
	else:
		minimap.set_cars(my_pos, my_s, cars)


## 함께 달리기: 내 별명(오른쪽 아래)
func set_name_tag(nick: String) -> void:
	if name_label == null:
		name_label = Ui.label("", Pal.GOLD)
		name_label.position = Vector2(W - 8 - 200, 324)
		name_label.size = Vector2(200, 14)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		add_child(name_label)
	name_label.text = "나: " + nick


## 함께 달리기: 친구 차 위 별명. list = [{pos: 화면 위치, text}], 가까운 순
func update_tags(list: Array[Dictionary]) -> void:
	while tags.size() < mini(list.size(), MAX_TAGS):
		var p := Ui.panel(Pal.BG, Pal.BG)
		p.add_child(Ui.label("", Pal.TEXT))
		add_child(p)
		move_child(p, 1)  # 던전 점 무늬 위, 문제·피드백 패널 아래
		tags.append(p)
	for i in tags.size():
		var p := tags[i]
		if i >= list.size():
			p.visible = false
			continue
		var l := p.get_child(0) as Label
		if l.text != String(list[i]["text"]):
			l.text = String(list[i]["text"])
			p.reset_size()
		var at: Vector2 = list[i]["pos"]
		p.position = (at - Vector2(p.size.x * 0.5, p.size.y)).floor()
		p.visible = true


func _touch_box(text: String, pos: Vector2) -> PanelContainer:
	var p := Ui.panel(Pal.PANEL, Pal.TEXT_QUIET)
	p.position = pos
	p.custom_minimum_size = Vector2(120, 56)
	var l := Ui.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(104, 44)
	p.add_child(l)
	add_child(p)
	return p


func show_touch(on: bool) -> void:
	_touch_on = on
	touch_l.visible = on
	touch_r.visible = on
	if not on:
		touch_boost.visible = false


## 터치 부스트 버튼 자리(게이지가 가득일 때만 보인다)
func boost_hit(pos: Vector2) -> bool:
	return touch_boost.visible and Rect2(touch_boost.position, touch_boost.size).has_point(pos)


## gauge 0~1, super_frac: 게이지 부스트 남은 비율(0이면 꺼짐), blocked: 갈림길 안이라 못 씀
func update_gauge(gauge: float, super_frac: float, blocked: bool) -> void:
	_blink += get_process_delta_time()
	var full := gauge >= 1.0
	if super_frac > 0.0:
		gauge_fill.size.x = roundf(172.0 * super_frac)
		gauge_fill.color = Pal.GAUGE_SUPER
		gauge_label.text = "부스트 중!"
		gauge_label.add_theme_color_override("font_color", Pal.GAUGE_SUPER)
	else:
		gauge_fill.size.x = roundf(172.0 * clampf(gauge, 0.0, 1.0))
		# 가득 차면 두 팔레트 색이 번갈아(투명도 대신 색 바꾸기)
		gauge_fill.color = (Pal.PAD_ARROW if int(_blink * 4.0) % 2 == 0 else Pal.GAUGE) if full else Pal.GAUGE
		if full and blocked:
			gauge_label.text = "부스트 준비 · 갈림길 지나서 쓰기"
		elif full:
			gauge_label.text = "부스트 준비! Space · ↑"
		else:
			gauge_label.text = "부스트 게이지 · 드리프트로 채우기"
		gauge_label.add_theme_color_override("font_color", Pal.GOLD if full else Pal.TEXT_QUIET)
	touch_boost.visible = _touch_on and full and super_frac <= 0.0 and not blocked
	if calm:
		_show_gauge(calm_gauge(gauge, super_frac, blocked, get_process_delta_time()))


func _show_gauge(on: bool) -> void:
	gauge_label.visible = on
	gauge_back.visible = on


## 게이지를 보여 줄 때인지: 채우는 중(멈춘 뒤 잠깐까지), 가득 차서 쓸 수 있을 때, 부스트 중
func calm_gauge(gauge: float, super_frac: float, blocked: bool, dt: float) -> bool:
	_gauge_t = GAUGE_STAY if gauge > _gauge_was else maxf(0.0, _gauge_t - dt)
	_gauge_was = gauge
	if super_frac > 0.0:
		return true
	if blocked:
		return false  # 갈림길 안에서는 해설을 읽는 때이고 부스트도 못 쓴다
	return gauge >= 1.0 or _gauge_t > 0.0


## 안내 글을 보여 줄 때인지: 같은 안내는 처음 한 번, HINT_STAY초 동안만
func calm_hint(text: String, dt: float) -> String:
	if text != _hint_now:
		if _hint_now != "":
			_hints_seen[_hint_now] = true
		_hint_now = text
		_hint_t = 0.0 if _hints_seen.has(text) else HINT_STAY
	_hint_t = maxf(0.0, _hint_t - dt)
	return text if _hint_t > 0.0 else ""


func pause_hit(pos: Vector2) -> bool:
	return Rect2(pause_btn.position, pause_btn.size).has_point(pos)


func show_paused(on: bool) -> void:
	pause_panel.visible = on


func show_count(n: int) -> void:
	count_text.visible = n > 0
	if n > 0:
		count_text.set_number(n, Pal.GOLD)
		count_text.position = (Vector2(W, H) * 0.5 - count_text.size * 0.5 - Vector2(0, 40)).floor()
		set_hint("PC: ← → 조향 · ↓ 브레이크 · Shift 드리프트 · Space 부스트   태블릿: 왼쪽·오른쪽 누르기")


func flash(text: String) -> void:
	flash_label.text = text
	_flash_t = 0.9


func show_dungeon(on: bool) -> void:
	dungeon_overlay.visible = on


func show_feedback(fb: Dictionary) -> void:
	var ok: bool = fb["correct"]
	fb_panel.add_theme_stylebox_override("panel", Ui.box(Pal.BG, Pal.GOOD if ok else Pal.BAD, 3))
	fb_title.text = ("○ " if ok else "× ") + String(fb["title"])
	fb_title.add_theme_color_override("font_color", Pal.GOOD if ok else Pal.BAD)
	fb_explain.text = String(fb["explain"])
	fb_miscon.text = String(fb["miscon"])
	fb_miscon.visible = fb_miscon.text != ""
	fb_panel.visible = true


func hide_feedback() -> void:
	fb_panel.visible = false


func show_finish(time: float, correct: int, n: int) -> void:
	if time < 0.0:
		finish_label.text = "레이스 끝!\n\n결승 전에 끝났어요   정답 %d / %d" % [correct, n]
	else:
		finish_label.text = "결승!\n\n기록 %s   정답 %d / %d" % [time_text(time), correct, n]
	finish_panel.visible = true
	fb_panel.visible = false


static func time_text(t: float) -> String:
	var m := int(t) / 60
	var s := t - m * 60
	return "%d:%04.1f" % [m, s]


func update_race(time: float, speed: float, si: int, item: Dictionary, lane: int, phase: String, water: bool, rank: int, backwards: bool = false) -> void:
	time_label.text = time_text(time)
	speed_text.set_number(int(round(speed * 3.6)), Pal.TEXT)
	if rank > 0:
		rank_label.text = "순위 %d" % rank
	_fps_acc += Engine.get_frames_per_second()
	_fps_n += 1
	if _fps_n >= 10:
		fps_label.text = "FPS %d" % int(round(_fps_acc / _fps_n))
		_fps_acc = 0.0
		_fps_n = 0
	if _flash_t > 0.0:
		_flash_t -= get_process_delta_time()
		if _flash_t <= 0.0:
			flash_label.text = ""

	var has_q := si >= 0 and not item.is_empty()
	q_panel.visible = has_q
	for i in 4:
		opt_boxes[i].visible = has_q and phase != "after"
	if has_q:
		q_label.text = "문제 %d / %d    %s" % [si + 1, total, String(item["question"])]
		var opts: Array = item["options"]
		for i in 4:
			opt_labels[i].text = "%s) %s" % [Pal.LANE_LETTERS[i], String(opts[i])]
			var mine := i == lane
			var locked := phase == "commit"
			var fill: Color = Pal.LANES[i] if (mine or not locked) else Pal.PANEL
			opt_boxes[i].add_theme_stylebox_override("panel", Ui.box(fill, Pal.TEXT if mine else Pal.BG, 3 if mine else 2))
			opt_labels[i].add_theme_color_override("font_color", Ui.text_on(fill) if (mine or not locked) else Pal.LINE)
	var hint := state_hint(phase, water)
	if calm:
		hint = calm_hint(hint, 0.0 if count_text.visible else get_process_delta_time())
	if backwards:  # 거꾸로 갈 때는 바로 설 때까지 늘 알려 준다
		hint = "반대 방향이에요! 한쪽으로 길게 꺾어 돌아요"
	if hint != hint_label.text and count_text.visible == false:
		set_hint(hint)


func set_hint(text: String) -> void:
	hint_label.text = text
	hint_panel.visible = text != ""
	hint_panel.reset_size()
	hint_panel.position = Vector2(floorf((W - hint_panel.size.x) * 0.5), 322)


func state_hint(phase: String, water: bool) -> String:
	if water:
		return "던전 감속 구간 · 천천히 달리며 위의 해설을 읽어 봐요"
	match phase:
		"think":
			return "정답 코스로 들어가요 · ↓(브레이크)로 생각할 시간을 늘릴 수 있어요"
		"commit":
			return "코스 확정! 칸막이 때문에 바꿀 수 없어요"
	return ""
