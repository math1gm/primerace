class_name Real
extends RefCounted
## 현실적인 디자인. 2026-12-26부터 학생 주소의 기본 디자인이다(다른 파일 주석의 "시험판"은 이 디자인을 말한다).
## 처음 디자인(픽셀, 팔레트 44색)은 내보내기 설정 "Classic"(기능 이름 classic)에서만 켜진다.
## 설정 "Trial"(기능 이름 trial)은 같은 디자인에 "디자인 시험판" 표시만 붙는다. 다음 변경을 먼저 보여 줄 때 쓴다.
## 규칙·주행·문제는 같고 그리는 방법만 다르다:
## - 3D는 640×360 화면 뒤의 높은 해상도 화면에 따로 그린다(글자·버튼은 그대로)
## - MeshKit의 팔레트 색을 재질(아스팔트·잔디·콘크리트·페인트·물·모래)로 바꿔 질감과 햇빛·그림자를 입힌다
## - 나무는 잎 그림을 단 나무(RealTree)로 바꾼다. 그림은 모두 tools/real_art.py가 만든다

const DIR := "res://assets/real/"
const MAX_LINES := 720       # 3D를 그리는 최대 세로 해상도(학교 기기 부담 때문에)
const LOW_LINES := 432       # 화질 '낮음'일 때
const TREE_SEEN := 420.0
const TUFT_SEEN := 65.0
const SHADOW_FAR := 90.0
## 노을 해: 높이 16°, 출발 방향의 왼쪽 55°. 갈림길은 모두 출발 방향을 보므로 해가 보기 표지판 뒤에 오지 않는다.
## 하늘 그림(tools/real_art.py의 DUSK_SUN)과 같은 방향이어야 한다.
const DUSK_SUN := Vector2(-16.0, -125.0)
const SIGN_GLOW := 1.15       # 노을에서 보기 표지판이 스스로 내는 빛(낮에는 절반)
const RAY_LEAN := 1.5        # 노을 빛줄기가 눕는 정도(높이 1m당). 실제 각도로 눕히면 도로를 가로질러 앞을 가린다

enum { PAINT, ASPHALT, GRASS, CONCRETE, WATER, SAND, GLOW, SNOW, GLASS, MATTE, SIGN }

## 테마별 땅 재질(LOOKS보다 먼저 본다)
const LAND_LOOKS := [
	{},
	{"1ebc73": [SNOW, "e9eef4"], "239063": [SNOW, "e9eef4"], "165a4c": [SNOW, "cfd8e2"], "4d9be6": [SNOW, "a9c6d4"], "e6904e": [SNOW, "d8dde2"]},
	{"1ebc73": [SAND, "b2916b"], "239063": [SAND, "b2916b"], "165a4c": [SAND, "8f6a4a"]},
	{"1ebc73": [CONCRETE, "8a8985"], "239063": [CONCRETE, "8a8985"], "165a4c": [CONCRETE, "686764"]},
]

## 팔레트 색 → [재질, 실제 색]. 없는 색은 페인트로 보고 채도만 조금 낮춘다.
const LOOKS := {
	"7f708a": [ASPHALT, "57565a"], "625565": [ASPHALT, "555458"],
	"1ebc73": [GRASS, "ffffff"], "239063": [GRASS, "ffffff"], "165a4c": [GRASS, "c8d0c0"],
	"c7dcd0": [CONCRETE, "aeaca5"], "9babb2": [CONCRETE, "8f8d87"], "ffffff": [PAINT, "c9c7c0"],
	"484a77": [CONCRETE, "6f6d69"], "323353": [CONCRETE, "4c4b49"], "3e3546": [CONCRETE, "3b3a3c"], "2e222f": [CONCRETE, "242326"],
	"e83b3b": [SIGN, "c81c26"], "4d65b4": [SIGN, "1f68cc"], "f79617": [SIGN, "e28e1e"], "905ea9": [SIGN, "8c4aa8"],
	"f9c22b": [PAINT, "e0a81c"], "fbff86": [GLOW, "fff3b0"], "0eaf9b": [GLOW, "bfe8dc"],
	"4d9be6": [WATER, "2c4a50"], "e6904e": [SAND, "b59a72"], "cd683d": [SAND, "8a6238"], "9e4539": [SAND, "6d4a2c"], "7a3045": [SAND, "4e3524"],
}

const SURFACE_CODE := "
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D concrete : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sign_glow = 0.0;
varying vec3 wp;
varying flat vec4 look;

vec3 to_linear(vec3 c) { return pow(c, vec3(2.2)); }

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	look = COLOR;
}

