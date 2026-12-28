class_name RaceScreen
extends Control
## 레이스 한 판(차 뒤 시점). 출발 신호 → 문제마다 갈림길 → 결승 → finished 신호(복기 화면으로).
## 성능 확인 모드: 다른 차 29대를 함께 달리게 해 학교 기기의 프레임을 잰다(네트워크 없음).
## 다른 차와 부딪히면 내 차만 밀려나고 느려진다(기획서의 "내 차만 튕기기"). 게이지 부스트 중이면 부스트도 끝난다.
## 출발: 모든 차가 출발선 뒤 격자(Track.grid_slot)에 선다. 혼자 달리기는 앞줄, 성능 확인은 셋째 줄.
## 함께 달리기(setup_online): 들어온 순서(slot)대로 같은 격자 칸에 서고, 출발 시각은 선생님 화면이 정한 서버 시각.
## 내 위치는 0.2초마다 보내고, 친구 차는 0.25초 늦게 받은 위치 사이를 이어 그린다. 부딪힘은 내 기기에서만(내 차만 튕기기).

signal finished(result: Dictionary)

const CAM_H := 3.2        # 차 뒤 카메라 높이(운전자와 카트가 함께 보이게)
const CAM_D := 7.0        # 차 뒤 카메라 거리
const NEAR_CAM_H := 2.8   # 시험판은 카메라를 당겨 운전자와 차가 크게 보이게
const NEAR_CAM_D := 5.0
const COUNTDOWN := 3.0
const BOT_RADIUS := 2.0
const BOT_SIDE_RATE := 0.3  # 봇이 앞으로 1m 가는 동안 옆으로 옮길 수 있는 거리(m). 서 있으면 옆으로도 못 움직인다
const BOT_SIDE_TOP := 7.0   # 봇의 옆 이동 최고 속도 m/s
const SOLO_SLOT := 2      # 혼자 달리기: 앞줄 가운데
const CROWD_SLOT := 14    # 차 30대: 셋째 줄 가운데(앞뒤로 차가 있게)
const DUNGEON_MARGIN := 1.6  # 던전 안은 벽 옆 소품이 있어 벽에서 조금 더 떨어져 달린다
const HOP_RATE := 1.3       # 던전 돌길에서 크게 튀는 간격(약 2.4m마다)
const POS_EVERY := 0.2      # 함께 달리기: 위치 보내는 간격(초당 5번)
const REMOTE_DELAY := 250.0 # 친구 차는 이만큼(ms) 늦게 그려 받은 위치 사이를 잇는다
const DNF_TIME := 999.9     # 선생님이 끝냈을 때 결승 못 한 기록
const TAG_RANGE := 90.0     # 이 거리 안의 친구 차에만 별명을 띄운다

var problems: Array[Dictionary] = []
var track: Track
var view: TrackView
var kart := Kart.new()
var cam: Camera3D
var snow: CPUParticles3D = null  # 설원 테마에서만
var avatar: Avatar
var cam_yaw := 0.0
var hud: RaceHud
var sfx: Sfx
var dust: CPUParticles3D
var skipped := 0.0             # 느린 기기에서 한 걸음(0.05초)보다 더 지난 시간. 결승 표시는 실제 시간만큼만 보인다
var finale: FinishShow = null   # 시험판 결승 장면
var finish_rank := 0          # 결승선을 지난 순간의 순위(봇과 달릴 때)
var fx: DriveFx = null         # 시험판에서만: 바퀴 자국·먼지·바람 줄
var my_look: Look
var world: Node3D

var state := "count"   # count / race / done
var t_count := COUNTDOWN
var race_time := 0.0
var done_time := 0.0
var proj := {"s": 0.0, "d": 0.0, "idx": 0}
var prev_s := 0.0
var lane := -1           # 지금 칸막이 안에서 확정된 코스(-1: 칸막이 밖)
var lane_sec := -1
var choices: Array[int] = []
var judged: Array[bool] = []
var pads_hit := {}
var was_dungeon := false
var player_slot := 0
var paused := false
var autopilot := -2      # 테스트용: -2 끔, -1 정답 코스, 0~3 그 코스로 자동 주행
var bots: Array[Dictionary] = []
var bot_nodes: Array[Node3D] = []
var bot_drivers: Array[Driver] = []   # 원래 게임에서는 모두 null
var my_shadow: CarShadow
var bot_shadows: Array[CarShadow] = []
var frame_times := PackedFloat32Array()
var shake := 0.0
var fb_section := -1
var odo := 0.0          # 달린 거리(덜컹거림 박자)
var rough := Vector3.ZERO
var link: NetLink = null  # 함께 달리기일 때만
var round_no := 0
var remotes := {}        # uid → {node: Avatar, slot, samples: [[t, s, d, v]...], s, d, v}
var _pos_timer := 0.0
var result_sent := false
var dnf := false

## 입력(키보드·터치를 합친 값)
var touch_left := {}
var touch_right := {}


## 함께 달리기: 방에서 받은 문제로 달린다. 다른 차는 봇 대신 친구들.
func setup_online(probs: Array[Dictionary], net: NetLink, sound: Sfx, look: Look) -> void:
	link = net
	round_no = net.round_no()
	setup(probs, 0, sound, look, net.course(), net.theme())


