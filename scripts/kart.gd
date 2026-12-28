class_name Kart
extends RefCounted
## 직접 만든 아케이드 주행(Godot 차량 물리 대신). 빛·충돌 계산 없이 숫자만 다뤄 가볍다.
## - 가속은 자동(태블릿은 좌우 버튼만), ↓는 브레이크
## - 같은 방향으로 0.6초 넘게 꺾고 빠르면 자동 드리프트(Shift로 바로 시작 가능)
## - 드리프트하는 동안 부스트 게이지가 찬다(DRIFT_FILL초 모으면 가득). 가득 차면 부스트를 켤 수 있다:
##   기본 최고 속도의 2배로 5초. 부스트 중 다른 차와 부딪히면 부스트가 바로 끝난다.
## 숫자 근거: 정답 터널 120m를 가속 발판으로 약 2.9초, 오답 던전은 약 9.3초 → 문제당 약 6초 차이.
## 부스트 한 번은 약 4.5초 이득이라, 게이지를 오래(드리프트 10초) 모아야 하고 갈림길 안에서는 못 쓰게 해서
## 순위의 중심이 정답 판단에 남게 한다(레이스 화면에서 막는다).

const TOP := 28.0           # 최고 속도 m/s (약 100km/h 느낌)
const ACCEL := 11.0
const OVER_DECEL := 14.0    # 최고 속도를 넘었을 때 줄어드는 정도
const BRAKE := 26.0
const COAST := 4.0
const TURN := 1.1           # 조향 rad/s (반지름 60m 굽은 길은 약 0.5면 충분)
const DRIFT_TURN := 1.6
const GRIP := 9.0           # 진행 방향이 차 방향을 따라가는 빠르기
const DRIFT_GRIP := 2.2
const AUTO_DRIFT_HOLD := 0.6
const DRIFT_MIN_SPEED := 0.6
const BOOST_MUL := 1.5       # 가속 발판(정답 코스)
const BOOST_TIME := 1.1
const SUPER_MUL := 2.0       # 게이지 부스트: 기본 최고 속도의 2배
const SUPER_TIME := 5.0
const SUPER_ACCEL := 26.0    # 부스트를 켜면 약 1초 만에 2배 속도
const DRIFT_FILL := 10.0     # 드리프트를 모두 10초 하면 게이지 가득(한 판 곡선 약 48초 → 많아야 3~4번)
const DUNGEON_MUL := 0.42
const BUMP_TIME := 0.5

## 차 종류별 능력치(Look.TYPES와 같은 순서). 어느 차나 2·3·5점을 하나씩 나눠 가진다(곱은 늘 2×3×5 = 30).
## 실제 값은 아래 *_OF 표. 코스 5종류를 운전 솜씨 3가지로 달려 평균 기록이 거의 같아지게
## 맞췄고, 코스마다의 차이도 오답 한 번 손해(약 6초)보다 작다(tools/car_balance.gd로 다시 잴 수 있다). 던전 속도는 모든 차가 같아 오답 손해도 같다.
const STATS: Array[Dictionary] = [
	{"speed": 2, "accel": 5, "corner": 3},
	{"speed": 5, "accel": 3, "corner": 2},
	{"speed": 3, "accel": 2, "corner": 5},
]
const TOP_OF := {2: 27.85, 3: 28.0, 5: 29.25}
const ACCEL_OF := {2: 7.0, 3: 11.0, 5: 24.0}
const TURN_OF := {2: 1.02, 3: 1.1, 5: 1.2}
const GRIP_OF := {2: 7.5, 3: 9.0, 5: 11.0}        # 작을수록 커브에서 바깥으로 밀린다
const SCRUB_OF := {2: 0.25, 3: 0.06, 5: 0.0}      # 끝까지 꺾었을 때 줄어드는 최고 속도 비율
const FASTEST := 29.25       # 가장 빠른 차의 최고 속도. 코스 길이를 여기에 맞춰 누구나 생각할 시간을 다 갖는다

var pos := Vector3.ZERO
var yaw := 0.0          # 차가 보는 방향
var move_yaw := 0.0     # 실제로 미끄러져 가는 방향
var speed := 0.0
var steer := 0.0        # 부드럽게 따라가는 조향 -1..1 (+ 오른쪽)
var drifting := false
var drift_dir := 0.0
var drift_time := 0.0
var hold_time := 0.0
var boost_t := 0.0
var super_t := 0.0     # 게이지 부스트 남은 시간
var gauge := 0.0       # 부스트 게이지 0~1
var bump_t := 0.0
var top := TOP          # 아래 다섯은 차 종류에 따라 다르다(tune)
var accel := ACCEL
var turn_rate := TURN
var grip_rate := GRIP
var scrub := 0.0
var in_dungeon := false
var auto_accel := true
var events: Array[String] = []   # 이번 프레임에 생긴 일(소리·연출용): drift_start, gauge_full, boost, super, super_stop, bump


