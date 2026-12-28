class_name CarShadow
extends MeshInstance3D
## 차와 운전자의 바닥 그림자 하나. 매 프레임 follow로 차를 따라가며 빛 반대쪽 바닥에 눌러 그린다.

const CAR_H := 2.0
const TURN_SPEED := 5.0   # 빛이 바뀔 때(터널 입구, 횃불 사이) 그림자가 도는 빠르기

var lean := Vector2.ZERO
var _lit := false


static func make(look: Look) -> CarShadow:
	var key := "car%d" % look.kind
	var sh := CarShadow.new()
	sh.visible = not Real.on
	if RealCar.use():   # 햇빛 그림자를 쓰므로 바닥에 눌러 그리는 메시가 필요 없다
		return sh
	var car := look.build()
	sh.mesh = ShadowKit.solid_mesh(car, key)
	car.free()
	sh.material_override = ShadowKit.material()
	sh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sh.top_level = true
	return sh


## car: 차 모델의 월드 변환, s·d: 트랙 위 자리
func follow(car: Transform3D, track: Track, s: float, d: float, dt: float) -> void:
	var want := ShadowKit.lean_at(track, s, d)
	lean = lean.lerp(want, clampf(dt * TURN_SPEED, 0.0, 1.0)) if _lit else want
	_lit = true
	var dungeon := track.zone(track.in_lanes(s), Track.lane_of(d), s) == "dungeon"
	material_override = ShadowKit.material(ShadowKit.DUNGEON_LIFT if dungeon else 0.0)
	var dir := track.dir_at(s)
	var n := (Vector3.UP - dir * track.slope(s)).normalized()
	var p := track.world(s, d) + Vector3(0, ShadowKit.PLANE_Y, 0)
	global_transform = ShadowKit.flatten(lean, p, n) * car
