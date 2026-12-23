class_name Kenney
extends RefCounted
## Kenney 3D 모델(CC0) 불러오기. 재질을 게임에 맞게 고친다.
## - 색: 텍스처 없는 재질의 색은 팔레트 44색 중 가장 가까운 색으로(colormap.png는 미리 팔레트로 바꿔 둠)
## - 빛: 툰(2단) 명암 + 반사광 없음 → 덩어리 명암, 픽셀이 또렷하게 nearest 필터
## 불러온 장면은 한 번만 고치고 복제해서 쓴다(30대도 가볍게).

const DIR := "res://assets/kenney/"

static var _cache: Dictionary = {}
static var _mats: Dictionary = {}


## 테마가 바뀌면 색을 다시 칠하도록 저장해 둔 것을 비운다
static func forget() -> void:
	for k: String in _cache:
		if _cache[k] is Node:
			(_cache[k] as Node).free()
	_cache.clear()
	_mats.clear()


static func model(path: String) -> Node3D:
	if not _cache.has(path):
		var ps: PackedScene = load(DIR + path)
		var n: Node3D = ps.instantiate()
		_fix(n)
		_cache[path] = n
	return (_cache[path] as Node3D).duplicate()


## MultiMesh용: 모델 안 메시들을 하나로 합친 메시(노드 변환 반영)와 크기
static func merged_mesh(path: String) -> ArrayMesh:
	if path.begins_with("code/"):
		return LandProps.mesh(path)
	var key := "mesh:" + path
	if _cache.has(key):
		return _cache[key]
	var n := model(path)
	var out := ArrayMesh.new()
	_merge(n, Transform3D.IDENTITY, out)
	n.free()
	_cache[key] = out
	return out


static func _merge(node: Node, xf: Transform3D, out: ArrayMesh) -> void:
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		for i in mi.mesh.get_surface_count():
			var st := SurfaceTool.new()
			st.create_from(mi.mesh, i)
			var arrays := st.commit_to_arrays()
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			for k in verts.size():
				verts[k] = here * verts[k]
			if norms.size() == verts.size():
				for k in norms.size():
					norms[k] = (here.basis * norms[k]).normalized()
				arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_VERTEX] = verts
			out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			var m := mi.get_active_material(i)
			out.surface_set_material(out.get_surface_count() - 1, m)
	for c in node.get_children():
		_merge(c, here, out)


static func aabb(node: Node, xf: Transform3D = Transform3D.IDENTITY) -> AABB:
	var box := AABB()
	var first := true
	var here := xf
	if node is Node3D:
		here = xf * (node as Node3D).transform
	if node is MeshInstance3D:
		box = here * (node as MeshInstance3D).mesh.get_aabb()
		first = false
	for c in node.get_children():
		var b := aabb(c, here)
		if b.size != Vector3.ZERO:
			box = b if first else box.merge(b)
			first = false
	return box


static func _fix(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if Real.on else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m is StandardMaterial3D:
				mi.set_surface_override_material(i, _fixed(m as StandardMaterial3D))
	for c in node.get_children():
		_fix(c)


## 재질 이름으로 고른 색(가장 가까운 색이 너무 밝게 잡히는 자연 재질은 직접 정한다)
const NAMED := {
	"leafsDark": "165a4c", "leafsGreen": "239063", "leafs": "1ebc73", "leafsFall": "cd683d",
	"woodBarkDark": "7a3045", "woodBark": "9e4539", "wood": "9e4539",
	"grass": "1ebc73", "dirt": "9e4539", "stone": "9babb2", "rock": "7f708a",
	"flowerRed": "e83b3b", "mushroomRed": "e83b3b", "mushroomTan": "fdcbb0",
}


static func _fixed(m: StandardMaterial3D) -> StandardMaterial3D:
	if _mats.has(m):
		return _mats[m]
	if Real.on:
		_mats[m] = Real.prop(m)
		return _mats[m]
	var f := m.duplicate() as StandardMaterial3D
	if f.albedo_texture == null:
		var named := String((Land.NAMED[Land.now] as Dictionary).get(m.resource_name, NAMED.get(m.resource_name, "")))
		# Kenney 색 값은 sRGB로 만든 것인데 glTF 규칙대로 선형으로 읽혀 밝아지므로 되돌린 뒤 팔레트에 맞춘다
		f.albedo_color = Color("#" + named) if named != "" else nearest(f.albedo_color.srgb_to_linear())
	f.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	f.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	f.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	f.metallic = 0.0
	f.roughness = 1.0
	_mats[m] = f
	return f


## 팔레트에서 가장 가까운 색
static func nearest(c: Color) -> Color:
	var best := Color.BLACK
	var bd := INF
	for h in Pal.PALETTE:
		var p := Color("#" + h)
		var d := (p.r - c.r) * (p.r - c.r) * 0.3 + (p.g - c.g) * (p.g - c.g) * 0.59 + (p.b - c.b) * (p.b - c.b) * 0.11
		if d < bd:
			bd = d
			best = p
	return best
