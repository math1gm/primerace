class_name Scenery
extends Node3D
## Kenney 모델로 꾸미기(Nature Kit 나무·바위·풀, Racing Kit 관중석·깃발·조명탑). 오답 던전은 Dungeon.
## 같은 모델은 MultiMesh 하나로 그려 학교 기기에서도 가볍다.

const GROVE_EVERY := 170.0   # 키 큰 나무 숲이 나오는 간격
const GROVE_LEN := 90.0
const GROVE_GAP := 10.0      # 숲 앞줄 나무 사이(이 틈으로 빛줄기)

var track: Track
var rays: SunRays
var towers := 0              # 빌딩 수(도심)
var tall := 0                # 키 큰 나무 수
var shadows := ShadowKit.Batch.new()
var counts := {}  # 모델별 개수(테스트·성능 확인용)


func setup(t: Track) -> void:
	track = t
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var groups := {}
	var trees: Array = Land.TREES[Land.now]
	var small: Array = Land.SMALL[Land.now]
	var city := Land.now == Land.CITY
	# 나무와 작은 소품: 길에서 떨어진 곳에만
	var i := 0
	while i < track.count():
		var s := i * Track.STEP
		if not track.in_tunnel(s) and track.heights[i] < 0.3:
			for side in [-1.0, 1.0]:
				var d: float = side * rng.randf_range(track.half_width(s) + 7.0, track.half_width(s) + 36.0)
				var p := track.world(s, d) + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
				p.y = 0.0
				if not city and _clear(p, Track.HALF_W + 5.0):
					_put(groups, trees[rng.randi() % trees.size()], p, rng.randf() * TAU, rng.randf_range(5.5, 8.0))
				if rng.randf() < 0.35:
					var q := track.world(s, side * (track.half_width(s) + rng.randf_range(3.5, 6.0)))
					q.y = 0.0
					if _clear(q, Track.HALF_W + 2.5):
						_put(groups, small[rng.randi() % small.size()], q, rng.randf() * TAU, rng.randf_range(4.0, 6.0))
		i += 6
	# 갈래길 섬 위 나무
	for sp in track.splits:
		var s := sp.x + 70.0
		while s < sp.y - 70.0:
			var p := track.world(s, rng.randf_range(-3.0, 3.0))
			p.y = 0.4
			_put(groups, trees[rng.randi() % 3], p, rng.randf() * TAU, rng.randf_range(5.0, 6.5))
			s += 14.0
	_groves(groups)
	if city:
		_city(groups)
	for path: String in groups:
		if Real.on and (path.contains("tree_") or path.begins_with("code/") or small.has(path)):
			_real_plants(path, groups[path])
		else:
			_multimesh(path, groups[path])
	if Real.on:
		_real_tufts()
		_plant_real()
	_racing_props(rng)
	shadows.build(self, "Props")