func place(p: Vector3, y: float) -> void:
	pos = p
	yaw = y
	move_yaw = y
	speed = 0.0


## 차 종류에 맞는 능력치로 바꾼다
func tune(kind: int) -> void:
	var st: Dictionary = STATS[clampi(kind, 0, STATS.size() - 1)]
	top = TOP_OF[st["speed"]]
	accel = ACCEL_OF[st["accel"]]
	turn_rate = TURN_OF[st["corner"]]
	grip_rate = GRIP_OF[st["corner"]]
	scrub = SCRUB_OF[st["corner"]]


func cap() -> float:
	var c := top * (1.0 - scrub * absf(steer))
	if in_dungeon:
		c = TOP * DUNGEON_MUL
	elif super_t > 0.0:
		c *= SUPER_MUL
	elif boost_t > 0.0:
		c *= BOOST_MUL
	if bump_t > 0.0:
		c *= 0.75
	return c


func boost() -> void:
	if not in_dungeon:
		if boost_t <= 0.0:
			events.append("boost")
		boost_t = BOOST_TIME
		speed = maxf(speed, top * 1.2)


func gauge_full() -> bool:
	return gauge >= 1.0


## 게이지 부스트 켜기(게이지가 가득일 때만). 켰으면 true
func start_super() -> bool:
	if not gauge_full() or super_t > 0.0 or in_dungeon:
		return false
	gauge = 0.0
	super_t = SUPER_TIME
	drifting = false
	events.append("super")
	return true


## 다른 차와 부딪힘: 내 차만 밀려나고 느려진다. 게이지 부스트 중이면 부스트가 끝난다.
func bump(push: Vector3, slow: float = 0.6) -> void:
	if super_t > 0.0:
		super_t = 0.0
		events.append("super_stop")
	pos += Vector3(push.x, 0.0, push.z)
	speed *= slow
	bump_t = BUMP_TIME
	drifting = false
	events.append("bump")


## input: steer_in -1..1(+오른쪽), brake, drift_btn, go(false면 출발 전이라 가속 안 함)
func step(dt: float, steer_in: float, brake: bool, drift_btn: bool, go: bool = true) -> void:
	boost_t = maxf(0.0, boost_t - dt)
	super_t = maxf(0.0, super_t - dt)
	bump_t = maxf(0.0, bump_t - dt)
	steer = move_toward(steer, steer_in, dt * 6.0)

	# 속도
	var c := cap()
	if brake:
		speed = move_toward(speed, 0.0, BRAKE * dt)
	elif go and auto_accel:
		if speed < c:
			var a := SUPER_ACCEL if super_t > 0.0 else maxf(accel, ACCEL * 2.2 if boost_t > 0.0 else 0.0)
			speed = minf(c, speed + a * dt)
		else:
			speed = move_toward(speed, c, OVER_DECEL * dt)
	else:
		speed = move_toward(speed, 0.0, COAST * dt)

	# 드리프트
	if absf(steer_in) > 0.5:
		hold_time += dt
	else:
		hold_time = 0.0
	var fast := speed > TOP * DRIFT_MIN_SPEED and not in_dungeon
	if not drifting and fast and absf(steer_in) > 0.5 and (drift_btn or hold_time > AUTO_DRIFT_HOLD):
		drifting = true
		drift_dir = signf(steer_in)
		drift_time = 0.0
		events.append("drift_start")
	if drifting:
		drift_time += dt
		if super_t <= 0.0 and gauge < 1.0:
			gauge = minf(1.0, gauge + dt / DRIFT_FILL)
			if gauge >= 1.0:
				events.append("gauge_full")
		var release := signf(steer_in) != drift_dir or not fast or brake
		if release:
			drifting = false

	# 방향
	var speed_k := clampf(speed / 8.0, 0.0, 1.0)  # 멈춰 있으면 안 돈다
	var turn := turn_rate * (DRIFT_TURN / TURN if drifting else 1.0)
	yaw -= steer * turn * speed_k * dt
	var grip := grip_rate * (DRIFT_GRIP / GRIP if drifting else 1.0)
	move_yaw = lerp_angle(move_yaw, yaw, clampf(grip * dt, 0.0, 1.0))

	var dir := Vector3(0, 0, -1).rotated(Vector3.UP, move_yaw)
	pos += dir * speed * dt


## 벽에 닿았을 때: 트랙 방향 쪽으로 차를 돌리고 부딪힌 각도만큼 감속
func hit_wall(track_yaw: float) -> void:
	var diff := absf(wrapf(yaw - track_yaw, -PI, PI))
	yaw = lerp_angle(yaw, track_yaw, 0.5)
	move_yaw = lerp_angle(move_yaw, track_yaw, 0.7)
	var loss := clampf(diff * 1.5, 0.05, 0.5)
	speed *= 1.0 - loss
	if diff > 0.12:
		bump_t = maxf(bump_t, 0.25)
		events.append("wall")
	drifting = false