func setup(probs: Array[Dictionary], bot_count: int, sound: Sfx, look: Look = null, course: int = 0, theme: int = 0) -> void:
	Land.use(theme)
	problems = probs
	sfx = sound
	my_look = look if look != null else Look.make(0, 0, 0)
	size = Vector2(640, 360)
	mouse_filter = Control.MOUSE_FILTER_PASS
	# 가장 빠른 차로도 문제마다 정한 생각시간을 다 갖도록 코스 길이를 정한다(차와 상관없이 같은 코스)
	track = Track.build(problems, Kart.FASTEST, course)
	kart.tune(my_look.kind)
	for i in problems.size():
		choices.append(-1)
		judged.append(false)

	world = Node3D.new()
	Real.host(self, world)
	var env := WorldEnvironment.new()
	var sun := DirectionalLight3D.new()
	sun.rotation = ShadowKit.SUN_ROTATION  # 빛은 왼쪽 위 하나
	sun.light_energy = 0.75
	sun.shadow_enabled = false
	world.add_child(sun)
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Land.sky()
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#c7dcd0")
	e.ambient_light_energy = 0.4
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	if Real.on:
		Real.light(sun, e)
	env.environment = e
	world.add_child(env)
	view = TrackView.new()
	world.add_child(view)
	view.setup(track, problems)

	cam = Camera3D.new()
	cam.near = 0.1
	cam.far = 2500.0
	cam.fov = 72.0
	world.add_child(cam)
	cam.current = true
	avatar = Avatar.new()
	avatar.look = my_look
	world.add_child(avatar)
	if avatar.scarf != null:
		avatar.scarf.set_long(true)
	my_shadow = CarShadow.make(my_look)
	world.add_child(my_shadow)
	if Real.on:
		fx = DriveFx.new()
		world.add_child(fx)
		fx.setup(cam, my_look.kind)
	dust = _make_dust()
	cam.add_child(dust)
	if Land.now == Land.SNOW:
		snow = _make_snow()
		world.add_child(snow)

	if link != null:
		player_slot = clampi(link.slot, 0, 29)
	else:
		player_slot = CROWD_SLOT if bot_count > 0 else SOLO_SLOT
	var g := Track.grid_slot(player_slot)
	kart.place(track.world(track.start_s + g.x, g.y), track.yaw_at(track.start_s + g.x))
	cam_yaw = kart.yaw
	proj = track.project(kart.pos)
	prev_s = proj["s"]
	_spawn_bots(bot_count)

	hud = RaceHud.new()
	add_child(hud)
	hud.setup(problems.size(), bot_count > 0 or link != null)
	hud.minimap.setup_track(track)
	hud.minimap.position.x = 640 - 8 - hud.minimap.size.x  # 오른쪽 끝에 붙이기
	if link != null:
		hud.set_name_tag(link.my_nick())
		hud.pause_btn.visible = false  # 함께 달릴 때는 멈춤 없음(모두 같은 시계)
		_sync_countdown()
		_update_remotes(0.0)
	_update_camera(0.0)


## 던전 먼지: 천장에서 떨어지는 작은 돌가루(팔레트 색 상자, 투명도 없음)
func _make_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(0.06, 0.06, 0.06)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Pal.DUST
	q.material = m
	p.mesh = q
	p.amount = 36
	p.lifetime = 1.8
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(2.4, 0.3, 1.6)
	p.position = Vector3(0, 1.2, -3.0)
	p.direction = Vector3(0, -1, 0)
	p.spread = 10.0
	p.gravity = Vector3(0, -1.2, 0)
	p.initial_velocity_min = 0.2
	p.initial_velocity_max = 0.5
	p.emitting = false
	return p


## 설원 눈송이(흰 상자, 투명도 없음). 카메라 둘레에만 내리고 터널 안에서는 그친다.
func _make_snow() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var q := BoxMesh.new()
	q.size = Vector3(0.07, 0.07, 0.07)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Pal.TEXT
	q.material = m
	p.mesh = q
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.amount = 160
	p.lifetime = 4.0
	p.preprocess = 4.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18.0, 1.0, 13.0)
	p.local_coords = true  # 빨리 달려도 눈이 뒤로 다 흘러가 버리지 않게
	p.direction = Vector3(0.2, -1, 0.1)
	p.spread = 12.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 3.2
	return p


