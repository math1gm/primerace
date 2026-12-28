class_name Driver
extends Node
## 운전자 몸짓(시험판에서만): 커브에서는 도는 쪽으로 몸을 기울이고 고개를 돌리며, 드리프트에서는 더 깊이 숙인다.
## 부스트를 켜면 뒤로 젖혀지고, 부딪히면 부딪힌 쪽으로 휘청하며 움찔한다.
## 운전자 메시와 목도리 고리를 앉은 자리를 중심으로 함께 돌릴 뿐이라 그리는 양은 늘지 않는다.
## 보기에만 쓰이고 달리기 규칙·충돌·기록과는 관계없다.

const LEAN := 0.24           # 커브에서 기울이는 각도(rad)
const LEAN_DRIFT := 0.12     # 드리프트할 때 더 기울이는 각도
const LOOK := 0.30           # 도는 쪽으로 고개를 돌리는 각도
const STIFF := 120.0         # 용수철 세기와 제동: 한 번 살짝 지나쳤다가 돌아온다
const DAMP := 13.0
const PUSH := 0.74           # 속도 변화(m/s²)가 몸을 앞뒤로 미는 정도
const KICK := 4.2            # 부딪혔을 때 옆으로 휘청하는 빠르기(rad/s)
const FLINCH := 15.0         # 부딪혔을 때 움츠리는 빠르기
const TILT_MAX := 0.42       # 몸이 차를 뚫지 않게 막는 각도
const SEEN := 35.0           # 다른 차 운전자는 이 거리 안에서만 움직인다
const TURN_FULL := 1.6       # 다른 차: 도는 빠르기(rad/s)에 곱하면 조향(-1~1)이 된다

var lean := Vector3.ZERO     # 지금 몸 각도: x 앞뒤(+뒤로), y 고개(+왼쪽), z 옆(+왼쪽)
var duck := 0.0              # 움츠린 정도(1이면 많이)
var _lean_v := Vector3.ZERO
var _duck_v := 0.0
var _body: Node3D            # 운전자 메시
var _scarf: Scarf
var _base := Transform3D.IDENTITY   # 차 기준으로 본 운전자의 원래 자리
var _to_parent := Transform3D.IDENTITY
var _seat := Vector3.ZERO    # 몸을 돌리는 중심(앉은 자리)
var _size := 1.0
var _speed := 0.0
var _yaw := 0.0
var _rough := 0.0
var _known := false
var _mat: ShaderMaterial = null   # 사실적인 운전자: 메시를 돌리는 대신 셰이더에 자세를 보낸다
var _turn := 0.0
var _wheels: Array[Node3D] = []   # 다른 차의 바퀴(내 차 바퀴는 Avatar가 돌린다)
var _roll := 0.0


## car: Look.build()가 만든 차. 운전자(character)와 목도리(Scarf)를 찾아 묶는다.
static func make(car: Node3D, kind: int) -> Driver:
	var d := Driver.new()
	d.name = "Driver"
	d._body = car.find_child("character", true, false) as Node3D
	d._scarf = car.get_node_or_null("Scarf") as Scarf
	var up := Transform3D.IDENTITY
	var n := d._body.get_parent()
	while n != car and n is Node3D:
		up = (n as Node3D).transform * up
		n = n.get_parent()
	d._to_parent = up.affine_inverse()
	d._base = up * d._body.transform
	d._size = float(Scarf.FIT[kind]["r"]) / 0.8
	d._seat = d._base.origin
	return d


## 사실적인 운전자(RealCar)
static func make_real(mat: ShaderMaterial, wheels: Array[Node3D]) -> Driver:
	var d := Driver.new()
	d.name = "Driver"
	d._mat = mat
	d._wheels = wheels
	return d


## 내 차: 조향을 그대로 따라간다. slide는 드리프트로 돌아간 각도, rough는 비포장 위아래 흔들림(m)
func drive(dt: float, steer: float, speed: float, drift: float, rough: float) -> void:
	_step(dt, clampf(steer, -1.0, 1.0), speed, drift, rough)


## 다른 차: 차가 돌아가는 빠르기로 조향을 짐작한다
func ride(dt: float, yaw: float, speed: float) -> void:
	var turn := 0.0
	if _known and dt > 0.0:
		turn = clampf(-wrapf(yaw - _yaw, -PI, PI) / dt * TURN_FULL, -1.0, 1.0)
	_yaw = yaw
	_step(dt, turn, speed, 0.0, 0.0)
	_roll = fposmod(_roll + dt * speed / 0.45, TAU)
	for w in _wheels:
		w.rotation = Vector3(_roll, _turn * 0.4 if String(w.name).contains("front") else 0.0, 0.0)


## 부딪힘. side: 차가 밀려난 쪽(-1 왼쪽 ~ 1 오른쪽). 몸은 그 반대로 남는다.
func jolt(side: float, power: float) -> void:
	_lean_v.z += clampf(side, -1.0, 1.0) * KICK * power
	_duck_v += FLINCH * power


func _step(dt: float, steer: float, speed: float, drift: float, rough: float) -> void:
	if dt <= 0.0:
		return
	var gain := clampf(speed - _speed, -9.0, 9.0) if _known else 0.0
	var hop := clampf(rough - _rough, -0.08, 0.08) if _known else 0.0
	_speed = speed
	_rough = rough
	_known = true
	var go := clampf(speed / (Kart.TOP * 0.4), 0.0, 1.0)   # 서 있을 때는 바로 앉는다
	var want := Vector3(0.0, -steer * LOOK, -steer * LEAN - drift * LEAN_DRIFT) * go
	_lean_v.x += gain * PUSH
	_duck_v += hop * 60.0
	var left := minf(dt, 0.1)
	while left > 0.0:   # 느린 기기에서도 용수철이 튀지 않게 잘게 나눈다
		var h := minf(left, 1.0 / 60.0)
		left -= h
		_lean_v += ((want - lean) * STIFF - _lean_v * DAMP) * h
		lean += _lean_v * h
		_duck_v += (-duck * STIFF - _duck_v * DAMP) * h
		duck += _duck_v * h
	lean = lean.clampf(-TILT_MAX, TILT_MAX)
	duck = clampf(duck, -0.5, 1.2)
	_turn = lerpf(_turn, steer, 1.0 - exp(-dt * 12.0))
	_pose()


func _pose() -> void:
	if _mat != null:
		# 모형은 뒤돌아 있어서(+z가 앞) 앞뒤·옆 기울기를 돌려 넘긴다. 고개는 따로 돌린다
		_mat.set_shader_parameter("lean", Basis.from_euler(Vector3(-lean.x, 0.0, -lean.z)))
		_mat.set_shader_parameter("look", lean.y)
		_mat.set_shader_parameter("duck", duck)
		_mat.set_shader_parameter("turn", _turn * RealCar.HAND_TURN)
		return
	var b := Basis.from_euler(lean).scaled_local(Vector3(1.0 + 0.05 * duck, 1.0 - 0.13 * duck, 1.0 + 0.05 * duck))
	var t := Transform3D(b, _seat + Vector3(0, -0.06 * duck * _size, 0)) * Transform3D(Basis.IDENTITY, -_seat)
	_body.transform = _to_parent * t * _base
	if _scarf != null:
		_scarf.follow(t)
