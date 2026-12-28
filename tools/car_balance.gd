extends SceneTree
## 차 세 종류의 균형 재기: 코스 5종류를 운전 솜씨 세 가지로 달려 완주 기록을 견준다.
## 쓰는 법: godot --headless --path . -s res://tools/car_balance.gd
## 화면 없이 주행 규칙(벽·가속 발판·던전·부스트)만 돌린다. 규칙은 scripts/race_screen.gd의 _track_rules와 같다.

const DT := 1.0 / 60.0
## 반응이 늦은 정도(초), 꺾기 시작하는 어긋남(라디안), 드리프트를 쓰는지, 문제마다 정답인지, 몇 초마다 부딪히는지(0이면 안 부딪힘)
const PILOTS := [
	{"name": "능숙(모두 정답)", "delay": 0.1, "dead": 0.05, "drift": true, "wrong": [], "bump": 0.0},
	{"name": "보통(2문제 오답)", "delay": 0.2, "dead": 0.09, "drift": true, "wrong": [1, 4], "bump": 25.0},
	{"name": "서툶(4문제 오답)", "delay": 0.3, "dead": 0.14, "drift": false, "wrong": [0, 2, 3, 5], "bump": 12.0},
]


func _initialize() -> void:
	var ps := ProblemSet.from_file("res://data/problems_example.csv")
	for p in PILOTS:
		print("== ", p["name"])
		var sums := [0.0, 0.0, 0.0]
		for c in Track.COURSES.size():
			var t := Track.build(ps.items, Kart.FASTEST, c)
			var row: Array[float] = []
			for k in Look.TYPES.size():
				var x := average(t, k, p)
				row.append(x)
				sums[k] += x
			var best: float = row.min()
			print("%-8s %s   차이 %.1f초" % [Track.COURSES[c]["name"], " ".join(row.map(func(x: float) -> String: return "%6.1f" % x)), row.max() - best])
		print("평균     %s" % " ".join(sums.map(func(x: float) -> String: return "%6.1f" % (x / 5.0))))
	quit(0)


## 반응 빠르기를 조금씩 바꿔 세 번 달린 평균(한 번만 달리면 부스트를 켠 때에 따라 몇 초씩 출렁인다)
static func average(t: Track, kind: int, p: Dictionary) -> float:
	var sum := 0.0
	for v: float in [0.8, 1.0, 1.2]:
		var q := p.duplicate()
		q["delay"] = float(p["delay"]) * v
		q["dead"] = float(p["dead"]) * v
		sum += float(race(t, car(kind), q)["time"])
	return sum / 3.0


static func car(kind: int) -> Kart:
	var k := Kart.new()
	k.tune(kind)
	return k


## 한 판 달리기. 자판처럼 왼쪽·오른쪽·가운데 세 가지로만 꺾는다.
static func race(t: Track, k: Kart, p: Dictionary) -> Dictionary:
	k.place(t.world(t.start_s, 0.0), t.yaw_at(t.start_s))
	var proj := t.project(k.pos)
	var time := 0.0
	var lane := -1
	var lane_sec := -1
	var pads := {}
	var was := false
	var key := 0.0
	var wait := 0.0
	var walls := 0
	var supers := 0
	var missed := 0      # 고르려던 코스가 아닌 곳으로 들어간 횟수(운전 실수)
	var next_bump := float(p["bump"])
	while time < 400.0:
		var s: float = proj["s"]
		if s >= t.finish_s:
			break
		# 갈 곳: 문제를 읽은 뒤 고른 코스 가운데로
		var target := 0.0
		var si := t.section_at(s)
		if si >= 0 and s > float(t.sections[si]["commit"]) - 80.0 and s < float(t.sections[si]["fork_end"]):
			var ans: int = t.sections[si]["answer"]
			target = Track.lane_center((ans + 1) % 4 if (p["wrong"] as Array).has(si) else ans)
		var isl := maxf(t.island_half(s + 12.0), t.island_half(s + 40.0))
		if isl > 0.0:
			target = isl + Track.HALF_W * 0.5
		var to := t.world(s + 16.0, target) - k.pos
		var diff := -wrapf(atan2(-to.x, -to.z) - k.yaw, -PI, PI)
		wait -= DT
		if wait <= 0.0:
			var want := key
			if absf(diff) > float(p["dead"]):
				want = signf(diff)
			elif absf(diff) < float(p["dead"]) * 0.3 or signf(diff) != key:
				want = 0.0
			if want != key:
				key = want
				wait = float(p["delay"])
		if k.gauge_full() and t.in_lanes(s) < 0 and k.start_super():
			supers += 1
		k.events.clear()
		k.step(DT, key, false, bool(p["drift"]) and absf(diff) > float(p["dead"]))
		time += DT
		if float(p["bump"]) > 0.0 and time > next_bump:
			next_bump += float(p["bump"])
			k.bump(Vector3.ZERO, 0.7)
		if key == 0.0 and not k.drifting:
			k.yaw += wrapf(t.yaw_at(s) - k.yaw, -PI, PI) * clampf(DT * 1.5, 0.0, 1.0)  # 조향 도우미
		proj = t.project(k.pos, int(proj["idx"]))
		s = proj["s"]
		var d: float = proj["d"]
		var inl := t.in_lanes(s)
		if inl >= 0 and lane_sec != inl:
			lane_sec = inl
			lane = Track.lane_of(d)
			missed += int(absf(Track.lane_center(lane) - target) > 0.1)
		elif inl < 0:
			lane = -1
			lane_sec = -1
		var dun := t.zone(lane_sec, lane, s) == "dungeon"
		var fix := t.clamp_d(s, d, lane, RaceScreen.DUNGEON_MARGIN if dun else 0.85)
		if fix.y > 0.5:
			k.pos = t.point_at(s) + Track.right_of(t.dir_at(s)) * fix.x
			k.hit_wall(t.yaw_at(s))
			walls += int(k.events.has("wall"))
		if lane_sec >= 0 and lane == int(t.sections[lane_sec]["answer"]):
			for ps in t.pad_positions(lane_sec):
				var id := "%d:%d" % [lane_sec, int(ps)]
				if not pads.has(id) and s >= ps and s <= ps + 4.0:
					pads[id] = true
					k.boost()
		if dun and not was:
			k.drifting = false
			k.super_t = 0.0
			k.speed = minf(k.speed, Kart.TOP * 0.6)
		was = dun
		k.in_dungeon = dun
	return {"time": time, "walls": walls, "supers": supers, "missed": missed}
