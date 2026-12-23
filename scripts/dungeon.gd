class_name Dungeon
extends Node3D
## 오답 코스의 지하 던전(Kenney Modular Dungeon Kit + Mini Dungeon, CC0).
## 오답 코스 터널 안 감속 구간에 돌벽·기둥·깃발·통·상자·돌무더기, 길 위 돌멩이를 놓는다(갱도 나무 지지대와 횃불은 TrackView가 코드로).
## 같은 모델은 문제 구간마다 MultiMesh 하나로 묶고, 가까운 구간만 그리게 해서(visibility_range) 가볍다.
## 소품은 벽에서 1.4m 안쪽까지만 놓고, 차는 던전 안에서 벽에서 1.6m 떨어져 달린다(소품을 뚫지 않게).

const WALL := "dungeon/template-wall.glb"
const WALL_DETAIL := "dungeon/template-wall-detail-a.glb"
const COLUMN := "dungeon/template-detail.glb"
const FLOOR_A := "dungeon/template-floor-detail.glb"
const FLOOR_B := "dungeon/template-floor-detail-a.glb"
const BANNER := "minidungeon/banner.glb"
const STONES: Array[String] = ["minidungeon/stones.glb", "minidungeon/rocks.glb"]
const PROPS: Array[String] = ["minidungeon/barrel.glb", "minidungeon/chest.glb", "minidungeon/pot.glb", "minidungeon/stones.glb", "minidungeon/rocks.glb"]

const WALL_STEP := 4.0       # 벽 한 조각 폭(m)
const WALL_SCALE := Vector3(1.0, 1.2, 0.7)   # 높이 약 5m(터널 천장), 벽 앞 돌무더기는 얇게
const FLOOR_SCALE := 3.0     # 4m 바닥 조각 → 12m(코스 폭)
const SUPPORT_GAP := 16.0
const PROP_GAP := 9.0
const BANNER_SCALE := 3.2
const STONE_GAP := 2.6       # 길 위 돌멩이 간격(비포장 느낌)
const SHADOWED: Array[String] = [COLUMN]  # 그림자를 지는 모델(소품·돌멩이도. 벽·바닥·깃발은 뺀다)
const SEEN := 260.0          # 이 거리 안의 던전만 그린다

var track: Track
var counts := {}             # 모델별 개수(테스트용)
var _mats := {}
var shadows := ShadowKit.Batch.new()


func setup(t: Track) -> void:
	track = t
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for si in track.sections.size():
		var groups := {}
		_section(si, rng, groups)
		for path in groups:
			_multimesh(path, groups[path], si)
	_frame_shadows()
	shadows.build(self, "Dungeon", ShadowKit.DUNGEON_LIFT)


## 오답 코스 하나의 던전 구간 [시작 s, 끝 s]
func span(si: int) -> Vector2:
	var sec := track.sections[si]
	return Vector2(float(sec["fork"]) + Track.DUNGEON_IN, float(sec["fork_end"]) - Track.DUNGEON_OUT)