func _spawn_bots(n: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var slot := 0
	for i in n:
		if slot == player_slot:
			slot += 1
		var g := Track.grid_slot(slot)  # 모두 출발선 뒤 격자에(내 차 칸은 건너뜀)
		slot += 1
		var b := {
			"s": track.start_s + g.x,
			"d": g.y,
			"kind": Look.for_bot(i).kind,
			"skill": rng.randf_range(0.82, 0.98),
			"right": rng.randf_range(0.35, 0.8),   # 정답 코스를 고를 확률
			"lane": -1,
			"sec": -1,
			"wander": rng.randf_range(-6.0, 6.0),
			"boost": 0.0,
			"speed": 0.0,
			"turn": 0.0,   # 차선을 옮길 때 차 앞머리가 돌아간 각도
			"rng": rng.randi(),
		}
		bots.append(b)
		var holder := Node3D.new()
		holder.add_child(Avatar.make_kart(i))
		world.add_child(holder)
		bot_nodes.append(holder)
		bot_drivers.append(holder.find_child("Driver", true, false) as Driver)
		var sh := CarShadow.make(Look.for_bot(i))
		world.add_child(sh)
		bot_shadows.append(sh)
		_place_bot(i)


func _place_bot(i: int, dt: float = 0.0) -> void:
	var b := bots[i]
	var s: float = b["s"]
	bot_nodes[i].position = track.world(s, float(b["d"]))
	var r := Vector3.ZERO
	if track.zone(int(b.get("sec", -1)), int(b.get("lane", -1)), s) == "dungeon":
		r = bumpy(s + i * 3.7, float(b.get("speed", 0.0)))
	bot_nodes[i].position.y += r.x
	bot_nodes[i].rotation = Vector3(r.y, track.yaw_at(s) + float(b["turn"]), r.z)
	_ride(bot_drivers[i], bot_nodes[i], dt, float(b["speed"]))
	bot_shadows[i].follow(bot_nodes[i].global_transform, track, s, float(b["d"]), dt)


# ---------- 입력 ----------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		hud.show_touch(true)
		_touch(t.index, t.position, t.pressed)
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		_touch(d.index, d.position, true)
	elif event is InputEventKey and event.pressed and not event.echo:
		var k := (event as InputEventKey).keycode
		if k == KEY_ESCAPE or k == KEY_P:
			toggle_pause()
		elif k == KEY_SPACE or k == KEY_UP or k == KEY_W:
			try_super()
		elif k == KEY_F:
			hud.fps_label.visible = not hud.fps_label.visible


func _touch(index: int, pos: Vector2, pressed: bool) -> void:
	touch_left.erase(index)
	touch_right.erase(index)
	if not pressed:
		return
	if hud.pause_hit(pos):
		toggle_pause()
		return
	if hud.boost_hit(pos):
		try_super()
		return
	var half := size.x * 0.5  # 게임 화면은 늘 640 폭
	if pos.x < half:
		touch_left[index] = true
	else:
		touch_right[index] = true


func toggle_pause() -> void:
	if state == "done" or link != null:
		return
	paused = not paused
	hud.show_paused(paused)


func _steer_input() -> float:
	var s := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		s -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		s += 1.0
	if not touch_left.is_empty():
		s -= 1.0
	if not touch_right.is_empty():
		s += 1.0
	return clampf(s, -1.0, 1.0)


func _brake_input() -> bool:
	return Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S) or (not touch_left.is_empty() and not touch_right.is_empty())


func _drift_input() -> bool:
	return Input.is_key_pressed(KEY_SHIFT)


## 게이지 부스트 켜기(Space·↑·부스트 버튼). 칸막이·터널(갈림길) 안에서는 못 쓴다:
## 부스트로 오답 손해를 메우거나 코스를 휙 지나가지 않게(순위의 중심은 정답 판단).
func try_super() -> bool:
	if state != "race" or paused:
		return false
	if not kart.gauge_full():
		if kart.super_t <= 0.0:
			hud.flash("드리프트로 부스트 게이지를 채워요")
		return false
	if track.in_lanes(float(proj["s"])) >= 0:
		hud.flash("갈림길 안에서는 부스트를 쓸 수 없어요")
		return false
	return kart.start_super()


## 테스트용 자동 주행: 목표 코스 가운데를 따라간다
func _autopilot_input() -> float:
	var s: float = proj["s"]
	var target_d := 0.0
	var si := track.section_at(s)
	if si >= 0 and s > float(track.sections[si]["commit"]) - 80.0 and s < float(track.sections[si]["fork_end"]):
		var want: int = int(problems[si]["answer"]) if autopilot == -1 else autopilot
		target_d = Track.lane_center(want)
	var isl := maxf(track.island_half(s + 12.0), track.island_half(s + 40.0))
	if isl > 0.0:
		target_d = isl + Track.HALF_W * 0.5
	var ahead := s + 12.0
	var aim := track.world(ahead, target_d)
	var to := aim - kart.pos
	var want_yaw := atan2(-to.x, -to.z)
	var diff := wrapf(want_yaw - kart.yaw, -PI, PI)
	return clampf(-diff * 3.0, -1.0, 1.0)


# ---------- 매 프레임 ----------

func _process(delta: float) -> void:
	if paused:
		sfx.stop_loops()
		return
	var dt := minf(delta, 1.0 / 20.0)
	skipped = clampf(delta - dt, 0.0, 0.5)
	if state == "race":
		frame_times.append(delta)
	step(dt)
	skipped = 0.0


