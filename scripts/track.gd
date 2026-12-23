class_name Track
extends RefCounted
## 트랙 모양(데이터만). 가운데 선을 STEP(m)마다 점으로 저장하고, 문제마다 구간을 만든다.
##
## 문제 한 개 구간(s는 출발선부터 가운데 선을 따라 잰 거리 m):
##   q_start  문제가 화면에 뜸 → 볼거리 구간(곡선·터널·고가도로·갈래길·입체 교차 중 하나) → 곧은 접근로
##   commit   코스 칸막이 시작(여기서 고른 코스가 확정, 칸막이 때문에 바꿀 수 없음)
##   fork     정답 터널 입구(커튼에 보기). 지나면 정답/오답 판정
##   fork_end 터널 끝 → merge_end 까지 네 코스가 다시 하나로 합쳐짐
## 판단 시간: q_start ~ commit 길이 ≥ 생각시간 × 최고 속도. 볼거리 구간이 더 길면 그만큼 더 생각할 수 있다.
## 길이 자기 위를 지나가면(입체 교차) 나중에 지나는 쪽을 자동으로 고가도로로 올린다.

const STEP := 2.0
const HALF_W := 24.0        # 도로 반폭(전체 48m, 코스 하나 12m = 차 3대 나란히) — 30대가 함께 달릴 수 있게
const LANE_W := 12.0
const LANES := 4
const COMMIT_LEN := 24.0
const FORK_LEN := 120.0
const MERGE_LEN := 40.0
const APPROACH := 90.0      # 칸막이 앞 곧은 길(커튼 보기를 미리 읽을 수 있게)
const START_LEN := 80.0
const FINISH_RUN := 70.0
const PAD_FIRST := 8.0
const PAD_GAP := 16.0
const DUNGEON_IN := 10.0     # 오답 터널 입구에서 던전 감속 시작까지
const DUNGEON_OUT := 8.0
const BRIDGE_H := 10.0      # 고가도로 높이(아래로 차가 지나갈 수 있게)
const RAMP := 110.0         # 오르막·내리막 길이(기울기 약 9%)
const CROSS_FLAT := 30.0    # 교차점 앞뒤 평평한 다리 길이
const ISLAND_MAX := 14.0    # 갈래길 가운데 섬 반폭
const ISLAND_RAMP := 60.0
## 출발 격자: 모든 차가 출발선(start_s) 뒤에 선다. 한 줄 6대, 줄 간격 8m(최대 30대 = 5줄)
const GRID_COLS := 6
const GRID_ROW := 8.0
const GRID_SIDE := 8.0
const GRID_FRONT := 5.0
const GRID_STAGGER := 2.0   # 홀수 칸은 2m 더 뒤(옆 차와 겹쳐 보이지 않게)

