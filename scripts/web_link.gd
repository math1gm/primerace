class_name WebLink
extends NetLink
## 웹 빌드에서 web/src/bridge.js(window.PrimeNet)를 부른다. Firebase는 자바스크립트 쪽에서만 다룬다.

var _js: JavaScriptObject
var _ver := -1.0


## 웹이 아니거나 bridge가 없으면 null
static func create() -> WebLink:
	if not OS.has_feature("web"):
		return null
	var js := JavaScriptBridge.get_interface("PrimeNet")
	if js == null:
		return null
	var l := WebLink.new()
	l._js = js
	return l


func join(code: String, look: String) -> void:
	status = "joining"
	error = ""
	_js.join(code, look)


func poll() -> bool:
	var v := float(_js.version())
	if v == _ver:
		return false
	_ver = v
	var data = JSON.parse_string(String(_js.state()))
	if not data is Dictionary:
		return false
	var d: Dictionary = data
	status = String(d.get("status", "idle"))
	uid = String(d.get("uid", ""))
	room = String(d.get("room", ""))
	slot = int(d.get("slot", -1))
	info = d["info"] if d.get("info") is Dictionary else {}
	players = d["players"] if d.get("players") is Dictionary else {}
	pos = d["pos"] if d.get("pos") is Dictionary else {}
	results = d["results"] if d.get("results") is Dictionary else {}
	error = String(d.get("error", ""))
	return true


func server_now() -> float:
	return float(_js.serverNow())


func send_pos(s: float, d: float, v: float, round_: int) -> void:
	_js.sendPos(s, d, v, round_)


func send_result(time: float, correct: int, choices: String, round_: int) -> void:
	_js.sendResult(time, correct, choices, round_)


func leave() -> void:
	_js.leave()


func room_param() -> String:
	return String(_js.roomParam())
