extends Control
## 화면 흐름: (처음이면 내 차 꾸미기) → 시작 → 레이스 → 복기.
## 함께 달리기: 방 번호(QR이면 ?room=으로 미리 채움) → 대기실 → 선생님 [출발] → 레이스 → 복기(선생님이 넘기는 문제 따라가기)
## → 선생님 [다음 판]이면 다시 대기실. 문제는 선생님이 콘솔에서 고른 세트를 방에서 받는다.
## 혼자 연습하기·성능 확인은 네트워크 없이 예시 문제 파일을 쓴다.
## 모든 화면(3D 포함)을 640×360 SubViewport 하나에 그린 뒤, 창에 들어가는 가장 큰 정수 배로
## nearest 확대해 가운데에 둔다. 3D를 작은 해상도로 그리므로 학교 기기에서도 가볍다.

const PROBLEM_FILE := "res://data/problems_example.csv"
const GAME_SIZE := Vector2i(640, 360)

var problems: ProblemSet
var frame: SubViewportContainer
var stage: SubViewport
var back: SubViewportContainer = null  # 시험판(Real)에서만: 글자 화면 뒤의 높은 해상도 3D
var screen: Control
var sfx: Sfx
var last_bots := 0
var course := 0               # 혼자 달릴 때 고른 코스·테마(함께 달리기는 방에서 정한 것)
var theme_no := 0
var look: Look
var link: NetLink = null      # 웹 빌드에서만(WebLink). 시험은 FakeLink를 넣는다
var pending_room := ""
var joining: JoinScreen = null
var online_set: ProblemSet = null
var online_round := -1
var online_result: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	if Real.on:
		back = Real.make_stage()
		add_child(back)
	frame = SubViewportContainer.new()
	frame.stretch = true
	frame.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(frame)
	stage = SubViewport.new()
	stage.transparent_bg = Real.on
	stage.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	stage.snap_2d_transforms_to_pixel = true
	stage.snap_2d_vertices_to_pixel = true
	stage.handle_input_locally = true
	stage.msaa_3d = Viewport.MSAA_DISABLED
	stage.scaling_3d_scale = 1.0
	frame.add_child(stage)
	sfx = Sfx.new()
	add_child(sfx)
	resized.connect(_center)
	_center()
	problems = ProblemSet.from_file(PROBLEM_FILE)
	for e in problems.errors:
		push_warning(e)
	look = Look.load_saved()
	if link == null:
		link = WebLink.create()
	pending_room = link.room_param() if link != null else ""
	if not Look.has_saved():
		show_garage(true)  # 처음 들어올 때 한 번 꾸미기(QR로 들어와도 먼저)
	elif pending_room != "":
		show_join(pending_room)
	else:
		show_title()


func _process(_delta: float) -> void:
	if joining == null or link == null:
		return
	link.poll()
	if link.status == "joined" and not link.info.is_empty():
		joining = null
		online_route()
	elif link.status == "error":
		joining.set_status(link.error, true)
		link.status = "idle"


func scale_for(window: Vector2i) -> int:
	return maxi(1, mini(window.x / GAME_SIZE.x, window.y / GAME_SIZE.y))


func _center() -> void:
	var k := scale_for(Vector2i(size))
	frame.stretch_shrink = k
	frame.size = Vector2(GAME_SIZE * k)
	var free_space := (Vector2i(size) - GAME_SIZE * k) / 2
	frame.position = Vector2(maxi(free_space.x, 0), maxi(free_space.y, 0))
	if back != null:
		back.size = frame.size
		back.position = frame.position
		Real.fit(frame.size.y)


func _swap(next: Control) -> void:
	if screen != null:
		screen.queue_free()
	screen = next
	next.theme = Ui.theme()
	stage.add_child(next)


