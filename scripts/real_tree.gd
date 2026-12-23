class_name RealTree
extends RefCounted
## 시험판 나무: 껍질 질감 줄기 + 잎 그림 카드(약 150~230 삼각형). 높이 1m로 만들어 심을 때 키운다.

const KINDS := 5            # 0~2 넓은잎, 3~4 바늘잎

const FULL: Array[Vector2] = [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]

static var _cache: Dictionary = {}


## 테마가 바뀌면 재질을 다시 고르게
static func forget() -> void:
	_cache.clear()


static func is_pine(path: String) -> bool:
	return path.contains("pine") or path.contains("cone")


## 원래 모델 대신 쓸 나무 종류
static func kind_for(path: String, k: int) -> int:
	return 3 + k % 2 if is_pine(path) else k % 3


static func mesh(kind: int) -> ArrayMesh:
	if _cache.has(kind):
		return _cache[kind]
	var rng := RandomNumberGenerator.new()
	rng.seed = 100 + kind
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := SurfaceTool.new()
	leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
	if kind < 3:
		_broad(rng, wood, leaf, kind)
	else:
		_pine(rng, wood, leaf)
	var out := ArrayMesh.new()
	wood.commit(out)
	leaf.commit(out)
	out.surface_set_material(0, Real.bark())
	out.surface_set_material(1, Real.leaves("needles.png", Color(1.25, 1.2, 1.1)) if kind >= 3 else Real.leaves("leaves.png", [Color(1.15, 1.1, 1.0), Color(0.95, 1.05, 0.9), Color(1.3, 1.15, 0.85)][kind]))
	_cache[kind] = out
	return out


## 굽은 통나무 한 토막
static func _limb(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, sides: int) -> void:
	var up := (b - a).normalized()
	var x := up.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	var z := x.cross(up)
	var l := a.distance_to(b)
	for i in sides:
		var q: Array[Vector3] = []
		var n: Array[Vector3] = []
		for k in 2:
			var t := TAU * (i + k) / sides
			var o := x * cos(t) + z * sin(t)
			n.append(o)
			q.append(a + o * r0)
			q.append(b + o * r1)
		for v: Array in [[0, 0, 0.0], [1, 0, 1.0], [3, 1, 1.0], [0, 0, 0.0], [3, 1, 1.0], [2, 1, 0.0]]:
			st.set_normal(n[int(v[1])])
			st.set_uv(Vector2(float(i + int(v[1])) / sides * 2.0, float(v[2]) * l * 5.0))
			st.add_vertex(q[int(v[0])])


static func _card(st: SurfaceTool, p: Array[Vector3], n: Array[Vector3], shade: Array[float], sway: float, uv: Array[Vector2] = FULL) -> void:
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n[i])
		st.set_uv(uv[i])
		st.set_color(Color(shade[i], sway, 0))
		st.add_vertex(p[i])


