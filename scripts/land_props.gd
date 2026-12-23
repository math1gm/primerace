class_name LandProps
extends RefCounted
## 테마의 길가 물건을 코드로 만든다: 선인장, 야자수, 눈사람, 빌딩. 나무류는 높이 약 1.3m(심을 때 키움), 빌딩은 실제 크기(m).
## 왼쪽 위에서 빛을 받는 덩어리 명암, 팔레트 색만.

const BUILDINGS := 6
## 빌딩 벽 색 [밝은 면, 어두운 면, 옥상], 가로, 세로, 층수
const TOWERS := [
	[["c7dcd0", "9babb2", "9babb2"], 15.0, 13.0, 4],
	[["fca790", "cd683d", "9e4539"], 14.0, 12.0, 3],
	[["9babb2", "7f708a", "625565"], 15.0, 13.0, 7],
	[["fdcbb0", "e6904e", "9e4539"], 14.0, 13.0, 5],
	[["7f708a", "625565", "3e3546"], 16.0, 15.0, 10],
	[["c7dcd0", "9babb2", "7f708a"], 14.0, 14.0, 12],
]
const FLOOR_H := 3.2

static var _cache: Dictionary = {}


static func mesh(path: String) -> ArrayMesh:
	var key := "%s %s" % [path, Real.on]
	if not _cache.has(key):
		Land.raw = true
		var st := MeshKit.begin()
		var what := path.trim_prefix("code/")
		match what:
			"cactus":
				_cactus(st, 1.3, [Vector3(-1, 0.45, 0.42), Vector3(1, 0.62, 0.32)])
			"cactus2":
				_cactus(st, 1.0, [Vector3(1, 0.4, 0.36)])
			"barrel_cactus":
				_ball(st, Vector3(0, 0.12, 0), 0.15, "239063", "165a4c")
				_ball(st, Vector3(0.02, 0.27, 0), 0.05, "cf657f", "a24b6f")
			"palm":
				_palm(st)
			"snowman":
				_snowman(st)
			_:
				_tower(st, int(what.trim_prefix("tower")))
		_cache[key] = MeshKit.finish(st)
		Land.raw = false
	return _cache[key]


static func tower_size(k: int) -> Vector3:
	return Vector3(TOWERS[k][1], FLOOR_H * int(TOWERS[k][3]) + 1.5, TOWERS[k][2])


static func _c(h: String) -> Color:
	return Color("#" + h)


## 8각 기둥 한 토막(왼쪽·뒤는 밝게, 오른쪽은 어둡게)
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, light: String, dark: String) -> void:
	var up := (b - a).normalized()
	var x := up.cross(Vector3(0.0, 0.05, 1.0)).normalized()
	var z := x.cross(up)
	for i in 8:
		var t0 := TAU * i / 8.0
		var t1 := TAU * (i + 1) / 8.0
		var o0 := x * cos(t0) + z * sin(t0)
		var o1 := x * cos(t1) + z * sin(t1)
		var n := o0 + o1
		var col := _c(light if n.x - n.z * 0.3 < 0.2 else dark)
		MeshKit.quad(st, a + o0 * r0, b + o0 * r1, b + o1 * r1, a + o1 * r0, col)
		MeshKit.tri(st, b, b + o1 * r1, b + o0 * r1, _c(light))


static func _ball(st: SurfaceTool, c: Vector3, r: float, light: String, dark: String) -> void:
	for j in 4:
		var p0 := PI * j / 4.0
		var p1 := PI * (j + 1) / 4.0
		for i in 8:
			var t0 := TAU * i / 8.0
			var t1 := TAU * (i + 1) / 8.0
			var q := func(p: float, t: float) -> Vector3: return c + Vector3(sin(p) * cos(t), cos(p), sin(p) * sin(t)) * r
			var a: Vector3 = q.call(p0, t0)
			var b: Vector3 = q.call(p0, t1)
			var d: Vector3 = q.call(p1, t1)
			var e: Vector3 = q.call(p1, t0)
			var mid := (a + b + d + e) * 0.25 - c
			MeshKit.quad(st, a, b, d, e, _c(light if mid.x - mid.y < r * 0.35 else dark))


## arms: x = 왼쪽(-1)/오른쪽(1), y = 갈라지는 높이, z = 팔 길이
static func _cactus(st: SurfaceTool, h: float, arms: Array) -> void:
	_tube(st, Vector3(0, -0.05, 0), Vector3(0, h * 0.94, 0), 0.1, 0.09, "1ebc73", "239063")
	_ball(st, Vector3(0, h * 0.94, 0), 0.09, "1ebc73", "239063")
	for a: Vector3 in arms:
		var elbow := Vector3(a.x * 0.27, a.y, 0)
		_tube(st, Vector3(0, a.y - 0.03, 0), elbow, 0.055, 0.06, "1ebc73", "239063")
		_ball(st, elbow, 0.062, "1ebc73", "239063")
		_tube(st, elbow, elbow + Vector3(0, a.z, 0), 0.06, 0.055, "1ebc73", "239063")
		_ball(st, elbow + Vector3(0, a.z, 0), 0.056, "1ebc73", "239063")


