class_name Sfx
extends Node
## 소리를 파일 없이 코드로 만든다(내려받을 에셋 없음, 용량 0).
## 교실에서 30대가 동시에 울리므로 기본 음량은 작게, 화면의 소리 버튼으로 끌 수 있다.

const RATE := 22050
static var muted := false

const THUDS := 3            # 덜컹 소리 가짓수(같은 소리가 반복되지 않게)

var engine: AudioStreamPlayer
var gravel: AudioStreamPlayer  # 비포장 자갈 구르는 소리(반복)
var _thud_n := 0
var _players: Dictionary = {}


func _ready() -> void:
	engine = AudioStreamPlayer.new()
	engine.stream = _engine_loop()
	engine.volume_db = -20.0
	add_child(engine)
	gravel = AudioStreamPlayer.new()
	gravel.stream = _gravel_loop()
	add_child(gravel)
	for i in THUDS:
		_make("thud%d" % i, _thud(i), -7.0)
	_make("correct", _notes([523.0, 659.0, 784.0, 1047.0], 0.09, 0.5), -10.0)
	_make("wrong", _notes([330.0, 262.0], 0.16, 0.6, true), -12.0)
	_make("dungeon", _noise(0.4, 160.0), -10.0)
	_make("boost", _sweep(300.0, 900.0, 0.35), -16.0)
	_make("gauge_full", _notes([784.0, 1047.0], 0.07, 0.5), -14.0)
	_make("super", _sweep(200.0, 1200.0, 0.6), -12.0)
	_make("super_stop", _sweep(700.0, 180.0, 0.3), -12.0)
	_make("bump", _noise(0.15, 200.0), -8.0)
	_make("wall", _noise(0.08, 300.0), -14.0)
	_make("drift_start", _noise(0.12, 2500.0), -22.0)
	_make("beep", _notes([440.0], 0.18, 0.5), -12.0)
	_make("go", _notes([880.0], 0.4, 0.5), -10.0)
	_make("finish", _notes([523.0, 659.0, 784.0, 659.0, 784.0, 1047.0], 0.11, 0.5), -10.0)


func _make(key: String, stream: AudioStreamWAV, vol: float) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = vol
	add_child(p)
	_players[key] = p


func play(key: String) -> void:
	if muted or not _players.has(key):
		return
	_players[key].play()


func set_engine(speed_ratio: float, on: bool) -> void:
	if muted or not on:
		if engine.playing:
			engine.stop()
		return
	if not engine.playing:
		engine.play()
	engine.pitch_scale = clampf(0.55 + speed_ratio * 0.75, 0.4, 2.0)


## 비포장(오답 던전) 바퀴 소리. 빠를수록 크고 높게, 멈추면 조용히.
func set_gravel(speed_ratio: float, on: bool) -> void:
	if muted or not on or speed_ratio < 0.03:
		if gravel.playing:
			gravel.stop()
		return
	gravel.volume_db = -13.0 + linear_to_db(clampf(speed_ratio * 2.5, 0.1, 1.0))
	gravel.pitch_scale = clampf(0.75 + speed_ratio * 0.6, 0.7, 1.4)
	if not gravel.playing:
		gravel.play()


## 차가 튀었다가 바닥에 닿을 때 덜컹. strength 0~1(느리면 약하게)
func thud(strength: float) -> void:
	var key := "thud%d" % (_thud_n % THUDS)
	_thud_n += 1
	var p: AudioStreamPlayer = _players[key]
	p.volume_db = -7.0 + linear_to_db(clampf(strength, 0.15, 1.0))
	p.pitch_scale = randf_range(0.9, 1.12)
	play(key)


## 계속 울리는 소리 모두 끄기(멈춤·화면 바뀔 때)
func stop_loops() -> void:
	set_engine(0.0, false)
	set_gravel(0.0, false)


static func _wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.stereo = false
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_begin = 0
		w.loop_end = samples.size()
	return w


