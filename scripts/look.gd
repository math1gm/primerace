class_name Look
extends RefCounted
## 내 차 꾸미기: 차 종류·차 색·헬멧 색. 이 기기에만 저장한다(user://look.cfg, 개인정보 없음).
## Kenney Car Kit 모델의 색 지도(colormap.png) 칸을 읽어 꼭짓점 색으로 바꾼 뒤,
## 차체 칸은 고른 차 색으로, 운전자 헬멧 칸은 고른 헬멧 색으로 칠한다(모두 팔레트 색).

const SAVE_PATH := "user://look.cfg"
const COLORMAP := "res://assets/kenney/car/Textures/colormap.png"
const DRIVER_FROM := "car/kart-oobi.glb"

## 차 종류. body: 차체 색 칸(색 지도 8×4 칸 중 열·행), accent: 차체 색의 어두운 쪽으로 칠할 칸.
## 능력치는 Kart.STATS(같은 순서).
## driver: 운전자를 얹을 자리(포뮬러형은 원래 운전자가 없어 카트의 운전자를 태운다)
const TYPES: Array[Dictionary] = [
	{"name": "카트", "path": "car/kart-oobi.glb", "body": Vector2i(5, 2), "accent": Vector2i(5, 3), "driver": null,
		"note": "출발이 빠르고, 부딪혀도 금방 회복해요.\n대신 최고 속도가 낮아요."},
	{"name": "포뮬러", "path": "car/race.glb", "body": Vector2i(6, 1), "accent": Vector2i(-1, -1), "driver": Vector3(0.0, 0.02, -0.12),
		"note": "직선에서 가장 빨라요.\n대신 커브에서 느려지고 바깥으로 밀려요."},
	{"name": "스포츠카", "path": "car/race-future.glb", "body": Vector2i(7, 1), "accent": Vector2i(-1, -1), "driver": Vector3(0.0, 0.08, 0.2),
		"note": "커브를 가장 빠르게 돌아요.\n대신 출발과 회복이 느려요."},
]
const BODY_COLORS: Array[String] = ["e83b3b", "4d65b4", "f79617", "1ebc73", "905ea9", "f9c22b", "ed8099", "3e3546"]
const BODY_NAMES: Array[String] = ["빨강", "파랑", "주황", "초록", "보라", "노랑", "분홍", "검정"]
const HELMET_COLORS: Array[String] = ["ffffff", "f9c22b", "4d9be6", "e83b3b", "30e1b9", "2e222f"]
const HELMET_NAMES: Array[String] = ["하양", "노랑", "하늘", "빨강", "민트", "검정"]
const HELMET_CELL := Vector2i(6, 2)
const SCALE := 1.8          # Kenney 카트(길이 1.43) → 약 2.6m
const RACE_SCALE := 1.15    # 포뮬러(길이 2.6) → 약 3m
const DRIVER_SCALE := 0.9   # 포뮬러형에 태운 운전자 크기(모델 단위)
const FACE_YAW := PI        # Kenney 차는 +z를 보고 있어 게임 앞(-z)으로 돌린다

var kind := 0
var body := 0
var helmet := 0

static var _img: Image
static var _mesh_cache: Dictionary = {}
static var _mat: StandardMaterial3D


static func make(k: int, b: int, h: int) -> Look:
	var l := Look.new()
	l.kind = clampi(k, 0, TYPES.size() - 1)
	l.body = clampi(b, 0, BODY_COLORS.size() - 1)
	l.helmet = clampi(h, 0, HELMET_COLORS.size() - 1)
	return l


## 성능 확인용 다른 차: 번호마다 다른 조합
static func for_bot(i: int) -> Look:
	return make(i % TYPES.size(), (i * 3 + 1) % BODY_COLORS.size(), (i * 5 + 2) % HELMET_COLORS.size())


## 서버에 보내는 모양 번호 "종류,차 색,헬멧 색"(개인정보 없음)
func code() -> String:
	return "%d,%d,%d" % [kind, body, helmet]


static func from_code(c: String) -> Look:
	var p := c.split(",")
	if p.size() != 3:
		return make(0, 0, 0)
	return make(p[0].to_int(), p[1].to_int(), p[2].to_int())


static func has_saved() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