## 키 큰 나무 숲(높이 약 17~23m)과 그 사이 빛줄기. 다른 나무 자리가 바뀌지 않게 난수를 따로 쓴다.
func _groves(groups: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	rays = SunRays.new()
	add_child(rays)
	# 도심은 빌딩이 주인공이라 공원(나무 숲)을 두 번에 한 번만
	var city := Land.now == Land.CITY
	var every := GROVE_EVERY * (2.0 if city else 1.0)
	var from := track.start_s + 60.0 + (GROVE_EVERY if city else 0.0)
	while from < track.finish_s - 40.0:
		for side: float in [-1.0, 1.0]:
			var gaps := PackedVector3Array()
			var along := PackedVector3Array()
			var tops := PackedFloat32Array()
			var last := Vector3.INF
			var last_h := 0.0
			var back := false
			var s := from
			while s < minf(from + GROVE_LEN, track.finish_s - 40.0):
				var h := _tall_tree(groups, rng, s, side * (track.half_width(s) + rng.randf_range(8.0, 11.0)))
				if h > 0.0:
					var p: Vector3 = track.world(s, side * (track.half_width(s) + 9.5))
					p.y = 0.0
					if last != Vector3.INF and last.distance_to(p) < GROVE_GAP * 1.8:
						gaps.append((last + p) * 0.5)
						along.append((p - last).normalized())
						tops.append(minf(h, last_h))
					last = p
					last_h = h
				back = not back  # 뒷줄은 한 칸 걸러 하나(학교 기기에서 가볍게)
				if back:
					_tall_tree(groups, rng, s + GROVE_GAP * 0.5, side * (track.half_width(s) + rng.randf_range(18.0, 26.0)))
				s += GROVE_GAP
			rays.add_grove(gaps, along, tops, rng)
		from += every


## 도심: 길 양쪽 빌딩(앞줄)과 더 높은 뒷줄, 빌딩 사이 가로수. 키 큰 나무 숲 자리는 공원으로 비워 둔다.
func _city(groups: Dictionary) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 47
	var put := PackedVector3Array()
	for row in 2:
		var gap := 21.0 if row == 0 else 30.0
		var s := track.start_s + 60.0
		while s < track.finish_s - 20.0:
			var park := fposmod(s - track.start_s - 60.0 - GROVE_EVERY + 12.0, GROVE_EVERY * 2.0) < GROVE_LEN + 14.0
			if not track.in_tunnel(s) and track.height(s) < 0.3 and not (park and row == 0):
				for side: float in [-1.0, 1.0]:
					var k := rng.randi_range(0, 3) if row == 0 else rng.randi_range(2, LandProps.BUILDINGS - 1)
					var p := track.world(s, side * (track.half_width(s) + (15.0 if row == 0 else 52.0)))
					p.y = 0.0
					if not _clear(p, Track.HALF_W + 13.0) or not _apart(put, p, 20.0):
						continue
					put.append(p)
					_put(groups, "code/tower%d" % k, p, track.yaw_at(s) + PI * 0.5, 1.0)
					var q := track.world(s + gap * 0.5, side * (track.half_width(s) + 4.2))
					q.y = 0.0
					if row == 0 and _clear(q, Track.HALF_W + 3.0):
						_put(groups, "nature/tree_default.glb", q, rng.randf() * TAU, rng.randf_range(2.8, 3.6))
			s += gap
	towers = put.size()


func _apart(put: PackedVector3Array, p: Vector3, gap: float) -> bool:
	for q in put:
		if q.distance_squared_to(p) < gap * gap:
			return false
	return true


## 심은 나무 높이(m). 터널·다리·다른 길 근처라 심지 않았으면 0
func _tall_tree(groups: Dictionary, rng: RandomNumberGenerator, s: float, d: float) -> float:
	var kinds: Array = Land.TALL[Land.now]
	var path: String = kinds[rng.randi() % kinds.size()]
	var want := rng.randf_range(17.0, 23.0)
	var yaw := rng.randf() * TAU
	if track.in_tunnel(s) or track.in_fork_tunnel(s) or track.height(s) > 0.3:
		return 0.0
	var p := track.world(s, d)
	p.y = 0.0
	if not _clear(p, Track.HALF_W + 6.0):
		return 0.0
	_put(groups, path, p, yaw, want / ShadowKit.model_mesh(path).get_aabb().size.y)
	tall += 1
	return want


func _put(groups: Dictionary, path: String, p: Vector3, yaw: float, sc: float) -> void:
	if not groups.has(path):
		groups[path] = []
	(groups[path] as Array).append(Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3(sc, sc, sc)), p))


func _multimesh(path: String, xfs: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = Kenney.merged_mesh(path)
	mm.instance_count = xfs.size()
	for k in xfs.size():
		mm.set_instance_transform(k, xfs[k])
		var xf: Transform3D = xfs[k]
		shadows.put(ShadowKit.model_mesh(path), xf, ShadowKit.sun_lean(), xf.origin.y)
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.name = path.get_file().get_basename()
	add_child(mmi)
	counts[path] = xfs.size()


## 시험판: 나무·풀을 [메시, 100m 칸]별로 모아 두었다가 칸마다 MultiMesh 하나로 그린다(먼 칸은 그리지 않음)
var _real := {}


func _real_put(mesh: Mesh, seen: float, xf: Transform3D, size: float) -> void:
	var key := [mesh, floori(xf.origin.x / size), floori(xf.origin.z / size)]
	if not _real.has(key):
		_real[key] = {"seen": seen, "xfs": []}
	(_real[key]["xfs"] as Array).append(xf)


func _real_plants(path: String, xfs: Array) -> void:
	counts[path] = xfs.size()
	var h := ShadowKit.model_mesh(path).get_aabb().size.y
	for k in xfs.size():
		var xf: Transform3D = xfs[k]
		if path.contains("tree_"):
			_real_put(RealTree.mesh(RealTree.kind_for(path, k)), Real.TREE_SEEN, Transform3D(xf.basis * h, xf.origin), 100.0)
		elif path == "code/palm":
			_real_put(RealTree.palm(), Real.TREE_SEEN, xf, 100.0)
		elif path.begins_with("code/"):
			_real_put(LandProps.mesh(path), Real.TREE_SEEN, xf, 100.0)
		elif path.contains("rock_"):
			_real_put(Kenney.merged_mesh(path), Real.TREE_SEEN, Transform3D(xf.basis * (0.6 if Land.now != Land.DESERT else 0.9), xf.origin), 100.0)
		else:
			_real_put(RealTree.bush(), 200.0, Transform3D(xf.basis * 0.75, xf.origin), 100.0)


## 길가 풀 포기(가까운 곳만 보인다)
func _real_tufts() -> void:
	if Land.now == Land.SNOW or Land.now == Land.CITY:
		return
	var per_side := 5 if Land.now == Land.FOREST else 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var i := 0
	while i < track.count():
		var s := i * Track.STEP
		if not track.in_tunnel(s) and not track.in_fork_tunnel(s) and track.heights[i] < 0.3:
			for side: float in [-1.0, 1.0]:
				for k in per_side:
					var d := track.half_width(s) + 2.2 + 9.0 * pow(rng.randf(), 1.6)
					var p := track.world(s + rng.randf() * Track.STEP, side * d)
					p.y = -0.05
					var sc := rng.randf_range(0.45, 1.0)
					_real_put(RealTree.tuft(), Real.TUFT_SEEN, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc * 1.3, sc, sc * 1.3)), p), 40.0)
		i += 1


