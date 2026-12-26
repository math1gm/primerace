class_name FinishShow
extends Control
## 시험판(Real) 결승 장면: 카메라가 차 앞쪽으로 돌아가고, 순위·정답 수·기록을 화면 가득 크게 보여 준다.
## 순위만 남지 않도록 정답 수를 두 번째로 크게 둔다. 결승하면 몇 등이든 같은 장면이 나온다.
## 글자는 3D와 같은 높은 해상도 화면(Real.stage3d)에 그린다. 달리기 규칙·기록과는 관계없다.

const STAY := 3.8            # 결승한 뒤 복기로 넘어가기까지(초)
const LEFT := 30.0
const SWING_FROM := 0.2      # 카메라가 돌기 시작하는 때와 다 돈 때(초)
const SWING_TO := 1.9
const SWING := 2.65          # 도는 각도(rad): 차 앞쪽 비스듬한 자리
const CAR_RIGHT := 1.9       # 글자를 가리지 않게 차를 화면 오른쪽으로 밀기(m)
const FOV := 58.0
const NEAR_HIDE := 3.4       # 카메라 바로 앞을 지나는 다른 차는 숨긴다(m)
const MEDALS: Array[Color] = [Color("#f9c22b"), Color("#dbe6ee"), Color("#e8a468")]  # 1·2·3등

## 줄마다 [이름, 글자 크기, 위쪽 자리, 나타나는 때(초)] — 640×360 기준
const LINES := [
	["top", 30.0, 20.0, 0.0],
	["big", 136.0, 70.0, 0.15],
	["score", 46.0, 218.0, 0.75],
	["time", 26.0, 276.0, 0.95],
]
const POP := 0.28            # 글자 하나가 튀어나오는 시간

var art: Control
var rank := 0                # 0이면 순위 없이(혼자 연습)
var dnf := false
var side := 1.0              # 카메라가 도는 쪽(길 가운데 쪽)
var labels: Dictionary = {}
var _shade: Array[TextureRect] = []
var _t := 0.0
var _drawn_for := 0.0
var _fov_from := 0.0


## info: time(초), correct, total, rank(0이면 없음), field(함께 달린 수), unit("명"/"대"), dnf
func setup(info: Dictionary) -> void:
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	dnf = bool(info["dnf"])
	art = Control.new()
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.append(Real.shade(art, Vector2(0, 0), Vector2(1, 0), 0.88))
	for l: Array in LINES:
		labels[l[0]] = _label()
	var correct := int(info["correct"])
	var total := int(info["total"])
	var ranked := not dnf and int(info["rank"]) > 0
	(labels["top"] as Label).text = "" if dnf else ("결승! %d%s 중" % [int(info["field"]), String(info["unit"])] if ranked else "결승!")
	(labels["top"] as Label).add_theme_color_override("font_color", Pal.GOLD)
	(labels["score"] as Label).text = "정답 %d / %d" % [correct, total]
	(labels["score"] as Label).add_theme_color_override("font_color", Pal.GOOD if correct == total else Pal.TEXT)
	(labels["time"] as Label).text = "결승 전에 끝났어요" if dnf else "기록 " + RaceHud.time_text(float(info["time"]))
	rank = -1
	set_rank(0 if dnf else int(info["rank"]))
	if Real.stage3d != null:
		Real.stage3d.add_child(art)
		tree_exiting.connect(art.queue_free)
	else:
		add_child(art)
	advance(0.0)


## 함께 달리기에서는 먼저 들어온 친구의 기록이 조금 늦게 올 수 있어 그때 고쳐 쓴다
func set_rank(r: int) -> void:
	if r == rank:
		return
	rank = r
	var big: Label = labels["big"]
	big.text = "레이스 끝!" if dnf else ("%d등" % r if r > 0 else "완주!")
	big.add_theme_color_override("font_color", rank_color(r))
	_drawn_for = 0.0


static func rank_color(r: int) -> Color:
	return MEDALS[r - 1] if r >= 1 and r <= MEDALS.size() else Pal.TEXT


func _label() -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", Real.big_font())
	l.add_theme_color_override("font_shadow_color", Color(Pal.BG, 0.8))
	art.add_child(l)
	return l


func advance(dt: float) -> void:
	_t += dt
	_fit()
	_shade[0].modulate.a = clampf(_t / 0.3, 0.0, 1.0)
	for l: Array in LINES:
		_pop(labels[l[0]], _t - float(l[3]))


## 크게 나타나 제 크기로 줄어든다(가운데 왼쪽을 붙잡고)
static func _pop(l: Label, t: float) -> void:
	var k := clampf(t / POP, 0.0, 1.0)
	l.modulate.a = minf(1.0, k * 2.0)
	l.scale = Vector2.ONE * lerpf(1.45, 1.0, 1.0 - pow(1.0 - k, 3.0))


## 창 크기나 글자가 바뀌면 크기와 자리를 다시 맞춘다
func _fit() -> void:
	var w: float = Real.stage3d.size.x if Real.stage3d != null else 640.0
	if w == _drawn_for:
		return
	_drawn_for = w
	var k := w / 640.0
	_shade[0].size = Vector2(430, 360) * k
	for l: Array in LINES:
		var px := float(l[1])
		if l[0] == "big" and rank <= 0:  # 숫자 대신 글자일 때는 폭에 맞춰 작게
			px = 58.0 if dnf else 112.0
		_place(labels[l[0]], px, Vector2(LEFT, float(l[2]) + (float(l[1]) - px) * 0.7), k)


static func _place(l: Label, px: float, at: Vector2, k: float) -> void:
	l.add_theme_font_size_override("font_size", roundi(px * k))
	for axis in ["x", "y"]:
		l.add_theme_constant_override("shadow_offset_" + axis, maxi(1, roundi(px * 0.03 * k)))
	l.reset_size()
	l.position = at * k
	l.pivot_offset = Vector2(0, l.size.y * 0.5)


## 뒤따르던 카메라에서 차 앞쪽으로 부드럽게 돌아간다. 결승 전에 끝났으면 벽을 뚫지 않게 그대로 둔다.
func place_camera(cam: Camera3D, car: Vector3, yaw: float) -> void:
	if dnf:
		return
	if _fov_from == 0.0:
		_fov_from = cam.fov
	var k := smoothstep(SWING_FROM, SWING_TO, _t)
	var aside := smoothstep(0.0, 0.75, _t)  # 글자가 나오기 전에 차부터 오른쪽으로 비킨다
	var back := Vector3(0, 0, 1).rotated(Vector3.UP, yaw + side * SWING * k)
	var ahead := Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
	cam.position = car + back * lerpf(RaceScreen.NEAR_CAM_D, 5.6, k) + Vector3(0, lerpf(RaceScreen.NEAR_CAM_H, 1.7, k), 0)
	cam.look_at(car + ahead * lerpf(7.0, 0.0, aside) + Vector3(0, lerpf(1.2, 1.25, k), 0), Vector3.UP)
	cam.h_offset = -CAR_RIGHT * aside
	cam.fov = lerpf(_fov_from, FOV, k)


## 카메라를 가리는 다른 차인지
static func blocks(cam: Camera3D, car: Node3D) -> bool:
	return car.position.distance_to(cam.position) < NEAR_HIDE
