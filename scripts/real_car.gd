class_name RealCar
extends RefCounted
## 사실적인 차와 운전자(카트·포뮬러·스포츠카). 모형과 질감은 tools/cars의 코드가 만들어 assets/real/cars에 넣는다.
## 내 차는 자세한 모형, 다른 차는 가벼운 모형(light)을 쓴다. 가벼운 모형도 삼각형 3천 개쯤으로 예전 차와 비슷하다.
## 노드 이름은 예전 차와 같다: wheel로 시작하는 노드가 바퀴, character가 운전자.
## 고른 색은 그림에 굽지 않고 셰이더에서 입힌다: 최종 색 = 나머지 색(_c) + 고른 색 × 색 자리(_p)

const DIR := "res://assets/real/cars/"
const KINDS: Array[String] = ["kart", "formula", "future"]
const SIZE: Array[float] = [1.46, 1.15, 1.15]     # 모형 1m → 게임 몇 m
## 오른쪽 바퀴 중심(가로, 앞뒤)과 반지름, 운전자를 올리거나 내리는 높이. tools/cars/models.py의 RIG와 같아야 한다(tests가 비교)
const FRONT: Array[Vector3] = [Vector3(0.56, 0.130, 0.56), Vector3(0.66, 0.240, 0.90), Vector3(0.64, 0.240, 0.92)]
const BACK: Array[Vector3] = [Vector3(0.58, 0.140, -0.50), Vector3(0.64, 0.260, -1.02), Vector3(0.64, 0.260, -0.92)]
const DRIVER_Y: Array[float] = [0.0, -0.09, -0.10]
const PAINT := 0.85         # 고른 색을 실제 도장처럼 조금 어둡게
const SUIT := 1.0
const HAND_TURN := 0.6      # 끝까지 꺾었을 때 핸들과 손이 도는 각도(rad)

const CAR_CODE := "
shader_type spatial;
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pack_map : filter_linear_mipmap;
uniform sampler2D bump_map : hint_normal, filter_linear_mipmap;
uniform vec3 paint;
void fragment() {
	vec3 rest = texture(color_map, UV).rgb;
	vec3 pack = texture(pack_map, UV).rgb;
	ALBEDO = rest + paint * pack.r;
	ROUGHNESS = pack.g;
	METALLIC = pack.b;
	NORMAL_MAP = texture(bump_map, UV).xyz;
	// 하늘색 띠와 빨간 뒷등은 스스로 빛난다
	float glow = smoothstep(0.45, 0.7, rest.b - rest.r) + smoothstep(0.55, 0.8, rest.r - rest.g - rest.b);
	EMISSION = rest * glow * 1.4;
}
"

## 운전자는 뼈대 없이 셰이더로 움직인다. 정점 색: r = 몸을 따라 기우는 정도, g = 머리, b = 핸들을 잡은 손
const DRIVER_CODE := "
shader_type spatial;
uniform sampler2D color_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D pack_map : filter_linear_mipmap;
uniform sampler2D bump_map : hint_normal, filter_linear_mipmap;
uniform vec3 suit;
uniform vec3 helmet;
uniform mat3 lean = mat3(1.0);
uniform float look = 0.0;
uniform float duck = 0.0;
uniform float turn = 0.0;
const vec3 SEAT = vec3(0.0, 0.22, -0.33);
const vec3 NECK = vec3(0.0, 0.73, -0.37);
const vec3 WHEEL = vec3(0.0, 0.50, 0.13);
const vec3 AXIS = vec3(0.0, 0.7828, -0.6222);

vec3 around(vec3 v, vec3 k, float a) {
	return v * cos(a) + cross(k, v) * sin(a) + k * dot(k, v) * (1.0 - cos(a));
}

vec3 pose(vec3 v, vec3 w, float at) {   // at: 자리는 1, 방향(법선)은 0
	v = around(v - WHEEL * at, AXIS, turn * w.b) + WHEEL * at;
	v = around(v - NECK * at, vec3(0.0, 1.0, 0.0), look * w.g) + NECK * at;
	vec3 d = v - SEAT * at;
	d = mix(d, lean * d, w.r);
	d.y -= duck * 0.06 * w.r * at;
	return d + SEAT * at;
}

void vertex() {
	VERTEX = pose(VERTEX, COLOR.rgb, 1.0);
	NORMAL = normalize(pose(NORMAL, COLOR.rgb, 0.0));
	TANGENT = normalize(pose(TANGENT, COLOR.rgb, 0.0));
	BINORMAL = normalize(pose(BINORMAL, COLOR.rgb, 0.0));
}

