class_name ShadowKit
extends RefCounted
## 바닥 그림자. 물체 모양을 빛 반대쪽 바닥에 납작하게 눌러(투영) 그린다. 게임 규칙·충돌과는 관계없다.
## - 바깥: 해(왼쪽 위 뒤) 반대쪽. 던전: 가까운 횃불 반대쪽. 터널: 천장 등 바로 아래.
## - 색: 반투명 검정 대신, 바닥에 이미 칠해진 색을 팔레트 안의 어두운 색으로 바꾼다(그림자끼리 겹쳐도 더 어두워지지 않음).
## - 움직이지 않는 물체는 처음에 한 번만 눌러 100m 칸마다 메시 하나로 합친다. 차는 한 대에 그리기 한 번.

const SUN_ROTATION := Vector3(-0.9599311, -0.6108652, 0.0)  # (-55°, -35°) 화면의 햇빛과 같은 방향
const PLANE_Y := 0.05        # 바닥 바로 위(길 위 줄무늬·발판보다 위)
const DUNGEON_LIFT := 0.32   # 던전 바닥 돌 두께: 그림자가 튀어나온 돌에 가려지지 않게
const THICK := 0.002        # 완전히 납작한(부피 0) 물체는 엔진이 그리지 않으므로 높이를 0.2%만 남긴다
const LAMP_H := 3.1          # 물체 가운데에서 횃불까지 높이
const MAX_LEAN := 1.1        # 횃불 그림자 길이 한도(물체 높이의 배수)
const TORCH_REACH := 20.0
const CELL := 100.0
const SEEN := 230.0
const LUT_N := 16

## 바닥 색 → 그림자 색(모두 팔레트). 어두운 쪽은 파랑·보라로.
const SHADE := {
	"2e222f": "2e222f", "3e3546": "2e222f", "625565": "323353", "7f708a": "484a77", "9babb2": "7f708a", "c7dcd0": "9babb2", "ffffff": "9babb2",
	"165a4c": "323353", "239063": "165a4c", "1ebc73": "165a4c", "91db69": "239063", "cddf6c": "1ebc73",
	"45293f": "2e222f", "7a3045": "45293f", "9e4539": "6e2727", "cd683d": "9e4539", "e6904e": "9e4539", "fbb954": "cd683d", "fca790": "cd683d", "fdcbb0": "e6904e",
	"323353": "2e222f", "484a77": "323353", "4d65b4": "484a77", "4d9be6": "4d65b4", "8fd3ff": "4d9be6",
	"0b5e65": "323353", "0b8a8f": "0b5e65", "0eaf9b": "0b5e65", "30e1b9": "0b8a8f", "8ff8e2": "0eaf9b",
	"6e2727": "45293f", "b33831": "6e2727", "e83b3b": "b33831", "f68181": "b33831", "f79617": "cd683d", "f9c22b": "e6904e", "fbff86": "f79617",
	"6b3e75": "45293f", "905ea9": "6b3e75", "a884f3": "905ea9", "eaaded": "a884f3", "a24b6f": "7a3045", "cf657f": "a24b6f", "ed8099": "a24b6f",
}

const CODE := "
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_nearest;
uniform sampler2D lut : source_color, repeat_disable, filter_nearest;
uniform float lift = 0.0;

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// 화면에서 같은 자리에 둔 채 카메라 쪽으로만 당긴다(깊이 비교에서 바닥 돌보다 앞)
	float h = CAMERA_POSITION_WORLD.y - p.y;
	float k = h > lift + 0.2 ? (h - lift) / h : 1.0;
	p = CAMERA_POSITION_WORLD + (p - CAMERA_POSITION_WORLD) * k;
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
}

void fragment() {
	vec3 c = texture(screen, SCREEN_UV).rgb;  // Compatibility 렌더러의 화면 그림은 sRGB 값 그대로다
	ivec3 q = ivec3(clamp(c, 0.0, 0.9999) * 16.0);
	ALBEDO = texelFetch(lut, ivec2(q.r + q.b * 16, q.g), 0).rgb;
}
"

static var _mats: Dictionary = {}
static var _lut: ImageTexture
static var _meshes: Dictionary = {}


