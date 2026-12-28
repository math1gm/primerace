class_name DriveFx
extends Node3D
## 주행 효과(시험판에서만, 내 차에만): 드리프트 바퀴 자국과 먼지, 빠를 때 바람 줄.
## 셋 다 메시 하나씩이라 그리는 횟수는 많아야 3번 는다. 움직임은 셰이더가 계산하고
## 여기서는 새로 생긴 자국·먼지만 넣고 오래된 것을 지운다. 규칙·충돌·기록과는 관계없다.

const MARKS := 300              # 바퀴 자국 조각 수(조각 하나 = MARK_STEP m)
const MARK_STEP := 0.55
const MARK_WIDE := 0.24
const MARK_LIFE := 7.0
const MARK_LIFT := 0.028        # 차선 색 띠(0.015)보다 조금 위
const PUFFS := 48
const PUFF_LIFE := 1.0
const PUFF_RATE := 30.0         # 드리프트할 때 1초에 생기는 먼지 수(화질 낮음이면 절반)
const STREAKS := 84
const CLOCK := 32.0             # 셰이더에 넘기는 시각은 이만큼마다 되감는다(16비트 소수라 큰 수는 거칠다)
const REAR_WHEELS: Array[Vector2] = [Vector2(0.50, 0.65), Vector2(0.40, 1.01), Vector2(0.35, 1.07)]  # 차 종류별 뒷바퀴 (x, z)

## 테마별 먼지 색과 바람 줄 색
const DUST: Array[Color] = [Color(0.82, 0.78, 0.70), Color(0.94, 0.97, 1.0), Color(0.86, 0.70, 0.48), Color(0.80, 0.80, 0.82)]
const WIND: Array[Color] = [Color(1.0, 1.0, 1.0), Color(0.62, 0.76, 0.95), Color(1.0, 0.95, 0.85), Color(1.0, 1.0, 1.0)]

const MARK_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float now;
uniform float life;
varying float k;
varying float power;
void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x, 32.0);
	power = INSTANCE_CUSTOM.y;
	k = 1.0 - smoothstep(life * 0.45, life, age);
}
void fragment() {
	float edge = 1.0 - smoothstep(0.62, 1.0, abs(UV.x * 2.0 - 1.0));
	float tread = 0.78 + 0.22 * step(0.12, abs(fract(UV.x * 3.0) - 0.5));
	ALBEDO = vec3(0.018, 0.017, 0.018);
	ALPHA = 0.62 * power * k * edge * tread;
}
"

const PUFF_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float now;
uniform float life;
uniform vec3 tint;
uniform sampler2D noise : repeat_enable, filter_linear_mipmap;
varying float k;
varying float seed;
// INSTANCE_CUSTOM = (생긴 시각, 무늬, 끝 크기, 도는 정도), 조각 색 = 처음 속도(m/s)
void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x, 32.0);
	seed = INSTANCE_CUSTOM.y;
	k = clamp(age / life, 0.0, 1.0);
	float size = mix(0.45, INSTANCE_CUSTOM.z, sqrt(k));
	float turn = INSTANCE_CUSTOM.w * (0.5 + age);
	vec2 q = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy * size;
	VERTEX = COLOR.rgb * (1.0 - exp(-0.8 * age)) / 0.8 + vec3(0.0, 0.7 * age, 0.0)
		+ INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(noise, UV * 0.35 + vec2(seed, seed * 1.7)).r * 3.2 - 1.6;
	float a = 1.0 - smoothstep(0.15, 1.0, length(p) + n * 0.5);
	ALBEDO = tint * (0.86 + 0.20 * n);
	// 카메라 바로 앞 먼지는 지워 시야를 가리지 않게
	ALPHA = a * pow(1.0 - k, 1.4) * smoothstep(0.0, 0.06, k) * 0.80 * smoothstep(0.8, 2.6, -VERTEX.z);
}
"

