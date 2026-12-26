class_name TrackView
extends Node3D
## Track 데이터를 보고 3D 트랙을 만든다. 100m 조각마다 MeshInstance3D를 나눠 화면 밖은 그리지 않는다.
## 고가도로(다리 바닥·기둥·강), 산 터널(지붕·입구·산), 갈래길(가운데 섬)도 여기서 만든다.

const CHUNK := 50
const GROUND_CELL := 60.0   # 시험판 바닥 한 칸(m)
const CURB_W := 1.2
const WALL_H := 1.0
const RAIL_H := 1.2          # 다리 난간
const WALL_T := 0.6
const GRASS_W := 34.0
const FORK_H := 5.0          # 정답 터널 높이
const MTN_H := 7.0           # 산 터널 높이
const DIVIDER_T := 0.4
const TORCH_GAP := 12.0      # 던전 횃불 간격
const TORCH_Y := 3.2
const MINE_GAP := 16.0       # 갱도 지지대 간격
const STRIPE_LEN := 6
const DECK_T := 1.2          # 다리 바닥 두께

var track: Track
var scenery: Scenery
var dungeon: Dungeon
var problems: Array[Dictionary]
var shadows := ShadowKit.Batch.new()


func setup(t: Track, probs: Array[Dictionary]) -> void:
	track = t
	problems = probs
	_build_ground()
	_build_road()
	_build_lanes()
	_build_bridges()
	_build_tunnel_portals()
	_build_scenery()
	_build_start_finish()
	_build_wall_shadows()
	shadows.build(self, "Track")
	scenery = Scenery.new()
	add_child(scenery)
	scenery.setup(t)
	dungeon = Dungeon.new()
	add_child(dungeon)
	dungeon.setup(t)


func _w(i: int, d: float, y: float = 0.0) -> Vector3:
	var r := Track.right_of(track.dirs[i])
	return track.pts[i] + r * d + Vector3(0, y, 0)


func _ws(s: float, d: float, y: float = 0.0) -> Vector3:
	return track.world(s, d) + Vector3(0, y, 0)