## 볼거리 구간 틀. 모두 들어간 방향 그대로 나온다(트랙이 한쪽으로 휘어 겹치지 않게).
## ["S", 길이] 직선, ["L"/"R", 각도, 반지름] 곡선, ["TUN", 길이] 산 터널,
## ["SPLIT", 길이] 좌우 갈래길, ["BRIDGE", 길이] 강 위 고가도로, ["HIGH", 길이] 땅 위 고가도로
const FEATURES := [
	{"name": "S자 곡선", "cmds": [["S", 40], ["L", 45, 90], ["S", 60], ["R", 90, 90], ["S", 60], ["L", 45, 90]]},
	{"name": "산 터널", "cmds": [["S", 40], ["R", 35, 120], ["S", 30], ["TUN", 180], ["S", 30], ["L", 35, 120]]},
	{"name": "입체 교차", "cmds": [["S", 140], ["L", 270, 60], ["S", 120], ["L", 90, 60]]},
	{"name": "좌우 갈래길", "cmds": [["S", 40], ["L", 30, 150], ["S", 20], ["SPLIT", 260], ["S", 20], ["R", 30, 150]]},
	{"name": "강 위 고가도로", "cmds": [["S", 40], ["R", 40, 110], ["S", 20], ["BRIDGE", 340], ["S", 20], ["L", 40, 110]]},
	{"name": "급커브", "cmds": [["S", 40], ["L", 100, 70], ["S", 50], ["R", 100, 70]]},
	# 여기부터 코스 1~4에서 쓰는 구간
	{"name": "지그재그", "cmds": [["S", 40], ["R", 60, 80], ["S", 50], ["L", 120, 80], ["S", 60], ["R", 60, 80]]},
	{"name": "거꾸로 급커브", "cmds": [["S", 40], ["R", 100, 70], ["S", 50], ["L", 100, 70]]},
	{"name": "물결 길", "cmds": [["S", 30], ["L", 35, 75], ["R", 70, 75], ["L", 70, 75], ["R", 70, 75], ["L", 35, 75]]},
	{"name": "거꾸로 입체 교차", "cmds": [["S", 140], ["R", 270, 60], ["S", 120], ["R", 90, 60]]},
	{"name": "긴 고가도로", "cmds": [["S", 40], ["L", 30, 150], ["S", 20], ["HIGH", 380], ["S", 20], ["R", 30, 150]]},
	{"name": "쌍둥이 터널", "cmds": [["S", 40], ["L", 30, 130], ["TUN", 130], ["S", 70], ["TUN", 130], ["R", 30, 130]]},
	{"name": "굽은 터널 길", "cmds": [["S", 40], ["R", 60, 100], ["S", 20], ["TUN", 160], ["S", 20], ["L", 60, 100]]},
	{"name": "큰 활 곡선", "cmds": [["S", 40], ["R", 55, 230], ["S", 40], ["L", 55, 230]]},
	{"name": "거꾸로 큰 활", "cmds": [["S", 40], ["L", 55, 230], ["S", 40], ["R", 55, 230]]},
	{"name": "긴 갈래길", "cmds": [["S", 40], ["R", 25, 180], ["S", 20], ["SPLIT", 340], ["S", 20], ["L", 25, 180]]},
]

## 코스 5종류: 문제마다 나오는 볼거리의 순서. 교사 콘솔(web/src/courses.js)도 같은 순서·이름을 쓴다(tests가 비교).
## 판단 시간(생각시간 × 최고 속도)은 어느 코스에서나 지키므로, 코스 난이도는 운전만 달라지고 문제의 공정함은 같다.
const COURSES := [
	{"name": "모둠 코스", "note": "곡선·터널·다리 골고루", "level": "보통", "feats": [0, 1, 2, 3, 4, 5]},
	{"name": "질주 코스", "note": "크고 완만한 곡선, 갈래길", "level": "쉬움", "feats": [13, 15, 14, 4, 3, 13]},
	{"name": "구불 코스", "note": "급커브와 지그재그", "level": "어려움", "feats": [6, 8, 7, 0, 5, 8]},
	{"name": "하늘 코스", "note": "고가도로와 입체 교차", "level": "보통", "feats": [10, 9, 4, 14, 2, 10]},
	{"name": "터널 코스", "note": "산속 터널이 이어지는 길", "level": "보통", "feats": [1, 11, 6, 12, 13, 11]},
]

var pts := PackedVector3Array()      # 가운데 선(y = 높이)
var dirs := PackedVector3Array()     # 진행 방향(수평)
var heights := PackedFloat32Array()
var sections: Array[Dictionary] = []
var tunnels: Array[Vector2] = []     # 산 터널 [시작 s, 끝 s]
var splits: Array[Vector2] = []
var bridges: Array[Dictionary] = []  # {"a","b","h","river": bool, "cross_s": 아래 길 s(교차일 때)}
var features: Array[String] = []     # 문제마다 고른 볼거리 이름
var course := 0
var start_s := 50.0
var finish_s := 0.0
var length := 0.0

var _pos := Vector3.ZERO
var _yaw := 0.0