void fragment() {
	vec3 pack = texture(pack_map, UV).rgb;
	ALBEDO = texture(color_map, UV).rgb + helmet * pack.r + suit * pack.b;
	ROUGHNESS = pack.g;
	METALLIC = 0.0;
	NORMAL_MAP = texture(bump_map, UV).xyz;
}
"

static var on := true          # false면 예전 차(비교용)
static var _meshes: Dictionary = {}
static var _shaders: Dictionary = {}
static var _paints: Dictionary = {}


static func use() -> bool:
	return Real.on and on


## 차 한 대. light면 가벼운 모형
static func build(look: Look, light: bool) -> Node3D:
	var kind := KINDS[look.kind]
	var tail := "_light" if light else ""
	var root := Node3D.new()
	root.name = "Car"
	var m := Node3D.new()
	m.name = "Model"
	m.rotation.y = PI      # 모형은 +z를 보고 있다(예전 차와 같다)
	m.scale = Vector3.ONE * SIZE[look.kind]
	root.add_child(m)
	var parts := _load(kind + tail)
	var body := _paint(kind + tail, look)
	var wheels: Array[Node3D] = []
	m.add_child(_part("chassis", parts["chassis"], body))
	for front: bool in [true, false]:
		var at := (FRONT if front else BACK)[look.kind]
		for side: float in [-1.0, 1.0]:   # -1 = 오른쪽(모형이 뒤돌아 있으므로)
			var hub := Node3D.new()
			hub.name = "wheel-%s-%s" % ["front" if front else "back", "right" if side < 0.0 else "left"]
			hub.position = Vector3(at.x * side, at.y, at.z)
			var tyre := _part("tyre", parts["front" if front else "back"], body)
			tyre.rotation.y = 0.0 if side < 0.0 else PI
			hub.add_child(tyre)
			m.add_child(hub)
			wheels.append(hub)
	var people := _load("driver" + tail)
	var mat := _material("driver" + tail, DRIVER_CODE)
	mat.set_shader_parameter("suit", _linear(look.body_color(), SUIT))
	mat.set_shader_parameter("helmet", _linear(look.helmet_color(), 1.0))
	var who := _part("character", people["body"], mat)
	who.position.y = DRIVER_Y[look.kind]
	m.add_child(who)
	if look.kind == 0:             # 다른 차는 다리가 차 안에 들어가 보이지 않는다
		m.add_child(_part("legs", people["legs"], mat))
	root.add_child(Driver.make_real(mat, wheels))
	return root


## 뒷바퀴 자리(가로, 뒤쪽) m: 바퀴 자국과 먼지가 나오는 곳
static func rear(kind: int) -> Vector2:
	return Vector2(BACK[kind].x, -BACK[kind].z) * SIZE[kind]


static func _linear(c: Color, k: float) -> Vector3:
	var l := c.srgb_to_linear()
	return Vector3(l.r, l.g, l.b) * k


static func _part(name_: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.material_override = mat
	return mi


## glb 안의 메시를 이름별로
static func _load(file: String) -> Dictionary:
	if not _meshes.has(file):
		var scene := (load(DIR + file + ".glb") as PackedScene).instantiate()
		var out := {}
		for n in scene.find_children("*", "MeshInstance3D", true, false):
			out[String(n.name)] = (n as MeshInstance3D).mesh
		scene.free()
		_meshes[file] = out
	return _meshes[file]


static func _material(file: String, code: String) -> ShaderMaterial:
	if not _shaders.has(code):
		var sh := Shader.new()
		sh.code = code
		_shaders[code] = sh
	var m := ShaderMaterial.new()
	m.shader = _shaders[code]
	for p: Array in [["color_map", "_c"], ["pack_map", "_p"], ["bump_map", "_n"]]:
		m.set_shader_parameter(p[0], load(DIR + file + String(p[1]) + ".webp"))
	return m


## 같은 종류·같은 색 차는 재질을 함께 쓴다
static func _paint(file: String, look: Look) -> ShaderMaterial:
	var key := "%s %d" % [file, look.body]
	if not _paints.has(key):
		var m := _material(file, CAR_CODE)
		m.set_shader_parameter("paint", _linear(look.body_color(), PAINT))
		_paints[key] = m
	return _paints[key]
