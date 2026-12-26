extends SceneTree
## 화면 캡처: xvfb-run godot --path . --resolution 1280x720 -s res://tests/screenshots.gd -- <출력 폴더>

var out_dir := "/tmp/shots"
var main: Control


func _initialize() -> void:
	Real.on = false  # 팔레트 검사용이라 처음 디자인(Classic)으로 찍는다
	var args := OS.get_cmdline_user_args()
	if args.size() > 0:
		out_dir = args[0]
	DirAccess.make_dir_recursive_absolute(out_dir)
	create_timer(300.0).timeout.connect(func() -> void: quit(1))
	_run.call_deferred()


func _shot(name: String) -> void:
	for i in 3:
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = main.stage.get_texture().get_image()
	img.save_png("%s/%s.png" % [out_dir, name])
	print("saved ", name)


func _drive_to(r: RaceScreen, s_target: float) -> void:
	var guard := 0
	while float(r.proj["s"]) < s_target and guard < 60000:
		r.step(1.0 / 60.0)
		guard += 1


func _run() -> void:
	Sfx.muted = true
	main = load("res://scripts/main.gd").new()
	root.add_child(main)
	main.size = Vector2(1280, 720)
	var g := main.screen as GarageScreen
	if g != null:
		await _shot("00_garage_first")
		g._pick_type(1)
		g._pick_body(3)
		g._pick_helmet(1)
		await _shot("00b_garage_formula")
		g._pick_type(2)
		g._pick_body(1)
		g._pick_helmet(4)
		await _shot("00c_garage_future")
		g._pick_type(0)
		g._pick_body(0)
		g._pick_helmet(1)
		g.finish()
	await _shot("01_title")

	var r: RaceScreen = main.start_race(0)
	r.set_process(false)
	r.autopilot = -1
	var t := r.track
	var marks: Array = []
	marks.append([float(t.sections[0]["q_start"]) + 60.0, "02_s_curve"])
	marks.append([float(t.sections[0]["fork"]) - 10.0, "03_curtain"])
	marks.append([t.tunnels[0].x - 30.0, "04_tunnel_portal"])
	marks.append([t.tunnels[0].x + 60.0, "05_tunnel_inside"])
	for b in t.bridges:
		if float(b["cross_s"]) >= 0.0:
			marks.append([float(b["cross_s"]) - 70.0, "06_cross_below"])
			marks.append([float(b["up_s"]) - 50.0, "07_cross_on_bridge"])
		else:
			marks.append([float(b["a"]) + 40.0, "09_river_ramp"])
			marks.append([(float(b["a"]) + float(b["b"])) * 0.5 - 20.0, "10_river_bridge"])
	marks.append([t.splits[0].x + 90.0, "08_split"])
	marks.append([float(t.sections[5]["q_start"]) + 70.0, "11_hairpin"])
	marks.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) < float(b[0]))
	for m in marks:
		_drive_to(r, float(m[0]))
		await _shot(String(m[1]))
	var guard := 0
	while r.state != "finished" and guard < 60000:
		r.step(1.0 / 60.0)
		guard += 1
	await _shot("12_review")

	var r2: RaceScreen = main.start_race(29)
	r2.set_process(false)
	r2.autopilot = -1
	r2.step(1.0 / 60.0)
	await _shot("13a_start_grid_30")
	for i in 300:
		r2.step(1.0 / 60.0)
	await _shot("13_perf_30cars")

	var r3: RaceScreen = main.start_race(0)
	r3.set_process(false)
	r3.autopilot = 0
	_drive_to(r3, float(r3.track.sections[0]["fork"]) + 14.0)
	await _shot("14_dungeon_enter")
	_drive_to(r3, float(r3.track.sections[0]["fork"]) + 60.0)
	await _shot("15_dungeon_inside")
	# 게이지 부스트
	_drive_to(r3, float(r3.track.sections[1]["q_start"]) + 30.0)
	r3.kart.gauge = 1.0
	r3.step(1.0 / 60.0)
	await _shot("16_gauge_full")
	r3.try_super()
	for i in 90:
		r3.step(1.0 / 60.0)
	await _shot("17_boost_on")
	quit(0)