static func build(problems: Array[Dictionary], top_speed: float, course_no: int = 0) -> Track:
	var t := Track.new()
	t.course = clampi(course_no, 0, COURSES.size() - 1)
	var feats: Array = COURSES[t.course]["feats"]
	t._emit_point()
	t._straight(START_LEN)
	for i in problems.size():
		var sec := {"index": i, "answer": int(problems[i]["answer"])}
		sec["q_start"] = t.length
		var feat: Dictionary = FEATURES[int(feats[i % feats.size()])]
		t.features.append(String(feat["name"]))
		for c in feat["cmds"]:
			t._cmd(c)
		var want: float = float(problems[i]["think"]) * top_speed
		var used: float = t.length - float(sec["q_start"])
		var fill := maxf(0.0, want - used - APPROACH)
		if fill > 0.0:
			# 남는 길이는 완만한 S자로 채운다(곧기만 한 길이 되지 않게)
			if fill > 160.0:
				var arc := 20.0
				var r := 140.0
				var arc_len := deg_to_rad(arc) * r
				var rest := fill - arc_len * 2.0
				t._arc(arc if i % 2 == 0 else -arc, r)
				t._straight(rest)
				t._arc(-arc if i % 2 == 0 else arc, r)
			else:
				t._straight(fill)
		t._straight(APPROACH)
		sec["commit"] = t.length
		t._straight(COMMIT_LEN)
		sec["fork"] = t.length
		t._straight(FORK_LEN)
		sec["fork_end"] = t.length
		t._straight(MERGE_LEN)
		sec["merge_end"] = t.length
		t.sections.append(sec)
	t._straight(40.0)
	t.finish_s = t.length
	t._straight(FINISH_RUN)
	t._find_crossings()
	t._apply_heights()
	return t


func _cmd(c: Array) -> void:
	match String(c[0]):
		"S":
			_straight(float(c[1]))
		"L":
			_arc(float(c[1]), float(c[2]))
		"R":
			_arc(-float(c[1]), float(c[2]))
		"TUN":
			var a := length
			_straight(float(c[1]))
			tunnels.append(Vector2(a, length))
		"SPLIT":
			var a := length
			_straight(float(c[1]))
			splits.append(Vector2(a, length))
		"BRIDGE":
			var a := length
			_straight(float(c[1]))
			bridges.append({"a": a, "b": length, "h": BRIDGE_H, "river": true, "cross_s": -1.0})
		"HIGH":
			var a := length
			_straight(float(c[1]))
			bridges.append({"a": a, "b": length, "h": BRIDGE_H, "river": false, "cross_s": -1.0})


func _emit_point() -> void:
	pts.append(_pos)
	dirs.append(Vector3(0, 0, -1).rotated(Vector3.UP, _yaw))


func _straight(len: float) -> void:
	var n := int(round(len / STEP))
	for i in n:
		_pos += Vector3(0, 0, -1).rotated(Vector3.UP, _yaw) * STEP
		length += STEP
		_emit_point()


## deg > 0 이면 왼쪽으로 굽는다
func _arc(deg: float, radius: float) -> void:
	var len := deg_to_rad(absf(deg)) * radius
	var n := maxi(1, int(round(len / STEP)))
	var dyaw := deg_to_rad(deg) / n
	for i in n:
		_yaw += dyaw * 0.5
		_pos += Vector3(0, 0, -1).rotated(Vector3.UP, _yaw) * STEP
		_yaw += dyaw * 0.5
		length += STEP
		_emit_point()


## 길이 자기 위를 지나는 곳을 찾아 나중 쪽을 다리로 올린다(40m 칸 격자로 빠르게 찾기)
func _find_crossings() -> void:
	var cell := 60.0  # near(56m)보다 커야 이웃 칸만 봐도 빠짐없이 찾는다
	var grid := {}
	for i in pts.size():
		var key := Vector2i(floori(pts[i].x / cell), floori(pts[i].z / cell))
		if not grid.has(key):
			grid[key] = []
		grid[key].append(i)
	var near := (2.0 * HALF_W + 8.0)
	var hits: Array[Vector3i] = []  # (아래 i, 위 j, 거리×100)
	for j in pts.size():
		var kj := Vector2i(floori(pts[j].x / cell), floori(pts[j].z / cell))
		for dx in range(-1, 2):
			for dz in range(-1, 2):
				var k := kj + Vector2i(dx, dz)
				if not grid.has(k):
					continue
				for i in grid[k]:
					if j - int(i) < int(150.0 / STEP):
						continue
					var dd := Vector2(pts[j].x - pts[i].x, pts[j].z - pts[i].z).length()
					if dd < near:
						hits.append(Vector3i(int(i), j, int(dd * 100.0)))
	# j가 가까운 것끼리 한 교차로 묶고, 가장 가까운 점을 교차점으로
	hits.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	var groups: Array = []
	for h in hits:
		if groups.is_empty() or h.y - (groups[-1] as Array)[-1].y > int(60.0 / STEP):
			groups.append([h])
		else:
			(groups[-1] as Array).append(h)
	for g in groups:
		var best: Vector3i = g[0]
		for h in g:
			if h.z < best.z:
				best = h
		var s_up := best.y * STEP
		bridges.append({"a": s_up - CROSS_FLAT - RAMP, "b": s_up + CROSS_FLAT + RAMP, "h": BRIDGE_H, "river": false, "cross_s": best.x * STEP, "up_s": s_up})