func _add(mesh: ArrayMesh, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.name = name_
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Real.on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _build_ground() -> void:
	var st := MeshKit.begin()
	var c := track.pts[track.count() / 2]
	c.y = 0.0
	var e := 4000.0
	if Real.on:
		# 8km짜리 사각형 하나로 깔면 깊이 계산이 어긋나 8cm 위의 도로가 잔디에 덮이는 순간이 있다.
		# 코스 둘레는 잘게, 멀어질수록 크게 나눈 바둑판으로 깐다.
		var box := AABB(track.pts[0], Vector3.ZERO)
		for p in track.pts:
			box = box.expand(p)
		var xs := ground_lines(box.position.x, box.end.x, e)
		var zs := ground_lines(box.position.z, box.end.z, e)
		for i in xs.size() - 1:
			for j in zs.size() - 1:
				MeshKit.quad(st, Vector3(xs[i], -0.08, zs[j]), Vector3(xs[i + 1], -0.08, zs[j]), Vector3(xs[i + 1], -0.08, zs[j + 1]), Vector3(xs[i], -0.08, zs[j + 1]), Pal.GROUND_FAR)
	else:
		MeshKit.quad(st, c + Vector3(-e, -0.08, -e), c + Vector3(e, -0.08, -e), c + Vector3(e, -0.08, e), c + Vector3(-e, -0.08, e), Pal.GROUND_FAR)
	_add(MeshKit.finish(st), "Ground")


## 바닥 바둑판의 금: from~to는 GROUND_CELL 간격, 그 바깥은 두 배씩 넓어지며 far까지
static func ground_lines(from: float, to: float, far: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var cells := maxi(1, ceili((to - from) / GROUND_CELL))
	for i in cells + 1:
		out.append(from + i * GROUND_CELL)
	var gap := GROUND_CELL
	var reach := 0.0
	while reach < far:
		reach += gap
		gap *= 2.0
		out.insert(0, from - reach)
		out.append(from + cells * GROUND_CELL + reach)
	return out


func _build_road() -> void:
	var n := track.count()
	var start := 0
	var chunk_no := 0
	while start < n - 1:
		var end := mini(start + CHUNK, n - 1)
		var st := MeshKit.begin()
		var grass_y := -0.02 - 0.004 * (chunk_no % 4)  # 겹치는 잔디끼리 깜빡이지 않게 높이를 조금씩 다르게
		for i in range(start, end):
			_road_piece(st, i, grass_y)
		_add(MeshKit.finish(st), "Road%d" % start)
		start = end
		chunk_no += 1


func _road_piece(st: SurfaceTool, i: int, grass_y: float) -> void:
	var j := i + 1
	var si := i * Track.STEP
	var sj := j * Track.STEP
	var band := (i / STRIPE_LEN) % 2 == 0
	var hw_i := track.half_width(si)
	var hw_j := track.half_width(sj)
	var isl_i := track.island_half(si)
	var isl_j := track.island_half(sj)
	var road_col := Pal.ROAD if band else Pal.ROAD_DARK
	var fork_tun := track.in_fork_tunnel(si)
	var mtn_tun := track.in_tunnel(si)
	var high := track.heights[i] > 0.3 or track.heights[j] > 0.3
	# 도로(갈래길이면 섬 양쪽 두 길)
	if isl_i > 0.05 or isl_j > 0.05:
		MeshKit.quad(st, _w(i, -hw_i), _w(i, -isl_i), _w(j, -isl_j), _w(j, -hw_j), road_col)
		MeshKit.quad(st, _w(i, isl_i), _w(i, hw_i), _w(j, hw_j), _w(j, isl_j), road_col)
		if isl_i > 0.8 and isl_j > 0.8:
			# 섬: 연석 벽 + 잔디 윗면
			for side in [-1.0, 1.0]:
				var a: float = side * isl_i
				var b: float = side * isl_j
				MeshKit.quad(st, _w(i, a), _w(i, a, 0.4), _w(j, b, 0.4), _w(j, b), Pal.CURB_RED if band else Pal.CURB_WHITE)
			MeshKit.quad(st, _w(i, -isl_i, 0.4), _w(i, isl_i, 0.4), _w(j, isl_j, 0.4), _w(j, -isl_j, 0.4), Pal.GRASS_A)
	else:
		MeshKit.quad(st, _w(i, -hw_i), _w(i, hw_i), _w(j, hw_j), _w(j, -hw_j), road_col)
		if i % 4 < 2 and track.in_lanes(si) < 0:
			MeshKit.quad(st, _w(i, -0.15, 0.01), _w(i, 0.15, 0.01), _w(j, 0.15, 0.01), _w(j, -0.15, 0.01), Pal.LINE_WHITE)
	# 양쪽: 연석, 벽(터널 안은 높다), 잔디 띠
	var h := WALL_H
	if fork_tun:
		h = FORK_H
	elif mtn_tun:
		h = MTN_H
	elif high:
		h = RAIL_H
	for side in [-1.0, 1.0]:
		var d0i: float = side * hw_i
		var d0j: float = side * hw_j
		var d1i: float = side * (hw_i + CURB_W)
		var d1j: float = side * (hw_j + CURB_W)
		var d2i: float = side * (hw_i + CURB_W + WALL_T)
		var d2j: float = side * (hw_j + CURB_W + WALL_T)
		MeshKit.quad(st, _w(i, d0i, 0.01), _w(i, d1i, 0.01), _w(j, d1j, 0.01), _w(j, d0j, 0.01), Pal.CURB_RED if band else Pal.CURB_WHITE)
		var inner := Pal.WALL_SIDE if side > 0 else Pal.WALL_TOP
		if fork_tun:
			inner = Pal.TUNNEL_STRIPE if i % 8 == 0 else Pal.TUNNEL_WALL
		elif mtn_tun:
			inner = Pal.GOLD if i % 10 == 0 else Pal.LINE  # 터널 등
		# 다리 위 난간은 가로대와 기둥만(아래 땅·강이 보여 높이를 느끼게)
		var low := 0.8 if (high and not fork_tun and not mtn_tun) else 0.0
		MeshKit.quad(st, _w(i, d1i, low), _w(i, d1i, h), _w(j, d1j, h), _w(j, d1j, low), inner)
		MeshKit.quad(st, _w(i, d1i, h), _w(i, d2i, h), _w(j, d2j, h), _w(j, d1j, h), Pal.WALL_TOP)
		MeshKit.quad(st, _w(i, d2i, low), _w(i, d2i, h), _w(j, d2j, h), _w(j, d2j, low), Pal.WALL_SIDE if side < 0 else Pal.LINE)
		if low > 0.0:
			MeshKit.quad(st, _w(i, d0i, 0.01), _w(i, d2i, 0.01), _w(j, d2j, 0.01), _w(j, d0j, 0.01), Pal.CURB_RED if band else Pal.CURB_WHITE)
			if i % 3 == 0:
				var mid_d: float = (d1i + d2i) * 0.5
				MeshKit.box(st, Transform3D(Basis(Vector3.UP, track.yaw_at(si)), _w(i, mid_d, low * 0.5)), Vector3(0.3, low, 0.3), Pal.WALL_TOP, Pal.WALL_SIDE, Pal.LINE)
		if high:
			# 다리 옆면(바닥 두께)
			MeshKit.quad(st, _w(i, d2i, -DECK_T), _w(i, d2i), _w(j, d2j), _w(j, d2j, -DECK_T), Pal.WALL_SIDE if side < 0 else Pal.LINE)
		else:
			var d3i: float = side * (hw_i + CURB_W + WALL_T + GRASS_W)
			var d3j: float = side * (hw_j + CURB_W + WALL_T + GRASS_W)
			MeshKit.quad(st, _w(i, d2i, grass_y), _w(i, d3i, grass_y), _w(j, d3j, grass_y), _w(j, d2j, grass_y), Pal.GRASS_A if band else Pal.GRASS_B)
		if mtn_tun:
			# 산: 터널 벽 위에서 바깥으로 내려가는 비탈
			var outer_i: float = side * (hw_i + 30.0)
			var outer_j: float = side * (hw_j + 30.0)
			MeshKit.quad(st, _w(i, d2i, h), _w(i, outer_i, grass_y), _w(j, outer_j, grass_y), _w(j, d2j, h), Pal.TREE_LIGHT if side < 0 else Pal.TREE_DARK)
	var wall_out := hw_i + CURB_W + WALL_T
	var wall_out_j := hw_j + CURB_W + WALL_T
	if high:
		MeshKit.quad(st, _w(i, -wall_out, -DECK_T), _w(i, wall_out, -DECK_T), _w(j, wall_out_j, -DECK_T), _w(j, -wall_out_j, -DECK_T), Pal.PANEL_LIGHT)
	if fork_tun:
		MeshKit.quad(st, _w(i, -wall_out, FORK_H), _w(i, wall_out, FORK_H), _w(j, wall_out_j, FORK_H), _w(j, -wall_out_j, FORK_H), Pal.TUNNEL_ROOF)
	elif mtn_tun:
		MeshKit.quad(st, _w(i, -wall_out, MTN_H), _w(i, wall_out, MTN_H), _w(j, wall_out_j, MTN_H), _w(j, -wall_out_j, MTN_H), Pal.PANEL)


func _build_lanes() -> void:
	for si in track.sections.size():
		var sec := track.sections[si]
		var st := MeshKit.begin()
		var commit: float = sec["commit"]
		var fork: float = sec["fork"]
		var fork_end: float = sec["fork_end"]
		var ans: int = sec["answer"]
		for k in range(1, Track.LANES):
			var d := -Track.HALF_W + Track.LANE_W * k
			var s := commit
			while s < fork_end - 0.01:
				var s2 := minf(s + Track.STEP, fork_end)
				var h := WALL_H if s < fork else FORK_H
				var col := Pal.TUNNEL_WALL if s >= fork else Pal.WALL_SIDE
				if s >= fork and int(s / Track.STEP) % 8 == 0:
					col = Pal.TUNNEL_STRIPE
				for side in [-1.0, 1.0]:
					var dd: float = d + side * DIVIDER_T * 0.5
					MeshKit.quad(st, _ws(s, dd), _ws(s, dd, h), _ws(s2, dd, h), _ws(s2, dd), col)
				MeshKit.quad(st, _ws(s, d - 0.2, h), _ws(s, d + 0.2, h), _ws(s2, d + 0.2, h), _ws(s2, d - 0.2, h), Pal.WALL_TOP)
				s = s2
			MeshKit.quad(st, _ws(commit, d - 0.3), _ws(commit, d + 0.3), _ws(commit, d + 0.3, WALL_H + 0.1), _ws(commit, d - 0.3, WALL_H + 0.1), Pal.GOLD)
		for lane in Track.LANES:
			var b := Track.bounds(lane)
			MeshKit.quad(st, _ws(commit, b.x + 0.5, 0.015), _ws(commit, b.y - 0.5, 0.015), _ws(fork, b.y - 0.5, 0.015), _ws(fork, b.x + 0.5, 0.015), Pal.LANES[lane])
		var hw := Track.HALF_W + CURB_W
		MeshKit.quad(st, _ws(fork, -hw, FORK_H), _ws(fork, hw, FORK_H), _ws(fork, hw, FORK_H + 2.8), _ws(fork, -hw, FORK_H + 2.8), Pal.PANEL)
		for lane in Track.LANES:
			var b := Track.bounds(lane)
			MeshKit.quad(st, _ws(fork, b.x + 0.25), _ws(fork, b.y - 0.25), _ws(fork, b.y - 0.25, FORK_H), _ws(fork, b.x + 0.25, FORK_H), Pal.LANES[lane])
		# 가속 발판(정답 코스)
		var pb := Track.bounds(ans)
		for ps in track.pad_positions(si):
			var l0 := pb.x + 1.4
			var l1 := pb.y - 1.4
			var mid := (l0 + l1) * 0.5
			MeshKit.quad(st, _ws(ps, l0, 0.03), _ws(ps, l1, 0.03), _ws(ps + 4.0, l1, 0.03), _ws(ps + 4.0, l0, 0.03), Pal.PAD)
			for off in [0.6, 2.2]:
				var tip: float = ps + off + 1.4
				MeshKit.tri(st, _ws(ps + off, l0 + 0.3, 0.04), _ws(tip, mid, 0.04), _ws(ps + off + 0.5, l0 + 0.3, 0.04), Pal.PAD_ARROW)
				MeshKit.tri(st, _ws(ps + off, l1 - 0.3, 0.04), _ws(ps + off + 0.5, l1 - 0.3, 0.04), _ws(tip, mid, 0.04), Pal.PAD_ARROW)
				MeshKit.tri(st, _ws(tip, mid, 0.04), _ws(ps + off + 0.5, l0 + 0.3, 0.04), _ws(tip + 0.5, mid, 0.04), Pal.PAD_ARROW)
				MeshKit.tri(st, _ws(tip, mid, 0.04), _ws(tip + 0.5, mid, 0.04), _ws(ps + off + 0.5, l1 - 0.3, 0.04), Pal.PAD_ARROW)
		# 오답 코스 던전: 횃불(막대 + 불꽃 3겹 + 벽에 비친 빛 고리 2겹, 모두 팔레트 색)
		for lane in Track.LANES:
			if lane == ans:
				continue
			var b := Track.bounds(lane)
			for t in ShadowKit.torches(track, si, lane):  # 돌벽 앞면(0.42m)보다 앞
				_torch(st, t.x, t.y, t.z)
			# 갱도 나무 지지대(기둥 둘 + 들보 + 버팀목): 코스를 가로지르는 문틀
			var s := fork + Track.DUNGEON_IN + 2.0
			while s < fork_end - Track.DUNGEON_OUT - 2.0:
				_mine_frame(st, s, b)
				s += MINE_GAP
		_add(MeshKit.finish(st), "Lanes%d" % si)
		_add_labels(si)


## 벽에 붙은 횃불. side -1이면 코스 왼쪽 벽
func _torch(st: SurfaceTool, s: float, d: float, side: float) -> void:
	var basis := Basis(Vector3.UP, track.yaw_at(s))
	var inward := -side
	# 빛 고리(벽면에 붙은 납작한 상자 두 겹)
	MeshKit.box(st, Transform3D(basis, _ws(s, d + inward * 0.02, TORCH_Y + 0.5)), Vector3(0.06, 2.2, 2.2), Pal.TORCH_RING_OUT, Pal.TORCH_RING_OUT, Pal.TORCH_RING_OUT)
	MeshKit.box(st, Transform3D(basis, _ws(s, d + inward * 0.06, TORCH_Y + 0.5)), Vector3(0.06, 1.3, 1.3), Pal.TORCH_RING_IN, Pal.TORCH_RING_IN, Pal.TORCH_RING_IN)
	# 막대와 불꽃
	MeshKit.box(st, Transform3D(basis, _ws(s, d + inward * 0.3, TORCH_Y)), Vector3(0.22, 0.9, 0.22), Pal.TORCH_STICK, Pal.TORCH_STICK, Pal.BG)
	MeshKit.box(st, Transform3D(basis, _ws(s, d + inward * 0.3, TORCH_Y + 0.65)), Vector3(0.5, 0.5, 0.5), Pal.FLAME_OUT, Pal.FLAME_OUT, Pal.FLAME_OUT)
	MeshKit.box(st, Transform3D(basis, _ws(s, d + inward * 0.3, TORCH_Y + 0.8)), Vector3(0.34, 0.5, 0.34), Pal.FLAME_MID, Pal.FLAME_MID, Pal.FLAME_MID)
	MeshKit.box(st, Transform3D(basis, _ws(s, d + inward * 0.3, TORCH_Y + 0.95)), Vector3(0.16, 0.4, 0.16), Pal.FLAME_IN, Pal.FLAME_IN, Pal.FLAME_IN)


## 갱도 나무 지지대: 코스 양쪽 벽 앞 기둥 + 천장 아래 들보 + 모서리 버팀목
func _mine_frame(st: SurfaceTool, s: float, b: Vector2) -> void:
	var basis := Basis(Vector3.UP, track.yaw_at(s))
	var top := FORK_H - 0.35
	for d in [b.x + 0.8, b.y - 0.8]:
		MeshKit.box(st, Transform3D(basis, _ws(s, d, top * 0.5)), Vector3(0.5, top, 0.5), Pal.WOOD_TOP, Pal.WOOD_SIDE, Pal.TORCH_STICK)
	var mid := (b.x + b.y) * 0.5
	MeshKit.box(st, Transform3D(basis, _ws(s, mid, top + 0.15)), Vector3(b.y - b.x - 1.0, 0.5, 0.6), Pal.WOOD_TOP, Pal.WOOD_SIDE, Pal.TORCH_STICK, true)
	for side in [-1.0, 1.0]:
		var d: float = (b.x + 1.6) if side < 0.0 else (b.y - 1.6)
		var brace := Transform3D(basis * Basis(Vector3(0, 0, 1), side * deg_to_rad(45.0)), _ws(s, d, top - 0.7))
		MeshKit.box(st, brace, Vector3(0.3, 1.8, 0.3), Pal.WOOD_TOP, Pal.WOOD_SIDE, Pal.TORCH_STICK, true)


## 다리 기둥과 강
func _build_bridges() -> void:
	var st := MeshKit.begin()
	for b in track.bridges:
		var a: float = b["a"]
		var e: float = b["b"]
		var s := a
		while s < e:
			var h := track.height(s)
			if h > 3.0:
				for d in [-Track.HALF_W + 3.0, Track.HALF_W - 3.0]:
					var p := _ws(s, d)
					if _clear_of_other_road(p, s, Track.HALF_W + 4.0):
						var top := h - DECK_T
						var pillar := Transform3D(Basis(Vector3.UP, track.yaw_at(s)), Vector3(p.x, top * 0.5, p.z))
						MeshKit.box(st, pillar, Vector3(2.0, top, 2.0), Pal.WALL_TOP, Pal.WALL_SIDE, Pal.LINE)
						shadows.box(pillar, Vector3(2.0, top, 2.0), ShadowKit.sun_lean())
			s += 24.0
		if bool(b["river"]):
			var mid := (a + e) * 0.5
			var dir := track.dir_at(mid)
			var right := Track.right_of(dir)
			var c := track.point_at(mid)
			c.y = -0.05
			var half_len := 220.0
			var half_w := 22.0
			MeshKit.quad(st, c - right * half_len - dir * half_w, c + right * half_len - dir * half_w, c + right * half_len + dir * half_w, c - right * half_len + dir * half_w, Pal.WATER_TOP)
			for k in 2:
				var off := (half_w + 3.0) * (1.0 if k == 0 else -1.0)
				MeshKit.quad(st, c - right * half_len + dir * off + Vector3(0, 0.01, 0), c + right * half_len + dir * off + Vector3(0, 0.01, 0), c + right * half_len + dir * (off * 0.88) + Vector3(0, 0.01, 0), c - right * half_len + dir * (off * 0.88) + Vector3(0, 0.01, 0), Pal.SAND)
	_add(MeshKit.finish(st), "Bridges")


## 산 터널 입구(양쪽 끝 돌 벽, 가운데는 뚫림)
func _build_tunnel_portals() -> void:
	var st := MeshKit.begin()
	for t in track.tunnels:
		for s in [t.x, t.y]:
			var hw := Track.HALF_W + CURB_W + WALL_T
			var top := MTN_H + 6.0
			MeshKit.quad(st, _ws(s, -hw - 26.0), _ws(s, -hw), _ws(s, -hw, top), _ws(s, -hw - 26.0, top), Pal.PANEL_LIGHT)
			MeshKit.quad(st, _ws(s, hw), _ws(s, hw + 26.0), _ws(s, hw + 26.0, top), _ws(s, hw, top), Pal.PANEL_LIGHT)
			MeshKit.quad(st, _ws(s, -hw, MTN_H), _ws(s, hw, MTN_H), _ws(s, hw, top), _ws(s, -hw, top), Pal.LINE)
			# 입구 테두리(노랑)
			MeshKit.quad(st, _ws(s - 0.05, -hw, MTN_H - 0.6), _ws(s - 0.05, hw, MTN_H - 0.6), _ws(s - 0.05, hw, MTN_H), _ws(s - 0.05, -hw, MTN_H), Pal.GOLD)
		# 터널 위 산 꼭대기
		var mid: float = (t.x + t.y) * 0.5
		var p := track.point_at(mid)
		MeshKit.cone(st, Vector3(p.x, MTN_H - 1.0, p.z), (t.y - t.x) * 0.45, 26.0, 7, Pal.TREE_LIGHT, Pal.TREE_DARK)
	_add(MeshKit.finish(st), "Portals")


func _label(text: String, size: int, col: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = Ui.font()
	l.font_size = size
	l.pixel_size = 0.06
	l.modulate = col
	l.outline_modulate = Pal.BG
	l.outline_size = 8
	l.shaded = false
	l.double_sided = true
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return l


func _add_labels(si: int) -> void:
	var sec := track.sections[si]
	var fork: float = sec["fork"]
	var item := problems[si]
	var face_yaw := track.yaw_at(fork)
	for lane in Track.LANES:
		var text := "%s\n%s" % [Pal.LANE_LETTERS[lane], String(item["options"][lane])]
		var l := _label(text, 24, Pal.TEXT)
		l.position = _ws(fork - 0.05, Track.lane_center(lane), 2.7)
		l.rotation = Vector3(0, face_yaw, 0)
		l.width = 120.0
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		add_child(l)
	var head := _label("문제 %d" % (si + 1), 24, Pal.GOLD)
	head.position = _ws(fork - 0.05, 0.0, FORK_H + 1.4)
	head.rotation = Vector3(0, face_yaw, 0)
	add_child(head)


func _build_start_finish() -> void:
	var st := MeshKit.begin()
	for k in 2:
		var s := track.start_s + 3.0 if k == 0 else track.finish_s
		var cells := 16
		for r in 2:
			for c in cells:
				var d0 := -Track.HALF_W + 2.0 * Track.HALF_W * c / cells
				var d1 := -Track.HALF_W + 2.0 * Track.HALF_W * (c + 1) / cells
				var col := Pal.TEXT if (r + c) % 2 == 0 else Pal.BG
				MeshKit.quad(st, _ws(s + r, d0, 0.02), _ws(s + r, d1, 0.02), _ws(s + r + 1, d1, 0.02), _ws(s + r + 1, d0, 0.02), col)
		for side in [-1.0, 1.0]:
			var d: float = side * (Track.HALF_W + 1.0)
			var post := Transform3D(Basis(Vector3.UP, track.yaw_at(s)), _ws(s, d, 3.5))
			MeshKit.box(st, post, Vector3(0.8, 7.0, 0.8), Pal.WALL_TOP, Pal.WALL_SIDE, Pal.LINE)
			shadows.box(post, Vector3(0.8, 7.0, 0.8), ShadowKit.sun_lean())
		var gate := Transform3D(Basis(Vector3.UP, track.yaw_at(s)), _ws(s, 0.0, 7.4))
		var gate_size := Vector3(2.0 * Track.HALF_W + 2.8, 1.6, 0.6)
		MeshKit.box(st, gate, gate_size, Pal.GOLD, Pal.GOLD, Pal.CURB_RED)
		shadows.box(gate, gate_size, ShadowKit.sun_lean())
		var l := _label("출발" if k == 0 else "결승", 24, Pal.TEXT if Real.on else Pal.BG)
		l.outline_size = 0
		l.position = _ws(s - 0.4, 0.0, 7.4)
		l.rotation = Vector3(0, track.yaw_at(s), 0)
		add_child(l)
	# 출발 격자 칸(모든 차가 출발선 뒤 이 칸에 선다)
	for i in Track.GRID_COLS * 5:
		var g := Track.grid_slot(i)
		var gs := track.start_s + g.x
		MeshKit.quad(st, _ws(gs + 1.8, g.y - 1.6, 0.02), _ws(gs + 1.8, g.y + 1.6, 0.02), _ws(gs + 2.2, g.y + 1.6, 0.02), _ws(gs + 2.2, g.y - 1.6, 0.02), Pal.LINE_WHITE)
		for e in [-1.6, 1.2]:
			MeshKit.quad(st, _ws(gs - 0.6, g.y + e, 0.02), _ws(gs - 0.6, g.y + e + 0.4, 0.02), _ws(gs + 2.2, g.y + e + 0.4, 0.02), _ws(gs + 2.2, g.y + e, 0.02), Pal.LINE_WHITE)
	_add(MeshKit.finish(st), "StartFinish")


## 길가 벽·코스 칸막이·다리 바닥의 해 그림자(터널 안쪽은 해가 들지 않아 뺀다)
func _build_wall_shadows() -> void:
	var lean := ShadowKit.sun_lean()
	for i in track.count() - 1:
		var j := i + 1
		var s := i * Track.STEP
		var hi := track.half_width(s) + CURB_W
		var hj := track.half_width(j * Track.STEP) + CURB_W
		if minf(track.heights[i], track.heights[j]) > 0.3:
			var a := hi + WALL_T
			var b := hj + WALL_T
			shadows.quad(_w(i, -a), _w(i, a), _w(j, b), _w(j, -b), lean)
			continue
		if track.in_tunnel(s) or track.heights[i] > 0.05 or track.heights[j] > 0.05:
			continue
		var tun := track.in_fork_tunnel(s)
		for side: float in [-1.0, 1.0]:
			var out := Track.right_of(track.dirs[i]) * side
			if tun and out.x * lean.x + out.z * lean.y < 0.0:
				continue  # 터널 벽은 바깥으로 지는 쪽만
			var h := FORK_H if tun else WALL_H
			shadows.quad(_w(i, side * hi), _w(j, side * hj), _w(j, side * hj, h), _w(i, side * hi, h), lean)
			shadows.quad(_w(i, side * hi, h), _w(j, side * hj, h), _w(j, side * (hj + WALL_T), h), _w(i, side * (hi + WALL_T), h), lean)
	for sec in track.sections:
		for k in range(1, Track.LANES):
			var d := -Track.HALF_W + Track.LANE_W * k
			var s: float = sec["commit"]
			var fork: float = sec["fork"]
			while s < fork - 0.01:
				var e := minf(s + Track.STEP, fork)
				shadows.quad(_ws(s, d), _ws(e, d), _ws(e, d, WALL_H), _ws(s, d, WALL_H), lean)
				s = e


## 먼 산(코드). 나무·소품은 Scenery(Kenney 모델)가 놓는다.
func _build_scenery() -> void:
	if Real.on and Land.now != Land.CITY and Land.now != Land.DESERT:
		return  # 먼 산은 하늘 그림에 있다
	Land.raw = true  # 먼 풍경은 테마마다 색을 직접 고른다
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ms := MeshKit.begin()
	var center := track.pts[track.count() / 2]
	center.y = 0.0
	var far := 0.0
	for p in track.pts:
		far = maxf(far, Vector2(p.x - center.x, p.z - center.z).length())
	for k in 16:
		var a := TAU * k / 16 + rng.randf_range(-0.1, 0.1)
		var r := far + rng.randf_range(700.0, 1000.0)
		var base := center + Vector3(cos(a) * r, -1.0, sin(a) * r)
		var rad := rng.randf_range(260.0, 400.0)
		var h := rng.randf_range(180.0, 320.0)
		match Land.now:
			Land.DESERT:
				_mesa(ms, base, rad, h * 0.5)
			Land.CITY:
				_skyline(ms, base, rad, h * 0.75, rng)
			Land.SNOW:
				MeshKit.cone(ms, base, rad, h, 7, Pal.WALL_SIDE, Pal.LINE)
				MeshKit.cone(ms, base + Vector3(0, h * 0.4, 0), rad * 0.6, h * 0.6, 7, Pal.TEXT, Pal.WALL_TOP)
			_:
				MeshKit.cone(ms, base, rad, h, 7, Pal.MOUNTAIN, Pal.TUNNEL_WALL)
				MeshKit.cone(ms, base + Vector3(0, h * 0.72, 0), rad * 0.28, h * 0.28, 7, Pal.MOUNTAIN_SNOW, Pal.WALL_SIDE)
	Land.raw = false
	_add(MeshKit.finish(ms), "Mountains")


## 꼭대기가 평평한 사막 바위산
func _mesa(st: SurfaceTool, base: Vector3, r: float, h: float) -> void:
	for lv in 2:
		var y0 := h * 0.55 * lv
		var y1 := h * (0.55 if lv == 0 else 1.0)
		var r0 := r * (0.8 if lv == 0 else 0.42)
		var r1 := r * (0.5 if lv == 0 else 0.36)
		for i in 9:
			var a0 := TAU * i / 9.0
			var a1 := TAU * (i + 1) / 9.0
			var d0 := Vector3(cos(a0), 0, sin(a0))
			var d1 := Vector3(cos(a1), 0, sin(a1))
			var col := (Pal.WOOD_TOP if lv == 0 else Pal.SAND) if d0.x + d1.x < 0.2 else Pal.WOOD_SIDE
			MeshKit.quad(st, base + d0 * r0 + Vector3(0, y0, 0), base + d0 * r1 + Vector3(0, y1, 0), base + d1 * r1 + Vector3(0, y1, 0), base + d1 * r0 + Vector3(0, y0, 0), col)
			MeshKit.tri(st, base + Vector3(0, y1, 0), base + d1 * r1 + Vector3(0, y1, 0), base + d0 * r1 + Vector3(0, y1, 0), Pal.SAND)


## 멀리 보이는 고층 빌딩 무리
func _skyline(st: SurfaceTool, base: Vector3, r: float, h: float, rng: RandomNumberGenerator) -> void:
	for i in 9:
		var p := base + Vector3(rng.randf_range(-r, r), 0, rng.randf_range(-r, r))
		var size := Vector3(rng.randf_range(50, 90), h * rng.randf_range(0.35, 1.0), rng.randf_range(50, 90))
		MeshKit.box(st, Transform3D(Basis(), p + Vector3(0, size.y * 0.5, 0)), size, Pal.WALL_SIDE, Pal.WALL_SIDE, Pal.LINE)


func _clear_of_road(p: Vector3, margin: float) -> bool:
	var k := 0
	while k < track.count():
		if Vector2(p.x - track.pts[k].x, p.z - track.pts[k].z).length() < margin + track.island_half(k * Track.STEP):
			return false
		k += 2
	return true


## 다리 기둥이 아래 다른 길 위에 서지 않게(내 길 근처 ±100m는 빼고 검사)
func _clear_of_other_road(p: Vector3, s: float, margin: float) -> bool:
	var k := 0
	while k < track.count():
		if absf(k * Track.STEP - s) > 100.0 and Vector2(p.x - track.pts[k].x, p.z - track.pts[k].z).length() < margin:
			return false
		k += 2
	return true
