class_name NetLink
extends RefCounted
## 함께 달리기 연결(방·위치·결과). 실제는 WebLink(Firebase, 웹에서만), 시험은 tests/fake_link.gd.
## 게임은 poll()로 바뀐 내용을 받아 가고, send_pos·send_result로 내 것만 보낸다.
## 서버에 가는 것: 출발 칸 번호, 차 모양 번호, 위치(s, d, 속도), 기록·정답 수·고른 답. 이름·학번 없음.

var status := "idle"          # idle / joining / joined / error
var uid := ""
var room := ""
var slot := -1
var info: Dictionary = {}     # state(lobby/race/done/review), startAt, round, review, problems, setName, seed
var players: Dictionary = {}  # uid → {slot, look}
var pos: Dictionary = {}      # uid → {s, d, v, t, r}
var results: Dictionary = {}  # uid → {time, correct, choices, round}
var error := ""


func join(_code: String, _look: String) -> void:
	pass


## 바뀐 것이 있으면 true
func poll() -> bool:
	return false


## 서버 기준 지금 시각(ms)
func server_now() -> float:
	return Time.get_unix_time_from_system() * 1000.0


func send_pos(_s: float, _d: float, _v: float, _round: int) -> void:
	pass


func send_result(_time: float, _correct: int, _choices: String, _round: int) -> void:
	pass


func leave() -> void:
	pass


func state() -> String:
	return String(info.get("state", ""))


func round_no() -> int:
	return int(info.get("round", 0))


func room_seed() -> int:
	return int(info.get("seed", 0))


## 코스·테마는 방 숫자 seed 안에 함께 담는다: 별명 번호(0~999) + 1000 × 코스 + 10000 × 테마.
## (서버 규칙에 새 칸을 더하면 교사가 규칙을 다시 게시해야 하고, 게시 전에는 방을 만들 수 없게 되므로.
## 예전에 만든 방은 1000보다 작아 코스 0·테마 0이 된다.) web/src/courses.js와 같다.
func course() -> int:
	return clampi((room_seed() / 1000) % 10, 0, Track.COURSES.size() - 1)


func theme() -> int:
	return clampi((room_seed() / 10000) % 10, 0, Land.THEMES.size() - 1)


func nick_of(player_uid: String) -> String:
	if not players.has(player_uid):
		return "?"
	return Nick.make(int((players[player_uid] as Dictionary).get("slot", 0)), room_seed())


func my_nick() -> String:
	return Nick.make(slot, room_seed()) if slot >= 0 else ""


## 방 주소의 ?room=1234(QR로 들어온 경우)
func room_param() -> String:
	return ""