static func _engine_loop() -> AudioStreamWAV:
	# 90Hz 톱니파 + 45Hz, 한 주기 단위로 딱 맞게 반복
	var n := RATE / 45
	var s := PackedFloat32Array()
	s.resize(n)
	for i in n:
		var t := float(i) / RATE
		var saw := fmod(t * 90.0, 1.0) * 2.0 - 1.0
		var low := sin(TAU * 45.0 * t)
		s[i] = (saw * 0.35 + low * 0.4) * 0.6
	return _wav(s, true)


## 자갈길: 낮게 우르릉거리는 소리 + 잔돌이 튀는 따닥 소리. 끝과 처음을 겹쳐 이음매 없이 반복
static func _gravel_loop() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var n := int(RATE * 1.3)
	var fade := int(RATE * 0.12)
	var raw := PackedFloat32Array()
	raw.resize(n + fade)
	var low := 0.0
	var mid := 0.0
	var mid_slow := 0.0
	var click := 0.0
	var click_y := 0.0
	for i in n + fade:
		var w := rng.randf_range(-1.0, 1.0)
		low += (w - low) * 0.05                 # 약 180Hz 아래
		mid += (w - mid) * 0.33                 # 약 1.4kHz 아래
		mid_slow += (mid - mid_slow) * 0.1      # 낮은 쪽을 빼서 자갈 소리만
		if rng.randf() < 45.0 / RATE:           # 1초에 잔돌 45개쯤
			click = rng.randf_range(0.25, 0.8)
		click *= 0.992
		click_y += (w * click - click_y) * 0.5
		raw[i] = low * 1.3 + (mid - mid_slow) * 0.35 + click_y * 0.7
	var s := raw.slice(0, n)
	for i in fade:
		var k := float(i) / fade
		s[i] = raw[i] * sqrt(k) + raw[n + i] * sqrt(1.0 - k)
	return _wav(s, true)


## 덜컹: 차체가 떨어지는 낮은 쿵 + 부품이 부딪히는 짧은 달그락(노트북 작은 스피커에서도 들리는 높이)
static func _thud(kind: int) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 500 + kind
	var n := int(RATE * 0.17)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	var y := 0.0
	var knock: float = [310.0, 260.0, 370.0][kind]
	for i in n:
		var t := float(i) / RATE
		ph += TAU * lerpf(150.0, 70.0, minf(t / 0.08, 1.0)) / RATE
		y += (rng.randf_range(-1.0, 1.0) - y) * 0.25
		var attack := minf(t / 0.003, 1.0)
		var end := minf((n - i) / 200.0, 1.0)
		var body := sin(ph) * exp(-t * 26.0) * 0.45
		var clack := (sin(TAU * knock * t) * 0.45 + y * 0.8) * exp(-t * 55.0)
		var rattle := sin(TAU * knock * 2.3 * t) * exp(-absf(t - 0.055) * 130.0) * 0.14
		s[i] = (body + clack + rattle) * attack * end
	return _wav(s)


static func _notes(freqs: Array, each: float, vol: float, square: bool = false) -> AudioStreamWAV:
	var s := PackedFloat32Array()
	for f in freqs:
		var n := int(each * RATE)
		for i in n:
			var t := float(i) / RATE
			var env := 1.0 - float(i) / n
			var v := sin(TAU * float(f) * t)
			if square:
				v = signf(v) * 0.6
			s.append(v * env * vol)
	return _wav(s)


static func _noise(dur: float, cutoff: float) -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(cutoff)
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var y := 0.0
	var a := clampf(TAU * cutoff / RATE, 0.0, 1.0)
	for i in n:
		y += (rng.randf_range(-1.0, 1.0) - y) * a
		s[i] = y * (1.0 - float(i) / n) * 1.5
	return _wav(s)


static func _sweep(f0: float, f1: float, dur: float) -> AudioStreamWAV:
	var n := int(dur * RATE)
	var s := PackedFloat32Array()
	s.resize(n)
	var ph := 0.0
	for i in n:
		var k := float(i) / n
		ph += TAU * lerpf(f0, f1, k) / RATE
		s[i] = sin(ph) * 0.5 * (1.0 - k)
	return _wav(s)