const STREAK_CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform float run;
uniform float power;
uniform float keep = 1.0;
uniform vec3 tint;
varying float a;
// UV.x = 옆(-1/1), UV.y = 앞뒤(0/1), COLOR = (각도, 반지름, 시작 자리, 남길 순서)
void vertex() {
	float f = fract(COLOR.b + run / 40.0);
	float z = -40.0 * (1.0 - f) - UV.y * (1.5 + 5.0 * power);
	float ang = COLOR.r * TAU;
	vec2 d = vec2(cos(ang), sin(ang));
	float r = 3.2 + COLOR.g * 4.5;
	vec3 p = vec3(d * r + vec2(-d.y, d.x) * UV.x * 0.042, z);
	a = power * smoothstep(0.1, 0.5, f) * (1.0 - UV.y) * smoothstep(-0.4, -3.0, z) * step(COLOR.a, keep);
	VERTEX = p;
}
void fragment() {
	ALBEDO = tint;
	ALPHA = a * 0.85 * (1.0 - abs(UV.x));
}
"

var marks: MultiMeshInstance3D
var puffs: MultiMeshInstance3D
var streaks: MeshInstance3D
var wheel := Vector2.ZERO
var wind := 0.0                 # 바람 줄 세기 0~1
var _mark_mat: ShaderMaterial
var _puff_mat: ShaderMaterial
var _streak_mat: ShaderMaterial
var _now := 0.0
var _run := 0.0
var _last: Array[Vector3] = [Vector3.INF, Vector3.INF]
var _mark_ring := Ring.new(MARKS, MARK_LIFE)
var _puff_ring := Ring.new(PUFFS, PUFF_LIFE)
var _owed := 0.0
var _rng := RandomNumberGenerator.new()


## 차례로 덮어쓰는 칸과 각 칸이 생긴 시각. 수명이 지난 칸을 오래된 것부터 내준다.
class Ring:
	var born: PackedFloat64Array = []
	var life := 1.0
	var head := 0        # 지금까지 넣은 수
	var tail := 0        # 지금까지 지운 수

	func _init(n: int, seconds: float) -> void:
		born.resize(n)
		life = seconds

	func push(now: float) -> int:
		var i := head % born.size()
		born[i] = now
		head += 1
		tail = maxi(tail, head - born.size())
		return i

	func pop_old(now: float) -> int:
		if tail >= head or now - born[tail % born.size()] < life:
			return -1
		tail += 1
		return (tail - 1) % born.size()

	func alive() -> int:
		return head - tail


func setup(cam: Camera3D, kind: int) -> void:
	wheel = RealCar.rear(kind) if RealCar.use() else REAR_WHEELS[kind]
	_rng.seed = 7
	_mark_mat = _material(MARK_CODE)
	_mark_mat.render_priority = -1
	_mark_mat.set_shader_parameter("life", MARK_LIFE)
	marks = _instances(MARKS, _flat_quad(), _mark_mat)
	_puff_mat = _material(PUFF_CODE)
	_puff_mat.set_shader_parameter("life", PUFF_LIFE)
	_puff_mat.set_shader_parameter("noise", Real.tex("concrete.webp"))
	puffs = _instances(PUFFS, QuadMesh.new(), _puff_mat)
	(puffs.multimesh.mesh as QuadMesh).size = Vector2(1, 1)
	_streak_mat = _material(STREAK_CODE)
	_streak_mat.render_priority = 10
	_streak_mat.set_shader_parameter("tint", WIND[Land.now])
	streaks = MeshInstance3D.new()
	streaks.mesh = _streak_mesh()
	streaks.material_override = _streak_mat
	streaks.custom_aabb = AABB(Vector3(-9, -9, -50), Vector3(18, 18, 50))
	streaks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	streaks.visible = false
	cam.add_child(streaks)


static func _material(code: String) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = code
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func _instances(n: int, mesh: Mesh, mat: ShaderMaterial) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	for i in n:
		mm.set_instance_transform(i, _gone())
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20000, -100, -20000), Vector3(40000, 300, 40000))
	mi.visible = false
	add_child(mi)
	return mi


## 지운 조각: 땅속 깊이 크기 0으로
static func _gone() -> Transform3D:
	return Transform3D(Basis.from_scale(Vector3.ZERO), Vector3(0, -900, 0))


static func _flat_quad() -> Mesh:
	var m := PlaneMesh.new()
	m.size = Vector2(1, 1)
	return m


static func _streak_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in STREAKS:
		var c := Color(rng.randf(), rng.randf(), rng.randf(), (i + 0.5) / STREAKS)
		for q: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_color(c)
			st.set_uv(q)
			st.add_vertex(Vector3.ZERO)
	return st.commit()