void fragment() {
	// 면이 납작한 도형이라 법선은 화면 미분으로 구한다(늘 카메라를 보는 쪽)
	vec3 n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX)));
	n *= dot(n, VERTEX) > 0.0 ? -1.0 : 1.0;
	vec3 wn = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.6 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	int kind = int(look.a * 16.0 + 0.5);
	vec3 col = to_linear(look.rgb);
	float broad = texture(concrete, uv * 0.013).r * 4.0;   // 넓은 얼룩(평균 약 1)
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	if (kind == 1) {
		float d = texture(asphalt, uv * 0.66).r * 4.9;
		col *= d * mix(0.8, 1.2, clamp(broad - 0.45, 0.0, 1.0));
		vec3 t = texture(asphalt_n, uv * 0.66).xyz * 2.0 - 1.0;
		if (an.y > 0.6) {
			n = normalize(n + (VIEW_MATRIX * vec4(t.x, 0.0, -t.y, 0.0)).xyz * 0.55);
		}
		ROUGHNESS = 0.82;
	} else if (kind == 2) {
		vec3 near_g = texture(grass, uv * 0.31).rgb;
		vec3 far_g = texture(grass, uv.yx * 0.047).rgb;
		col *= mix(near_g, far_g, 0.35) * mix(vec3(1.55, 1.45, 1.0), vec3(1.0, 1.25, 1.0), clamp(broad * 1.4 - 0.9, 0.0, 1.0)) * 0.8;
		ROUGHNESS = 1.0;
		SPECULAR = 0.1;
	} else if (kind == 3) {
		col *= mix(1.0, texture(concrete, uv * 0.23).r * 4.67, 0.4) * mix(0.85, 1.1, clamp(broad - 0.4, 0.0, 1.0));
		// 콘크리트 벽 아래쪽 때
		col *= an.y < 0.5 ? mix(0.8, 1.0, smoothstep(0.0, 0.5, fract(wp.y * 0.999))) : 1.0;
	} else if (kind == 4) {
		float w = texture(concrete, wp.xz * 0.05 + vec2(TIME * 0.012, TIME * 0.007)).r - texture(concrete, wp.zx * 0.07 - vec2(TIME * 0.01)).r;
		n = normalize(n + (VIEW_MATRIX * vec4(w, 0.0, -w, 0.0)).xyz * 1.6);
		ROUGHNESS = 0.08;
		SPECULAR = 0.6;
	} else if (kind == 5) {
		// 모래: 바람 물결
		float wave = sin(uv.x * 2.1 + uv.y * 3.4 + broad * 5.0) * 0.5 + 0.5;
		col *= mix(1.0, texture(asphalt, uv * 0.3).r * 4.67, 0.35) * mix(0.9, 1.06, wave) * mix(0.85, 1.1, clamp(broad - 0.5, 0.0, 1.0));
	} else if (kind == 7) {
		// 눈: 넓게 물결치는 밝기와 고운 반짝임
		float drift = texture(concrete, uv * 0.035).r * 4.67;
		col *= mix(0.86, 1.04, clamp(drift - 0.5, 0.0, 1.0)) * mix(0.94, 1.06, texture(asphalt, uv * 0.9).r);
		ROUGHNESS = 0.7;
	} else if (kind == 8) {
		// 유리창: 창틀과 하늘 반사
		vec2 f = fract(uv * vec2(0.8, 0.62));
		float frame = step(f.x, 0.06) + step(f.y, 0.05);
		col = mix(col, vec3(0.35), clamp(frame, 0.0, 1.0));
		ROUGHNESS = frame > 0.0 ? 0.7 : 0.08;
		METALLIC = frame > 0.0 ? 0.0 : 0.55;
	} else if (kind == 9) {
		col *= mix(0.9, 1.08, clamp(broad - 0.5, 0.0, 1.0));
	} else if (kind == 6) {
		EMISSION = col * 0.9;
	} else {
		// 페인트: 군데군데 닳아 아스팔트가 비친다
		float worn = smoothstep(0.30, 0.42, texture(asphalt, uv * 0.42).r + 0.35 * (broad - 1.0));
		col = mix(col, col * 0.62, worn);
		ROUGHNESS = 0.55;
		if (kind == 10) {
			// 보기 A~D의 색: 스스로 조금 빛나게 해서 그늘이나 노을빛에서도 빨강·파랑·주황·보라가 서로 구별되게
			vec3 own = to_linear(look.rgb);
			EMISSION = own * sign_glow;
			col *= 1.0 - 0.7 * min(sign_glow, 1.0);
			SPECULAR = mix(SPECULAR, 0.05, min(sign_glow, 1.0));
		}
	}
	NORMAL = n;
	ALBEDO = col;
}
"