func show_title() -> void:
	var t: TitleScreen = RealTitle.new() if Real.on else TitleScreen.new()
	t.setup(problems.size(), problems.errors, link != null)
	t.start.connect(show_select)
	t.garage.connect(show_garage.bind(false))
	t.online.connect(func() -> void: show_join(""))
	_swap(t)
	if t is RealTitle:
		(t as RealTitle).quality_changed = _center
		(t as RealTitle).light_changed = show_title  # 해 방향과 빛줄기까지 새로 만든다
		_run_title_demo(t as RealTitle)


## 시험판 첫 화면 뒤의 달리는 장면. 제목과 버튼을 먼저 그린 다음에 만든다.
func _run_title_demo(t: RealTitle) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(t) and t == screen:
		t.start_demo(problems.items, look, theme_no)


func show_garage(first_time: bool) -> void:
	var g := GarageScreen.new()
	_swap(g)
	g.setup(look, first_time)
	g.done.connect(func(l: Look) -> void:
		look = l
		if pending_room != "":
			show_join(pending_room)
		else:
			show_title())


## 혼자 달리기 전에 코스·테마 고르기
func show_select(bot_count: int) -> void:
	var v := SelectScreen.new()
	_swap(v)
	v.setup(problems.items, course, theme_no)
	v.back.connect(show_title)
	v.go.connect(func(c: int, t: int) -> void:
		course = c
		theme_no = t
		start_race(bot_count))


func start_race(bot_count: int) -> RaceScreen:
	last_bots = bot_count
	var r := RaceScreen.new()
	_swap(r)
	r.setup(problems.items, bot_count, sfx, look, course, theme_no)
	r.finished.connect(show_review)
	return r


func show_review(result: Dictionary) -> void:
	sfx.stop_loops()
	var v := ReviewScreen.new()
	v.setup(problems.items, result)
	v.again.connect(func() -> void: start_race(last_bots))
	v.home.connect(show_title)
	_swap(v)


# ---------- 함께 달리기 ----------

func show_join(prefill: String) -> void:
	pending_room = ""
	var j := JoinScreen.new()
	_swap(j)
	j.setup(prefill)
	j.join.connect(func(code: String) -> void: link.join(code, look.code()))
	j.back.connect(leave_online)
	joining = j


func leave_online() -> void:
	joining = null
	if link != null and link.status != "idle":
		link.leave()
	sfx.stop_loops()
	show_title()


## 방 상태에 맞는 화면으로(대기실·레이스·복기). 화면들이 방 상태가 바뀌면 다시 부른다.
func online_route() -> void:
	joining = null
	if link.status == "error":
		var msg := link.error
		show_join("")
		(screen as JoinScreen).set_status(msg, true)
		link.status = "idle"
		return
	if not _load_online_problems():
		return
	var st := link.state()
	var mine: Dictionary = link.results.get(link.uid, {})
	var sent := not mine.is_empty() and int(mine.get("round", -1)) == link.round_no()
	if st == "race" and not sent:
		start_online_race()
	elif st == "race" or st == "done" or st == "review":
		show_online_review(online_result if online_round == link.round_no() else {})
	else:
		show_lobby()


func _load_online_problems() -> bool:
	var text := String(link.info.get("problems", ""))
	online_set = ProblemSet.from_text(text)
	if online_set.size() == 0:
		show_join("")
		(screen as JoinScreen).set_status("방의 문제를 읽지 못했어요. 선생님께 알려 주세요", true)
		return false
	return true


func show_lobby() -> void:
	var l := LobbyScreen.new()
	_swap(l)
	l.setup(link)
	l.changed.connect(online_route)
	l.home.connect(leave_online)


func start_online_race() -> RaceScreen:
	online_round = link.round_no()
	online_result = {}
	var r := RaceScreen.new()
	_swap(r)
	r.setup_online(online_set.items, link, sfx, look)
	r.finished.connect(func(res: Dictionary) -> void:
		online_result = res
		show_online_review(res))
	return r


func show_online_review(result: Dictionary) -> void:
	sfx.stop_loops()
	var v := OnlineReviewScreen.new()
	_swap(v)
	v.setup(link, online_set.items, result)
	v.changed.connect(online_route)
	v.home.connect(leave_online)
