class_name Sfx
extends Node
## 소리를 파일 없이 코드로 만든다(내려받을 에셋 없음, 용량 0).
## 교실에서 30대가 동시에 울리므로 기본 음량은 작게, 화면의 소리 버튼으로 끌 수 있다.

const RATE := 22050
static var muted := false

var engine: AudioStreamPlayer
var _players: Dictionary = {}


func _ready() -> void:
	engine = AudioStreamPlayer.new()
	engine.stream = _engine_loop()
	engine.volume_db = -20.0
	add_child(engine)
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