const LEAF_CODE := "
shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap;
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 0.42;
uniform float sway = 0.012;
uniform float snow = 0.0;
varying vec3 vn;
varying float shade;
varying float up;

void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * 1.3 + w.x * 0.21 + w.z * 0.17;
	VERTEX.x += (sin(t) + 0.5 * sin(t * 2.7 + VERTEX.y * 9.0)) * sway * COLOR.g;
	vn = (MODELVIEW_NORMAL_MATRIX * NORMAL);
	up = normalize(NORMAL).y;
	shade = COLOR.r;    // 나무 안쪽·아래쪽은 어둡게
}

void fragment() {
	vec4 c = texture(tex, UV);
	ALPHA = c.a;  // 멀리서도 잎이 줄지 않게 가져오기 설정에서 밉맵의 투명도 비율을 지킨다
	ALPHA_SCISSOR_THRESHOLD = cut;
	vec3 col = c.rgb * tint * shade;
	col = mix(col, vec3(0.78, 0.83, 0.90) * (0.55 + 0.45 * shade), snow * smoothstep(0.0, 0.55, up + (c.g - 0.12) * 1.5));
	ALBEDO = col;
	NORMAL = normalize(vn);
	BACKLIGHT = c.rgb * tint * shade * 0.45;
	ROUGHNESS = 0.8;
	SPECULAR = 0.15;
}
"

const DUNGEON_CODE := "
shader_type spatial;
render_mode ambient_light_disabled;
uniform sampler2D map : source_color, filter_linear;
uniform sampler2D grain : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec3 an = abs(wn);
	vec2 uv = an.y > 0.6 ? wp.xz : (an.x > an.z ? wp.zy : wp.xy);
	vec3 c = texture(map, UV).rgb;
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	c = mix(vec3(l), c, 0.22) * vec3(1.05, 0.98, 0.88);
	float g = texture(grain, uv * 0.3).r * 2.3 + texture(grain, uv * 1.1).r * 2.3;
	// 횃불빛: 벽 중간 높이가 가장 밝고 천장과 바닥 구석은 어둡다
	float glow = 1.0 - 0.55 * smoothstep(0.8, 3.0, abs(wp.y - 2.8));
	ALBEDO = c * g * 0.12;
	EMISSION = c * g * glow * vec3(1.0, 0.72, 0.46) * 0.36 * (0.75 + 0.25 * wn.y);
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
}
"

const CAR_CODE := "
shader_type spatial;
varying vec3 c;
void vertex() { c = pow(COLOR.rgb, vec3(2.2)); }
void fragment() {
	float l = dot(c, vec3(0.3, 0.6, 0.1));
	bool rubber = l < 0.045;
	ALBEDO = rubber ? c * 0.7 : c * 0.72;
	ROUGHNESS = rubber ? 0.85 : 0.22;
	METALLIC = rubber ? 0.0 : 0.12;
	SPECULAR = 0.5;
}
"

const RAY_CODE := "
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform, fog_disabled;
uniform vec3 tint = vec3(1.0, 0.92, 0.74);
varying float away;
void vertex() {
	vec3 side = normalize(cross(NORMAL, CAMERA_POSITION_WORLD - VERTEX));
	VERTEX = (VIEW_MATRIX * vec4(VERTEX + side * UV.x * UV2.x * 1.5, 1.0)).xyz;
	away = -VERTEX.z;
}
void fragment() {
	float k = 1.0 - smoothstep(0.0, 1.0, abs(UV.x));
	k *= smoothstep(0.0, 0.2, UV.y) * (1.0 - smoothstep(0.45, 1.0, UV.y));
	k *= smoothstep(8.0, 26.0, away) * (1.0 - smoothstep(110.0, 200.0, away));
	ALBEDO = tint;
	ALPHA = k * 0.11;
}
"

static var on := not (OS.has_feature("classic") or OS.get_cmdline_user_args().has("--classic"))
static var preview := OS.has_feature("trial")   # 첫 화면에 "디자인 시험판"이라고 알릴지
static var low := false             # 화질 낮음(느린 기기용)
static var dusk := true             # 노을(false면 낮). 이 기기에서 보이는 빛만 바꾼다
static var stage3d: SubViewport     # Main이 만든 높은 해상도 화면
static var _big_font: FontVariation
static var _mats: Dictionary = {}


