class_name FakeLink
extends NetLink
## 시험용 연결: 서버 시계·방 상태를 테스트가 직접 바꾼다. 보낸 위치·결과는 목록에 쌓인다.

var now_ms := 1_000_000.0
var sent_pos: Array[Dictionary] = []
var sent_results: Array[Dictionary] = []
var joined_code := ""
var joined_look := ""
var dirty := true


func join(code: String, look: String) -> void:
	joined_code = code
	joined_look = look
	room = code
	status = "joined"
	dirty = true


func poll() -> bool:
	var d := dirty
	dirty = false
	return d


func server_now() -> float:
	return now_ms


func send_pos(s: float, d: float, v: float, round_: int) -> void:
	sent_pos.append({"s": s, "d": d, "v": v, "r": round_, "t": now_ms})


func send_result(time: float, correct: int, choices: String, round_: int) -> void:
	var r := {"time": time, "correct": correct, "choices": choices, "round": round_}
	sent_results.append(r)
	results[uid] = r
	dirty = true


func leave() -> void:
	status = "idle"


## 다른 학생 위치(서버에 막 도착한 것처럼)
func put_pos(who: String, s: float, d: float, v: float, round_: int) -> void:
	pos[who] = {"s": s, "d": d, "v": v, "t": now_ms, "r": round_}
	dirty = true