## 해 그림자가 뻗는 방향과 길이(높이 1m당 x, z)
static func sun_lean() -> Vector2:
	var dir := Basis.from_euler(SUN_ROTATION) * Vector3(0, 0, -1)
	return Vector2(dir.x, dir.z) / -dir.y


## 해가 있는 쪽
static func sun_side() -> Vector3:
	return Basis.from_euler(SUN_ROTATION) * Vector3(0, 0, 1)


static func material(lift: float = 0.0) -> ShaderMaterial:
	if not _mats.has(lift):
		var sh := Shader.new()
		sh.code = CODE
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("lut", lut())
		m.set_shader_parameter("lift", lift)
		_mats[lift] = m
	return _mats[lift]


static func lut() -> ImageTexture:
	if _lut == null:
		_lut = make_lut(SHADE)
	return _lut


## 색 → 바꿀 색 표(16×16×16을 256×16 그림으로). 팔레트에서 조금 어긋난 색도 가장 가까운 팔레트 색으로 본다.
static func make_lut(table: Dictionary) -> ImageTexture:
	var pal := PackedVector3Array()
	var to: Array[Color] = []
	for h in Pal.PALETTE:
		var c := Color("#" + h)
		pal.append(Vector3(c.r, c.g, c.b))
		to.append(Color("#" + String(table[h])))
	var img := Image.create(LUT_N * LUT_N, LUT_N, false, Image.FORMAT_RGB8)
	for b in LUT_N:
		for g in LUT_N:
			for r in LUT_N:
				var v := (Vector3(r, g, b) + Vector3.ONE * 0.5) / LUT_N
				var best := 0
				var bd := INF
				for i in pal.size():
					var d := v.distance_squared_to(pal[i])
					if d < bd:
						bd = d
						best = i
				img.set_pixel(r + b * LUT_N, g, to[best])
	for i in pal.size():
		img.set_pixelv(lut_cell(Color(pal[i].x, pal[i].y, pal[i].z)), to[i])
	return ImageTexture.create_from_image(img)


static func lut_cell(c: Color) -> Vector2i:
	var r := mini(int(c.r * LUT_N), LUT_N - 1)
	var g := mini(int(c.g * LUT_N), LUT_N - 1)
	var b := mini(int(c.b * LUT_N), LUT_N - 1)
	return Vector2i(r + b * LUT_N, g)


## 점 p를 지나고 법선이 n인 바닥에, 높이 1m당 lean만큼 밀며 납작하게 누르는 변환
static func flatten(lean: Vector2, p: Vector3, n: Vector3 = Vector3.UP) -> Transform3D:
	var dir := Vector3(lean.x, -1.0, lean.y)
	var k := dir / -dir.dot(n) * (1.0 - THICK)
	return Transform3D(Vector3(1, 0, 0) + k * n.x, Vector3(0, 1, 0) + k * n.y, Vector3(0, 0, 1) + k * n.z, -k * n.dot(p))


## 모델 전체를 꼭짓점만 있는 메시 하나로(그림자는 색·법선이 필요 없다)
static func solid_mesh(root: Node, key: String) -> ArrayMesh:
	if not _meshes.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_collect(root, Transform3D.IDENTITY, st)
		_meshes[key] = st.commit()
	return _meshes[key]


