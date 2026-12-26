class_name Scarf
extends MeshInstance3D
## 운전자 목도리(시험판에서만): 목에 두른 고리와 뒤로 휘날리는 띠.
## 차가 움직인 만큼 맞바람을 계산해 셰이더가 띠를 휜다. 띠 끝은 바람을 늦게 따라가므로
## 커브에서는 바깥으로 흔들리고, 멈추면 차 뒤에 내려앉는다. 물리 계산이 없어 30대가 모두 매도 가볍다.

const SEGMENTS := 14
const SEEN := 45.0              # 다른 차 목도리는 이 거리 안에서만 그린다
const HANG := Vector3(0, -0.7, 0.7)  # 바람이 없을 때 띠 방향(차 뒤쪽 아래)
const FULL_WIND := 0.45         # 최고 속도의 이만큼이면 띠가 다 펴진다
const NEAR_LAG := 9.0
const FAR_LAG := 3.2
const GUST := 0.30            # 옆에서 부는 잔바람: 뒤에서 봐도 띠가 S자로 흔들려 보이게
const TELEPORT := 90.0          # 이보다 빠르면 자리를 옮긴 것으로 보고 바람으로 치지 않는다(m/s)

## 차 종류별 운전자 헬멧 중심·반지름과 차 뒤쪽 윗면(높이, 끝 z). 띠가 차를 뚫지 않게 한다.
const FIT: Array[Dictionary] = [
	{"at": Vector3(0, 1.58, 0.16), "r": 0.80, "deck": 1.24, "rear": 1.15},
	{"at": Vector3(0, 0.96, 0.24), "r": 0.46, "deck": 0.80, "rear": 1.45},
	{"at": Vector3(0, 1.03, -0.13), "r": 0.46, "deck": 0.98, "rear": 1.65},
]
## 차 색마다 눈에 띄는 목도리 색(Look.BODY_COLORS 순서). 고르는 항목을 늘리지 않으려고 차 색에서 정한다.
const COLORS: Array[String] = ["e0a21e", "c02626", "2d58b0", "d9771c", "e0ac28", "c02626", "3a5ab4", "c02626"]

const CODE := "
shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color;
uniform vec3 near_dir;
uniform vec3 far_dir;
uniform vec3 root;
uniform mat4 tilt;
uniform float phase;
uniform float wave;
uniform float len;
uniform float wide;
uniform float deck;
uniform float rear;
varying float along;
varying float band;
varying float across_uv;

vec3 path(float t) {
	vec3 p = root + (near_dir * t + (far_dir - near_dir) * t * t * 0.5) * len;
	float a = wave * smoothstep(0.0, 0.35, t) * len;
	p.y += sin(phase - t * 7.0) * 0.10 * a * (0.5 + t);
	p.x += sin(phase * 0.77 - t * 5.2 + 1.3) * 0.12 * a * (0.4 + t);
	// 차 윗면보다 아래로는 내려가지 않는다
	p.y = max(p.y, mix(deck, 0.2, smoothstep(rear, rear + 0.35, p.z)) + 0.02 * t);
	return p;
}

void vertex() {
	band = COLOR.r;
	along = UV.y;
	across_uv = UV.x;
	if (COLOR.r > 0.5) {
		vec3 p = path(UV.y);
		vec3 dir = normalize(path(UV.y + 0.04) - p);
		float twist = sin(phase * 0.6 - UV.y * 3.6) * 0.75 * wave * UV.y;
		vec3 across = normalize(vec3(cos(twist), sin(twist), 0.0));
		across = normalize(across - dir * dot(across, dir));
		VERTEX = p + across * UV.x * wide * mix(0.62, 1.0, smoothstep(0.0, 0.3, UV.y));
		NORMAL = normalize(cross(dir, across));
	} else {
		// 목에 두른 고리는 운전자 몸을 따라 기운다
		VERTEX = (tilt * vec4(VERTEX, 1.0)).xyz;
		NORMAL = normalize(mat3(tilt) * NORMAL);
	}
}