func _section(si: int, rng: RandomNumberGenerator, groups: Dictionary) -> void:
	var ans: int = track.sections[si]["answer"]
	var sp := span(si)
	for lane in Track.LANES:
		if lane == ans:
			continue
		var b := Track.bounds(lane)
		var mid := (b.x + b.y) * 0.5
		# 바닥: 12m 돌·흙 바닥 조각
		var k := 0
		var s := sp.x + Track.LANE_W * 0.5
		while s - Track.LANE_W * 0.5 < sp.y - 0.5:
			var yaw := track.yaw_at(s) + (PI * 0.5 if k % 2 == 1 else 0.0)
			_put(groups, FLOOR_A if k % 2 == 0 else FLOOR_B, track.world(s, mid) + Vector3(0, 0.03, 0), Basis(Vector3.UP, yaw), Vector3.ONE * FLOOR_SCALE)
			s += Track.LANE_W
			k += 1
		# 양쪽 벽(뒷면이 코스 경계, 앞면이 코스 안쪽을 본다)
		for side in [-1.0, 1.0]:
			var edge: float = b.x if side < 0.0 else b.y
			var n := 0
			s = sp.x + WALL_STEP * 0.5
			while s < sp.y:
				var inward: Vector3 = Track.right_of(track.dir_at(s)) * -side
				var basis := Basis.looking_at(inward, Vector3.UP)
				_put(groups, WALL_DETAIL if n % 3 == 1 else WALL, track.world(s, edge), basis, WALL_SCALE)
				if n % 4 == 2:
					# 벽에 걸린 깃발(양쪽 번갈아)
					if (n / 4 + (0 if side < 0.0 else 1)) % 2 == 0:
						# 깃발 모델은 원점에서 0.5 앞에 걸려 있어 벽면(0.42m) 바로 앞에 오도록 당긴다
						_put(groups, BANNER, track.world(s, edge) + inward * (0.5 - 0.475 * BANNER_SCALE) + Vector3(0, 1.0, 0), basis, Vector3.ONE * BANNER_SCALE)
				s += WALL_STEP
				n += 1
			# 벽 기둥
			s = sp.x + 2.0
			while s < sp.y:
				var inward2: Vector3 = Track.right_of(track.dir_at(s)) * -side
				_put(groups, COLUMN, track.world(s, edge) + inward2 * 0.6, Basis(Vector3.UP, track.yaw_at(s)), Vector3(0.7, 1.18, 0.7))
				s += 12.0
		# 길 위 돌멩이(작고 낮아서 차가 밟고 지나간다 → 레이스 화면에서 차가 덜컹거림)
		s = sp.x + 1.5
		while s < sp.y - 1.0:
			var dd := rng.randf_range(b.x + 1.2, b.y - 1.2)
			var big := rng.randf() < 0.25
			var sc := rng.randf_range(0.45, 0.7) if big else rng.randf_range(0.6, 1.0)
			_put(groups, STONES[1] if big else STONES[0], track.world(s, dd) + Vector3(0, 0.02, 0), Basis(Vector3.UP, rng.randf() * TAU), Vector3(sc, sc * 0.8, sc))
			s += STONE_GAP * rng.randf_range(0.6, 1.4)
		# 통·상자·항아리·돌무더기(벽 가까이)
		s = sp.x + 5.0
		while s < sp.y - 3.0:
			var side2 := -1.0 if rng.randf() < 0.5 else 1.0
			var edge2: float = b.x if side2 < 0.0 else b.y
			var path := PROPS[rng.randi() % PROPS.size()]
			var sc := rng.randf_range(1.8, 2.3)
			var p := track.world(s, edge2 - side2 * 0.75)
			_put(groups, path, p, Basis(Vector3.UP, rng.randf() * TAU), Vector3.ONE * sc)
			s += PROP_GAP + rng.randf_range(-2.0, 2.0)


func _put(groups: Dictionary, path: String, pos: Vector3, basis: Basis, sc: Vector3) -> void:
	if not groups.has(path):
		groups[path] = []
	(groups[path] as Array).append(Transform3D(basis.scaled_local(sc), pos))
	counts[path] = int(counts.get(path, 0)) + 1


func _multimesh(path: String, xforms: Array, si: int) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kenney.merged_mesh(path)
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		if path in SHADOWED or path in PROPS:
			_shadow(path, xforms[i], si)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.name = "Dungeon%d_%s" % [si, path.get_file().get_basename()]
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.visibility_range_end = SEEN
	mmi.material_override = _dark_material(path)
	add_child(mmi)


## 갱도 나무 지지대 기둥 그림자(기둥은 TrackView._mine_frame이 세운다)
func _frame_shadows() -> void:
	var top := TrackView.FORK_H - 0.35
	for si in track.sections.size():
		var sp := span(si)
		for lane in Track.LANES:
			if lane == int(track.sections[si]["answer"]):
				continue
			var b := Track.bounds(lane)
			var s := sp.x + 2.0
			while s < sp.y - 2.0:
				for d: float in [b.x + 0.8, b.y - 0.8]:
					var post := Transform3D(Basis(Vector3.UP, track.yaw_at(s)), track.world(s, d) + Vector3(0, top * 0.5, 0))
					shadows.box(post, Vector3(0.5, top, 0.5), ShadowKit.torch_lean(track, si, lane, s, d, top))
				s += TrackView.MINE_GAP


## 가까운 횃불 반대쪽 바닥 그림자
func _shadow(path: String, xf: Transform3D, si: int) -> void:
	var at := track.project(xf.origin, track.idx_at(float(track.sections[si]["fork"]) + Track.FORK_LEN * 0.5))
	var mesh := ShadowKit.model_mesh(path)
	var height := maxf(mesh.get_aabb().end.y * xf.basis.y.length(), 0.1)
	var d := float(at["d"])
	shadows.put(mesh, xf, ShadowKit.torch_lean(track, si, Track.lane_of(d), float(at["s"]), d, height), 0.0)


## 던전 안은 햇빛이 들지 않으므로 빛 계산 없이(unshaded), 색 지도를 한 단계 어두운 팔레트 색으로 바꾼
## colormap_dark.png(미리 만든 파일)를 쓴다. 화면 색이 팔레트 그대로 나오고, 횃불·나무 지지대가 더 또렷하다.
func _dark_material(path: String) -> Material:
	var kit := path.get_slice("/", 0)
	if Real.on:
		return Real.dungeon(load("res://assets/kenney/%s/Textures/colormap.png" % kit), kit)
	if not _mats.has(kit):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = load("res://assets/kenney/%s/Textures/colormap_dark.png" % kit)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_mats[kit] = m
	return _mats[kit]