func step(dt: float) -> void:
	kart.events.clear()
	if link != null:
		link.poll()
	if state == "count":
		var before := ceili(t_count)
		if link != null:
			_sync_countdown()
		else:
			t_count -= dt
		var after := ceili(t_count)
		if after != before and after > 0:
			sfx.play("beep")
		hud.show_count(after)
		if t_count <= 0.0:
			state = "race"
			race_time = -t_count if link != null else 0.0  # 늦게 들어와도 시계는 모두 같게
			hud.show_count(0)
			sfx.play("go")
	var racing := state == "race"
	var steer := _autopilot_input() if autopilot > -2 else _steer_input()
	var brake := false if autopilot > -2 else _brake_input()
	kart.step(dt, steer if racing or state == "done" else 0.0, brake or state == "done", _drift_input(), racing)
	_assist(dt, steer)
	if racing:
		race_time += dt
	elif state == "done":
		done_time += dt + skipped

	_track_rules()
	_bots_step(dt, racing or state == "done")
	if link != null:
		_online_step(dt)
	_handle_events()
	_update_camera(dt)
	if finale != null:
		_finish_step(dt)
	avatar.position = kart.pos
	avatar.rotation = Vector3(-atan(track.slope(float(proj["s"]))), kart.yaw, 0)
	var hops := hop_count(odo)
	odo += kart.speed * dt
	if kart.in_dungeon and hop_count(odo) != hops:
		sfx.thud(kart.speed / (Kart.TOP * Kart.DUNGEON_MUL))
	rough = bumpy(odo, kart.speed) if kart.in_dungeon else rough.lerp(Vector3.ZERO, clampf(dt * 8.0, 0.0, 1.0))
	var slide := wrapf(kart.move_yaw - kart.yaw, -PI, PI) * 0.6 if kart.drifting else 0.0
	avatar.animate(dt, kart.steer, kart.speed, slide, rough)
	if avatar.driver != null:
		avatar.driver.drive(dt, kart.steer, kart.speed, kart.drift_dir if kart.drifting else 0.0, rough.x)
	if fx != null:
		var at := float(proj["s"])
		fx.update(dt, kart, avatar.transform, slide, track.in_tunnel(at) or track.in_fork_tunnel(at))
	sfx.set_engine(kart.speed / Kart.TOP, state != "count" and not kart.in_dungeon)
	sfx.set_gravel(kart.speed / Kart.TOP, kart.in_dungeon)
	my_shadow.follow(avatar.body.global_transform, track, float(proj["s"]), float(proj["d"]), dt)
	_update_hud()

	if state == "done" and done_time > (FinishShow.STAY if finale != null else 2.2):
		state = "finished"
		finished.emit(result())


## 지금까지 튀었다 내려앉은 횟수(bumpy의 큰 튐이 바닥에 닿는 순간마다 1 늘어난다 → 덜컹 소리 박자)
static func hop_count(dist: float) -> int:
	return int(dist * HOP_RATE / PI)


## 비포장(던전 돌길) 덜컹거림: 돌멩이를 밟을 때마다 튀어 오르고 앞뒤·좌우로 흔들린다.
## 달린 거리로 박자를 정해 빠를수록 자주 덜컹. 멈춰 있으면 흔들리지 않는다.
static func bumpy(dist: float, speed: float) -> Vector3:
	var k := clampf(speed / 8.0, 0.0, 1.0)
	var hop := absf(sin(dist * HOP_RATE)) * 0.16 + absf(sin(dist * 3.1 + 1.7)) * 0.07
	var pitch := sin(dist * 1.3 + 0.8) * 0.05
	var roll := sin(dist * 2.3) * 0.045 + sin(dist * 5.9) * 0.015
	return Vector3(hop, pitch, roll) * k


## 조향 도우미: 손을 떼면 차가 천천히 트랙 방향으로 돌아온다(조작이 서툰 학생도 문제에 집중하게).
## 거꾸로 서 있을 때(90도 넘게 틀어짐)는 돕지 않는다.
func _assist(dt: float, steer: float) -> void:
	if absf(steer) > 0.1 or kart.drifting:
		return
	var ty := track.yaw_at(float(proj["s"]))
	var diff := wrapf(ty - kart.yaw, -PI, PI)
	if absf(diff) < PI * 0.5:
		kart.yaw += diff * clampf(dt * 1.5, 0.0, 1.0)


