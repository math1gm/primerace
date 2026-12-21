class_name TitleScreen
extends Control
## 시작 화면: 함께 달리기(방 번호) / 혼자 달리기 / 성능 확인(차 30대) / 내 차 꾸미기 / 소리. 로그인·이름 입력 없음.

signal start(bot_count: int)
signal garage
signal online

var sound_btn: Button


func setup(problem_count: int, errors: Array[String], online_ok: bool = false) -> void:
	size = Vector2(640, 360)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.size = size
	add_child(bg)
	# 바닥에 코스 네 줄 색 띠(장식)
	for i in 4:
		var r := ColorRect.new()
		r.color = Pal.LANES[i]
		r.position = Vector2(0, 340 + i * 4)
		r.size = Vector2(640, 4)
		add_child(r)
	var title := Ui.label("소인수 레이싱", Pal.GOLD)
	title.position = Vector2(0, 24)
	title.size = Vector2(640, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var sub := Ui.label("정답 코스는 가속 발판, 오답 코스는 지하 던전(느려져요)!\n문제를 읽고 정답이라고 생각하는 코스(A·B·C·D)로 들어가요.", Pal.TEXT)
	sub.position = Vector2(0, 46)
	sub.size = Vector2(640, 30)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)

	var on := Ui.button("함께 달리기  (방 번호로 들어가기)" if online_ok else "함께 달리기는 웹 주소에서만 돼요", Pal.GOOD, Pal.BG)
	on.position = Vector2(170, 84)
	on.size = Vector2(300, 48)
	on.disabled = not online_ok
	on.pressed.connect(func() -> void: online.emit())
	add_child(on)
	var solo := Ui.button("혼자 연습하기  (예시 문제 %d개)" % problem_count, Pal.PANEL_LIGHT)
	solo.position = Vector2(170, 138)
	solo.size = Vector2(300, 40)
	solo.custom_minimum_size = Vector2(48, 40)
	solo.pressed.connect(func() -> void: start.emit(0))
	add_child(solo)
	var perf := Ui.button("성능 확인: 차 30대와 달리기", Pal.PANEL_LIGHT)
	perf.position = Vector2(170, 184)
	perf.size = Vector2(300, 40)
	perf.custom_minimum_size = Vector2(48, 40)
	perf.pressed.connect(func() -> void: start.emit(29))
	add_child(perf)
	var g := Ui.button("내 차 꾸미기  (차 종류·차 색·헬멧 색)", Pal.PANEL_LIGHT)
	g.position = Vector2(170, 230)
	g.size = Vector2(300, 40)
	g.custom_minimum_size = Vector2(48, 40)
	g.pressed.connect(func() -> void: garage.emit())
	add_child(g)
	sound_btn = Ui.button("", Pal.PANEL)
	sound_btn.position = Vector2(170, 276)
	sound_btn.size = Vector2(300, 40)
	sound_btn.custom_minimum_size = Vector2(48, 40)
	sound_btn.pressed.connect(func() -> void:
		Sfx.muted = not Sfx.muted
		_sound_text())
	add_child(sound_btn)
	_sound_text()

	var keys := Ui.label("PC ←→ 조향 · ↓ 브레이크 · Shift 드리프트 · Space 부스트 · Esc 멈춤 | 태블릿 화면 누르기", Pal.TEXT_QUIET)
	keys.position = Vector2(0, 322)
	keys.size = Vector2(640, 14)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(keys)
	if not errors.is_empty():
		var e := Ui.label("문제 파일 확인: " + errors[0], Pal.BAD)
		e.position = Vector2(8, 4)
		e.size = Vector2(624, 14)
		e.clip_text = true
		add_child(e)


func _sound_text() -> void:
	sound_btn.text = "소리: 끔" if Sfx.muted else "소리: 켬 (교실에서는 끄기 추천)"
