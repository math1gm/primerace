class_name NearMap
extends Control
## 새 디자인의 레이스 지도: 내 차 주변만 크게 확대한 반투명 지도. 늘 내가 가는 쪽이 위라서 지도에서 왼쪽으로
## 굽으면 실제로도 왼쪽 커브다. 아래 띠는 전체 코스에서 지금 어디쯤인지(청록 칸 = 문제 갈림길, 끝 네모 = 결승).
## 코스 고르기 화면과 처음 디자인은 전체 모양을 보여 주는 MiniMap을 쓴다.
## 갈림길은 어느 코스가 정답인지 드러나지 않게 네 칸을 모두 같은 색으로 그린다.

const MAP_SIZE := Vector2(140, 120)
const ZOOM := 0.36           # 1m가 지도에서 몇 px인지(도로 48m ≈ 17px)
const ME := Vector2(70, 80)  # 내 차 자리: 앞쪽 약 220m(약 8초 앞)가 보이게 아래쪽에
const STEP := 6.0            # 길 모양 점 간격(m)
const AHEAD := 480.0         # 앞뒤로 그리는 거리(m). 멀리 있는 다른 구간이 겹쳐 보이지 않게 자른다
const BEHIND := 200.0
const BAR := Rect2(8, 109, 124, 4)

const BACK := Color(Pal.BG, 0.5)
const FRAME := Color(Pal.LINE_WHITE, 0.35)
const EDGE := Color(Pal.BG, 0.75)
const ROAD := Color(Pal.LINE_WHITE, 0.8)
const CAR := Color("#4d9be6")
const PAST := Color(Pal.LINE_WHITE, 0.4)

var pts := PackedVector2Array()
var forks: Array[Vector2] = []      # 문제마다 갈림길 [시작 s, 끝 s]
var walls: Array[PackedVector2Array] = []   # 갈림길마다 칸막이 세 줄(두 점씩)
var finish_line := PackedVector2Array()
var finish_s := 1.0
var start_s := 0.0
var me := Vector2.ZERO
var me_s := 0.0
var view_yaw := 0.0
var car_yaw := 0.0
var others := PackedVector2Array()


func setup_track(track: Track) -> void:
	size = MAP_SIZE
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pts.clear()
	var s := 0.0
	while s <= track.length:
		pts.append(flat(track.point_at(s)))
		s += STEP
	forks.clear()
	walls.clear()
	for sec in track.sections:
		var a: float = sec["fork"]
		var b: float = sec["fork_end"]
		forks.append(Vector2(a, b))
		var w := PackedVector2Array()
		for i in 3:
			var d := (i - 1) * Track.LANE_W
			w.append(flat(track.world(a, d)))
			w.append(flat(track.world(b, d)))
		walls.append(w)
	start_s = track.start_s
	finish_s = track.finish_s
	finish_line = PackedVector2Array([flat(track.world(finish_s, -Track.HALF_W)), flat(track.world(finish_s, Track.HALF_W))])
	queue_redraw()


static func flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


## yaw: 내 차가 보는 방향, look_yaw: 카메라가 보는 방향(지도의 위쪽). 카메라를 따라 돌려 지도가 홱홱 돌지 않게 한다.
func set_cars(my_pos: Vector3, my_s: float, other_pos: Array[Vector3], yaw: float, look_yaw: float) -> void:
	me = flat(my_pos)
	me_s = my_s
	car_yaw = yaw
	view_yaw = look_yaw
	others.clear()
	var xf := world_to_map()
	var seen := Rect2(Vector2(2, 2), Vector2(MAP_SIZE.x - 4, BAR.position.y - 6))
	for p in other_pos:
		var q := xf * flat(p)
		if seen.has_point(q):
			others.append(q)
	queue_redraw()


func world_to_map() -> Transform2D:
	return Transform2D(view_yaw, Vector2(ZOOM, ZOOM), 0.0, ME) * Transform2D(0.0, -me)


## s 구간의 길 모양(점이 둘보다 적으면 빈 배열)
func piece(a: float, b: float) -> PackedVector2Array:
	var i := clampi(floori(a / STEP), 0, pts.size())
	var j := clampi(ceili(b / STEP) + 1, 0, pts.size())
	return pts.slice(i, j) if j - i >= 2 else PackedVector2Array()


func progress(s: float) -> float:
	return clampf((s - start_s) / maxf(finish_s - start_s, 1.0), 0.0, 1.0)


func _draw() -> void:
	if pts.is_empty():
		return  # 코스를 받기 전
	draw_rect(Rect2(Vector2.ZERO, size), BACK)
	draw_set_transform_matrix(world_to_map())
	var from := me_s - BEHIND
	var to := me_s + AHEAD
	_road(piece(from, to), Track.HALF_W * 2.0 + 8.0, EDGE)
	_road(piece(from, me_s), Track.HALF_W * 2.0, PAST)
	_road(piece(me_s, to), Track.HALF_W * 2.0, ROAD)
	for i in forks.size():
		if forks[i].y < from or forks[i].x > to:
			continue
		_road(piece(forks[i].x, forks[i].y), Track.HALF_W * 2.0, Pal.TUNNEL_STRIPE if me_s < forks[i].y else PAST)
		draw_multiline(walls[i], Pal.BG, 1.2 / ZOOM)
	if finish_s < to:
		draw_line(finish_line[0], finish_line[1], Pal.BG, 5.0 / ZOOM)
		draw_dashed_line(finish_line[0], finish_line[1], Pal.TEXT, 3.0 / ZOOM, 8.0)
	draw_set_transform_matrix(Transform2D.IDENTITY)
	for p in others:
		var at := p.floor()
		draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Pal.BG)
		draw_rect(Rect2(at - Vector2(1, 1), Vector2(2, 2)), CAR)
	# 내 차: 가는 쪽을 가리키는 노란 화살표(늘 맨 위)
	var turn := Transform2D(view_yaw - car_yaw, ME)
	draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -10), Vector2(8, 8), Vector2(0, 4), Vector2(-8, 8)]), Pal.BG)
	draw_colored_polygon(turn * PackedVector2Array([Vector2(0, -7), Vector2(5, 5), Vector2(0, 2), Vector2(-5, 5)]), Pal.GOLD)
	_bar()
	draw_rect(Rect2(Vector2.ZERO, size), FRAME, false, 1.0)


func _road(line: PackedVector2Array, width: float, c: Color) -> void:
	if line.size() >= 2:
		draw_polyline(line, c, width)


## 전체 코스 띠
func _bar() -> void:
	draw_rect(BAR.grow(1.0), Pal.BG)
	draw_rect(BAR, Pal.PANEL_LIGHT)
	draw_rect(Rect2(BAR.position, Vector2(roundf(BAR.size.x * progress(me_s)), BAR.size.y)), Pal.GOLD)
	for f in forks:
		var x := roundf(BAR.position.x + BAR.size.x * progress(f.x))
		draw_rect(Rect2(x - 2, BAR.position.y - 2, 5, 8), Pal.BG)
		draw_rect(Rect2(x - 1, BAR.position.y - 1, 3, 6), Pal.LINE if me_s > f.y else Pal.TUNNEL_STRIPE)
	draw_rect(Rect2(BAR.end.x - 3, BAR.position.y - 2, 6, 8), Pal.BG)
	draw_rect(Rect2(BAR.end.x - 2, BAR.position.y - 1, 4, 6), Pal.TEXT)