func _track_rules() -> void:
	proj = track.project(kart.pos, int(proj["idx"]))
	var s: float = proj["s"]
	var d: float = proj["d"]
	var si := track.in_lanes(s)
	# 칸막이 들어갈 때 코스 확정
	if si >= 0 and lane_sec != si:
		lane_sec = si
		lane = Track.lane_of(d)
	elif si < 0:
		lane = -1
		lane_sec = -1
	# 좌우 벽(던전 안은 벽 옆 소품 때문에 조금 더 안쪽)
	var in_dun := track.zone(lane_sec, lane, s) == "dungeon"
	var fix := track.clamp_d(s, d, lane, DUNGEON_MARGIN if in_dun else 0.85)
	if fix.y > 0.5:
		var base := track.point_at(s)
		kart.pos = base + Track.right_of(track.dir_at(s)) * fix.x
		kart.hit_wall(track.yaw_at(s))
		if kart.events.has("wall"):
			_jolt(Track.right_of(track.dir_at(s)) * signf(fix.x - d), 0.55)
	kart.pos.y = track.height(s)  # 고가도로 오르내리기
	# 판정(터널 입구 통과)
	for i in track.sections.size():
		var f: float = track.sections[i]["fork"]
		if not judged[i] and prev_s < f and s >= f:
			_judge(i, lane if lane_sec == i else Track.lane_of(d))
	# 가속 발판 / 던전
	var dungeon := in_dun
	if lane_sec >= 0 and lane == int(track.sections[lane_sec]["answer"]):
		for ps in track.pad_positions(lane_sec):
			var key := "%d:%d" % [lane_sec, int(ps)]
			if not pads_hit.has(key) and s >= ps and s <= ps + 4.0:
				pads_hit[key] = true
				kart.boost()
	if dungeon != was_dungeon:
		if dungeon:
			sfx.play("dungeon")
			kart.drifting = false
			kart.super_t = 0.0
			kart.speed = minf(kart.speed, Kart.TOP * 0.6)  # 던전 돌바닥에 들어가는 순간 덜컹 감속
			shake = maxf(shake, 0.2)
		was_dungeon = dungeon
	kart.in_dungeon = dungeon
	dust.emitting = dungeon
	hud.show_dungeon(dungeon)
	# 결승
	if state == "race" and prev_s < track.finish_s and s >= track.finish_s:
		state = "done"
		finish_rank = _rank()
		sfx.play("finish")
		_show_finish()
	prev_s = s


func _judge(i: int, chosen: int) -> void:
	judged[i] = true
	choices[i] = chosen
	fb_section = i
	var fb := ProblemSet.feedback(problems[i], chosen)
	sfx.play("correct" if bool(fb["correct"]) else "wrong")
	hud.show_feedback(fb)


func _handle_events() -> void:
	for ev in kart.events:
		match ev:
			"boost":
				sfx.play("boost")
				hud.flash("가속!")
			"gauge_full":
				sfx.play("gauge_full")
				hud.flash("부스트 게이지 가득! Space·↑ 또는 [부스트]")
			"super":
				sfx.play("super")
				hud.flash("부스트! 5초 동안 2배 속도")
			"super_stop":
				sfx.play("super_stop")
				hud.flash("쾅! 부딪혀서 부스트가 멈췄어요")
			"bump":
				sfx.play("bump")
				shake = 0.25
			"wall":
				sfx.play("wall")
				shake = maxf(shake, 0.12)
			"drift_start":
				sfx.play("drift_start")


func _bots_step(dt: float, go: bool) -> void:
	for i in bots.size():
		var b := bots[i]
		var s: float = b["s"]
		var si := track.in_lanes(s)
		if si >= 0 and int(b["sec"]) != si:
			b["sec"] = si
			var rng := RandomNumberGenerator.new()
			rng.seed = int(b["rng"]) + si
			var ans: int = track.sections[si]["answer"]
			b["lane"] = ans if rng.randf() < float(b["right"]) else (ans + 1 + rng.randi() % 3) % 4
		elif si < 0:
			b["lane"] = -1
			b["sec"] = -1
		var bl: int = b["lane"]
		var st: Dictionary = Kart.STATS[int(b["kind"])]
		var top: float = Kart.TOP_OF[st["speed"]]
		# 커브에서는 내 차처럼 코너링이 약한 차가 더 느려진다(굽은 정도 = 핸들을 꺾는 정도)
		var bend := absf(wrapf(track.yaw_at(s + 8.0) - track.yaw_at(s), -PI, PI)) / 8.0 * top / float(Kart.TURN_OF[st["corner"]])
		var cap := top * float(b["skill"]) * (1.0 - float(Kart.SCRUB_OF[st["corner"]]) * minf(bend, 1.0))
		var z := track.zone(int(b["sec"]), bl, s)
		if z == "dungeon":
			cap = Kart.TOP * Kart.DUNGEON_MUL
		elif z == "pad":
			cap = top * Kart.BOOST_MUL
		if s > track.finish_s + 20.0 or not go:
			cap = 0.0
		var sp: float = b["speed"]
		sp = move_toward(sp, cap, (float(Kart.ACCEL_OF[st["accel"]]) if cap > sp else Kart.OVER_DECEL) * dt)
		b["speed"] = sp
		s = minf(s + sp * dt, track.length - 4.0)
		b["s"] = s
		var target_d: float = Track.lane_center(bl) if bl >= 0 else clampf(float(b["wander"]) * 3.0, -Track.HALF_W + 4.0, Track.HALF_W - 4.0)
		var isl := maxf(track.island_half(s), track.island_half(s + 50.0))
		if bl < 0 and isl > 0.0:
			# 갈래길: 왼쪽·오른쪽 길 중 하나로
			var side := 1.0 if float(b["wander"]) >= 0.0 else -1.0
			target_d = side * (isl + Track.HALF_W * 0.5)
		var sec_now := track.section_at(s)
		if bl < 0 and sec_now >= 0 and s > float(track.sections[sec_now]["commit"]) - 40.0 and s < float(track.sections[sec_now]["commit"]):
			# 칸막이 앞에서 고를 코스 쪽으로 미리 옮겨 간다
			var rng2 := RandomNumberGenerator.new()
			rng2.seed = int(b["rng"]) + sec_now
			var ans2: int = track.sections[sec_now]["answer"]
			var pick := ans2 if rng2.randf() < float(b["right"]) else (ans2 + 1 + rng2.randi() % 3) % 4
			target_d = Track.lane_center(pick)
		var from_d: float = b["d"]
		b["d"] = move_toward(from_d, target_d, bot_side_speed(sp) * dt)
		# 옮겨 가는 쪽으로 앞머리를 살짝 돌린다
		var want_turn := -atan2(float(b["d"]) - from_d, sp * dt) if sp > 0.5 else 0.0
		b["turn"] = lerpf(float(b["turn"]), want_turn, clampf(dt * 6.0, 0.0, 1.0))
		var fixed := track.clamp_d(s, float(b["d"]), bl, DUNGEON_MARGIN if z == "dungeon" else 0.9)
		b["d"] = fixed.x
		_place_bot(i, dt)
		_bump_from(bot_nodes[i].position)