## 줄기가 살짝 굽은 야자수. 잎은 가운데가 꺾인 긴 마름모 두 장씩
static func _palm(st: SurfaceTool) -> void:
	var p := [Vector3(0, -0.02, 0), Vector3(0.03, 0.35, 0), Vector3(0.09, 0.7, 0.01), Vector3(0.18, 1.0, 0.02)]
	for i in 3:
		_tube(st, p[i], p[i + 1], 0.034 - i * 0.005, 0.03 - i * 0.005, "9e4539", "7a3045")
	if Real.on:
		return  # 시험판의 잎은 RealTree.palm이 잎 그림으로 단다
	palm_fronds(p[3], func(root: Vector3, mid: Vector3, tip: Vector3, side: Vector3, k: int) -> void:
		var light := _c("1ebc73" if k % 2 == 0 else "91db69")
		var dark := _c("239063")
		var drop := Vector3(0, -0.035, 0)
		MeshKit.quad(st, root, mid + side + drop, tip, mid, light)
		MeshKit.quad(st, root, mid, tip, mid - side + drop, dark))


static func palm_fronds(top: Vector3, put: Callable) -> void:
	for k in 9:
		var a := TAU * k / 9.0
		var out := Vector3(cos(a), 0, sin(a))
		var l := 0.36 + 0.05 * (k % 3)
		put.call(top, top + out * l * 0.55 + Vector3(0, 0.09, 0), top + out * l + Vector3(0, -0.1 - 0.05 * (k % 2), 0), out.cross(Vector3.UP) * 0.07, k)


static func _snowman(st: SurfaceTool) -> void:
	_ball(st, Vector3(0, 0.13, 0), 0.16, "ffffff", "9babb2")
	_ball(st, Vector3(0, 0.36, 0), 0.115, "ffffff", "9babb2")
	_ball(st, Vector3(0, 0.53, 0), 0.08, "ffffff", "9babb2")
	_tube(st, Vector3(0, 0.44, 0), Vector3(0, 0.475, 0), 0.09, 0.09, "e83b3b", "b33831")
	_tube(st, Vector3(0, 0.59, 0), Vector3(0, 0.61, 0), 0.09, 0.09, "3e3546", "2e222f")
	_tube(st, Vector3(0, 0.61, 0), Vector3(0, 0.7, 0), 0.055, 0.055, "3e3546", "2e222f")
	_tube(st, Vector3(0, 0.53, 0.07), Vector3(0, 0.53, 0.15), 0.018, 0.004, "f79617", "cd683d")


## 층마다 창문 띠가 있는 빌딩. 1층은 유리 가게와 차양
static func _tower(st: SurfaceTool, k: int) -> void:
	var t: Array = TOWERS[k]
	var cols: Array = t[0]
	var size := tower_size(k)
	var hx := size.x * 0.5
	var hz := size.z * 0.5
	MeshKit.box(st, Transform3D(Basis(), Vector3(0, size.y * 0.5, 0)), size, _c(cols[2]), _c(cols[0]), _c(cols[1]))
	MeshKit.box(st, Transform3D(Basis(), Vector3(hx * 0.3, size.y + 0.9, 0)), Vector3(4, 1.8, 4), _c(cols[2]), _c(cols[0]), _c(cols[1]))
	# 창문(벽에서 4cm 앞). 넓은 두 면은 창을 기둥으로 나눈다
	for f in int(t[3]):
		var y0 := f * FLOOR_H + (0.4 if f == 0 else 1.0)
		var y1 := f * FLOOR_H + 2.7
		var wins := 4 if f > 0 else 2
		for side: float in [-1.0, 1.0]:
			var glass := _c("8fd3ff" if side < 0.0 else "4d9be6")
			for w in wins:
				var a := -hx + 1.0 + (size.x - 2.0) * w / wins + 0.35
				var b := -hx + 1.0 + (size.x - 2.0) * (w + 1) / wins - 0.35
				var z: float = -side * (hz + 0.04)
				MeshKit.quad(st, Vector3(a, y0, z), Vector3(a, y1, z), Vector3(b, y1, z), Vector3(b, y0, z), glass)
			if f > 0:
				var x: float = side * (hx + 0.04)
				MeshKit.quad(st, Vector3(x, y0, -hz + 1.4), Vector3(x, y1, -hz + 1.4), Vector3(x, y1, hz - 1.4), Vector3(x, y0, hz - 1.4), glass)
	for side: float in [-1.0, 1.0]:
		var z: float = side * (hz + 0.7)
		var awn: String = ["e83b3b", "1ebc73", "f9c22b"][k % 3]
		MeshKit.quad(st, Vector3(-hx + 1, 3.1, side * hz), Vector3(hx - 1, 3.1, side * hz), Vector3(hx - 1, 2.6, z + side * 0.6), Vector3(-hx + 1, 2.6, z + side * 0.6), _c(awn))
