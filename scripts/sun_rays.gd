class_name SunRays
extends Node3D
## 빛줄기(god rays): 해 쪽(ShadowKit과 같은 방향)에서 키 큰 나무 사이로 갈라져 비스듬히 내려온다. 규칙·충돌과는 관계없다.
## 반투명 대신, 빛줄기가 지나는 자리의 색을 팔레트 안의 밝은 색으로 바꾼다. 가장자리와 끝은 점 무늬로 성겨진다.
## 숲 한 칸이 메시 하나(빛줄기 하나 = 사각형 하나, 카메라 쪽으로 돌려 세우는 일은 셰이더가 한다).

const SEEN := 210.0
const NEAR_CLEAR := 9.0      # 카메라 바로 앞 빛줄기는 지워서 화면을 가리지 않게
const PER_GAP := 3           # 나무 틈 하나에서 갈라지는 빛줄기 수
const SPREAD := 0.13         # 갈라지는 정도(높이 1m당 옆으로 m)

## 원래 색 → 빛 받은 색(모두 팔레트). 밝은 쪽은 노랑으로.
const LIGHT := {
	"2e222f": "45293f", "3e3546": "625565", "625565": "7f708a", "7f708a": "9babb2", "9babb2": "c7dcd0", "c7dcd0": "ffffff", "ffffff": "ffffff",
	"165a4c": "239063", "239063": "1ebc73", "1ebc73": "91db69", "91db69": "cddf6c", "cddf6c": "fbff86",
	"45293f": "7a3045", "7a3045": "9e4539", "9e4539": "cd683d", "cd683d": "e6904e", "e6904e": "fbb954", "fbb954": "fbff86", "fca790": "fdcbb0", "fdcbb0": "ffffff",
	"323353": "484a77", "484a77": "4d65b4", "4d65b4": "4d9be6", "4d9be6": "8fd3ff", "8fd3ff": "c7dcd0",
	"0b5e65": "0b8a8f", "0b8a8f": "0eaf9b", "0eaf9b": "30e1b9", "30e1b9": "8ff8e2", "8ff8e2": "ffffff",
	"6e2727": "b33831", "b33831": "e83b3b", "e83b3b": "f68181", "f68181": "fca790", "f79617": "f9c22b", "f9c22b": "fbff86", "fbff86": "ffffff",
	"6b3e75": "905ea9", "905ea9": "a884f3", "a884f3": "eaaded", "eaaded": "ffffff", "a24b6f": "cf657f", "cf657f": "ed8099", "ed8099": "fdcbb0",
}

const CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D lut : source_color, repeat_disable, filter_nearest;
uniform float seen = 210.0;
uniform float near_clear = 9.0;
varying float away;

// NORMAL: 빛줄기 방향, UV: (옆 -1~1, 위 0 → 아래 1), UV2.x: 반폭(m)
void vertex() {
	vec3 to_cam = CAMERA_POSITION_WORLD - VERTEX;
	vec3 side = normalize(cross(NORMAL, to_cam));
	vec3 p = VERTEX + side * UV.x * UV2.x;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	away = -VERTEX.z;
}

void fragment() {
	float k = 1.0 - smoothstep(0.35, 1.0, abs(UV.x));
	k *= smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.6, 1.0, UV.y) * 0.75);
	k *= smoothstep(near_clear, near_clear * 2.0, away) * (1.0 - smoothstep(seen * 0.6, seen * 0.95, away));
	// 세 단계: 가운데는 꽉 차게, 그다음은 점 두 개 중 하나, 바깥은 넷 중 하나
	ivec2 px = ivec2(FRAGCOORD.xy);
	bool half_dot = ((px.x + px.y) & 1) == 0;
	bool quarter_dot = (px.x & 1) == 0 && (px.y & 1) == 0;
	if (k < 0.12 || (k < 0.38 && !quarter_dot) || (k < 0.72 && !half_dot)) {
		discard;
	}
	vec3 c = texture(screen, SCREEN_UV).rgb;
	ivec3 q = ivec3(clamp(c, 0.0, 0.9999) * 16.0);
	ALBEDO = texelFetch(lut, ivec2(q.r + q.b * 16, q.g), 0).rgb;
}
"

static var _mat: ShaderMaterial

var count := 0


static func material() -> ShaderMaterial:
	if Real.on:
		return Real.ray()
	if _mat == null:
		var sh := Shader.new()
		sh.code = CODE
		_mat = ShaderMaterial.new()
		_mat.shader = sh
		_mat.set_shader_parameter("lut", ShadowKit.make_lut(LIGHT))
		_mat.set_shader_parameter("seen", SEEN)
		_mat.set_shader_parameter("near_clear", NEAR_CLEAR)
		_mat.render_priority = 1  # 바닥 그림자 다음에
	return _mat


## 숲 하나의 빛줄기. gaps: 나무 틈의 자리(바닥), 숲을 따라가는 방향 along, 나무 높이 tops
func add_grove(gaps: PackedVector3Array, along: PackedVector3Array, tops: PackedFloat32Array, rng: RandomNumberGenerator) -> void:
	if gaps.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lean := ShadowKit.sun_lean()
	for i in gaps.size():
		for k in PER_GAP:
			var fan := float(k) - (PER_GAP - 1) * 0.5 + rng.randf_range(-0.25, 0.25)
			var h := tops[i] * rng.randf_range(0.8, 0.95)
			var top := gaps[i] + along[i] * fan * 0.7 + Vector3(0, h, 0)
			var down := Vector3(lean.x, -1.0, lean.y) + along[i] * fan * SPREAD
			_ray(st, top, down * h, rng.randf_range(0.35, 1.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 3.0  # 셰이더가 폭을 벌리는 만큼
	mi.visibility_range_end = SEEN + 60.0
	mi.name = "Rays%d" % get_child_count()
	add_child(mi)


## 위는 좁고 아래로 갈수록 넓은 빛줄기 하나
func _ray(st: SurfaceTool, top: Vector3, down: Vector3, half: float) -> void:
	var dir := down.normalized()
	for v: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
		st.set_normal(dir)
		st.set_uv(v)
		st.set_uv2(Vector2(half * lerpf(0.7, 1.7, v.y), 0.0))
		st.add_vertex(top + down * v.y)
	count += 1
