class_name Scenery
extends Node3D
## Kenney 모델로 꾸미기(Nature Kit 나무·바위·풀, Racing Kit 관중석·깃발·조명탑). 오답 던전은 Dungeon.
## 같은 모델은 MultiMesh 하나로 그려 학교 기기에서도 가볍다.

const TREES: Array[String] = ["nature/tree_pineTallA.glb", "nature/tree_pineRoundC.glb", "nature/tree_default.glb", "nature/tree_oak.glb", "nature/tree_detailed.glb", "nature/tree_cone.glb", "nature/tree_fat.glb"]
const SMALL: Array[String] = ["nature/rock_largeA.glb", "nature/rock_largeC.glb", "nature/plant_bushLarge.glb", "nature/flower_redA.glb", "nature/mushroom_redGroup.glb"]

var track: Track
var shadows := ShadowKit.Batch.new()
var counts := {}  # 모델별 개수(테스트·성능 확인용)


func setup(t: Track) -> void:
	track = t
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var groups := {}
	# 나무와 작은 소품: 길에서 떨어진 곳에만
	var i := 0
	while i < track.count():
		var s := i * Track.STEP
		if not track.in_tunnel(s) and track.heights[i] < 0.3:
			for side in [-1.0, 1.0]:
				var d: float = side * rng.randf_range(track.half_width(s) + 7.0, track.half_width(s) + 36.0)
				var p := track.world(s, d) + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
				p.y = 0.0
				if _clear(p, Track.HALF_W + 5.0):
					_put(groups, TREES[rng.randi() % TREES.size()], p, rng.randf() * TAU, rng.randf_range(5.5, 8.0))
				if rng.randf() < 0.35:
					var q := track.world(s, side * (track.half_width(s) + rng.randf_range(3.5, 6.0)))
					q.y = 0.0
					if _clear(q, Track.HALF_W + 2.5):
						_put(groups, SMALL[rng.randi() % SMALL.size()], q, rng.randf() * TAU, rng.randf_range(4.0, 6.0))
		i += 6
	# 갈래길 섬 위 나무
	for sp in track.splits:
		var s := sp.x + 70.0
		while s < sp.y - 70.0:
			var p := track.world(s, rng.randf_range(-3.0, 3.0))
			p.y = 0.4
			_put(groups, TREES[rng.randi() % 3], p, rng.randf() * TAU, rng.randf_range(5.0, 6.5))
			s += 14.0
	for path in groups:
		_multimesh(path, groups[path])
	_racing_props(rng)
	shadows.build(self, "Props")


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
			var p := track.world(s, side * (edge + 7.0))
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
