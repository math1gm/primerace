class_name Avatar
extends Node3D
## 내 차와 운전자(Kenney Car Kit, 꾸미기는 Look). 차 뒤 카메라로 운전자 뒷모습이 보인다.
## 던전 감속 구간에서도 같은 차로 느리게 달린다.

var look: Look = null     # 비어 있으면 기본 차
var body: Node3D
var model: Node3D
var wheels: Array[Node3D] = []
var front_wheels: Array[Node3D] = []
var light := false        # 다른 사람 차: 가벼운 모형
var _spin := 0.0
var scarf: Scarf = null   # 시험판에서만
var driver: Driver = null # 시험판에서만


## 성능 확인용 다른 차(번호마다 다른 종류·색)
static func make_kart(index: int) -> Node3D:
	return Look.for_bot(index).build(true)


func _ready() -> void:
	body = Node3D.new()
	add_child(body)
	set_look(look if look != null else Look.make(0, 0, 0))


func set_look(l: Look) -> void:
	look = l
	if model != null:
		model.queue_free()
	wheels.clear()
	front_wheels.clear()
	model = l.build(light)
	body.add_child(model)
	_find_wheels(model)
	scarf = model.get_node_or_null("Scarf") as Scarf
	driver = model.get_node_or_null("Driver") as Driver


func _find_wheels(n: Node) -> void:
	for c in n.get_children():
		if c is Node3D and String(c.name).begins_with("wheel"):
			wheels.append(c)
			if String(c.name).contains("front"):
				front_wheels.append(c)
		_find_wheels(c)


## rough: 비포장 덜컹거림(x = 위아래 m, y = 앞뒤 끄덕임, z = 좌우 흔들림 rad)
func animate(dt: float, steer: float, speed: float, drift_angle: float, rough: Vector3 = Vector3.ZERO) -> void:
	_spin += dt * speed / 0.45
	# 차는 조향 쪽으로 살짝 기울고, 드리프트 때는 미끄러지는 방향만큼 돈다
	body.rotation = Vector3(rough.y, drift_angle, steer * 0.05 + rough.z)
	body.position.y = rough.x
	for w in wheels:
		w.rotation.x = _spin
	for w in front_wheels:
		w.rotation.y = steer * 0.4