static func load_saved() -> Look:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return make(0, 0, 0)
	return make(int(cfg.get_value("look", "kind", 0)), int(cfg.get_value("look", "body", 0)), int(cfg.get_value("look", "helmet", 0)))


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("look", "kind", kind)
	cfg.set_value("look", "body", body)
	cfg.set_value("look", "helmet", helmet)
	cfg.save(SAVE_PATH)


func body_color() -> Color:
	return Color("#" + BODY_COLORS[body])


func helmet_color() -> Color:
	return Color("#" + HELMET_COLORS[helmet])


func type_name() -> String:
	return String(TYPES[kind]["name"])


## 꾸민 차 모델(운전자 포함). 이름이 wheel로 시작하는 노드가 바퀴, character가 운전자.
## light: 다른 차에 쓰는 가벼운 모형(사실적인 차에서만 다르다)
func build(light: bool = false) -> Node3D:
	if RealCar.use():
		return RealCar.build(self, light)
	var t: Dictionary = TYPES[kind]
	var root := Node3D.new()
	root.name = "Car"
	var m := Kenney.model(String(t["path"]))
	_paint(m, t)
	var sc := SCALE if kind == 0 else RACE_SCALE
	m.scale = Vector3(sc, sc, sc)
	m.rotation.y = FACE_YAW
	root.add_child(m)
	if t["driver"] != null:
		var donor := Kenney.model(DRIVER_FROM)
		var ch := donor.find_child("character", true, false) as MeshInstance3D
		var d := MeshInstance3D.new()
		d.name = "character"
		d.mesh = ch.mesh
		d.transform = ch.transform
		d.position += t["driver"] as Vector3
		donor.free()
		# 포뮬러 운전석은 카트보다 낮고 좁아서 운전자를 카트 때의 약 60% 크기로
		d.scale = Vector3.ONE * DRIVER_SCALE
		m.add_child(d)
		_paint(d, t)
	if Real.on:
		root.add_child(Scarf.make(self))
		root.add_child(Driver.make(root, kind))
	return root


func _paint(n: Node, t: Dictionary) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		var is_driver := String(mi.name) == "character"
		var body_cell: Vector2i = t["body"] if not is_driver else Vector2i(-9, -9)
		var accent_cell: Vector2i = t["accent"] if not is_driver else Vector2i(-9, -9)
		var key := "%s|%s|%d|%d|%s" % [t["path"], mi.name, body if not is_driver else -1, helmet if is_driver else -1, str(mi.mesh.get_rid())]
		if not _mesh_cache.has(key):
			_mesh_cache[key] = _recolor(mi.mesh, body_cell, accent_cell, is_driver)
		mi.mesh = _mesh_cache[key]
		for i in mi.get_surface_override_material_count():
			mi.set_surface_override_material(i, null)
		mi.material_override = _material()
	for c in n.get_children():
		_paint(c, t)


func _recolor(src: Mesh, body_cell: Vector2i, accent_cell: Vector2i, is_driver: bool) -> ArrayMesh:
	if _img == null:
		_img = (load(COLORMAP) as Texture2D).get_image()
		if _img.is_compressed():
			_img.decompress()
	var out := ArrayMesh.new()
	var w := _img.get_width()
	var h := _img.get_height()
	var bc := body_color()
	var dark := Kenney.nearest(bc.darkened(0.3))
	if dark == bc:
		dark = Kenney.nearest(bc.darkened(0.5))
	var hc := helmet_color()
	for si in src.get_surface_count():
		var arr := src.surface_get_arrays(si)
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var cols := PackedColorArray()
		cols.resize(uv.size())
		for k in uv.size():
			var u := uv[k]
			var cell := Vector2i(clampi(int(u.x * 8.0), 0, 7), clampi(int(u.y * 4.0), 0, 3))
			var c := _img.get_pixel(clampi(int(u.x * w), 0, w - 1), clampi(int(u.y * h), 0, h - 1))
			# 칸 안 아래쪽(색 지도의 그늘 단)은 어두운 색으로
			var low := fposmod(u.y * 4.0, 1.0) > 0.6
			if cell == body_cell:
				c = dark if low else bc
			elif cell == accent_cell:
				c = dark
			elif is_driver and cell == HELMET_CELL:
				c = hc
			cols[k] = c
		arr[Mesh.ARRAY_COLOR] = cols
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


static func _material() -> Material:
	if Real.on:
		return Real.car()
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
		_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		_mat.metallic = 0.0
		_mat.roughness = 1.0
	return _mat