## 시험판: 가까이 있는 다른 차 운전자도 커브에서 몸을 기울인다(화질 낮음이면 내 운전자만)
func _ride(who: Driver, car: Node3D, dt: float, speed: float) -> void:
	if who == null or Real.low or car.position.distance_squared_to(kart.pos) > Driver.SEEN * Driver.SEEN:
		return
	who.ride(dt, car.rotation.y, speed)


## 시험판: 부딪히면 내 운전자가 움찔한다. push는 차가 밀려난 방향(월드)
func _jolt(push: Vector3, power: float) -> void:
	if avatar.driver != null:
		avatar.driver.jolt(push.normalized().dot(Vector3.RIGHT.rotated(Vector3.UP, kart.yaw)), power)


## 봇이 옆으로 움직이는 속도: 앞으로 가는 속도에 맞춘다(출발 전에는 0)
static func bot_side_speed(forward: float) -> float:
	return minf(BOT_SIDE_TOP, forward * BOT_SIDE_RATE)


## 내 차만 튕기기: 다른 차(봇·친구) 위치와 겹치면 내 차를 밀어낸다
func _bump_from(bp: Vector3) -> void:
	var diff := Vector3(kart.pos.x - bp.x, 0, kart.pos.z - bp.z)
	var dist := diff.length()
	if dist < BOT_RADIUS and dist > 0.001 and absf(kart.pos.y - bp.y) < 2.0:
		var push := diff / dist * (BOT_RADIUS - dist + 0.05)
		if kart.bump_t > 0.0:
			kart.pos += push
		else:
			kart.bump(push, 0.7)
			_jolt(push, 1.0)


# ---------- 함께 달리기 ----------

## 출발까지 남은 시간 = 선생님이 정한 출발 시각 - 서버 시각
func _sync_countdown() -> void:
	if link.info.has("startAt"):
		t_count = (float(link.info["startAt"]) - link.server_now()) / 1000.0


func _online_step(dt: float) -> void:
	var st := link.state()
	# 선생님이 레이스를 끝냈거나 다음 판으로 넘기면 여기까지의 답으로 마친다
	if (state == "race" or state == "count") and st != "race" and st != "":
		dnf = true
		state = "done"
		hud.flash("선생님이 레이스를 끝냈어요")
		_show_finish()
	if state == "race":
		_pos_timer -= dt
		if _pos_timer <= 0.0:
			_pos_timer = POS_EVERY
			link.send_pos(float(proj["s"]) - track.start_s, float(proj["d"]), kart.speed, round_no)
	if (state == "done" or state == "finished") and not result_sent:
		result_sent = true
		link.send_result(DNF_TIME if dnf else snappedf(race_time, 0.1), correct_count(), choices_text(), round_no)
	_update_remotes(dt)


func choices_text() -> String:
	var parts := PackedStringArray()
	for c in choices:
		parts.append(str(c))
	return ",".join(parts)


## 친구 차 만들기·없애기·움직이기
func _update_remotes(dt: float) -> void:
	var now := link.server_now()
	for uid in link.players:
		if uid == link.uid or remotes.has(uid):
			continue
		var pl: Dictionary = link.players[uid]
		var av := Avatar.new()
		av.look = Look.from_code(String(pl.get("look", "0,0,0")))
		av.light = true
		world.add_child(av)
		var sh := CarShadow.make(av.look)
		world.add_child(sh)
		var slot := clampi(int(pl.get("slot", 0)), 0, 29)
		var g := Track.grid_slot(slot)
		remotes[uid] = {"node": av, "shadow": sh, "slot": slot, "samples": [], "s": g.x, "d": g.y, "v": 0.0, "nick": link.nick_of(uid)}
	for uid in remotes.keys():
		if not link.players.has(uid):
			(remotes[uid]["node"] as Node3D).queue_free()
			(remotes[uid]["shadow"] as Node3D).queue_free()
			remotes.erase(uid)
	for uid in remotes:
		var r: Dictionary = remotes[uid]
		var smp: Array = r["samples"]
		if link.pos.has(uid):
			var p: Dictionary = link.pos[uid]
			var t := float(p.get("t", 0.0))
			if int(p.get("r", -1)) == round_no and (smp.is_empty() or t > float(smp[smp.size() - 1][0])):
				smp.append([t, float(p.get("s", 0.0)), float(p.get("d", 0.0)), float(p.get("v", 0.0))])
				while smp.size() > 6:
					smp.pop_front()
		if not smp.is_empty() and state != "count":
			var at := RaceScreen.interp(smp, now - REMOTE_DELAY)
			r["s"] = at.x
			r["d"] = at.y
			r["v"] = at.z
		_place_remote(r, dt)
	hud.update_tags(_tag_list())