## 3D 세계를 넣을 곳. 화면(2D)이 사라지면 세계도 함께 지운다.
static func host(screen: Control, world: Node3D) -> void:
	if not on or stage3d == null:
		screen.add_child(world)
		return
	stage3d.add_child(world)
	screen.tree_exiting.connect(world.queue_free)


## 3D 화면 좌표 → 640×360 좌표
static func to_ui(p: Vector2) -> Vector2:
	return p * 640.0 / stage3d.size.x if on and stage3d != null else p


## Main이 부른다: 글자 화면 뒤에 깔 3D 화면
static func make_stage() -> SubViewportContainer:
	var box := SubViewportContainer.new()
	box.stretch = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage3d = SubViewport.new()
	stage3d.msaa_3d = Viewport.MSAA_2X
	stage3d.anisotropic_filtering_level = Viewport.ANISOTROPY_4X
	stage3d.positional_shadow_atlas_size = 0
	box.add_child(stage3d)
	RenderingServer.directional_shadow_atlas_set_size(2048, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW)
	return box


static func fit(height: float) -> void:
	stage3d.scaling_3d_scale = minf(1.0, (LOW_LINES if low else MAX_LINES) / maxf(height, 1.0))
	stage3d.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X


static func tex(name: String) -> Texture2D:
	return load(DIR + name)


static func _shader(key: String, code: String, params: Dictionary) -> ShaderMaterial:
	if not _mats.has(key):
		var sh := Shader.new()
		sh.code = code
		var m := ShaderMaterial.new()
		m.shader = sh
		for p: String in params:
			m.set_shader_parameter(p, params[p])
		_mats[key] = m
	return _mats[key]


static func surface() -> ShaderMaterial:
	return _shader("surface", SURFACE_CODE, {"asphalt": tex("asphalt.webp"), "asphalt_n": tex("asphalt_n.webp"), "grass": tex("grass.webp"), "concrete": tex("concrete.webp")})


static func leaves(name: String, tint: Color, sway: float = 0.012) -> ShaderMaterial:
	var snow := 0.85 if Land.now == Land.SNOW else 0.0
	return _shader("leaf %s %s %s" % [name, tint, snow], LEAF_CODE, {"tex": tex(name), "tint": tint, "sway": sway, "snow": snow})


static func car() -> ShaderMaterial:
	return _shader("car", CAR_CODE, {})


static func dungeon(map: Texture2D, kit: String) -> ShaderMaterial:
	return _shader("dungeon " + kit, DUNGEON_CODE, {"map": map, "grain": tex("concrete.webp")})


static func ray() -> ShaderMaterial:
	return _shader("ray dusk", RAY_CODE, {"tint": Vector3(1.0, 0.70, 0.40)}) if dusk else _shader("ray", RAY_CODE, {})


static func bark() -> StandardMaterial3D:
	if not _mats.has("bark"):
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex("bark.webp")
		m.albedo_color = Color(0.8, 0.78, 0.76)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		m.roughness = 0.95
		_mats["bark"] = m
	return _mats["bark"]