static func _broad(rng: RandomNumberGenerator, wood: SurfaceTool, leaf: SurfaceTool, kind: int) -> void:
	var fork := Vector3(rng.randf_range(-0.03, 0.03), 0.34, rng.randf_range(-0.03, 0.03))
	_limb(wood, Vector3(0, -0.02, 0), Vector3(fork.x * 0.4, 0.05, fork.z * 0.4), 0.042, 0.028, 7)
	_limb(wood, Vector3(fork.x * 0.4, 0.05, fork.z * 0.4), fork, 0.028, 0.02, 7)
	# 가지마다 잎 덩어리 하나, 가운데 위에 하나
	var blobs: Array[Vector4] = [Vector4(fork.x, 0.72, fork.z, 0.24)]
	var arms := 5 + kind % 2
	for i in arms:
		var a := TAU * i / arms + rng.randf_range(-0.35, 0.35)
		var r := rng.randf_range(0.17, 0.25)
		var c := Vector3(cos(a) * r, rng.randf_range(0.46, 0.66), sin(a) * r)
		_limb(wood, fork, c, 0.015, 0.005, 4)
		blobs.append(Vector4(c.x, c.y, c.z, rng.randf_range(0.15, 0.2)))
	_limb(wood, fork, Vector3(fork.x, 0.75, fork.z), 0.018, 0.005, 5)
	var mid := Vector3(0, 0.56, 0)
	for b in blobs:
		var c := Vector3(b.x, b.y, b.z)
		for k in 15:
			var dir := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.15, rng.randfn()).normalized()
			var o := c + dir * b.w * rng.randf_range(0.35, 0.8)
			var face := (dir + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.45).normalized()
			var x := face.cross(Vector3(rng.randf() - 0.5, 1, rng.randf() - 0.5)).normalized()
			var y := x.cross(face)
			var h := rng.randf_range(0.085, 0.12)
			var p: Array[Vector3] = [o - x * h - y * h, o + x * h - y * h, o + x * h + y * h, o - x * h + y * h]
			var n: Array[Vector3] = []
			var sh: Array[float] = []
			for v in p:
				n.append(((v - mid) * Vector3(1, 0.8, 1) + (v - c) * 1.2 + Vector3(0, 0.05, 0)).normalized())
				sh.append(clampf(0.45 + 1.0 * (v.distance_to(mid) - 0.1) + 0.5 * (v.y - 0.5), 0.4, 1.0))
			_card(leaf, p, n, sh, 1.0)


static func _pine(rng: RandomNumberGenerator, wood: SurfaceTool, leaf: SurfaceTool) -> void:
	_limb(wood, Vector3(0, -0.02, 0), Vector3(0, 0.5, 0), 0.02, 0.011, 6)
	_limb(wood, Vector3(0, 0.5, 0), Vector3(0, 0.99, 0), 0.011, 0.001, 5)
	var tiers := 13
	for i in tiers:
		var t := float(i) / (tiers - 1)
		var y := lerpf(0.15, 0.93, pow(t, 0.92))
		var l := lerpf(0.23, 0.05, pow(t, 0.85)) * rng.randf_range(0.88, 1.1)
		var n_arm := 7 if t < 0.6 else 5
		for k in n_arm:
			var a := TAU * (k + 0.5 * (i % 2)) / n_arm + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0, sin(a))
			var tip := out * l * rng.randf_range(0.85, 1.12) + Vector3(0, y - l * rng.randf_range(0.25, 0.5), 0)
			var root := Vector3(0, y + 0.012, 0)
			var side := out.cross(Vector3.UP).normalized() * l * 0.55
			var drop := Vector3(0, -l * 0.2, 0)
			# 가운데 줄기에서 양옆으로 처지는 카드 두 장
			for sgn: float in [-1.0, 1.0]:
				var p: Array[Vector3] = [root, tip, tip + side * sgn + drop, root + side * sgn + drop]
				var uv: Array[Vector2] = [Vector2(0, 0.5), Vector2(1, 0.5), Vector2(1, 0.5 + 0.38 * sgn), Vector2(0, 0.5 + 0.38 * sgn)]
				var n: Array[Vector3] = []
				var sh: Array[float] = []
				for v in p:
					n.append((out * 0.75 + Vector3(0, 0.55, 0) + side.normalized() * sgn * 0.3).normalized())
					sh.append(clampf(0.4 + Vector2(v.x, v.z).length() / maxf(l, 0.01) * 0.55, 0.4, 1.0))
				_card(leaf, p, n, sh, 0.5, uv)
	for k in 2:
		var x := Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5)) * 0.035
		var n: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
		_card(leaf, [Vector3(0, 0.88, 0) + x, Vector3(0, 1.0, 0) + x, Vector3(0, 1.0, 0) - x, Vector3(0, 0.88, 0) - x], n, [0.9, 0.9, 0.9, 0.9], 0.5)