## 받은 위치 [t, s, d, v] 사이를 잇는다. 마지막 것보다 늦으면 속도로 0.5초까지만 앞질러 그린다.
static func interp(samples: Array, t: float) -> Vector3:
	var first: Array = samples[0]
	if t <= float(first[0]):
		return Vector3(float(first[1]), float(first[2]), float(first[3]))
	for i in range(samples.size() - 1):
		var a: Array = samples[i]
		var b: Array = samples[i + 1]
		if t <= float(b[0]):
			var span := maxf(float(b[0]) - float(a[0]), 1.0)
			var k := (t - float(a[0])) / span
			return Vector3(lerpf(float(a[1]), float(b[1]), k), lerpf(float(a[2]), float(b[2]), k), lerpf(float(a[3]), float(b[3]), k))
	var last: Array = samples[samples.size() - 1]
	var ahead := minf(t - float(last[0]), 500.0) / 1000.0
	return Vector3(float(last[1]) + float(last[3]) * ahead, float(last[2]), float(last[3]))


func _place_remote(r: Dictionary, dt: float) -> void:
	var av: Avatar = r["node"]
	var s := track.start_s + float(r["s"])
	var d := float(r["d"])
	av.position = track.world(s, d)
	av.rotation = Vector3(-atan(track.slope(s)), track.yaw_at(s), 0)
	var bump := Vector3.ZERO
	var si := track.in_lanes(s)
	if si >= 0 and track.zone(si, Track.lane_of(d), s) == "dungeon":
		bump = bumpy(s + int(r["slot"]) * 3.7, float(r["v"]))
	if av.body != null:
		av.animate(dt, 0.0, float(r["v"]), 0.0, bump)
		_ride(av.driver, av, dt, float(r["v"]))
		(r["shadow"] as CarShadow).follow(av.body.global_transform, track, s, d, dt)
	if state != "count":
		_bump_from(av.position)


## 화면에 띄울 친구 별명: 카메라 앞, 가까운 차만
func _tag_list() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for uid in remotes:
		var av: Avatar = remotes[uid]["node"]
		var p := av.position + Vector3(0, 3.0, 0)
		if cam.is_position_behind(p) or p.distance_to(cam.position) > TAG_RANGE:
			continue
		out.append({"pos": Real.to_ui(cam.unproject_position(p)), "text": String(remotes[uid]["nick"]), "dist": p.distance_to(cam.position)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["dist"]) < float(b["dist"]))
	return out


## 차 뒤를 따라가는 카메라. 방향은 조금 늦게 따라가 회전·드리프트가 보이게 한다.
func _update_camera(dt: float) -> void:
	var h := NEAR_CAM_H if Real.on else CAM_H
	var dist := NEAR_CAM_D if Real.on else CAM_D
	cam_yaw = lerp_angle(cam_yaw, kart.move_yaw, clampf(dt * 5.0, 0.0, 1.0)) if dt > 0.0 else kart.yaw
	var back := Vector3(0, 0, 1).rotated(Vector3.UP, cam_yaw)
	var want := kart.pos + back * dist
	# 카메라가 벽 밖으로 나가지 않게 같은 길 안으로
	var cp := track.project(want, maxi(0, int(proj["idx"]) - 4))
	var fix := track.clamp_d(float(cp["s"]), float(cp["d"]), lane if lane_sec >= 0 and float(cp["s"]) >= float(track.sections[lane_sec]["commit"]) else -1, 0.4)
	want = track.world(float(cp["s"]), fix.x)
	want.y = kart.pos.y + h + rough.x * 0.5  # 카메라도 반쯤 같이 덜컹
	var off := Vector3.ZERO
	if shake > 0.0:
		shake = maxf(0.0, shake - dt)
		off = Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * shake * 0.3
	cam.position = want + off
	if snow != null:
		var at := float(proj["s"])
		snow.position = cam.position + Vector3(0, 7.0, 0) + Vector3(0, 0, -20).rotated(Vector3.UP, cam_yaw)
		snow.rotation.y = cam_yaw
		snow.visible = not track.in_tunnel(at) and not track.in_fork_tunnel(at)
	var fwd := Vector3(0, 0, -1).rotated(Vector3.UP, cam_yaw)
	var target := kart.pos + fwd * 7.0 + Vector3(0, 1.2, 0)
	if cam.position.distance_to(target) > 0.1:
		cam.look_at(target, Vector3.UP)
	var target_fov := 66.0 + clampf((kart.speed - Kart.TOP * 0.5) / Kart.TOP, 0.0, 1.5) * 12.0
	cam.fov = lerpf(cam.fov, target_fov, clampf(dt * 4.0, 0.0, 1.0))