func height_at_s(s: float) -> float:
	var h := 0.0
	for b in bridges:
		var a: float = b["a"]
		var e: float = b["b"]
		if s <= a or s >= e:
			continue
		var k := clampf(minf(s - a, e - s) / RAMP, 0.0, 1.0)
		h = maxf(h, float(b["h"]) * k * k * (3.0 - 2.0 * k))
	return h


func _apply_heights() -> void:
	heights.resize(pts.size())
	for i in pts.size():
		var h := height_at_s(i * STEP)
		heights[i] = h
		pts[i].y = h


func count() -> int:
	return pts.size()


func idx_at(s: float) -> int:
	return clampi(int(s / STEP), 0, pts.size() - 2)


func point_at(s: float) -> Vector3:
	var i := idx_at(s)
	var f := clampf((s - i * STEP) / STEP, 0.0, 1.0)
	return pts[i].lerp(pts[i + 1], f)


func height(s: float) -> float:
	return point_at(s).y


## 오르막 기울기(높이/거리)
func slope(s: float) -> float:
	return (height(s + 2.0) - height(s - 2.0)) / 4.0


func dir_at(s: float) -> Vector3:
	var i := idx_at(s)
	var f := clampf((s - i * STEP) / STEP, 0.0, 1.0)
	return dirs[i].lerp(dirs[i + 1], f).normalized()


static func right_of(dir: Vector3) -> Vector3:
	return Vector3(-dir.z, 0.0, dir.x)


func yaw_at(s: float) -> float:
	var d := dir_at(s)
	return atan2(-d.x, -d.z)


func world(s: float, d: float) -> Vector3:
	return point_at(s) + right_of(dir_at(s)) * d


## 위치를 트랙 좌표(s, d)로. hint 근처만 찾는다(-1이면 전체). 입체 교차에서도 hint 덕분에 내 길을 놓치지 않는다.
func project(pos: Vector3, hint: int = -1) -> Dictionary:
	var lo := 0
	var hi := pts.size() - 1
	if hint >= 0:
		lo = maxi(0, hint - 12)
		hi = mini(pts.size() - 1, hint + 12)
	var best := lo
	var best_d := INF
	var flat := Vector2(pos.x, pos.z)
	for i in range(lo, hi + 1):
		var dd := flat.distance_squared_to(Vector2(pts[i].x, pts[i].z))
		if dd < best_d:
			best_d = dd
			best = i
	var i0 := clampi(best, 0, pts.size() - 2)
	var p3 := Vector3(pos.x, 0.0, pos.z)
	var along := (p3 - Vector3(pts[i0].x, 0, pts[i0].z)).dot(dirs[i0])
	if along < 0.0 and i0 > 0:
		i0 -= 1
		along = (p3 - Vector3(pts[i0].x, 0, pts[i0].z)).dot(dirs[i0])
	var s := i0 * STEP + clampf(along, 0.0, STEP)
	var c := point_at(s)
	var d := (p3 - Vector3(c.x, 0, c.z)).dot(right_of(dir_at(s)))
	return {"s": s, "d": d, "idx": i0}


func section_at(s: float) -> int:
	for i in sections.size():
		var sec := sections[i]
		if s >= float(sec["q_start"]) and s < float(sec["merge_end"]):
			return i
	return -1


func in_lanes(s: float) -> int:
	for i in sections.size():
		var sec := sections[i]
		if s >= float(sec["commit"]) and s < float(sec["fork_end"]):
			return i
	return -1


func in_tunnel(s: float) -> bool:
	for t in tunnels:
		if s >= t.x and s < t.y:
			return true
	return false