static func _collect(node: Node, xf: Transform3D, st: SurfaceTool) -> void:
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mesh := (node as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_arrays(i)
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = src[Mesh.ARRAY_VERTEX]
			arr[Mesh.ARRAY_INDEX] = src[Mesh.ARRAY_INDEX]
			var bare := ArrayMesh.new()
			bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			st.append_from(bare, 0, here)
	for c in node.get_children():
		_collect(c, here, st)


static func model_mesh(path: String) -> ArrayMesh:
	if _meshes.has(path):
		return _meshes[path]
	var m: Node3D
	if path.begins_with("code/"):
		m = MeshInstance3D.new()
		(m as MeshInstance3D).mesh = LandProps.mesh(path)
	else:
		m = Kenney.model(path)
	var out := solid_mesh(m, path)
	m.free()
	return out


# ---------- 움직이지 않는 물체 ----------

## 칸(100m)별로 모으는 통. put·quad로 넣고 build로 노드에 붙인다.
class Batch:
	var cells: Dictionary = {}

	func _st(p: Vector3) -> SurfaceTool:
		var key := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
		if not cells.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			cells[key] = st
		return cells[key]

	func put(mesh: ArrayMesh, xf: Transform3D, lean: Vector2, ground_y: float) -> void:
		var flat := ShadowKit.flatten(lean, Vector3(0, ground_y + PLANE_Y, 0))
		_st(xf.origin).append_from(mesh, 0, flat * xf)

	## 물체의 사각 면 하나(벽·기둥·다리 바닥)
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, lean: Vector2, ground_y: float = 0.0) -> void:
		var flat := ShadowKit.flatten(lean, Vector3(0, ground_y + PLANE_Y, 0))
		var st := _st(a)
		for v: Vector3 in [a, b, c, a, c, d]:
			st.add_vertex(flat * v)

	func box(xf: Transform3D, size: Vector3, lean: Vector2, ground_y: float = 0.0) -> void:
		var h := size * 0.5
		var c: Array[Vector3] = []
		for i in 8:
			c.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		for f: Array in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			quad(c[f[0]], c[f[1]], c[f[2]], c[f[3]], lean, ground_y)

	func build(parent: Node3D, name_: String, lift: float = 0.0) -> void:
		if Real.on:
			return  # 시험판은 진짜 그림자를 쓴다
		for key: Vector2i in cells:
			var mi := MeshInstance3D.new()
			mi.mesh = (cells[key] as SurfaceTool).commit()
			mi.material_override = ShadowKit.material(lift)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = SEEN
			mi.name = "Shadow%s_%d_%d" % [name_, key.x, key.y]
			parent.add_child(mi)


# ---------- 횃불 ----------

## 이 코스 던전 횃불 자리 [Vector3(s, d, 벽 방향 -1/1)]. TrackView가 횃불을 놓는 자리와 같다.
static func torches(track: Track, si: int, lane: int) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var sec := track.sections[si]
	if lane == int(sec["answer"]):
		return out
	var b := Track.bounds(lane)
	var s: float = float(sec["fork"]) + Track.DUNGEON_IN + 8.0
	while s < float(sec["fork_end"]) - Track.DUNGEON_OUT - 2.0:
		var side := -1.0 if out.size() % 2 == 0 else 1.0
		out.append(Vector3(s, (b.x + 0.45) if side < 0.0 else (b.y - 0.45), side))
		s += TrackView.TORCH_GAP
	return out


## 횃불 반대쪽으로 뻗는 그림자. 가까운 횃불일수록 세고, 양쪽에서 비추면 짧아진다.
## height: 물체 높이. 벽 너머 옆 코스로 그림자가 새지 않게 줄인다.
static func torch_lean(track: Track, si: int, lane: int, s: float, d: float, height: float) -> Vector2:
	var sum := Vector2.ZERO  # x: 옆(d), y: 앞(s)
	var total := 0.0
	for t in torches(track, si, lane):
		var away := Vector2(d - t.y, s - t.x)
		var dist := away.length()
		if dist > TORCH_REACH:
			continue
		var w := 1.0 / maxf(pow(dist, 4.0), 1.0)
		sum += (away / LAMP_H).limit_length(MAX_LEAN) * w
		total += w
	if total <= 0.0:
		return Vector2.ZERO
	var lean := sum / total
	var b := Track.bounds(lane)
	lean.x = clampf(lean.x, minf((b.x + 0.4 - d) / height, 0.0), maxf((b.y - 0.4 - d) / height, 0.0))
	var dir := track.dir_at(s)
	var w3 := Track.right_of(dir) * lean.x + dir * lean.y
	return Vector2(w3.x, w3.z)


## 차가 있는 곳의 빛: 던전은 횃불, 다른 터널 안은 천장 등(바로 아래), 바깥은 해
static func lean_at(track: Track, s: float, d: float) -> Vector2:
	var si := track.in_lanes(s)
	var lane := Track.lane_of(d)
	if track.zone(si, lane, s) == "dungeon":
		return torch_lean(track, si, lane, s, d, CarShadow.CAR_H)
	if track.in_fork_tunnel(s) or track.in_tunnel(s):
		return Vector2.ZERO
	return sun_lean()
