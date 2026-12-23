class_name MeshKit
extends RefCounted
## 단색 낮은 폴리곤 도형을 SurfaceTool로 만든다. 재질은 빛 계산 없는(unshaded) 정점 색 하나.
## 명암은 계산 대신 "덩어리 명암"으로 칠한다: 빛은 왼쪽 위 하나 → 윗면 밝게, 왼쪽 면 중간, 오른쪽·앞 면 어둡게.

static var _mat: StandardMaterial3D


static func material() -> Material:
	if Real.on:
		return Real.surface()
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mat.vertex_color_use_as_albedo = true
		_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	return _mat


static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func finish(st: SurfaceTool) -> ArrayMesh:
	var m := st.commit()
	if m.get_surface_count() > 0:
		m.surface_set_material(0, material())
	return m


static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	if Real.on:
		col = Real.paint(col)
		var n := Real.front(a, b, c)
		if n.dot(ShadowKit.sun_side()) < 0.0:  # 해 쪽이 앞면이 되게(그림자 얼룩 방지)
			n = -n
			var t := b
			b = c
			c = t
		st.set_normal(n)
	else:
		col = Land.tint(col)
	st.set_color(col)
	st.add_vertex(a)
	st.set_color(col)
	st.add_vertex(b)
	st.set_color(col)
	st.add_vertex(c)


## a-b-c-d 순서의 사각형
static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, col: Color) -> void:
	tri(st, a, b, c, col)
	tri(st, a, c, d, col)


## 상자. xf로 놓을 자리·방향을 정한다. 색: top(윗면), side_l(왼쪽·뒤), side_d(오른쪽·앞)
static func box(st: SurfaceTool, xf: Transform3D, size: Vector3, top: Color, side_l: Color, side_d: Color, bottom: bool = false) -> void:
	var h := size * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return xf * Vector3(x * h.x, y * h.y, z * h.z)
	quad(st, p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), top)
	quad(st, p.call(-1, -1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1), side_l)   # 왼쪽
	quad(st, p.call(1, -1, -1), p.call(1, -1, 1), p.call(1, 1, 1), p.call(1, 1, -1), side_d)     # 오른쪽
	quad(st, p.call(-1, -1, 1), p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1), side_d)     # 뒤(+z)
	quad(st, p.call(-1, -1, -1), p.call(1, -1, -1), p.call(1, 1, -1), p.call(-1, 1, -1), side_l) # 앞(-z)
	if bottom:
		quad(st, p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, -1, -1), side_d)


## 원뿔(나무·산). 왼쪽을 향한 면은 밝게, 오른쪽은 어둡게
static func cone(st: SurfaceTool, base: Vector3, radius: float, height: float, sides: int, light: Color, dark: Color) -> void:
	var tip := base + Vector3(0, height, 0)
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0 := base + Vector3(cos(a0), 0, sin(a0)) * radius
		var p1 := base + Vector3(cos(a1), 0, sin(a1)) * radius
		var mid := cos((a0 + a1) * 0.5)  # x 방향 성분: 음수면 왼쪽
		tri(st, p0, p1, tip, light if mid < 0.1 else dark)


## 카트(내 차 아님, 다른 차). 길이 방향 -z
static func kart(body: Color, dark: Color) -> ArrayMesh:
	var st := begin()
	box(st, Transform3D(Basis(), Vector3(0, 0.45, 0)), Vector3(1.5, 0.5, 2.6), body, body, dark)
	box(st, Transform3D(Basis(), Vector3(0, 0.95, 0.35)), Vector3(0.7, 0.6, 0.7), Pal.TEXT_QUIET, Pal.LINE, Pal.PANEL_LIGHT)  # 운전자
	box(st, Transform3D(Basis(), Vector3(0, 0.75, 1.25)), Vector3(1.6, 0.15, 0.3), dark, dark, Pal.BG)  # 뒷날개
	for x in [-0.85, 0.85]:
		for z in [-0.85, 0.85]:
			box(st, Transform3D(Basis(), Vector3(x, 0.32, z)), Vector3(0.35, 0.64, 0.64), Pal.PANEL, Pal.TIRE, Pal.TIRE)
	return finish(st)