func _plant_real() -> void:
	for key: Array in _real:
		var xfs: Array = _real[key]["xfs"]
		var small: bool = float(_real[key]["seen"]) < 100.0
		var mid := Vector3.ZERO
		for xf: Transform3D in xfs:
			mid += xf.origin / xfs.size()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = xfs.size()
		for k in xfs.size():
			var xf: Transform3D = xfs[k]
			mm.set_instance_transform(k, Transform3D(xf.basis, xf.origin - mid))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = mid
		mmi.visibility_range_end = float(_real[key]["seen"])
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if small else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(mmi)
	_real.clear()


## Racing Kit 모델은 원점이 칸 모서리라 가운데로 옮겨 놓는다
func place(path: String, pos: Vector3, yaw: float, sc: float) -> Node3D:
	var holder := Node3D.new()
	var m := Kenney.model(path)
	var box := Kenney.aabb(m)
	var c := box.get_center()
	m.position = -Vector3(c.x, box.position.y, c.z)
	holder.add_child(m)
	holder.position = pos
	holder.rotation.y = yaw
	holder.scale = Vector3(sc, sc, sc)
	add_child(holder)
	shadows.put(ShadowKit.model_mesh(path), holder.transform * m.transform, ShadowKit.sun_lean(), pos.y)
	counts[path] = int(counts.get(path, 0)) + 1
	return holder


func _racing_props(rng: RandomNumberGenerator) -> void:
	var edge := Track.HALF_W + 2.2
	# 출발선 양쪽 관중석(길을 바라보게)
	var s := 16.0
	while s < track.start_s + 50.0:
		for side in [-1.0, 1.0]:
			var p := track.world(s, side * (edge + (8.2 if Real.on else 7.0)))  # 시험판은 관중석 앞면과 벽이 겹쳐 깜빡이지 않게
			p.y = 0.0
			var yaw := track.yaw_at(s) + (PI * 0.5 if side < 0 else -PI * 0.5)
			place("racing/grandStandCovered.glb" if int(s) % 2 == 0 else "racing/grandStandAwning.glb", p, yaw, 9.0)
		s += 10.0
	# 출발·결승 깃발과 배너 탑
	for k in 2:
		var fs := track.start_s + 3.0 if k == 0 else track.finish_s
		for side in [-1.0, 1.0]:
			var p := track.world(fs - 6.0, side * (edge + 1.5))
			p.y = 0.0
			place("racing/flagCheckers.glb", p, track.yaw_at(fs) + PI * 0.5, 5.0)
			var q := track.world(fs + 14.0, side * (edge + 2.0))
			q.y = 0.0
			place("racing/bannerTowerRed.glb" if side < 0 else "racing/bannerTowerGreen.glb", q, track.yaw_at(fs), 7.0)
	# 조명탑: 땅 위 구간에 100m마다 번갈아
	var n := 0
	s = 120.0
	while s < track.length - 40.0:
		var i := track.idx_at(s)
		if track.heights[i] < 0.3 and not track.in_tunnel(s) and not track.in_fork_tunnel(s) and track.in_lanes(s) < 0:
			var side := -1.0 if n % 2 == 0 else 1.0
			var p := track.world(s, side * (track.half_width(s) + 2.6))
			p.y = 0.0
			if _clear(p, Track.HALF_W + 1.5):
				place("racing/lightPostLarge.glb", p, track.yaw_at(s) + (0.0 if side < 0 else PI), 8.0)
			n += 1
		s += 100.0
	# 결승선 근처 텐트
	for k in 3:
		var p := track.world(track.finish_s + 20.0 + k * 14.0, -(edge + 14.0))
		p.y = 0.0
		place("racing/tent.glb", p, track.yaw_at(track.finish_s) + PI * 0.5, 9.0)


func _clear(p: Vector3, margin: float) -> bool:
	var k := 0
	while k < track.count():
		if Vector2(p.x - track.pts[k].x, p.z - track.pts[k].z).length() < margin + track.island_half(k * Track.STEP):
			return false
		k += 2
	return true