func _update_hud() -> void:
	var s: float = proj["s"]
	var si := track.section_at(s)
	var shown_lane := lane if lane >= 0 else Track.lane_of(float(proj["d"]))
	var phase := ""
	if si >= 0:
		var sec := track.sections[si]
		if s < float(sec["commit"]):
			phase = "think"
		elif s < float(sec["fork"]):
			phase = "commit"
		else:
			phase = "after"
	var backwards := absf(wrapf(kart.yaw - track.yaw_at(s), -PI, PI)) > 1.9 and kart.speed > 2.0
	hud.update_race(race_time, kart.speed, si, problems[si] if si >= 0 else {}, shown_lane, phase, kart.in_dungeon, _rank(), backwards)
	hud.update_gauge(kart.gauge, kart.super_t / Kart.SUPER_TIME, track.in_lanes(s) >= 0)
	var cars: Array[Vector3] = []
	for n in bot_nodes:
		cars.append(n.position)
	for uid in remotes:
		cars.append((remotes[uid]["node"] as Node3D).position)
	hud.minimap.set_cars(kart.pos, s, cars)
	if si != fb_section:
		hud.hide_feedback()


func _rank() -> int:
	if link != null:
		return _online_rank()
	if bots.is_empty():
		return 0
	if finish_rank > 0:
		return finish_rank  # 결승 뒤 멈춘 내 차를 지나가는 봇은 세지 않는다
	var s: float = proj["s"]
	var r := 1
	for b in bots:
		if float(b["s"]) > s:
			r += 1
	return r


## 결승 표시: 원래 게임은 작은 상자, 시험판은 순위를 크게
func _show_finish() -> void:
	if not Real.on:
		hud.show_finish(-1.0 if dnf else race_time, correct_count(), problems.size())
		return
	finale = FinishShow.new()
	finale.side = -1.0 if float(proj["d"]) > 0.0 else 1.0
	add_child(finale)
	finale.setup({
		"time": race_time, "correct": correct_count(), "total": problems.size(), "dnf": dnf,
		"rank": _rank(), "field": link.players.size() if link != null else bots.size() + 1,
		"unit": "명" if link != null else "대",
	})
	hud.visible = false


## 결승 장면 한 걸음: 글자·카메라, 카메라를 가리는 차 숨기기, 늦게 온 친구 기록 반영
func _finish_step(dt: float) -> void:
	finale.advance(dt + skipped)
	finale.place_camera(cam, kart.pos, cam_yaw)
	if not dnf:
		finale.set_rank(_rank())
	for i in bot_nodes.size():
		bot_nodes[i].visible = not FinishShow.blocks(cam, bot_nodes[i])
		bot_shadows[i].visible = bot_nodes[i].visible
	for uid in remotes:
		var car: Node3D = remotes[uid]["node"]
		car.visible = not FinishShow.blocks(cam, car)
		(remotes[uid]["shadow"] as Node3D).visible = car.visible


## 함께 달리기 순위: 이번 판에 먼저 결승한 친구 + 나보다 앞에 있는 친구
func _online_rank() -> int:
	var finished_me := state == "done" or state == "finished"
	var my_s := float(proj["s"]) - track.start_s
	# 서버에는 0.1초 단위로 보내므로 같은 단위로 견준다(시험판에만 반영)
	var my_t := snappedf(race_time, 0.1) if Real.on else race_time
	var r := 1
	for uid in link.players:
		if uid == link.uid:
			continue
		var res: Dictionary = link.results.get(uid, {})
		if not res.is_empty() and int(res.get("round", -1)) == round_no:
			var t := float(res.get("time", DNF_TIME))
			if t < DNF_TIME and (not finished_me or dnf or t < my_t):
				r += 1
			continue
		if finished_me and not dnf:
			continue
		if remotes.has(uid) and float(remotes[uid]["s"]) > my_s:
			r += 1
	return r


func correct_count() -> int:
	var n := 0
	for i in problems.size():
		if choices[i] == int(problems[i]["answer"]):
			n += 1
	return n


func fps_stats() -> Dictionary:
	if frame_times.is_empty():
		return {"avg": 0.0, "low": 0.0, "frames": 0}
	var sorted := frame_times.duplicate()
	sorted.sort()
	var total := 0.0
	for f in sorted:
		total += f
	var avg := sorted.size() / total
	var p95: float = sorted[int(sorted.size() * 0.95) - 1] if sorted.size() >= 20 else sorted[sorted.size() - 1]
	return {"avg": avg, "low": 1.0 / maxf(p95, 0.0001), "frames": sorted.size()}


func result() -> Dictionary:
	return {
		"time": race_time,
		"choices": choices.duplicate(),
		"correct": correct_count(),
		"total": problems.size(),
		"fps": fps_stats(),
		"bots": bots.size(),
		"rank": _rank(),
		"online": link != null,
		"dnf": dnf,
		"players": link.players.size() if link != null else 0,
	}