## 레이스가 한 걸음 갈 때마다. car: 차가 놓인 자리(기울기·방향), slide: 드리프트로 돌아간 각도, dark: 터널 안
func update(dt: float, kart: Kart, car: Transform3D, slide: float, dark: bool) -> void:
	_now += dt
	var on := kart.drifting and kart.speed > 6.0
	var body := car * Transform3D(Basis(Vector3.UP, slide), Vector3.ZERO)
	for side in 2:
		var p := body * Vector3(wheel.x * (side * 2 - 1), MARK_LIFT, wheel.y)
		if not on:
			_last[side] = Vector3.INF
		elif _last[side] == Vector3.INF or _last[side].distance_to(p) > 6.0:
			_last[side] = p
		elif _last[side].distance_to(p) >= MARK_STEP:
			_add_mark(_last[side], p, car.basis.y, clampf(kart.drift_time * 2.5, 0.25, 1.0))
			_last[side] = p
	if on:
		_owed += dt * PUFF_RATE * (0.5 if Real.low else 1.0)
		while _owed >= 1.0:
			_owed -= 1.0
			_add_puff(body, kart)
	_expire()

	var want := clampf((kart.speed / Kart.TOP - 1.08) / 0.8, 0.0, 1.0)
	wind = lerpf(wind, want, 1.0 - exp(-dt * 5.0))
	if want == 0.0 and wind < 0.02:
		wind = 0.0
	_run += dt * kart.speed * 1.3
	streaks.visible = wind > 0.0
	if streaks.visible:
		_streak_mat.set_shader_parameter("run", fposmod(_run, 40.0))
		_streak_mat.set_shader_parameter("power", wind)
		_streak_mat.set_shader_parameter("keep", 0.5 if Real.low else 1.0)
	marks.visible = _mark_ring.alive() > 0
	puffs.visible = _puff_ring.alive() > 0
	_mark_mat.set_shader_parameter("now", fposmod(_now, CLOCK))
	_puff_mat.set_shader_parameter("now", fposmod(_now, CLOCK))
	var c := DUST[Land.now] * (0.32 if dark else 1.0)
	if Real.dusk:
		c *= Color(0.92, 0.74, 0.76)  # 빛을 계산하지 않는 먼지도 노을빛에 맞춘다
	_puff_mat.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))


func _add_mark(a: Vector3, b: Vector3, up: Vector3, power: float) -> void:
	var i := _mark_ring.push(_now)
	var along := (b - a) * 1.12  # 이음매가 보이지 않게 조금 겹친다
	var side := along.cross(up).normalized() * MARK_WIDE
	marks.multimesh.set_instance_transform(i, Transform3D(Basis(side, up, along), (a + b) * 0.5))
	marks.multimesh.set_instance_custom_data(i, Color(fposmod(_now, CLOCK), power, 0, 0))


func _add_puff(body: Transform3D, kart: Kart) -> void:
	var i := _puff_ring.push(_now)
	var side := (_puff_ring.head % 2) * 2 - 1
	var at := body * Vector3(wheel.x * side, 0.15, wheel.y + 0.2)
	var go := Vector3(0, 0, -1).rotated(Vector3.UP, kart.move_yaw) * kart.speed
	# 미끄러지는 바깥쪽으로 흩어진다
	var vel := go * 0.92 + body.basis.x * (kart.drift_dir * -2.2 + side * 0.8 + _rng.randf_range(-0.8, 0.8)) + Vector3(0, _rng.randf_range(0.4, 1.5), 0)
	puffs.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, at))
	puffs.multimesh.set_instance_color(i, Color(vel.x, vel.y, vel.z))
	puffs.multimesh.set_instance_custom_data(i, Color(fposmod(_now, CLOCK), _rng.randf(), _rng.randf_range(1.1, 1.9), _rng.randf_range(-1.6, 1.6)))


func _expire() -> void:
	var i := _mark_ring.pop_old(_now)
	while i >= 0:
		marks.multimesh.set_instance_transform(i, _gone())
		i = _mark_ring.pop_old(_now)
	i = _puff_ring.pop_old(_now)
	while i >= 0:
		puffs.multimesh.set_instance_transform(i, _gone())
		i = _puff_ring.pop_old(_now)