## 풀 포기(십자 카드 두 장), 덤불
static func tuft() -> ArrayMesh:
	if not _cache.has("tuft"):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var up: Array[Vector3] = [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
		for k in 2:
			var x := Vector3(cos(k * PI * 0.5 + 0.4), 0, sin(k * PI * 0.5 + 0.4)) * 0.5
			_card(st, [-x, x, x + Vector3.UP, -x + Vector3.UP], up, [0.75, 0.75, 1.05, 1.05], 0.8)
		var m := st.commit()
		m.surface_set_material(0, Real.leaves("tuft.png", Color(1.0, 1.0, 0.9) if Land.now != Land.DESERT else Color(1.9, 1.35, 0.9), 0.05))
		_cache["tuft"] = m
	return _cache["tuft"]


static func bush() -> ArrayMesh:
	if not _cache.has("bush"):
		var rng := RandomNumberGenerator.new()
		rng.seed = 55
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in 16:
			var dir := Vector3(rng.randfn(), absf(rng.randfn()) * 0.7, rng.randfn()).normalized()
			var o := dir * 0.22 + Vector3(0, 0.12, 0)
			var x := dir.cross(Vector3(rng.randf() - 0.5, 1, 0.2)).normalized()
			var y := x.cross(dir)
			var n: Array[Vector3] = [dir, dir, dir, dir]
			_card(st, [o - x * 0.2 - y * 0.2, o + x * 0.2 - y * 0.2, o + x * 0.2 + y * 0.2, o - x * 0.2 + y * 0.2], n, [0.65, 0.65, 0.95, 0.95], 0.5)
		var m := st.commit()
		m.surface_set_material(0, Real.leaves("leaves.png", Color(0.95, 1.0, 0.85)))
		_cache["bush"] = m
	return _cache["bush"]


## 야자수: LandProps의 줄기 + 바늘잎 그림을 늘인 잎
static func palm() -> ArrayMesh:
	if not _cache.has("palm"):
		var wood := SurfaceTool.new()
		wood.begin(Mesh.PRIMITIVE_TRIANGLES)
		var p: Array[Vector3] = [Vector3(0, -0.02, 0), Vector3(0.03, 0.35, 0), Vector3(0.09, 0.7, 0.01), Vector3(0.18, 1.0, 0.02)]
		for i in 3:
			_limb(wood, p[i], p[i + 1], 0.026 - i * 0.004, 0.022 - i * 0.004, 7)
		var leaf := SurfaceTool.new()
		leaf.begin(Mesh.PRIMITIVE_TRIANGLES)
		LandProps.palm_fronds(p[3], func(root: Vector3, mid: Vector3, tip: Vector3, side: Vector3, _k: int) -> void:
			var sd := side * 1.5
			for sgn: float in [-1.0, 1.0]:
				var out := sd * sgn + Vector3(0, -0.05, 0)
				var n: Array[Vector3] = []
				for i in 4:
					n.append((Vector3.UP + (tip - root) * 0.8 + side * sgn * 3.0).normalized())
				var sh: Array[float] = [0.85, 1.0, 1.0, 0.85]
				var v := 0.5 + 0.38 * sgn
				_card(leaf, [root, mid, mid + out, root + out * 0.6], n, sh, 0.8, [Vector2(0, 0.5), Vector2(0.5, 0.5), Vector2(0.5, v), Vector2(0, v)])
				_card(leaf, [mid, tip, tip + out * 0.7, mid + out], n, sh, 0.8, [Vector2(0.5, 0.5), Vector2(1, 0.5), Vector2(1, v), Vector2(0.5, v)]))
		var out := ArrayMesh.new()
		wood.commit(out)
		leaf.commit(out)
		out.surface_set_material(0, Real.bark())
		out.surface_set_material(1, Real.leaves("needles.png", Color(1.35, 1.2, 0.75)))
		_cache["palm"] = out
	return _cache["palm"]