## 삼각형 앞면(시계 방향)의 법선
static func front(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	return (c - a).cross(b - a).normalized()


## MeshKit 정점 색: rgb = 실제 색, a = 재질 번호/16
static func paint(c: Color) -> Color:
	var h := c.to_html(false)
	if Land.raw:  # 길가 물건: 유리창 말고는 무광 색
		if h == "8fd3ff" or h == "4d9be6":
			return Color(0.34, 0.44, 0.54, GLASS / 16.0)
		var grey := c.get_luminance()
		var m := c.lerp(Color(grey, grey, grey), 0.35).darkened(0.12)
		m.a = MATTE / 16.0
		return m
	var row: Array = (LAND_LOOKS[Land.now] as Dictionary).get(h, LOOKS.get(h, []))
	var out: Color
	if row.is_empty():
		out = c.lerp(Color(c.get_luminance(), c.get_luminance(), c.get_luminance()), 0.25)
		out.a = PAINT / 16.0
	else:
		out = Color("#" + String(row[1]))
		out.a = int(row[0]) / 16.0
	return out


## Kenney 소품(관중석·조명탑·깃발 등) 재질
static func prop(m: StandardMaterial3D) -> StandardMaterial3D:
	var f := m.duplicate() as StandardMaterial3D
	f.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	f.diffuse_mode = BaseMaterial3D.DIFFUSE_BURLEY
	f.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	f.metallic = 0.0
	f.roughness = 0.6
	if f.albedo_texture == null:
		var c := f.albedo_color.srgb_to_linear()
		f.albedo_color = c.lerp(Color(c.get_luminance(), c.get_luminance(), c.get_luminance()), 0.2)
	return f


## 햇빛이 오는 방향(DirectionalLight3D의 회전)
static func sun_rotation() -> Vector3:
	return Vector3(deg_to_rad(DUSK_SUN.x), deg_to_rad(DUSK_SUN.y), 0.0) if on and dusk else ShadowKit.SUN_ROTATION


## 빛줄기가 기우는 쪽과 정도(높이 1m당 x, z)
static func ray_lean() -> Vector2:
	if not (on and dusk):
		return ShadowKit.sun_lean()
	var dir := Basis.from_euler(sun_rotation()) * Vector3(0, 0, -1)
	return Vector2(dir.x, dir.z).normalized() * RAY_LEAN


## 해·하늘·안개. evening: 노을로 할지(차고는 차 색을 그대로 보여 주려고 늘 낮이다)
static func light(sun: DirectionalLight3D, e: Environment, evening: bool = dusk) -> void:
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if low else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.22
	sun.directional_shadow_max_distance = SHADOW_FAR * (0.6 if low else 1.0)
	sun.directional_shadow_fade_start = 0.75
	sun.shadow_bias = 0.12
	sun.shadow_normal_bias = 2.0
	sun.shadow_blur = 1.3
	var mat := PanoramaSkyMaterial.new()
	mat.panorama = tex("sky.webp")
	mat.filter = true
	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	e.sky = sky
	e.background_mode = Environment.BG_SKY
	e.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	e.ambient_light_energy = 0.55
	e.ambient_light_sky_contribution = 0.75
	e.ambient_light_color = Color(0.62, 0.60, 0.55)
	e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	e.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	e.tonemap_exposure = 0.95
	e.tonemap_white = 4.0
	e.fog_enabled = true
	e.fog_light_color = Color(0.70, 0.78, 0.85)
	e.fog_density = 0.0016
	e.fog_sky_affect = 0.0
	e.fog_sun_scatter = 0.1
	match Land.now:
		Land.SNOW:
			sun.light_color = Color(1.0, 0.96, 0.92)
			sun.light_energy = 1.05
			e.ambient_light_energy = 0.5
			e.fog_light_color = Color(0.80, 0.85, 0.90)
			e.fog_density = 0.0030
		Land.DESERT:
			sun.light_color = Color(1.0, 0.90, 0.74)
			sun.light_energy = 1.7
			e.fog_light_color = Color(0.85, 0.76, 0.64)
			e.fog_density = 0.0014
		Land.CITY:
			e.fog_light_color = Color(0.72, 0.76, 0.80)
			e.fog_density = 0.0024
	surface().set_shader_parameter("sign_glow", SIGN_GLOW if evening else SIGN_GLOW * 0.5)
	if evening:
		_evening(sun, e, mat)


## 노을: 낮은 주황빛 해와 긴 그림자. 그늘은 보라색 주변빛으로 채워 도로와 표지판이 읽히게 한다.
static func _evening(sun: DirectionalLight3D, e: Environment, sky: PanoramaSkyMaterial) -> void:
	sky.panorama = tex("sky_dusk.webp")
	sky.energy_multiplier = 1.2
	sun.rotation = sun_rotation()
	sun.light_color = Color(1.0, 0.70, 0.44)
	sun.light_energy *= 1.35
	sun.shadow_bias = 0.2       # 해가 낮으면 바닥에 줄무늬가 생기기 쉽다
	sun.shadow_normal_bias = 5.0
	e.ambient_light_color = Color(0.64, 0.56, 0.86)
	e.ambient_light_sky_contribution = 0.25
	e.ambient_light_energy *= 2.3
	e.fog_light_color = Color(0.86, 0.60, 0.52)
	e.fog_sun_scatter = 0.05
	e.fog_density *= 0.7


## 큰 글자(첫 화면 제목·결승 순위). 달리는 느낌으로 조금 기울인다. 글꼴에는 쓰는 글자만 들어 있다.
static func big_font() -> Font:
	if _big_font == null:
		_big_font = FontVariation.new()
		_big_font.base_font = load(DIR + "BlackHanSans-title.ttf")
		_big_font.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.16, 1), Vector2.ZERO)
	return _big_font


## 글자가 읽히게 까는 어두운 바탕(from 쪽이 진하고 to 쪽으로 옅어진다)
static func shade(into: Control, from: Vector2, to: Vector2, strength: float) -> TextureRect:
	var g := Gradient.new()
	g.set_color(0, Color(Pal.BG, strength))
	g.set_color(1, Color(Pal.BG, 0.0))
	g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill_from = from
	t.fill_to = to
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	into.add_child(r)
	return r
