extends SceneTree
## 헤드리스 테스트: godot --headless --path . -s res://tests/run_tests.gd
## 실패가 하나라도 있으면 종료 코드 1.

var failures := 0
var checks := 0
var problems: ProblemSet


func check(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		failures += 1
		printerr("FAIL: ", what)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		printerr("FAIL: test timeout")
		quit(1))
	_run.call_deferred()


func _run() -> void:
	problems = ProblemSet.from_file("res://data/problems_example.csv")
	check(Real.on and not Real.preview, "기본은 새 디자인이고 시험판 표시는 없음")
	Real.on = false  # 아래는 처음 디자인(Classic) 기준. 새 디자인 검사는 각자 켜고 끈다
	test_problem_set()
	test_feedback()
	test_track()
	test_courses()
	test_themes()
	test_course_select()
	test_kart()
	test_palette_and_font()
	test_race_flow()
	test_kenney()
	test_nicknames()
	test_interp()
	test_online_race()
	test_online_end_and_late()
	test_online_screens()
	test_online_main_flow()
	test_sets_and_minimap()
	test_near_map()
	test_shadows()
	test_gravel_sound()
	test_trial_title()
	test_trial_hud()
	test_scarf()
	test_drive_fx()
	test_finish_show()
	test_driver()
	test_real_car()
	test_car_stats()
	test_dusk()
	test_slow_device()
	print("%d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func test_problem_set() -> void:
	check(problems.errors.is_empty(), "예시 파일 오류 없음 %s" % [problems.errors])
	check(problems.size() == 6, "문제 6개")
	var answers: Array[int] = []
	for it in problems.items:
		answers.append(int(it["answer"]))
	check(answers == [3, 2, 0, 2, 1, 1], "정답 위치 %s" % [answers])
	check(String(problems.items[4]["options"][1]) == "2, 3", "따옴표 안 쉼표 보기")
	check(String(problems.items[0]["miscon"][3]) == "", "정답 칸 오개념은 비어 있음")
	check(float(problems.items[2]["think"]) == 18.0, "생각시간 18초")
	var bad := ProblemSet.from_text("번호,문제,A,B,C,D,정답,해설\n1,질문,1,2,3,4,E,해설\n2,질문,1,,3,4,A,해설\n3,짧음,1\n4,좋음,1,2,3,4,b,해설,99\n")
	check(bad.size() == 1, "잘못된 줄은 빼고 1개만 읽음")
	check(bad.errors.size() == 3, "오류 3개 %s" % [bad.errors])
	check(int(bad.items[0]["answer"]) == 1, "소문자 정답 b")
	check(float(bad.items[0]["think"]) == ProblemSet.MAX_THINK, "생각시간 상한")


func test_feedback() -> void:
	var it := problems.items[0]
	var ok := ProblemSet.feedback(it, 3)
	check(bool(ok["correct"]) and String(ok["miscon"]) == "", "정답 피드백")
	check(String(ok["explain"]).contains(SupFont.normalize("2² × 3 × 5")), "해설 문장")
	var bad := ProblemSet.feedback(it, 0)
	check(not bool(bad["correct"]), "오답 판정")
	check(String(bad["title"]).contains("D) 7"), "오답이면 정답을 알려 줌")
	check(String(bad["miscon"]).contains("소인수예요"), "오개념 설명")
	var b2 := ProblemSet.feedback(problems.items[1], 0)
	check(String(b2["miscon"]).contains("수 있어요"), "단정하지 않는 말투")


func test_track() -> void:
	var t := Track.build(problems.items, Kart.TOP)
	check(t.sections.size() == 6, "구간 6개")
	var last := 0.0
	for i in t.sections.size():
		var s := t.sections[i]
		var ordered := float(s["q_start"]) >= last and float(s["q_start"]) < float(s["commit"]) and float(s["commit"]) < float(s["fork"]) and float(s["fork"]) < float(s["fork_end"]) and float(s["fork_end"]) < float(s["merge_end"])
		check(ordered, "구간 %d 순서" % i)
		last = s["merge_end"]
		var think_len := float(s["commit"]) - float(s["q_start"])
		var want := float(problems.items[i]["think"]) * Kart.TOP
		check(think_len >= want - Track.STEP * 2.0, "구간 %d 판단 길이 %.0fm ≥ 생각시간×최고속도 %.0fm" % [i, think_len, want])
		check(int(s["answer"]) == int(problems.items[i]["answer"]), "구간 정답")
	check(t.finish_s > last and t.length > t.finish_s, "결승선 위치")
	# 좌표 왕복
	var worst := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	for k in 200:
		var s := rng.randf_range(10.0, t.length - 10.0)
		var d := rng.randf_range(-14.0, 14.0)
		var p := t.project(t.world(s, d), t.idx_at(s))
		worst = maxf(worst, absf(float(p["s"]) - s) + absf(float(p["d"]) - d))
	check(worst < 0.6, "트랙 좌표 왕복 오차 %.3f" % worst)
	var hinted := t.project(t.world(300.0, 2.0), t.idx_at(296.0))
	check(absf(float(hinted["s"]) - 300.0) < 0.6, "근처 검색")
	check(Track.lane_of(-13.0) == 0 and Track.lane_of(-1.0) == 1 and Track.lane_of(1.0) == 2 and Track.lane_of(13.0) == 3, "코스 번호")
	check(Track.bounds(2) == Vector2(0, 12), "코스 범위(코스 하나 12m)")
	# 판정 뒤 코스 하나에 차 3대가 나란히(차 폭 약 1.7m + 틈)
	var car_w := 1.7
	check(Track.LANE_W - 2.0 * 0.85 >= 3.0 * car_w + 2.0 * 0.8, "코스 하나에 차 3대 나란히(일반)")
	check(Track.LANE_W - 2.0 * RaceScreen.DUNGEON_MARGIN >= 3.0 * car_w, "던전 안에서도 차 3대 폭")
	check(Track.HALF_W * 2.0 >= 48.0, "전체 도로 48m")
	# 출발 격자: 30칸 모두 출발선 뒤, 도로 안, 서로 겹치지 않음
	var slots_ok := true
	for i in 30:
		var g := Track.grid_slot(i)
		if g.x > -4.0 or absf(g.y) > Track.HALF_W - 1.5 or t.start_s + g.x < 8.0:
			slots_ok = false
		for j in i:
			if Track.grid_slot(j).distance_to(g) < 4.0:
				slots_ok = false
	check(slots_ok, "출발 격자 30칸 모두 출발선 뒤")
	var s0 := t.sections[0]
	var mid := float(s0["fork"]) + 50.0
	check(t.zone(0, 3, mid) == "pad", "정답 코스 = 발판")
	check(t.zone(0, 0, mid) == "dungeon", "오답 코스 = 던전")
	check(t.zone(0, 0, float(s0["fork"]) + 2.0) == "", "입구 쪽에는 던전 없음(밖에서 안 보이게)")
	check(t.in_lanes(float(s0["commit"]) + 1.0) == 0 and t.in_lanes(float(s0["commit"]) - 1.0) == -1, "칸막이 구간")
	check(t.pad_positions(0).size() >= 6, "가속 발판 여러 개")
	# 다양한 구간
	print("볼거리: %s" % [t.features])
	print("트랙 길이 %.0fm, 다리 %d개, 터널 %d개, 갈래길 %d개" % [t.length, t.bridges.size(), t.tunnels.size(), t.splits.size()])
	check(t.tunnels.size() >= 1, "산 터널 있음")
	check(t.splits.size() >= 1, "갈래길 있음")
	var crossings := 0
	var rivers := 0
	for b in t.bridges:
		if float(b["cross_s"]) >= 0.0:
			crossings += 1
			print("입체 교차: 아래 s=%.0f, 위 s=%.0f" % [float(b["cross_s"]), float(b["up_s"])])
			check(t.height(float(b["up_s"])) >= 9.9 and t.height(float(b["cross_s"])) < 0.01, "교차: 위는 다리, 아래는 땅")
		elif bool(b["river"]):
			rivers += 1
	check(crossings == 1, "입체 교차 1곳(의도한 곳만) %d" % crossings)
	check(rivers == 1, "강 위 고가도로 1곳")
	var probs := t.layout_problems()
	check(probs.is_empty(), "트랙 모양 문제 없음 %s" % [probs])
	var max_slope := 0.0
	for k in range(0, int(t.length), 4):
		max_slope = maxf(max_slope, absf(t.slope(float(k))))
	check(max_slope < 0.16, "오르막 기울기 %.2f" % max_slope)
	# 갈래길 섬
	var sp: Vector2 = t.splits[0]
	var mids := (sp.x + sp.y) * 0.5
	check(t.island_half(mids) > 13.0 and t.half_width(mids) > 37.0, "갈래길 가운데 섬과 양쪽 길")
	check(t.clamp_d(mids, 1.0, -1, 0.85).x > 14.0, "섬 안으로 못 들어감")
	check(t.clamp_d(mids, -26.0, -1, 0.85).x == -26.0, "왼쪽 길은 그대로")
	# 각 문제의 생각 시간(최고 속도로 달릴 때)
	for i in t.sections.size():
		var sec := t.sections[i]
		print("문제 %d (%s): 문제 뜬 뒤 칸막이까지 %.1f초" % [i + 1, t.features[i], (float(sec["commit"]) - float(sec["q_start"])) / Kart.TOP])


## 코스 5종류: 문제 수가 달라도 모양 문제가 없고, 어느 코스든 생각할 시간이 똑같이 보장된다
func test_courses() -> void:
	check(Track.COURSES.size() == 5 and Land.THEMES.size() == 4, "코스 5종류·테마 4가지")
	var js := FileAccess.get_file_as_string("res://web/src/courses.js")
	for c: Dictionary in Track.COURSES:
		check(js.contains('{ name: "%s", note: "%s", level: "%s" }' % [c["name"], c["note"], c["level"]]), "교사 콘솔 코스 이름 %s" % c["name"])
	for h: Dictionary in Land.THEMES:
		check(js.contains('{ name: "%s", note: "%s" }' % [h["name"], h["note"]]), "교사 콘솔 테마 이름 %s" % h["name"])
	var shapes := {}
	for n in [3, 6, 12]:
		var items: Array[Dictionary] = []
		for k in n:
			items.append(problems.items[k % problems.items.size()])
		for c in Track.COURSES.size():
			var t := Track.build(items, Kart.TOP, c)
			var tag := "%s %d문제" % [Track.COURSES[c]["name"], n]
			check(t.sections.size() == n and t.layout_problems().is_empty(), "%s 모양 %s" % [tag, t.layout_problems()])
			var fair := true
			var steep := 0.0
			for i in n:
				if float(t.sections[i]["commit"]) - float(t.sections[i]["q_start"]) < float(items[i]["think"]) * Kart.TOP - Track.STEP * 2.0:
					fair = false
			for k in range(0, int(t.length), 4):
				steep = maxf(steep, absf(t.slope(float(k))))
			check(fair, "%s 생각할 시간" % tag)
			check(steep < 0.16, "%s 기울기 %.2f" % [tag, steep])
			if n == 6:
				shapes[",".join(t.features)] = true
				check(t.length > 4200.0 and t.length < 5600.0, "%s 길이 %.0fm" % [tag, t.length])
	check(shapes.size() == 5, "다섯 코스의 볼거리가 모두 다름")


## 테마: 팔레트 색만 쓰고, 바꾼 뒤 다시 숲으로 돌아오면 처음과 같다
func test_themes() -> void:
	var t := Track.build(problems.items, Kart.TOP)
	var first := {}
	for th: int in [0, 1, 2, 3, 0]:
		Land.use(th)
		check(Pal.in_palette(Land.sky()), "하늘 색")
		for k: String in Land.GROUND[th]:
			check(Pal.PALETTE.has(k) and Pal.PALETTE.has(String(Land.GROUND[th][k])), "땅 색 %s" % k)
		for k: String in Land.NAMED[th]:
			check(Pal.PALETTE.has(String(Land.NAMED[th][k])), "물건 색 %s" % k)
		var sc := Scenery.new()
		root.add_child(sc)
		sc.setup(t)
		check(sc.rays.count > 100, "%s 빛줄기 %d" % [Land.THEMES[th]["name"], sc.rays.count])
		check((sc.towers > 150) == (th == Land.CITY), "%s 빌딩 %d" % [Land.THEMES[th]["name"], sc.towers])
		if th == Land.DESERT:
			check(int(sc.counts.get("code/cactus", 0)) > 50 and int(sc.counts.get("code/palm", 0)) > 100, "사막 선인장·야자수")
		if first.is_empty():
			first = sc.counts.duplicate()
		elif th == 0:
			check(sc.counts == first, "다시 숲으로")
		sc.free()
	for p: String in ["code/cactus", "code/cactus2", "code/barrel_cactus", "code/palm", "code/snowman", "code/tower0", "code/tower1", "code/tower2", "code/tower3", "code/tower4", "code/tower5"]:
		var cols: PackedColorArray = LandProps.mesh(p).surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		var ok := cols.size() > 0
		for c in cols:
			ok = ok and Pal.in_palette(c)
		check(ok, "%s 팔레트 색" % p)
	check(not Land.raw, "색 바꾸기 다시 켜짐")


## 코스·테마 고르기: 혼자 달리기 화면과 방 숫자(seed)
func test_course_select() -> void:
	var v := SelectScreen.new()
	root.add_child(v)
	v.setup(problems.items, 2, 1)
	var got := []
	v.go.connect(func(c: int, t: int) -> void: got.append([c, t]))
	v.course_buttons[4].pressed.emit()
	v.theme_buttons[3].pressed.emit()
	for b in v.get_children():
		if b is Button:
			check((b as Button).size.y >= 44.0 and Rect2(0, 0, 640, 360).encloses((b as Button).get_rect()), "단추 크기·자리 %s" % (b as Button).text)
			if (b as Button).text.contains("출발"):
				(b as Button).pressed.emit()
	check(got == [[4, 3]], "고른 코스·테마로 출발 %s" % [got])
	check(v.map.get_rect().end.y < 290.0, "지도가 단추를 가리지 않음")
	v.free()
	var link := FakeLink.new()
	link.info = {"seed": 123}
	check(link.course() == 0 and link.theme() == 0, "예전 방은 모둠 코스·숲")
	link.info = {"seed": 32123}
	check(link.course() == 2 and link.theme() == 3, "방 숫자에서 코스·테마")
	link.info = {"seed": 99123}
	check(link.course() == 4 and link.theme() == 3, "없는 번호는 마지막 것으로")
	check(Nick.make(5, 32123) == Nick.make(5, 123), "코스를 바꿔도 별명은 그대로")


func _sim(k: Kart, sec: float, steer: float = 0.0, drift := false) -> void:
	var n := int(sec * 60.0)
	for i in n:
		k.step(1.0 / 60.0, steer, false, drift)


func test_kart() -> void:
	var k := Kart.new()
	k.place(Vector3.ZERO, 0.0)
	_sim(k, 1.0)
	check(k.speed > 8.0 and k.speed < Kart.TOP, "1초 뒤 가속 중 %.1f" % k.speed)
	_sim(k, 3.0)
	check(is_equal_approx(k.speed, Kart.TOP), "최고 속도 도달")
	check(k.pos.z < -40.0 and absf(k.pos.x) < 0.01, "앞(-z)으로 직진")
	k.boost()
	check(k.speed >= Kart.TOP * 1.2, "발판 가속")
	_sim(k, 0.5)
	check(k.speed > Kart.TOP * 1.3, "가속 유지 %.1f" % k.speed)
	_sim(k, 3.0)
	check(k.speed <= Kart.TOP + 0.01, "가속 끝나면 돌아옴")
	k.in_dungeon = true
	_sim(k, 3.0)
	check(k.speed <= Kart.TOP * Kart.DUNGEON_MUL + 0.01, "던전 감속 %.1f" % k.speed)
	k.in_dungeon = false
	_sim(k, 3.0)
	k.events.clear()
	_sim(k, 0.2, 1.0)
	check(not k.drifting, "짧게 꺾으면 드리프트 아님")
	_sim(k, 0.5, 1.0)
	check(k.drifting, "오래 꺾으면 자동 드리프트")
	var g0 := k.gauge
	_sim(k, 1.0, 1.0)
	check(k.gauge > g0 + 0.08, "드리프트하면 게이지가 참 %.2f" % k.gauge)
	_sim(k, 0.1, 0.0)
	check(not k.drifting, "손 떼면 드리프트 끝")
	check(k.yaw < -0.5, "오른쪽으로 돌면 yaw 감소")
	check(not k.start_super(), "게이지가 덜 차면 부스트 안 됨")
	# 게이지 부스트: 2배 속도 5초, 부딪히면 멈춤
	var kb := Kart.new()
	kb.place(Vector3.ZERO, 0.0)
	_sim(kb, 4.0)
	kb.gauge = 1.0
	check(kb.start_super() and kb.gauge == 0.0, "가득 차면 부스트 켜짐(게이지 비움)")
	_sim(kb, 2.0)
	check(kb.speed > Kart.TOP * 1.95, "부스트 = 기본 최고 속도의 2배 (%.1f)" % kb.speed)
	_sim(kb, 2.9)
	check(kb.super_t > 0.0 and kb.speed > Kart.TOP * 1.95, "5초 안에는 계속 2배")
	_sim(kb, 0.2)
	check(kb.super_t <= 0.0, "5초 뒤 부스트 끝")
	_sim(kb, 3.0)
	check(kb.speed <= Kart.TOP + 0.01, "부스트 끝나면 기본 속도로")
	kb.gauge = 1.0
	kb.start_super()
	_sim(kb, 1.0)
	kb.events.clear()
	kb.bump(Vector3(1, 0, 0), 0.7)
	check(kb.super_t <= 0.0 and kb.events.has("super_stop"), "부스트 중 다른 차와 부딪히면 부스트 멈춤")
	_sim(kb, 3.0)
	check(kb.speed <= Kart.TOP + 0.01, "멈춘 뒤 기본 속도")
	kb.gauge = 1.0
	kb.in_dungeon = true
	check(not kb.start_super(), "던전 안에서는 부스트 안 됨")
	# 숫자 근거: 정답/오답 터널 통과 시간
	var t_pad := Track.FORK_LEN / (Kart.TOP * Kart.BOOST_MUL)
	var t_water := (Track.FORK_LEN - Track.DUNGEON_IN - Track.DUNGEON_OUT) / (Kart.TOP * Kart.DUNGEON_MUL) + (Track.DUNGEON_IN + Track.DUNGEON_OUT) / Kart.TOP
	print("터널 통과: 정답 약 %.1f초, 오답 약 %.1f초" % [t_pad, t_water])
	check(t_water - t_pad > 5.0, "오답 한 번 손해가 5초 넘음")
	# 부스트 한 번 이득: 5초 동안 2배(가속 약 1초 포함) → 약 4초
	var gain := Kart.SUPER_TIME - Kart.TOP / Kart.SUPER_ACCEL * 0.5
	print("부스트 한 번 이득 약 %.1f초, 오답 한 번 손해 약 %.1f초, 게이지 채우기 드리프트 %.0f초" % [gain, t_water - t_pad, Kart.DRIFT_FILL])
	check(gain < t_water - t_pad, "부스트 한 번 이득 < 오답 한 번 손해")
	var k2 := Kart.new()
	k2.place(Vector3.ZERO, 0.0)
	_sim(k2, 4.0)
	k2.bump(Vector3(1, 0, 0))
	check(k2.speed < Kart.TOP * 0.7 and k2.bump_t > 0.0, "부딪히면 내 차만 감속")


func test_palette_and_font() -> void:
	var consts := (Pal as Script).get_script_constant_map()
	for key in consts:
		var v = consts[key]
		if v is Color:
			check(Pal.in_palette(v), "팔레트 밖 색 %s" % key)
		elif v is Array and key != "PALETTE" and key != "LANE_LETTERS":
			for c in v:
				check(Pal.in_palette(c), "팔레트 밖 색 %s" % key)
	var f := Ui.font()
	var text := ""
	for it in problems.items:
		text += String(it["question"]) + String(it["explain"]) + "".join(it["options"]) + "".join(it["miscon"])
	text += "◀▶○×·!결승출발가속드리프트던전감속구간덜컹느려져요천히멈춤순위복기생각해보기기록정답오답문제코스확정칸막이소리켬끔추천느린평균프레임이기기처음화면다시달리기"
	text += "○부스트게이지가득채우기준비중쾅부딪혀서멈췄어요갈림길지나서쓰기내차꾸미기종류색헬멧이로출발저장됨"
	for n in Look.BODY_NAMES + Look.HELMET_NAMES:
		text += n
	for ty in Look.TYPES:
		text += String(ty["name"])
	var missing := ""
	for ch in text:
		if ch == "\n" or ch == "\r":
			continue
		if not Ui.has_char(ch) and not missing.contains(ch):
			missing += ch
	check(missing == "", "글꼴에 없는 글자: [%s]" % missing)
	# 지수 표기: ^ 를 위 첨자로, 모든 위 첨자는 같은 비트맵 글꼴로
	var sup2 := SupFont.char_for("2")
	var box := SupFont.char_for("□")
	check(SupFont.normalize("2^□ × 3² × 5") == "2" + box + " × 3" + sup2 + " × 5", "2^□ → 위 첨자 빈칸")
	check(SupFont.normalize("2^? x") == "2" + box + " x", "2^? → 빈칸")
	check(SupFont.normalize("10^12") == "10" + SupFont.char_for("1") + sup2, "여러 자리 지수")
	check(SupFont.normalize("a^(n+1)") == "a" + SupFont.char_for("n") + SupFont.char_for("+") + SupFont.char_for("1"), "괄호 지수")
	check(SupFont.normalize("x ^ y 와 5^") == "x ^ y 와 5^", "지수가 아니면 그대로")
	var q6 := String(problems.items[5]["question"])
	check(not q6.contains("^") and q6.contains(box), "6번 문제 지수 빈칸이 위 첨자로")
	for k in SupFont.KEYS:
		check(Ui.has_char(SupFont.char_for(k)), "위 첨자 글자 %s" % k)


func _new_race(bot_count: int, pilot: int) -> RaceScreen:
	var sfx := Sfx.new()
	root.add_child(sfx)
	Sfx.muted = true
	var r := RaceScreen.new()
	root.add_child(r)
	r.setup(problems.items, bot_count, sfx)
	r.set_process(false)
	r.autopilot = pilot
	return r


func _drive(r: RaceScreen) -> Dictionary:
	var res := {}
	r.finished.connect(func(x: Dictionary) -> void: res.merge(x))
	var frames := 0
	while res.is_empty() and frames < 60 * 300:
		r.step(1.0 / 60.0)
		frames += 1
	return res


## 봇은 카운트다운 동안 제자리에 서 있고, 출발한 뒤에도 앞으로 간 만큼만 옆으로 옮긴다
func _check_bot_start(r: RaceScreen) -> void:
	var from: Array[Vector3] = []
	for n in r.bot_nodes:
		from.append(n.position)
	var me := r.kart.pos
	var frames := 0
	while r.state == "count" and frames < 1200:
		r.step(1.0 / 60.0)
		if r.state == "count":
			frames += 1
			for i in from.size():
				if not r.bot_nodes[i].position.is_equal_approx(from[i]):
					check(false, "출발 전에 봇 %d이(가) 움직임" % i)
					return
	check(frames > 60, "카운트다운 동안 봇 29대가 제자리")
	check(r.kart.pos.distance_to(me) < 0.05, "카운트다운 동안 내 차도 제자리")
	var slid := 0
	var shifted := 0.0
	for f in 90:
		var old: Array[Vector2] = []
		for b in r.bots:
			old.append(Vector2(float(b["s"]), float(b["d"])))
		r.step(1.0 / 60.0)
		for i in old.size():
			var ds := float(r.bots[i]["s"]) - old[i].x
			var dd := absf(float(r.bots[i]["d"]) - old[i].y)
			shifted += dd
			if dd > ds * 0.31 + 0.001:
				slid += 1
	check(slid == 0, "출발한 뒤 옆으로 미끄러지는 봇 없음 (%d)" % slid)
	check(shifted > 10.0, "봇이 저마다 다른 쪽으로 퍼짐 (%.0fm)" % shifted)


func test_race_flow() -> void:
	var r := _new_race(0, -1)
	var res := _drive(r)
	check(not res.is_empty(), "정답 주행 완주")
	check(int(res.get("correct", -1)) == 6, "정답 주행 6/6 (%s)" % [res.get("choices")])
	var t_good: float = res.get("time", 0.0)
	print("정답만 고른 기록: %.1f초" % t_good)
	r.queue_free()

	var r2 := _new_race(0, 0)  # 늘 A 코스
	var res2 := _drive(r2)
	check(int(res2.get("correct", -1)) == 1, "A만 고르면 1개 정답(3번)")
	check(res2.get("choices") == [0, 0, 0, 0, 0, 0], "고른 코스 기록")
	var t_bad: float = res2.get("time", 0.0)
	print("A만 고른 기록(오답 5개): %.1f초, 차이 %.1f초" % [t_bad, t_bad - t_good])
	check(t_bad - t_good > 25.0, "오답 5개면 25초 넘게 늦음")
	r2.queue_free()

	var r3 := _new_race(29, -1)
	check(r3.bots.size() == 29, "성능 확인 모드 29대")
	var behind: bool = float(r3.track.project(r3.kart.pos)["s"]) < r3.track.start_s
	for b in r3.bots:
		if float(b["s"]) >= r3.track.start_s:
			behind = false
	check(behind, "출발 전 30대 모두 출발선 뒤")
	_check_bot_start(r3)
	var res3 := _drive(r3)
	check(not res3.is_empty(), "29대와 함께 완주")
	check(int(res3.get("rank", 0)) >= 1, "순위 계산")
	r3.queue_free()

	# 터치: 화면 오른쪽 절반 누르면 오른쪽, 양쪽 다 누르면 브레이크
	var rt := _new_race(0, -2)
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = Vector2(500, 200)
	ev.pressed = true
	rt._input(ev)
	check(rt._steer_input() == 1.0, "오른쪽 터치 = 오른쪽")
	var ev2 := InputEventScreenTouch.new()
	ev2.index = 1
	ev2.position = Vector2(100, 200)
	ev2.pressed = true
	rt._input(ev2)
	check(rt._brake_input(), "양쪽 터치 = 브레이크")
	ev.pressed = false
	rt._input(ev)
	check(rt._steer_input() == -1.0, "왼쪽만 남음")
	check(rt.hud.touch_l.visible, "터치하면 터치 버튼 보임")
	var pz := InputEventScreenTouch.new()
	pz.index = 2
	pz.position = rt.hud.pause_btn.position + Vector2(5, 5)
	pz.pressed = true
	rt._input(pz)
	check(rt.paused and rt.hud.pause_panel.visible, "멈춤 버튼")
	rt.queue_free()

	# 부스트: 키·터치 버튼, 갈림길 안에서는 못 씀
	var rb := _new_race(0, -2)
	rb.state = "race"
	rb.hud.show_touch(true)
	rb.kart.gauge = 1.0
	rb.step(1.0 / 60.0)
	check(rb.hud.touch_boost.visible, "게이지 가득 → 터치 부스트 버튼")
	var tb := InputEventScreenTouch.new()
	tb.index = 3
	tb.position = rb.hud.touch_boost.position + Vector2(10, 10)
	tb.pressed = true
	rb._input(tb)
	check(rb.kart.super_t > 0.0 and rb._steer_input() == 0.0, "부스트 버튼 = 부스트(조향 아님)")
	rb.kart.super_t = 0.0
	rb.kart.gauge = 1.0
	var c0: float = rb.track.sections[0]["commit"]
	rb.kart.place(rb.track.world(c0 + 10.0, -6.0), rb.track.yaw_at(c0 + 10.0))
	rb.proj = rb.track.project(rb.kart.pos)
	check(not rb.try_super() and rb.kart.gauge == 1.0, "갈림길 안에서는 부스트 못 씀(게이지 그대로)")
	rb.queue_free()

	# 조향 도우미: 비스듬히 서 있어도 손 떼면 트랙 방향으로
	var ra := _new_race(0, -2)
	ra.state = "race"
	ra.kart.yaw += 0.6
	for i in 120:
		ra.step(1.0 / 60.0)
	check(absf(wrapf(ra.kart.yaw - ra.track.yaw_at(float(ra.proj["s"])), -PI, PI)) < 0.15, "조향 도우미")
	ra.queue_free()

	# 피드백 화면
	var r4 := _new_race(0, 2)
	var fork: float = r4.track.sections[0]["fork"]
	var guard := 0
	while float(r4.proj["s"]) < fork + 30.0 and guard < 3000:
		r4.step(1.0 / 60.0)
		guard += 1
	check(r4.hud.fb_panel.visible, "판정 뒤 피드백 패널")
	check(r4.hud.fb_title.text.begins_with("×"), "오답 표시")
	check(r4.kart.in_dungeon and r4.avatar.visible, "던전에서도 자동차로 달림")
	check(r4.hud.dungeon_overlay.visible, "던전 어두운 점 무늬")
	check(r4.kart.speed <= Kart.TOP * Kart.DUNGEON_MUL + 0.5, "던전 속도")
	check(r4.dust.emitting, "던전 먼지")
	var ys := PackedFloat32Array()
	for i in 40:
		r4.step(1.0 / 60.0)
		ys.append(r4.avatar.body.position.y)
	ys.sort()
	check(ys[ys.size() - 1] - ys[0] > 0.05, "비포장 돌길: 차가 위아래로 덜컹 (%.2fm)" % (ys[ys.size() - 1] - ys[0]))
	check(RaceScreen.bumpy(10.0, 0.0) == Vector3.ZERO, "멈춰 있으면 안 흔들림")
	var ld := Track.bounds(2)
	check(r4.proj["d"] > ld.x + RaceScreen.DUNGEON_MARGIN - 0.05 and r4.proj["d"] < ld.y - RaceScreen.DUNGEON_MARGIN + 0.05, "던전 안 벽 소품과 거리")
	for i in 30:
		r4.step(1.0 / 60.0)
	var sec1: Dictionary = r4.track.sections[1]
	while float(r4.proj["s"]) < float(sec1["q_start"]) + 20.0:
		r4.step(1.0 / 60.0)
	check(not r4.hud.fb_panel.visible, "다음 문제에서는 앞 문제 해설을 지움")
	r4.queue_free()


func test_kenney() -> void:
	for ty in Look.TYPES.size():
		var k := Look.make(ty, 2, 3).build()
		check(k.find_child("character", true, false) != null, "%s에 운전자(character) 있음" % Look.TYPES[ty]["name"])
		check(k.find_children("wheel*", "", true, false).size() == 4, "바퀴 4개")
		var size := Kenney.aabb(k).size  # 루트 배율 포함
		check(size.z > 2.2 and size.z < 3.3, "차 길이 2.2~3.3m (%.2f)" % size.z)
		k.free()
	# 꾸미기 색: 차체·헬멧이 고른 색으로
	var lk := Look.make(0, 1, 4)
	var car := lk.build()
	var body_has := false
	var helmet_has := false
	for mi in car.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		for si in m.get_surface_count():
			var cols: PackedColorArray = m.surface_get_arrays(si)[Mesh.ARRAY_COLOR]
			for c in cols:
				if String(mi.name) == "character" and c == lk.helmet_color():
					helmet_has = true
				if String(mi.name).begins_with("kart") and c == lk.body_color():
					body_has = true
	check(body_has, "차체가 고른 색")
	check(helmet_has, "헬멧이 고른 색")
	car.free()
	for c in Look.BODY_COLORS + Look.HELMET_COLORS:
		check(Pal.in_palette(Color("#" + c)), "꾸미기 색은 팔레트 안 %s" % c)
	# 저장: 기기에만(user://)
	var saved := Look.make(2, 5, 1)
	saved.save()
	var back := Look.load_saved()
	check(Look.has_saved() and back.kind == 2 and back.body == 5 and back.helmet == 1, "꾸미기 저장·불러오기")
	DirAccess.remove_absolute(Look.SAVE_PATH)
	check(not Look.has_saved(), "저장 지우기")
	var t := Track.build(problems.items, Kart.TOP)
	var sc := Scenery.new()
	root.add_child(sc)
	sc.setup(t)
	var trees := 0
	for p in sc.counts:
		if String(p).contains("tree_"):
			trees += int(sc.counts[p])
	print("Kenney 소품: %s" % [sc.counts])
	check(trees > 250, "나무 %d그루" % trees)
	var dn := Dungeon.new()
	root.add_child(dn)
	dn.setup(t)
	print("던전 소품: %s" % [dn.counts])
	check(int(dn.counts.get(Dungeon.WALL, 0)) > 200, "던전 돌벽")
	check(int(dn.counts.get(Dungeon.BANNER, 0)) >= 18, "던전 깃발")
	check(int(dn.counts.get(Dungeon.STONES[0], 0)) + int(dn.counts.get(Dungeon.STONES[1], 0)) > 400, "오답 길 위 돌멩이")
	check(dn.get_child_count() > 0 and (dn.get_child(0) as GeometryInstance3D).visibility_range_end > 0.0, "가까운 던전만 그림")
	# 던전은 오답 코스에만
	var only_wrong := true
	for si in t.sections.size():
		var ans: int = t.sections[si]["answer"]
		var mid_s := (dn.span(si).x + dn.span(si).y) * 0.5
		if t.zone(si, ans, mid_s) != "pad":
			only_wrong = false
	check(only_wrong, "정답 코스는 던전 아님")
	dn.queue_free()
	check(int(sc.counts.get("racing/grandStandCovered.glb", 0)) >= 2, "출발선 관중석")
	check(Kenney.nearest(Color("#e85553")) == Color("#e83b3b"), "팔레트 가까운 색")
	_test_sun_rays(t, sc)
	check(not Real.on and Real.stage3d == null and MeshKit.material() is StandardMaterial3D, "원래 게임에서는 디자인 시험판이 꺼져 있음")
	for h: String in Real.LOOKS:
		check(Pal.PALETTE.has(h), "시험판 재질 표의 색이 팔레트에 있음 %s" % h)
	for k in RealTree.KINDS:
		var tris := 0
		for su in 2:
			tris += RealTree.mesh(k).surface_get_array_len(su) / 3
		check(tris > 80 and tris < 400, "시험판 나무 %d는 가벼움(%d)" % [k, tris])
	sc.queue_free()


## 빛줄기: 해 쪽에서 내려오고, 팔레트 안의 더 밝은 색만 쓰며, 도로 가운데로 떨어지지 않는다
func _test_sun_rays(t: Track, sc: Scenery) -> void:
	print("키 큰 나무 %d그루, 빛줄기 %d개" % [sc.tall, sc.rays.count])
	check(sc.tall > 200 and sc.rays.count > 400, "키 큰 나무 숲과 빛줄기")
	for h in Pal.PALETTE:
		var to := String(SunRays.LIGHT.get(h, ""))
		check(Pal.PALETTE.has(to) and Color("#" + to).get_luminance() >= Color("#" + h).get_luminance(), "빛 받은 색은 팔레트 안의 더 밝은 색 %s" % h)
	check(SunRays.material().render_priority > 0, "빛줄기는 그림자 다음에 그림")
	var sun := Basis.from_euler(ShadowKit.SUN_ROTATION) * Vector3(0, 0, 1)
	var from_sun := true
	var off_center := true
	var no_tunnel := true
	for g in sc.rays.get_children():
		var a := (g as MeshInstance3D).mesh.surface_get_arrays(0)
		var pos: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var nor: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in range(0, pos.size(), 6):
			if nor[i].dot(-sun) < 0.95:
				from_sun = false
			var end := pos[i + 2]
			var pr := t.project(end)
			if absf(float(pr["d"])) < t.half_width(float(pr["s"])) * 0.5:
				off_center = false
			if t.in_tunnel(float(pr["s"])):
				no_tunnel = false
	check(from_sun, "빛줄기는 해 쪽에서 내려옴")
	check(off_center, "빛줄기 끝이 도로 가운데를 가리지 않음")
	check(no_tunnel, "터널 안에는 빛줄기 없음")


# ---------- 3단계: 함께 달리기 ----------

func _fake_room(state: String, start_in_ms: float) -> FakeLink:
	var f := FakeLink.new()
	f.uid = "me"
	f.room = "1234"
	f.slot = 1
	f.status = "joined"
	f.info = {"state": state, "startAt": f.now_ms + start_in_ms, "round": 1, "review": -1,
		"problems": FileAccess.get_file_as_string("res://data/problems_example.csv"), "setName": "예시", "seed": 7}
	f.players = {"me": {"slot": 1, "look": "1,2,3"}, "u0": {"slot": 0, "look": "0,1,0"}, "u2": {"slot": 2, "look": "2,4,5"}}
	return f


func _new_online(f: FakeLink, pilot: int) -> RaceScreen:
	var sfx := Sfx.new()
	root.add_child(sfx)
	Sfx.muted = true
	var r := RaceScreen.new()
	root.add_child(r)
	r.setup_online(ProblemSet.from_text(String(f.info["problems"])).items, f, sfx, Look.from_code("1,2,3"))
	r.set_process(false)
	r.autopilot = pilot
	return r


## 테스트 시계: 화면 한 프레임 + 서버 시계 같이
func _tick(r: RaceScreen, f: FakeLink, dt: float = 1.0 / 60.0) -> void:
	f.now_ms += dt * 1000.0
	r.step(dt)


func test_nicknames() -> void:
	var js := FileAccess.get_file_as_string("res://web/src/nicknames.js")
	check(js != "", "nicknames.js 읽기")
	var lists: Array[PackedStringArray] = []
	var re := RegEx.create_from_string("\\[([^\\]]*)\\]")
	for m in re.search_all(js):
		var words := PackedStringArray()
		for w in m.get_string(1).split(","):
			var t := w.strip_edges().trim_prefix("\"").trim_suffix("\"")
			if t != "":
				words.append(t)
		lists.append(words)
	check(lists.size() >= 2, "별명 목록 두 개")
	if lists.size() >= 2:
		check(Array(lists[0]) == Array(Nick.ADJ), "꾸밈말 목록이 웹과 같음")
		check(Array(lists[1]) == Array(Nick.ANIMALS), "동물 목록이 웹과 같음")
	var seen := {}
	for slot in 30:
		seen[Nick.make(slot, 12345)] = true
	check(seen.size() == 30, "한 방 30명 별명이 모두 다름")
	var text := "".join(Nick.ADJ) + "".join(Nick.ANIMALS)
	var missing := ""
	for ch in text:
		if not Ui.has_char(ch) and not missing.contains(ch):
			missing += ch
	check(missing == "", "별명 글자 글꼴에 있음 [%s]" % missing)


func test_interp() -> void:
	var smp := [[1000.0, 10.0, 0.0, 20.0], [1200.0, 14.0, 2.0, 20.0]]
	var a := RaceScreen.interp(smp, 1100.0)
	check(is_equal_approx(a.x, 12.0) and is_equal_approx(a.y, 1.0), "두 위치 사이 잇기 %s" % a)
	check(is_equal_approx(RaceScreen.interp(smp, 900.0).x, 10.0), "처음보다 이르면 처음 위치")
	check(is_equal_approx(RaceScreen.interp(smp, 1450.0).x, 19.0), "끝 뒤는 속도로 앞질러")
	check(is_equal_approx(RaceScreen.interp(smp, 5000.0).x, 24.0), "앞질러 그리기는 0.5초까지")


func test_online_race() -> void:
	var f := _fake_room("race", 3000.0)
	var r := _new_online(f, -1)
	check(r.player_slot == 1, "들어온 순서 칸(1번)")
	var g := Track.grid_slot(1)
	var p0 := r.track.project(r.kart.pos)
	check(absf(float(p0["s"]) - (r.track.start_s + g.x)) < 0.5 and absf(float(p0["d"]) - g.y) < 0.5, "내 차가 출발선 뒤 내 칸에")
	check(r.remotes.size() == 2, "친구 차 2대")
	var g0 := Track.grid_slot(0)
	var av0: Avatar = r.remotes["u0"]["node"]
	check(av0.position.distance_to(r.track.world(r.track.start_s + g0.x, g0.y)) < 0.5, "친구 차도 자기 칸에")
	check(absf(r.t_count - 3.0) < 0.01, "출발까지 3초(서버 시각 기준)")
	check(r.hud.name_label != null and r.hud.name_label.text.contains(f.my_nick()), "내 별명 표시")
	check(not r.hud.pause_btn.visible, "함께 달리기는 멈춤 없음")
	# 출발 전에는 위치를 보내지 않는다
	for i in 120:
		_tick(r, f)
	check(r.state == "count" and f.sent_pos.is_empty(), "출발 전 위치 안 보냄")
	for i in 70:
		_tick(r, f)
	check(r.state == "race", "서버 출발 시각에 출발")
	check(r.race_time < 0.2, "출발 직후 기록 0초 근처 %.2f" % r.race_time)
	# 친구 u0: 초당 20m로 달리는 위치를 0.2초마다 받는다
	var u0_s := 0.0
	var acc := 0.0
	var start_ms := f.now_ms
	for i in 600:
		acc += 1.0 / 60.0
		if acc >= 0.2:
			acc -= 0.2
			u0_s += 4.0
			f.put_pos("u0", u0_s, -18.0, 20.0, 1)
		_tick(r, f)
	var secs := (f.now_ms - start_ms) / 1000.0
	var hz := f.sent_pos.size() / secs
	check(hz > 4.5 and hz < 5.5, "위치 초당 5번 보냄 (%.1f)" % hz)
	check(int(f.sent_pos[0]["r"]) == 1, "위치에 판 번호")
	var rs := float(r.remotes["u0"]["s"])
	check(absf(rs - (u0_s - 20.0 * 0.25)) < 4.5, "친구 차는 0.25초 늦게 이어 그림 (%.1f / %.1f)" % [rs, u0_s])
	check(r.hud.tags.size() > 0, "친구 별명 띄움")
	# 다른 판(지난 판) 위치는 무시
	f.put_pos("u2", 999.0, 0.0, 0.0, 0)
	_tick(r, f)
	check(float(r.remotes["u2"]["s"]) < 50.0, "지난 판 위치는 무시")
	# u2가 먼저 결승했다고 치면 순위에 들어간다
	var rank_before := r._online_rank()
	f.results["u2"] = {"time": 50.0, "correct": 6, "choices": "3,2,0,2,1,1", "round": 1}
	check(r._online_rank() == rank_before + 1, "먼저 결승한 친구는 앞 순위")
	var res := {}
	r.finished.connect(func(x: Dictionary) -> void: res.merge(x))
	var frames := 0
	while res.is_empty() and frames < 60 * 300:
		_tick(r, f)
		frames += 1
	check(not res.is_empty(), "함께 달리기 완주")
	check(f.sent_results.size() == 1, "결과는 한 번만 보냄 (%d)" % f.sent_results.size())
	if f.sent_results.size() > 0:
		var sr: Dictionary = f.sent_results[0]
		check(String(sr["choices"]) == "3,2,0,2,1,1", "고른 답 보냄 %s" % sr["choices"])
		check(int(sr["correct"]) == 6 and int(sr["round"]) == 1, "정답 수·판 번호")
		check(absf(float(sr["time"]) - float(res["time"])) < 0.11, "기록 보냄")
	check(bool(res["online"]) and not bool(res["dnf"]), "결과: 함께 달리기·완주")
	check(int(res["rank"]) == 2, "순위: u2(50초) 다음 2등 (%d)" % int(res["rank"]))
	var pos_after := f.sent_pos.size()
	_tick(r, f)
	check(f.sent_pos.size() == pos_after, "결승 뒤 위치 안 보냄")
	r.queue_free()


func test_online_end_and_late() -> void:
	# 늦게 들어옴: 이미 2초 전에 출발한 방
	var f := _fake_room("race", -2000.0)
	var r := _new_online(f, -1)
	_tick(r, f)
	check(r.state == "race" and r.race_time > 1.9, "늦게 들어와도 같은 시계 (%.2f)" % r.race_time)
	for i in 300:
		_tick(r, f)
	# 선생님이 [레이스 끝]
	f.info["state"] = "done"
	f.dirty = true
	_tick(r, f)
	check(r.state == "done" and r.dnf, "선생님이 끝내면 여기까지로 마침")
	check(f.sent_results.size() == 1 and float(f.sent_results[0]["time"]) >= RaceScreen.DNF_TIME, "결승 못 함 기록 보냄")
	r.queue_free()


func test_online_screens() -> void:
	var f := _fake_room("lobby", 0.0)
	var items := ProblemSet.from_text(String(f.info["problems"])).items
	# 대기실
	var lobby := LobbyScreen.new()
	lobby.theme = Ui.theme()
	root.add_child(lobby)
	lobby.setup(f)
	check(lobby.count_label.text.contains("3명"), "대기실 인원 %s" % lobby.count_label.text)
	check(lobby.nick_list.text.contains(f.my_nick() + " (나)"), "내 별명 표시")
	var fired := [false]
	lobby.changed.connect(func() -> void: fired[0] = true)
	lobby._process(0.0)
	check(not fired[0], "대기실 그대로")
	f.info["state"] = "race"
	f.dirty = true
	lobby._process(0.0)
	check(fired[0], "선생님 [출발] → 대기실이 알림")
	# 복기: 선생님이 넘기는 문제 따라가기
	f.info["state"] = "done"
	var result := {"time": 170.0, "correct": 4, "choices": [3, 0, 0, 2, 3, 1], "dnf": false}
	f.results["u0"] = {"time": 160.0, "correct": 6, "choices": "3,2,0,2,1,1", "round": 1}
	f.results["u2"] = {"time": 999.9, "correct": 2, "choices": "0,0,0,0,0,0", "round": 1}
	var rv := OnlineReviewScreen.new()
	rv.theme = Ui.theme()
	root.add_child(rv)
	rv.setup(f, items, result)
	check(rv.my_rank() == 2, "복기 순위 2 (%d)" % rv.my_rank())
	check(rv.finished_count() == 1, "결승한 친구 수(결승 못 한 친구 빼고)")
	check(rv.head.text.contains("정답 4 / 6"), "내 정답 수")
	check(rv.teacher_index() == -1 and rv.body is ScrollContainer, "복기 전: 내 답 목록")
	f.info["state"] = "review"
	f.info["review"] = 1
	f.dirty = true
	rv._process(0.0)
	check(rv.teacher_index() == 1 and not (rv.body is ScrollContainer), "선생님이 2번 문제 → 내 화면도 2번")
	check(rv.sub.text.contains("2 / 6"), "몇 번 문제인지")
	var labels := _all_text(rv.body)
	check(labels.contains("내 답은 A"), "내 답(A) 표시")
	check(labels.contains("생각해 보기"), "오답이면 오개념")
	f.info["review"] = -1
	f.dirty = true
	rv._process(0.0)
	check(rv.body is ScrollContainer, "요약이면 다시 목록")
	var moved := [false]
	rv.changed.connect(func() -> void: moved[0] = true)
	f.info["state"] = "lobby"
	f.info["round"] = 2
	f.dirty = true
	rv._process(0.0)
	check(moved[0], "선생님 [다음 판] → 대기실로")
	# 새로고침해서 들어온 경우: 서버에 저장된 내 결과로 복기
	f.info["state"] = "review"
	f.info["round"] = 1
	f.results["me"] = {"time": 175.5, "correct": 5, "choices": "3,2,0,2,1,-1", "round": 1}
	var rv2 := OnlineReviewScreen.new()
	root.add_child(rv2)
	rv2.setup(f, items, {})
	check(rv2.my_correct == 5 and rv2.my_choices[5] == -1, "서버 결과로 복기")
	# 입장 화면
	var j := JoinScreen.new()
	root.add_child(j)
	j.setup("4821")
	check(j.code == "4821" and not j.go_btn.disabled, "QR 방 번호 미리 채움")
	var got := [""]
	j.join.connect(func(c: String) -> void: got[0] = c)
	j._key("◀")
	check(j.go_btn.disabled, "3자리면 못 들어감")
	j._key("7")
	j.submit()
	check(got[0] == "4827", "번호 보내기")
	j.set_status("없는 방 번호예요", true)
	check(not j.busy, "실패하면 다시 누를 수 있음")
	# 새 화면 글자가 모두 글꼴에 있는지
	var text := _all_text(lobby) + _all_text(rv) + _all_text(j)
	var tt := TitleScreen.new()
	root.add_child(tt)
	tt.setup(6, [] as Array[String], true)
	text += _all_text(tt) + "함께 달리기는 웹 주소에서만 돼요연결하는 중…방이 가득 찼어요(30명)선생님이 방을 닫았어요없는 방 번호예요. 선생님 화면의 번호를 확인해요연결하지 못했어요. 인터넷을 확인하고 다시 해 봐요방의 문제를 읽지 못했어요. 선생님께 알려 주세요레이스 끝!결승 전에 끝났어요선생님이 레이스를 끝냈어요나:"
	var missing := ""
	for ch in text:
		if ch == "\n" or ch == "\r":
			continue
		if not Ui.has_char(ch) and not missing.contains(ch):
			missing += ch
	check(missing == "", "함께 달리기 화면 글자 글꼴에 있음 [%s]" % missing)
	for n in [lobby, rv, rv2, j, tt]:
		n.queue_free()


func test_online_main_flow() -> void:
	var f := _fake_room("lobby", 6000.0)
	var m: Control = load("res://scripts/main.gd").new()
	m.link = f
	root.add_child(m)
	m.online_route()
	check(m.screen is LobbyScreen, "대기실로")
	f.info["state"] = "race"
	f.dirty = true
	m.online_route()
	check(m.screen is RaceScreen, "출발 → 레이스")
	f.results["me"] = {"time": 170.0, "correct": 6, "choices": "3,2,0,2,1,1", "round": 1}
	m.online_route()
	check(m.screen is OnlineReviewScreen, "이미 결승했으면 복기")
	f.info.erase("problems")
	f.info["problems"] = "망가진 내용"
	m.online_route()
	check(m.screen is JoinScreen, "문제를 못 읽으면 입장 화면에 알림")
	f.info["problems"] = FileAccess.get_file_as_string("res://data/problems_example.csv")
	f.status = "error"
	f.error = "선생님이 방을 닫았어요"
	m.online_route()
	check(m.screen is JoinScreen and (m.screen as JoinScreen).status_label.text == "선생님이 방을 닫았어요", "방이 닫히면 알림")
	m.queue_free()


func _all_text(n: Node) -> String:
	var t := ""
	if n is Label:
		t += (n as Label).text
	elif n is Button:
		t += (n as Button).text
	for c in n.get_children():
		t += _all_text(c)
	return t


func test_sets_and_minimap() -> void:
	var idx = JSON.parse_string(FileAccess.get_file_as_string("res://web/public/sets/index.json"))
	check(idx is Array and (idx as Array).size() == 4, "문제 세트 4개")
	var text := ""
	for e in idx:
		var ps := ProblemSet.from_text(FileAccess.get_file_as_string("res://web/public/sets/" + String(e["file"])))
		check(ps.errors.is_empty() and ps.size() == 6, "%s 6문제 오류 없음 %s" % [e["file"], ps.errors])
		for it in ps.items:
			text += String(it["question"]) + String(it["explain"]) + "".join(it["options"]) + "".join(it["miscon"])
			check(not String(it["question"]).contains("^"), "지수 위 첨자로 %s" % it["question"])
		check(Track.build(ps.items, Kart.TOP).sections.size() == 6, "%s 코스 만들기" % e["file"])
	var missing := ""
	for ch in text:
		if not Ui.has_char(ch) and not missing.contains(ch):
			missing += ch
	check(missing == "", "새 세트 글자 글꼴에 있음 [%s]" % missing)
	var r := _new_race(29, -1)
	r.step(1.0 / 60.0)
	var mm := r.hud.minimap
	check(mm.line.size() > 50 and mm.forks.size() == 6, "코스 지도 선·갈림길 6개")
	var inside := true
	for p in mm.line:
		inside = inside and p.x >= 0 and p.y >= 0 and p.x < mm.size.x and p.y < mm.size.y
	check(inside, "코스 지도가 칸 안에")
	check(mm.others.size() == 29, "다른 차 29대 점")
	var before := mm.me
	for i in 600:
		r.step(1.0 / 60.0)
	check(mm.me != before, "내 위치 점이 움직임")
	r.queue_free()


## 새 디자인의 확대 지도: 가는 쪽이 위, 왼쪽 커브는 왼쪽으로, 단추·보기를 가리지 않음
func test_near_map() -> void:
	var was_on := Real.on
	Real.on = true
	var r := _new_race(29, -1)
	var m := r.hud.near_map
	check(m != null and r.hud.minimap == null, "새 디자인은 확대 지도만")
	check(m.size.x * m.size.y > 48.0 * 110.0 * 2.5 and NearMap.BACK.a < 0.7, "예전보다 크고 반투명")
	var box := Rect2(m.position, m.size)
	check(Rect2(0, 0, 640, 360).encloses(box), "화면 안에")
	for o in r.hud.opt_boxes:
		check(not box.intersects(Rect2(o.position, o.custom_minimum_size)), "보기 칸을 가리지 않음")
	for p: Control in [r.hud.touch_l, r.hud.touch_r, r.hud.touch_boost, r.hud.pause_btn]:
		check(not box.intersects(Rect2(p.position, p.custom_minimum_size)), "단추를 가리지 않음")
	var t := r.track
	var none: Array[Vector3] = []
	var bends := 0
	var s := t.start_s
	while s < t.finish_s - 60.0:
		m.set_cars(t.world(s, 0.0), s, none, t.yaw_at(s), t.yaw_at(s))
		var xf := m.world_to_map()
		check(((xf * NearMap.flat(t.world(s, 0.0))) - NearMap.ME).length() < 0.1, "내 자리 고정")
		check((xf * NearMap.flat(t.world(s + 8.0, 0.0))).y < NearMap.ME.y - 2.0, "앞길이 위쪽")
		check((xf * NearMap.flat(t.world(s, 20.0))).x > NearMap.ME.x + 6.0, "오른쪽 코스가 지도에서도 오른쪽")
		var turn := wrapf(t.yaw_at(s + 40.0) - t.yaw_at(s), -PI, PI)  # +면 왼쪽 커브
		if absf(turn) > 0.35:
			bends += 1
			check(signf((xf * NearMap.flat(t.world(s + 40.0, 0.0))).x - NearMap.ME.x) == -signf(turn), "커브 방향이 맞음 %.0f" % s)
		s += 40.0
	check(bends > 5, "커브 %d곳 확인" % bends)
	check(m.forks.size() == 6 and m.walls.size() == 6, "갈림길 6개")
	check(not FileAccess.get_file_as_string("res://scripts/near_map.gd").contains("answer"), "지도에 정답 정보가 없음")
	check(m.progress(t.start_s) == 0.0 and m.progress(t.finish_s) == 1.0, "전체 코스 띠")
	m.set_cars(t.world(500.0, 0.0), 500.0, [t.world(520.0, 6.0), t.world(1500.0, 0.0)] as Array[Vector3], 0.0, t.yaw_at(500.0))
	check(m.others.size() == 1, "가까운 차만 점으로")
	r.queue_free()
	Real.on = was_on


func test_shadows() -> void:
	for h in Pal.PALETTE:
		check(Pal.PALETTE.has(String(ShadowKit.SHADE.get(h, ""))), "그림자 색이 팔레트 안 %s" % h)
	# 3D 색 오차(채널당 4)가 있어도 바닥 색은 정해 둔 그림자 색으로
	var img := ShadowKit.lut().get_image()
	for c: Color in [Pal.ROAD, Pal.ROAD_DARK, Pal.GRASS_A, Pal.GRASS_B, Pal.DUNGEON_FLOOR, Pal.TORCH_STICK, Pal.LINE_WHITE]:
		var want := String(ShadowKit.SHADE[c.to_html(false)])
		for k in 27:
			var o := Vector3(k % 3 - 1, k / 3 % 3 - 1, k / 9 - 1) * 4.0 / 255.0
			var got := img.get_pixelv(ShadowKit.lut_cell(Color(c.r + o.x, c.g + o.y, c.b + o.z))).to_html(false)
			check(got == want, "그림자 색 %s → %s (나온 값 %s)" % [c.to_html(false), want, got])
	# 투영: 바닥 위 점은 그대로, 높은 점은 빛 반대쪽으로 높이만큼
	var lean := ShadowKit.sun_lean()
	var f := ShadowKit.flatten(lean, Vector3.ZERO)
	check((f * Vector3(3, 0, 2)).is_equal_approx(Vector3(3, 0, 2)), "바닥 점은 제자리")
	check((f * Vector3(0, 2, 0)).distance_to(Vector3(lean.x * 2.0, 0, lean.y * 2.0)) < 0.01, "높은 점은 빛 반대쪽 바닥으로")
	var sun := Basis.from_euler(ShadowKit.SUN_ROTATION) * Vector3(0, 0, 1)  # 해가 있는 쪽
	check(Vector2(sun.x, sun.z).dot(lean) < 0.0, "그림자는 해 반대쪽")
	# 횃불: 옆에 서면 횃불에서 멀어지는 쪽
	var r := _new_race(3, 0)
	var t := r.track
	var ts := ShadowKit.torches(t, 0, 0)
	check(ts.size() > 5, "던전 횃불 자리 %d" % ts.size())
	var spot := ts[2]
	var mid := Track.lane_center(0)
	var tl := ShadowKit.torch_lean(t, 0, 0, spot.x, mid, CarShadow.CAR_H)
	var right := Track.right_of(t.dir_at(spot.x))
	check((tl.x * right.x + tl.y * right.z) * (mid - spot.y) > 0.0, "횃불 반대쪽으로 그림자")
	r.step(1.0 / 60.0)
	check(r.bot_shadows.size() == 3, "차마다 그림자")
	var a := r.my_shadow.global_transform * r.my_shadow.mesh.get_aabb()
	check(absf(r.my_shadow.global_transform.basis.determinant()) > 0.0001, "부피 0이면 엔진이 안 그림")
	check(a.size.y < 0.01 and absf(a.position.y - kart_ground(r) - ShadowKit.PLANE_Y) < 0.02, "차 그림자는 바닥에 납작하게 %s" % a)
	r.queue_free()


func kart_ground(r: RaceScreen) -> float:
	return r.track.height(float(r.proj["s"]))


func test_gravel_sound() -> void:
	var r := _new_race(0, 0)  # 늘 A 코스(1번 문제 오답)
	Sfx.muted = false
	var sfx := r.sfx
	var f := float(r.track.sections[0]["fork"])
	while float(r.proj["s"]) < f - 5.0:
		r.step(1.0 / 60.0)
	check(not sfx.gravel.playing and sfx._thud_n == 0, "포장도로에서는 비포장 소리 없음")
	while float(r.proj["s"]) < f + 40.0:
		r.step(1.0 / 60.0)
	check(r.kart.in_dungeon and sfx.gravel.playing, "오답 코스에서 자갈 소리")
	check(not sfx.engine.playing, "던전에서는 엔진 소리 대신")
	var n0 := sfx._thud_n
	for i in 120:
		r.step(1.0 / 60.0)
	var per_sec := (sfx._thud_n - n0) / 2.0
	check(per_sec > 2.0 and per_sec < 8.0, "덜컹 소리가 차 튀는 박자로 (초당 %.1f번)" % per_sec)
	Sfx.muted = true
	r.step(1.0 / 60.0)
	check(not sfx.gravel.playing, "소리 끄면 바로 멈춤")
	Sfx.muted = false
	r.step(1.0 / 60.0)
	check(sfx.gravel.playing, "다시 켜면 이어짐")
	while float(r.proj["s"]) < float(r.track.sections[0]["fork_end"]) + 5.0:
		r.step(1.0 / 60.0)
	check(not sfx.gravel.playing and sfx.engine.playing, "던전을 나오면 엔진 소리로")
	sfx.stop_loops()
	check(not sfx.engine.playing, "멈춤 때 모두 조용히")
	Sfx.muted = true
	r.queue_free()


## 시험판 첫 화면: 버튼이 겹치지 않고, 뒤의 달리는 장면이 끝없이 되풀이되며 소리를 내지 않는다
func test_trial_title() -> void:
	var t := RealTitle.new()
	root.add_child(t)
	t.theme = Ui.theme()
	t.setup(problems.size(), problems.errors, true)
	var got: Array[String] = []
	t.start.connect(func(n: int) -> void: got.append("start %d" % n))
	t.garage.connect(func() -> void: got.append("garage"))
	t.online.connect(func() -> void: got.append("online"))
	var boxes: Array[Rect2] = []
	for c in t.get_children():
		if c is Button:
			var b := c as Button
			var at := Rect2(b.position, b.size.max(b.get_combined_minimum_size()))
			check(at.size.x >= 44.0 and at.size.y >= 44.0, "시험판 첫 화면 버튼 크기: %s" % b.text)
			check(Rect2(0, 0, 640, 360).encloses(at), "버튼이 화면 안: %s" % b.text)
			for o in boxes:
				check(not o.intersects(at), "버튼이 겹치지 않음: %s" % b.text)
			boxes.append(at)
			if b != t.sound_btn and b != t.quality_btn and b != t.light_btn:
				b.pressed.emit()
	check(boxes.size() == 7, "버튼 7개")
	check(got == ["online", "start 0", "start 29", "garage"], "버튼 동작 %s" % [got])

	t.start_demo(problems.items, Look.make(0, 0, 0), Land.FOREST)
	check(t.demo.sfx is RealTitle.Quiet, "달리는 장면은 소리 없음")
	check(not t.demo.is_processing_input() and not t.demo.hud.visible, "달리는 장면은 조작을 받지 않고 글자를 숨김")
	var rewinds := 0
	var before := float(t.demo.proj["s"])
	var stuck := 0
	for i in 30 * 100:
		t.advance(1.0 / 30.0)
		var s := float(t.demo.proj["s"])
		if s < before - 100.0:
			rewinds += 1
		stuck = stuck + 1 if t.demo.kart.speed < 5.0 else 0
		if stuck > 60:
			break
		before = s
	check(rewinds >= 2 and stuck <= 60, "달리는 장면이 막힘없이 되풀이됨(%d번)" % rewinds)
	check(t.demo.state == "race" and t.demo.choices[0] == int(problems.items[0]["answer"]), "정답 코스로 달림")
	t.queue_free()


## 시험판 주행 화면: FPS는 숨기고 게이지·안내 글은 필요할 때만
func test_trial_hud() -> void:
	var plain := RaceHud.new()
	root.add_child(plain)
	plain.setup(6, false)
	plain.update_gauge(0.0, 0.0, false)
	check(plain.fps_label.visible and plain.gauge_back.visible, "원래 게임은 FPS·게이지를 늘 보여 줌")
	plain.queue_free()

	var h := RaceHud.new()
	h.calm = true
	root.add_child(h)
	h.setup(6, false)
	check(not h.fps_label.visible, "시험판은 FPS 숨김")
	check(h.gauge_label.get_theme_constant("outline_size") > 0, "시험판 게이지 글자는 목도리와 겹쳐도 읽힘")
	h.update_gauge(0.0, 0.0, false)
	check(not h.gauge_back.visible and not h.gauge_label.visible, "게이지가 비어 있으면 숨김")
	h.update_gauge(0.2, 0.0, false)
	check(h.gauge_back.visible and h.gauge_label.visible, "드리프트로 채우면 나타남")
	check(h.calm_gauge(0.2, 0.0, false, 1.0) and not h.calm_gauge(0.2, 0.0, false, 1.0), "채우기를 멈추면 잠깐 뒤 사라짐")
	check(h.calm_gauge(1.0, 0.0, false, 9.0) and h.calm_gauge(1.0, 0.0, false, 9.0), "가득 차면 계속 보임")
	check(not h.calm_gauge(1.0, 0.0, true, 0.1), "갈림길 안에서는 숨김")
	check(h.calm_gauge(0.0, 0.5, true, 0.1), "부스트 중에는 보임")

	var think := h.state_hint("think", false)
	check(h.calm_hint(think, 0.1) == think, "안내 글은 처음에 보임")
	check(h.calm_hint(think, RaceHud.HINT_STAY) == "", "안내 글은 몇 초 뒤 사라짐")
	h.calm_hint("", 0.1)
	check(h.calm_hint(think, 0.1) == "", "같은 안내는 두 번 나오지 않음")
	check(h.calm_hint(h.state_hint("think", true), 0.1) != "", "처음 보는 안내는 나옴")
	h.count_text.visible = false
	h.update_race(1.0, 20.0, -1, {}, 0, "", false, 0, true)
	check(h.hint_label.text.begins_with("반대 방향") and h.hint_panel.visible, "거꾸로 가면 늘 알려 줌")
	h.queue_free()


## 시험판 목도리: 달리면 뒤로 펴지고, 커브에서는 끝이 늦게 따라오며, 멈추면 내려앉는다
func test_scarf() -> void:
	var plain := Look.make(0, 0, 0).build()
	check(plain.get_node_or_null("Scarf") == null, "원래 게임 차에는 목도리 없음")
	plain.free()
	check(Scarf.COLORS.size() == Look.BODY_COLORS.size() and Scarf.FIT.size() == Look.TYPES.size(), "차 색·종류마다 목도리 정보")
	for k in Look.TYPES.size():
		var s := Scarf.make(Look.make(k, k, 0))
		root.add_child(s)
		s.set_process(false)
		check(s.mesh.get_faces().size() / 3 < 320, "목도리 %d는 가벼움(%d)" % [k, s.mesh.get_faces().size() / 3])
		for i in 60:
			s.blow(Vector3.ZERO, 1.0 / 60.0)
		check(s.wind == 0.0 and s.far.y < -0.5, "멈추면 늘어짐")
		for i in 120:
			s.blow(Vector3(0, 0, -Kart.TOP), 1.0 / 60.0)  # 앞(-z)으로 달리기
		check(s.wind == 1.0 and s.near.z > 0.9 and s.far.z > 0.9, "달리면 뒤로 펴짐")
		var before := s.far
		for i in 6:
			s.blow(Vector3(-Kart.TOP, 0, 0), 1.0 / 60.0)  # 갑자기 왼쪽으로
		check(s.near.x > s.far.x and s.far.x > before.x, "띠 끝이 뿌리보다 늦게 따라옴")
		var held := s.near
		s.blow(Vector3(0, 0, 5000.0), 1.0 / 60.0)
		check(s.near == held, "자리를 옮긴 것은 바람으로 치지 않음")
		check(is_equal_approx(s.near.length(), 1.0) and is_equal_approx(s.far.length(), 1.0), "띠 길이가 변하지 않음")
		s.queue_free()


## 시험판 주행 효과: 자국·먼지는 드리프트할 때만 생겼다가 사라지고, 바람 줄은 최고 속도보다 빠를 때만
func test_drive_fx() -> void:
	var r := _new_race(0, -1)
	check(r.fx == null, "원래 게임에는 주행 효과 없음")
	r.queue_free()

	var kinds := Look.TYPES.size()
	check(DriveFx.REAR_WHEELS.size() == kinds, "차 종류마다 뒷바퀴 자리")
	check(DriveFx.DUST.size() == Land.THEMES.size() and DriveFx.WIND.size() == Land.THEMES.size(), "테마마다 먼지·바람 색")
	var cam := Camera3D.new()
	root.add_child(cam)
	var k := Kart.new()
	k.speed = Kart.TOP
	var f := DriveFx.new()
	root.add_child(f)
	f.setup(cam, 0)
	var at := Transform3D.IDENTITY
	var dt := 1.0 / 30.0
	var go := func(seconds: float) -> void:
		for i in roundi(seconds / dt):
			at.origin.z -= k.speed * dt
			f.update(dt, k, at, 0.0, false)

	go.call(1.0)
	check(f._mark_ring.alive() == 0 and f._puff_ring.alive() == 0 and not f.marks.visible and not f.puffs.visible, "그냥 달리면 자국·먼지 없음")
	check(f.wind == 0.0 and not f.streaks.visible, "보통 최고 속도에서는 바람 줄 없음")

	k.drifting = true
	k.drift_dir = 1.0
	k.drift_time = 0.5
	go.call(1.0)
	var made := f._mark_ring.alive()
	check(made >= 40 and f.marks.visible, "드리프트하면 두 줄 자국(%d)" % made)
	check(f._puff_ring.alive() >= 20 and f.puffs.visible, "드리프트하면 먼지(%d)" % f._puff_ring.alive())
	at.origin.z -= 200.0
	f.update(dt, k, at, 0.0, false)
	check(f._mark_ring.alive() == made, "자리를 옮기면 긴 자국을 긋지 않음")
	go.call(20.0)
	check(f._mark_ring.alive() <= DriveFx.MARKS and f._puff_ring.alive() <= DriveFx.PUFFS, "오래 드리프트해도 정한 수를 넘지 않음")

	k.drifting = false
	go.call(DriveFx.PUFF_LIFE + 0.2)
	check(f._puff_ring.alive() == 0 and not f.puffs.visible and f.marks.visible, "드리프트를 멈추면 먼지가 먼저 사라짐")
	go.call(DriveFx.MARK_LIFE)
	check(f._mark_ring.alive() == 0 and not f.marks.visible, "자국도 몇 초 뒤 사라짐")

	k.speed = Kart.TOP * Kart.SUPER_MUL
	go.call(1.0)
	check(f.wind > 0.8 and f.streaks.visible and f.streaks.get_parent() == cam, "부스트하면 바람 줄(%.2f)" % f.wind)
	k.speed = Kart.TOP
	go.call(2.0)
	check(f.wind == 0.0 and not f.streaks.visible, "부스트가 끝나면 바람 줄도 사라짐")
	f.queue_free()
	cam.queue_free()


## 시험판 결승 장면: 순위를 크게, 정답 수·기록과 함께. 결승 순위는 결승선을 지난 순간에 정해진다
func test_finish_show() -> void:
	# 결승한 뒤 멈춘 내 차를 봇이 지나가도 순위는 그대로
	var r := _new_race(2, -1)
	r.t_count = 0.0
	r.step(1.0 / 60.0)
	var from := r.track.finish_s - 6.0
	r.kart.place(r.track.world(from, 0.0), r.track.yaw_at(from))
	r.kart.speed = Kart.TOP
	r.proj = r.track.project(r.kart.pos)
	r.prev_s = from
	for i in 2:
		r.bots[i]["s"] = r.track.finish_s + 25.0 if i == 0 else from - 4.0
		r.bots[i]["d"] = -15.0
		r.bots[i]["speed"] = Kart.TOP * 0.9
	var res := _drive(r)
	check(float(r.bots[1]["s"]) > float(r.proj["s"]), "뒤에 온 봇이 멈춘 내 차를 지나감")
	check(int(res["rank"]) == 2, "순위는 결승한 순간 그대로 2등 (%d)" % int(res["rank"]))
	check(r.finale == null and r.hud.finish_panel.visible and r.hud.visible, "원래 게임은 작은 결승 상자 그대로")
	r.queue_free()

	# 함께 달리기: 0.1초 단위로 같은 기록이면 같은 순위
	var f := _fake_room("race", -1000.0)
	var o := _new_online(f, -1)
	o.state = "done"
	o.race_time = 83.44
	f.results["u0"] = {"time": 83.4, "correct": 6, "choices": "3,2,0,2,1,1", "round": 1}
	var was_on := Real.on
	Real.on = true
	check(o._online_rank() == 1, "시험판: 같은 기록은 같은 순위")
	f.results["u2"] = {"time": 83.3, "correct": 6, "choices": "3,2,0,2,1,1", "round": 1}
	check(o._online_rank() == 2, "더 빠른 기록은 앞 순위")
	Real.on = was_on
	o.queue_free()

	var info := {"time": 83.4, "correct": 5, "total": 6, "rank": 3, "field": 30, "unit": "명", "dnf": false}
	var s := FinishShow.new()
	root.add_child(s)
	s.setup(info)
	s.advance(2.0)
	var big: Label = s.labels["big"]
	var score: Label = s.labels["score"]
	check(big.text == "3등" and (s.labels["top"] as Label).text == "결승! 30명 중", "순위와 함께 달린 수")
	check(score.text == "정답 5 / 6" and (s.labels["time"] as Label).text == "기록 1:23.4", "정답 수와 기록")
	check(big.get_theme_font_size("font_size") >= 120 and score.get_theme_font_size("font_size") > (s.labels["time"] as Label).get_theme_font_size("font_size"), "순위가 가장 크고, 정답 수가 기록보다 큼")
	check(big.scale == Vector2.ONE and big.modulate.a == 1.0, "나타난 뒤 제 크기")
	s.set_rank(28)
	s.advance(0.1)
	check(big.text == "28등" and big.position.x + big.size.x < 330.0, "늦게 온 기록 반영, 두 자리 순위도 차를 가리지 않음 (%.0f)" % (big.position.x + big.size.x))
	check(FinishShow.rank_color(1) == Pal.GOLD and FinishShow.rank_color(4) == Pal.TEXT, "1~3등은 메달 색")
	var cam := Camera3D.new()
	root.add_child(cam)
	s.place_camera(cam, Vector3.ZERO, 0.0)
	check(cam.position.z < -3.0, "카메라가 차 앞쪽으로 돌아감")
	var texts := ""
	for l: Label in s.labels.values():
		texts += l.text
	s.queue_free()

	info["rank"] = 0
	var solo := FinishShow.new()
	root.add_child(solo)
	solo.setup(info)
	check((solo.labels["big"] as Label).text == "완주!", "혼자 연습은 순위 대신 완주")
	texts += (solo.labels["big"] as Label).text
	solo.queue_free()

	info["dnf"] = true
	var late := FinishShow.new()
	root.add_child(late)
	late.setup(info)
	check((late.labels["big"] as Label).text == "레이스 끝!" and (late.labels["time"] as Label).text == "결승 전에 끝났어요", "결승 전에 끝났을 때")
	var held := Transform3D(Basis.IDENTITY, Vector3(1, 2, 3))
	cam.transform = held
	late.advance(2.0)
	late.place_camera(cam, Vector3.ZERO, 0.0)
	check(cam.transform == held, "결승 못 했으면 카메라가 돌지 않음(벽을 뚫지 않게)")
	for l: Label in late.labels.values():
		texts += l.text
	late.queue_free()
	cam.queue_free()
	var face := (Real.big_font() as FontVariation).base_font
	for ch in texts + "0123456789대" + "".join(RealTitle.TITLE_LINES):
		check(face.has_char(ch.unicode_at(0)), "큰 글꼴에 있는 글자 '%s'" % ch)


## 차 종류별 능력치: 2·3·5점을 나눠 갖고, 어느 차도 정답 판단보다 중요하지 않다
func test_car_stats() -> void:
	check(Kart.STATS.size() == Look.TYPES.size(), "차 종류마다 능력치")
	var tops: Array[float] = []
	var runs: Array[Kart] = []
	for k in Kart.STATS.size():
		var pts: Array = Kart.STATS[k].values()
		pts.sort()
		check(pts == [2, 3, 5], "%s: 2·3·5점을 하나씩" % Look.TYPES[k]["name"])
		check(String(Look.TYPES[k]["note"]).contains("대신"), "장점과 단점을 함께 알림")
		var c := Kart.new()
		c.tune(k)
		c.place(Vector3.ZERO, 0.0)
		_sim(c, 1.0)
		runs.append(c)
		tops.append(c.top)
	check(tops.max() == Kart.FASTEST and tops[1] == Kart.FASTEST, "포뮬러의 최고 속도가 가장 높음")
	check(runs[0].speed > runs[1].speed and runs[1].speed > runs[2].speed, "출발 1초 뒤 카트가 가장 빠름")
	for c in runs:
		_sim(c, 6.0)
		check(is_equal_approx(c.speed, c.top), "직선에서는 제 최고 속도까지")
		c.steer = 1.0
	check(runs[1].cap() < runs[0].cap() and runs[0].cap() < runs[2].cap(), "커브에서는 스포츠카가 가장 빠르고 포뮬러가 가장 느림")
	for c in runs:
		c.steer = 0.0
		c.in_dungeon = true
		check(is_equal_approx(c.cap(), Kart.TOP * Kart.DUNGEON_MUL), "오답 던전 속도는 어느 차나 같음")
	# 가장 빠른 차로도 문제마다 생각시간을 다 갖는다
	var r := RaceScreen.new()
	r.setup(problems.items, 5, Sfx.new(), Look.make(1, 0, 0))
	check(r.kart.top == Kart.FASTEST, "고른 차의 능력치로 달림")
	for i in r.track.sections.size():
		var sec := r.track.sections[i]
		check((float(sec["commit"]) - float(sec["q_start"])) / Kart.FASTEST >= float(problems.items[i]["think"]) - 0.2, "문제 %d 생각시간" % (i + 1))
	for i in r.bots.size():
		check(int(r.bots[i]["kind"]) == Look.for_bot(i).kind, "봇도 모습과 능력치가 같음")
	r.sfx.free()
	r.free()
	# 균형: 코스 5종류를 같은 솜씨로 달린 평균 기록
	var tool: GDScript = load("res://tools/car_balance.gd")
	var sums := [0.0, 0.0, 0.0]
	for course in Track.COURSES.size():
		var t := Track.build(problems.items, Kart.FASTEST, course)
		for k in 3:
			for p in [0, 2]:
				sums[k] += float(tool.call("race", t, tool.call("car", k), (tool.get_script_constant_map()["PILOTS"] as Array)[p])["time"]) / 10.0
	print("차별 평균 기록: 카트 %.1f, 포뮬러 %.1f, 스포츠카 %.1f초" % sums)
	check(float(sums.max()) - float(sums.min()) < 3.0, "세 차의 평균 기록 차이가 오답 손해의 절반보다 작음")


## 사실적인 차: 종류마다 자세한 모형과 가벼운 모형, 고른 색, 바퀴와 운전자의 움직임
func test_real_car() -> void:
	check(not RealCar.use(), "처음 디자인에서는 예전 차를 씀")
	var was_on := Real.on
	Real.on = true
	var rig := FileAccess.get_file_as_string("res://tools/cars/models.py")
	for k in Look.TYPES.size():
		var f := RealCar.FRONT[k]
		var b := RealCar.BACK[k]
		var want := '"%s": {"front": (%.2f, %.2f, %.3f), "back": (%.2f, %.2f, %.3f), "driver": (%.2f, 0)}' % [RealCar.KINDS[k], f.x, f.z, f.y, b.x, b.z, b.y, RealCar.DRIVER_Y[k]]
		check(rig.contains(want.replace("0.", ".").replace("(.00, 0)", "(0, 0)")), "차 %d: 바퀴·운전자 자리가 모형과 같음" % k)
		for light: bool in [false, true]:
			var car := Look.make(k, 1, 2).build(light)
			var faces := 0
			var box := AABB()
			for n in car.find_children("*", "MeshInstance3D", true, false):
				var mi := n as MeshInstance3D
				faces += mi.mesh.get_faces().size() / 3
				var xf := Transform3D.IDENTITY
				var up: Node = mi
				while up != car:
					xf = (up as Node3D).transform * xf
					up = up.get_parent()
				box = (xf * mi.get_aabb()) if box.size == Vector3.ZERO else box.merge(xf * mi.get_aabb())
			check(faces <= (3400 if light else 42000), "차 %d(%s): 삼각형 %d개" % [k, "가벼움" if light else "자세함", faces])
			check(box.size.x < 2.2 and box.size.z < 4.0 and box.size.y < 1.7 and absf(box.position.y) < 0.06, "차 %d: 크기 %s, 바퀴가 바닥에 닿음" % [k, box.size])
			check(car.find_child("character", true, false) != null and car.get_node_or_null("Scarf") == null, "운전자는 있고 목도리는 없음")
			var fl := car.find_child("wheel-front-left", true, false) as Node3D
			var br := car.find_child("wheel-back-right", true, false) as Node3D
			# 모형은 뒤돌아 있으므로 왼쪽 앞바퀴는 모형 좌표로 +x, +z
			check(fl.position.x > 0.0 and fl.position.z > 0.0 and br.position.x < 0.0 and br.position.z < 0.0, "바퀴 자리")
			car.free()
	var red := (Look.make(0, 0, 0).build(true).find_child("chassis", true, false) as MeshInstance3D).material_override as ShaderMaterial
	var blue := (Look.make(0, 1, 0).build(true).find_child("chassis", true, false) as MeshInstance3D).material_override as ShaderMaterial
	var again := (Look.make(0, 0, 3).build(true).find_child("chassis", true, false) as MeshInstance3D).material_override as ShaderMaterial
	var pr: Vector3 = red.get_shader_parameter("paint")
	var pb: Vector3 = blue.get_shader_parameter("paint")
	check(pr.x > pr.z * 3.0 and pb.z > pb.x * 3.0 and red == again, "차 색이 다르고, 같은 색은 재질을 함께 씀")

	var other := Look.make(1, 0, 1).build(true)
	var o := other.get_node("Driver") as Driver
	var mat := (other.find_child("character", true, false) as MeshInstance3D).material_override as ShaderMaterial
	var hat: Vector3 = mat.get_shader_parameter("helmet")
	check(hat.x > hat.z * 3.0, "헬멧 색을 입힘")
	var wheel := other.find_child("wheel-front-left", true, false) as Node3D
	var yaw := 0.0
	for i in 60:
		yaw -= 0.5 / 60.0  # 오른쪽 커브
		o.ride(1.0 / 60.0, yaw, Kart.TOP)
	var lean: Basis = mat.get_shader_parameter("lean")
	# 모형 좌표(+z가 앞)에서 오른쪽은 -x: 머리(위쪽)가 -x로 가야 한다
	check((lean * Vector3.UP).x < -0.1 and float(mat.get_shader_parameter("turn")) > 0.1, "오른쪽 커브에서 몸은 오른쪽으로, 핸들도 돌아감")
	check(wheel.rotation.x != 0.0 and wheel.rotation.y > 0.1, "다른 차 바퀴도 구르고 꺾임")
	for i in 120:
		o.ride(1.0 / 60.0, yaw, 0.0)
	lean = mat.get_shader_parameter("lean")
	check((lean * Vector3.UP).distance_to(Vector3.UP) < 0.02, "멈추면 바로 앉음")
	other.free()
	check(RealCar.rear(0).x > 0.7 and RealCar.rear(1).y > 1.0, "바퀴 자국은 새 뒷바퀴 자리에서")
	Real.on = was_on


## 시험판 운전자 몸짓: 도는 쪽으로 기울고, 부딪히면 움찔했다가 제자리로 돌아온다
func test_driver() -> void:
	var plain := Look.make(0, 0, 0).build()
	check(plain.get_node_or_null("Driver") == null, "원래 게임 운전자는 움직이지 않음")
	plain.free()
	var was_on := Real.on
	Real.on = true
	RealCar.on = false
	for k in Look.TYPES.size():
		var car := Look.make(k, 0, 0).build()
		var d := car.get_node("Driver") as Driver
		var body := car.find_child("character", true, false) as Node3D
		var rest := body.transform
		var scarf := car.get_node("Scarf") as Scarf
		var run := func(seconds: float, steer: float, drift: float) -> void:
			for i in roundi(seconds * 60.0):
				d.drive(1.0 / 60.0, steer, Kart.TOP, drift, 0.0)
		run.call(3.0, 0.0, 0.0)
		check(body.transform.is_equal_approx(rest), "차 %d: 똑바로 달리면 원래 자리" % k)
		run.call(1.0, 1.0, 0.0)
		var right := d.lean.z
		check(right < -0.2 and d.lean.y < -0.2, "오른쪽 커브에서는 오른쪽으로 기울고 그쪽을 봄 (%.2f)" % right)
		run.call(1.0, 1.0, 1.0)
		check(d.lean.z < right - 0.08, "드리프트에서는 더 기울임")
		check(not scarf.tilt.is_equal_approx(Transform3D.IDENTITY) and scarf.transform.is_equal_approx(Transform3D.IDENTITY), "목도리는 고리와 뿌리만 따라가고 띠는 차 기준 그대로")
		run.call(1.5, -1.0, 0.0)
		check(d.lean.z > 0.2, "왼쪽 커브에서는 왼쪽으로")
		run.call(1.5, 0.0, 0.0)
		d.jolt(1.0, 1.0)
		var most := 0.0
		var side := 0.0
		for i in 12:
			d.drive(1.0 / 60.0, 0.0, Kart.TOP * 0.7, 0.0, 0.0)
			most = maxf(most, d.duck)
			side = maxf(side, d.lean.z)
		check(most > 0.4 and side > 0.1 and d.lean.x < -0.05, "부딪히면 움츠리고 반대쪽·앞으로 휘청")
		for i in 120:
			d.drive(1.0 / 60.0, 0.0, Kart.TOP * 0.7, 0.0, 0.0)
		check(body.transform.is_equal_approx(rest) and scarf.tilt.is_equal_approx(Transform3D.IDENTITY), "곧 제자리로 돌아옴(목도리도)")
		# 느린 기기(초당 5번)에서도 각도가 정한 범위를 넘지 않음
		var wild := false
		for i in 60:
			d.jolt(1.0 if i % 2 == 0 else -1.0, 1.0)
			d.drive(0.2, 1.0 if i % 3 == 0 else -1.0, Kart.TOP * (i % 2), 1.0, 0.1 * (i % 2))
			wild = wild or d.lean.abs()[d.lean.abs().max_axis_index()] > Driver.TILT_MAX + 0.001 or not body.transform.is_finite()
		check(not wild, "느린 기기에서도 몸이 튀지 않음")
		car.free()

	var other := Look.make(0, 0, 0).build()
	var o := other.get_node("Driver") as Driver
	var yaw := 0.0
	for i in 60:
		yaw -= 0.5 / 60.0  # 오른쪽으로 도는 커브
		o.ride(1.0 / 60.0, yaw, Kart.TOP)
	check(o.lean.z < -0.1, "다른 차 운전자도 커브 안쪽으로 기울임 (%.2f)" % o.lean.z)
	for i in 90:
		o.ride(1.0 / 60.0, yaw, 0.0)
	check(o.lean.length() < 0.02, "멈추면 바로 앉음")
	other.free()
	RealCar.on = true
	Real.on = was_on

	# 시험판 바닥: 큰 사각형 하나면 깊이가 어긋나 도로가 잔디에 덮이므로 코스 둘레를 잘게 나눈다
	var lines := TrackView.ground_lines(-130.0, 470.0, 4000.0)
	var ok := lines[0] <= -4130.0 and lines[-1] >= 4470.0
	for i in lines.size() - 1:
		var gap := lines[i + 1] - lines[i]
		ok = ok and gap > 0.0 and (gap <= TrackView.GROUND_CELL + 0.01 or lines[i + 1] <= -130.0 or lines[i] >= 470.0)
	check(ok and lines.size() < 40, "바닥 바둑판: 코스 둘레는 잘게, 빈틈 없이 멀리까지 (%d줄)" % lines.size())


## 시험판 노을: 하늘 그림의 해·햇빛·그림자 방향이 맞고, 갈림길에서 해가 표지판 뒤에 오지 않으며, 보기 색이 살아 있다
func test_dusk() -> void:
	var was_on := Real.on
	var was_dusk := Real.dusk
	Real.on = false
	Real.dusk = true
	check(Real.sun_rotation() == ShadowKit.SUN_ROTATION and Real.ray_lean() == ShadowKit.sun_lean(), "원래 게임은 해 방향이 그대로")
	Real.on = true
	Real.dusk = false
	check(Real.sun_rotation() == ShadowKit.SUN_ROTATION and Real.ray_lean() == ShadowKit.sun_lean(), "낮을 고르면 해 방향이 그대로")
	Real.dusk = true
	var to_sun := Basis.from_euler(Real.sun_rotation()) * Vector3(0, 0, 1)
	check(to_sun.y > 0.2 and to_sun.y < 0.35, "해가 낮게 떠서 그림자가 김")
	check(Real.ray_lean().normalized().dot(Vector2(-to_sun.x, -to_sun.z).normalized()) > 0.99, "빛줄기는 해 반대쪽으로 기움")

	# 하늘 그림에서 가장 밝은 곳 = 햇빛이 오는 쪽
	var img := (Real.tex("sky_dusk.webp") as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	img.resize(512, 256, Image.INTERPOLATE_BILINEAR)
	var best := -1.0
	var spot := Vector2.ZERO
	for y in 128:
		for x in 512:
			var c := img.get_pixel(x, y)
			if c.r + c.g + c.b > best:
				best = c.r + c.g + c.b
				spot = Vector2((x + 0.5) / 512.0, (y + 0.5) / 256.0)
	var az := spot.x * TAU
	var el := (0.5 - spot.y) * PI
	var drawn := Vector3(sin(az) * cos(el), sin(el), -cos(az) * cos(el))
	check(rad_to_deg(drawn.angle_to(to_sun)) < 3.0, "하늘 그림의 해와 햇빛 방향이 같음(차이 %.1f°)" % rad_to_deg(drawn.angle_to(to_sun)))

	for c in Track.COURSES.size():
		var t := Track.build(problems.items, Kart.TOP, c)
		var near := 180.0
		for sec in t.sections:
			var d := t.dir_at(float(sec["fork"]))
			near = minf(near, rad_to_deg(absf(Vector2(d.x, d.z).angle_to(Vector2(to_sun.x, to_sun.z)))))
		check(near > 45.0, "%s: 갈림길에서 해가 표지판 옆으로 비켜 있음(%.0f°)" % [Track.COURSES[c]["name"], near])

	for lane in Track.LANES:
		var k := roundi(Real.paint(Pal.LANES[lane]).a * 16.0)
		check(k == Real.SIGN, "보기 %s 색은 스스로 빛나는 재질" % Pal.LANE_LETTERS[lane])
	var sun := DirectionalLight3D.new()
	var e := Environment.new()
	Real.light(sun, e)
	var warm := sun.light_color.r - sun.light_color.b
	var glow: float = Real.surface().get_shader_parameter("sign_glow")
	check(sun.rotation.is_equal_approx(Real.sun_rotation()) and warm > 0.4, "노을 햇빛은 주황")
	check(e.ambient_light_color.b > e.ambient_light_color.g and e.ambient_light_color.r > e.ambient_light_color.g, "그늘은 보라")
	Real.light(sun, e, false)
	check(sun.light_color.r - sun.light_color.b < 0.4 and float(Real.surface().get_shader_parameter("sign_glow")) < glow, "낮 빛으로 되돌아감")
	sun.free()
	Real.on = was_on
	Real.dusk = was_dusk


## 느린 기기(초당 2.5장)에서도 결승 표시는 실제 시간만큼만 보이고 복기로 넘어간다. 안내 글이 없으면 빈 상자도 없다
func test_slow_device() -> void:
	var was_on := Real.on
	Real.on = true
	var r := _new_race(0, 0)
	check(not r.hud.hint_panel.visible, "첫 안내가 나오기 전에는 빈 상자가 보이지 않음")
	var done := [0]
	r.finished.connect(func(_res: Dictionary) -> void: done[0] += 1)
	r.state = "done"
	r._show_finish()
	var frames := 0
	while done[0] == 0 and frames < 100:
		r._process(0.4)
		frames += 1
	check(done[0] == 1 and absf(frames * 0.4 - FinishShow.STAY) < 0.9, "느린 기기에서도 약 %.1f초 뒤 복기로(%.1f초)" % [FinishShow.STAY, frames * 0.4])
	r.free()
	Real.on = was_on
