class_name MiniMap
extends Control
## 화면 구석 전체 코스 지도(위에서 본 모양, 북쪽 위 고정). 내 차는 노란 네모, 다른 차는 작은 점.
## 문제 갈림길은 청록 점(지나면 어둡게), 결승은 흰 네모. 칸 크기는 코스 모양에 맞춘다(긴 쪽 SIZE). 1px 선·팔레트 색만, 확대·회전 없이 같은 격자로 그린다.

const SIZE := 110
const MIN_SIDE := 48
const PAD := 5

var line := PackedVector2Array()      # 코스 가운데 선(지도 좌표)
var forks := PackedVector2Array()     # 문제 갈림길 자리
var fork_s := PackedFloat32Array()
var finish := Vector2.ZERO
var me := Vector2.ZERO
var me_s := 0.0
var others := PackedVector2Array()
var _origin := Vector2.ZERO
var _scale := 1.0


func setup_track(track: Track) -> void:
	size = Vector2(SIZE, SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var raw := PackedVector2Array()
	var s := 0.0
	while s <= track.length:
		var p := track.point_at(s)
		raw.append(Vector2(p.x, p.z))
		s += 8.0
	var lo := raw[0]
	var hi := raw[0]
	for p in raw:
		lo = lo.min(p)
		hi = hi.max(p)
	var ext := hi - lo
	var span := maxf(ext.x, ext.y)
	_scale = (SIZE - PAD * 2) / maxf(span, 1.0)
	size = Vector2(maxf(ceilf(ext.x * _scale) + PAD * 2, MIN_SIDE), maxf(ceilf(ext.y * _scale) + PAD * 2, MIN_SIDE))
	# 가운데 맞춤
	_origin = ((size - ext * _scale) * 0.5 - lo * _scale).floor()
	line.clear()
	for p in raw:
		var q := to_map3(Vector3(p.x, 0, p.y))
		if line.is_empty() or line[line.size() - 1] != q:
			line.append(q)
	forks.clear()
	fork_s.clear()
	for sec in track.sections:
		var f: float = sec["fork"]
		forks.append(to_map3(track.point_at(f)))
		fork_s.append(f)
	finish = to_map3(track.point_at(track.finish_s))
	queue_redraw()


## 월드 위치 → 지도 위 정수 픽셀
func to_map3(p: Vector3) -> Vector2:
	return (Vector2(p.x, p.z) * _scale + _origin).floor()


func set_cars(my_pos: Vector3, my_s: float, other_pos: Array[Vector3]) -> void:
	var m := to_map3(my_pos)
	var o := PackedVector2Array()
	for p in other_pos:
		o.append(to_map3(p))
	if m == me and o == others and is_equal_approx(my_s, me_s):
		return
	me = m
	me_s = my_s
	others = o
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Pal.BG)
	draw_rect(Rect2(Vector2.ZERO, size), Pal.LINE, false, 1.0)
	if line.size() < 2:
		return
	# 길: 어두운 테두리 위에 밝은 1px 선
	for off in [Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0), Vector2(0, -1)]:
		var shifted := PackedVector2Array()
		for p in line:
			shifted.append(p + off)
		draw_polyline(shifted, Pal.PANEL, 1.0, false)
	draw_polyline(line, Pal.LINE_WHITE, 1.0, false)
	for i in forks.size():
		var passed := me_s > fork_s[i]
		draw_rect(Rect2(forks[i] - Vector2(1, 1), Vector2(3, 3)), Pal.PANEL_LIGHT if passed else Pal.TUNNEL_STRIPE)
	draw_rect(Rect2(finish - Vector2(3, 3), Vector2(7, 7)), Pal.BG)
	draw_rect(Rect2(finish - Vector2(2, 2), Vector2(5, 5)), Pal.TEXT)
	draw_rect(Rect2(finish - Vector2(1, 1), Vector2(3, 3)), Pal.BG)
	for p in others:
		draw_rect(Rect2(p, Vector2(2, 2)), Pal.LANES[1])
	# 내 차: 검은 테두리 + 노란 네모(늘 맨 위)
	draw_rect(Rect2(me - Vector2(3, 3), Vector2(7, 7)), Pal.BG)
	draw_rect(Rect2(me - Vector2(2, 2), Vector2(5, 5)), Pal.GOLD)