void fragment() {
	vec3 c = tint;
	if (band > 0.5) {
		// 끝쪽 줄무늬 두 개
		float s = step(0.76, along) * step(along, 0.82) + step(0.88, along) * step(along, 0.94);
		c = mix(c, vec3(0.80, 0.77, 0.70), s);
		// 뜨개 골과, 목에 가까운 쪽의 그늘
		c *= mix(0.80, 1.0, abs(sin(across_uv * 12.0))) * mix(0.62, 1.0, smoothstep(0.0, 0.22, along));
	} else {
		c *= 0.82;
	}
	ALBEDO = c * 0.78;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"

static var _shader: Shader
static var _meshes: Dictionary = {}

var kind := 0
var mat: ShaderMaterial
var near := Vector3.ZERO    # 띠 뿌리가 느끼는 바람(월드 방향)
var far := Vector3.ZERO     # 띠 끝이 느끼는 바람(늦게 따라간다)
var wind := 0.0             # 0 = 멈춤, 1 = 다 펴짐
var root := Vector3.ZERO    # 띠가 매달린 자리(차 기준, 몸이 바로 있을 때)
var tilt := Transform3D.IDENTITY   # 운전자 몸이 기운 만큼
var _phase := 0.0
var _was := Vector3.ZERO
var _known := false


static func make(look: Look) -> Scarf:
	var s := Scarf.new()
	s.name = "Scarf"
	s.kind = look.kind
	s.mesh = _mesh(look.kind)
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var fit := FIT[look.kind]
	var r: float = fit["r"]
	s.mat = ShaderMaterial.new()
	s.mat.shader = _shader
	s.mat.set_shader_parameter("tint", Color("#" + COLORS[look.body]))
	s.root = (fit["at"] as Vector3) + Vector3(0, -0.52 * r, 0.80 * r)
	s.mat.set_shader_parameter("wide", 0.21 * r)
	s.mat.set_shader_parameter("deck", fit["deck"])
	s.mat.set_shader_parameter("rear", fit["rear"])
	s.material_override = s.mat
	s._phase = look.body * 1.7 + look.helmet * 0.9   # 차마다 다르게 물결치게
	s.follow(Transform3D.IDENTITY)
	s.set_long(false)
	s._send(Basis.IDENTITY, HANG, HANG)
	return s


## 운전자가 기울면 고리와 띠 뿌리만 따라간다.
## 띠까지 통째로 돌리면 '차 윗면 아래로 내려가지 않기'도 함께 기울어 띠가 차를 뚫거나 옆으로 뻗는다.
func follow(t: Transform3D) -> void:
	tilt = t
	mat.set_shader_parameter("tilt", t)
	mat.set_shader_parameter("root", t * root)


## 내 차 목도리는 길고 그림자도 진다. 다른 차는 짧고 가까이 있을 때만 그린다.
func set_long(on: bool) -> void:
	var r: float = FIT[kind]["r"]
	var length := (1.25 if on else 0.8) + r * 0.5
	mat.set_shader_parameter("len", length)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end = 0.0 if on else SEEN
	var c: Vector3 = FIT[kind]["at"]
	custom_aabb = AABB(c - Vector3(1, 1, 1) * (length + r), Vector3(2, 2, 2) * (length + r))


func _process(dt: float) -> void:
	if dt <= 0.0:
		return
	var at := global_position
	blow((at - _was) / dt if _known else Vector3.ZERO, dt)
	_was = at
	_known = true


## vel: 차의 월드 속도(m/s)
func blow(vel: Vector3, dt: float) -> void:
	var b := global_basis if is_inside_tree() else Basis.IDENTITY
	var hang := (b * HANG).normalized()
	if near == Vector3.ZERO:
		near = hang
		far = hang
	var speed := vel.length()
	if speed > TELEPORT:
		return
	wind = smoothstep(0.0, FULL_WIND, speed / Kart.TOP)
	var want := hang
	if speed > 0.1:
		var gust := b.x * GUST * sin(_phase * 0.21) * sin(_phase * 0.083 + 1.0)
		want = hang.lerp(-vel / speed + Vector3(0, -0.02, 0) + gust, wind).normalized()
	near = near.lerp(want, 1.0 - exp(-dt * NEAR_LAG)).normalized()
	far = far.lerp(want, 1.0 - exp(-dt * FAR_LAG)).normalized()
	_phase = fposmod(_phase + dt * (2.0 + 11.0 * wind), TAU * 100.0)
	_send(b, near, far)


func _send(b: Basis, n: Vector3, f: Vector3) -> void:
	var inv := b.inverse()
	mat.set_shader_parameter("near_dir", inv * n)
	mat.set_shader_parameter("far_dir", inv * f)
	mat.set_shader_parameter("phase", _phase)
	mat.set_shader_parameter("wave", 0.12 + 0.88 * wind)


## 띠(색 r = 1, UV = 가로 -1..1·세로 0..1)와 목에 두른 고리(색 r = 0)
static func _mesh(k: int) -> ArrayMesh:
	if _meshes.has(k):
		return _meshes[k]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in SEGMENTS:
		for j in 2:
			var quad: Array[Vector2] = [Vector2(j - 1, i), Vector2(j, i), Vector2(j, i + 1), Vector2(j - 1, i), Vector2(j, i + 1), Vector2(j - 1, i + 1)]
			for q in quad:
				st.set_color(Color(1, 0, 0))
				st.set_uv(Vector2(q.x, q.y / SEGMENTS))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(q.x, 0, q.y))
	var c: Vector3 = FIT[k]["at"]
	var r: float = FIT[k]["r"]
	var mid := c + Vector3(0, -0.70 * r, 0.02 * r)
	var ring := func(a: int, b: int) -> Array[Vector3]:
		var ta := TAU * a / 18.0
		var tb := TAU * b / 7.0
		var out := Vector3(cos(ta), 0, sin(ta))
		var n := out * cos(tb) + Vector3.UP * sin(tb)
		var fold := 1.0 + 0.10 * sin(ta * 5.0)   # 도톰하게 접힌 느낌
		return [mid + out * r * 0.76 + n * r * 0.19 * fold, n]
	for a in 18:
		for b in 7:
			for p: Array[Vector3] in [ring.call(a, b), ring.call(a + 1, b), ring.call(a + 1, b + 1), ring.call(a, b), ring.call(a + 1, b + 1), ring.call(a, b + 1)]:
				st.set_color(Color(0, 0, 0))
				st.set_uv(Vector2.ZERO)
				st.set_normal(p[1])
				st.add_vertex(p[0])
	_meshes[k] = st.commit()
	return _meshes[k]