func in_fork_tunnel(s: float) -> bool:
	for sec in sections:
		if s >= float(sec["fork"]) and s < float(sec["fork_end"]):
			return true
	return false


## 갈래길 가운데 섬의 반폭(0이면 섬 없음)
func island_half(s: float) -> float:
	for sp in splits:
		if s > sp.x and s < sp.y:
			var k := clampf(minf(s - sp.x, sp.y - s) / ISLAND_RAMP, 0.0, 1.0)
			return ISLAND_MAX * k * k * (3.0 - 2.0 * k)
	return 0.0


## 그 자리 도로 반폭(갈래길에서는 섬만큼 넓어져 양쪽 길 폭이 그대로)
func half_width(s: float) -> float:
	return HALF_W + island_half(s)


## 출발 격자 칸 i의 (출발선 기준 s 차이(음수 = 뒤), d). 실제 참가 때도 들어온 순서대로 이 칸에 선다.
static func grid_slot(i: int) -> Vector2:
	var row := i / GRID_COLS
	var col := i % GRID_COLS
	return Vector2(-GRID_FRONT - row * GRID_ROW - (col % 2) * GRID_STAGGER, (col - (GRID_COLS - 1) * 0.5) * GRID_SIDE)


static func lane_of(d: float) -> int:
	return clampi(int(floor((d + HALF_W) / LANE_W)), 0, LANES - 1)


static func lane_center(lane: int) -> float:
	return -HALF_W + LANE_W * (lane + 0.5)


## 코스 칸 범위 [min, max] (lane >= 0)
static func bounds(lane: int) -> Vector2:
	if lane < 0:
		return Vector2(-HALF_W, HALF_W)
	return Vector2(-HALF_W + LANE_W * lane, -HALF_W + LANE_W * (lane + 1))


## 차가 있을 수 있는 d로 고친다(벽·갈래길 섬). 고쳤으면 true
func clamp_d(s: float, d: float, lane: int, margin: float) -> Vector2:
	var b := bounds(lane) if lane >= 0 else Vector2(-half_width(s), half_width(s))
	var nd := clampf(d, b.x + margin, b.y - margin)
	var isl := island_half(s)
	if lane < 0 and isl > 0.5 and absf(nd) < isl + margin:
		nd = (isl + margin) * (1.0 if nd >= 0.0 else -1.0)
	return Vector2(nd, 1.0 if absf(nd - d) > 0.0001 else 0.0)


func zone(sec_i: int, lane: int, s: float) -> String:
	if sec_i < 0 or lane < 0:
		return ""
	var sec := sections[sec_i]
	var f: float = sec["fork"]
	var fe: float = sec["fork_end"]
	if s < f or s >= fe:
		return ""
	return "pad" if lane == int(sec.get("answer", -1)) else ("dungeon" if s >= f + DUNGEON_IN and s < fe - DUNGEON_OUT else "")


func pad_positions(sec_i: int) -> Array[float]:
	var out: Array[float] = []
	var sec := sections[sec_i]
	var s: float = float(sec["fork"]) + PAD_FIRST
	while s < float(sec["fork_end"]) - 6.0:
		out.append(s)
		s += PAD_GAP
	return out


## 트랙 모양 검사(테스트용): 문제 구간·터널·갈래길이 다리 경사나 교차 아래와 겹치면 안 된다
func layout_problems() -> Array[String]:
	var out: Array[String] = []
	var busy: Array[Vector2] = []
	for sec in sections:
		busy.append(Vector2(float(sec["commit"]) - 20.0, float(sec["merge_end"])))
	for t in tunnels:
		busy.append(t)
	for sp in splits:
		busy.append(sp)
	for b in bridges:
		var range_ := Vector2(float(b["a"]), float(b["b"]))
		for z in busy:
			if range_.x < z.y and z.x < range_.y:
				out.append("다리 %s 가 다른 구간 %s 와 겹침" % [range_, z])
		if float(b["cross_s"]) >= 0.0:
			var cs: float = b["cross_s"]
			if height_at_s(cs) > 0.1:
				out.append("교차 아래 길(s=%.0f)도 높음" % cs)
			for z in busy:
				if cs > z.x - 40.0 and cs < z.y + 40.0:
					out.append("교차 아래 길(s=%.0f)이 구간 %s 근처" % [cs, z])
	return out
