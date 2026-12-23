class_name LobbyScreen
extends Control
## 함께 달리기 대기실: 내 별명, 들어온 친구 수와 별명. 선생님이 [출발]을 누르면 main이 레이스로 넘긴다.

signal changed      # 방 상태가 대기실이 아니게 됐다(레이스 시작·방 닫힘 등)
signal home

var link: NetLink
var count_label: Label
var nick_list: Label
var set_name: Label
var round_seen := -1


func setup(net: NetLink) -> void:
	link = net
	round_seen = link.round_no()
	size = Vector2(640, 360)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.size = size
	add_child(bg)
	var head := Ui.label("방 %s · %d번째 판" % [link.room, link.round_no()], Pal.TEXT_QUIET)
	head.position = Vector2(0, 14)
	head.size = Vector2(640, 14)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(head)
	var me := Ui.panel(Pal.PANEL, Pal.GOLD)
	var me_l := Ui.label("내 별명: " + link.my_nick(), Pal.GOLD)
	me_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	me_l.custom_minimum_size = Vector2(268, 18)
	me.add_child(me_l)
	me.position = Vector2(178, 34)
	add_child(me)
	set_name = Ui.label("", Pal.TEXT)
	set_name.position = Vector2(0, 70)
	set_name.size = Vector2(640, 14)
	set_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(set_name)
	var wait := Ui.label("선생님이 [출발]을 누르면 모두 함께 출발해요. 출발선 뒤 내 칸에서 기다려요!", Pal.TEXT)
	wait.position = Vector2(0, 90)
	wait.size = Vector2(640, 14)
	wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(wait)
	count_label = Ui.label("", Pal.GOOD)
	count_label.position = Vector2(0, 116)
	count_label.size = Vector2(640, 14)
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(count_label)
	var box := Ui.panel(Pal.PANEL, Pal.LINE)
	box.position = Vector2(40, 136)
	box.custom_minimum_size = Vector2(560, 150)
	nick_list = Ui.label("", Pal.TEXT_QUIET)
	nick_list.custom_minimum_size = Vector2(544, 140)
	nick_list.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(nick_list)
	add_child(box)
	var keys := Ui.label("PC ←→ 조향 · ↓ 브레이크 · Shift 드리프트 · Space 부스트 | 태블릿 화면 누르기", Pal.TEXT_QUIET)
	keys.position = Vector2(0, 300)
	keys.size = Vector2(640, 14)
	keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(keys)
	var out := Ui.button("나가기", Pal.PANEL)
	out.position = Vector2(270, 318)
	out.size = Vector2(100, 36)
	out.custom_minimum_size = Vector2(48, 36)
	out.pressed.connect(func() -> void: home.emit())
	add_child(out)
	_refresh()


func _process(_delta: float) -> void:
	if link.poll():
		_refresh()
	if link.status == "error" or link.state() != "lobby" or link.round_no() != round_seen:
		set_process(false)
		changed.emit()


func _refresh() -> void:
	var uids := link.players.keys()
	uids.sort_custom(func(a: String, b: String) -> bool:
		return int((link.players[a] as Dictionary).get("slot", 0)) < int((link.players[b] as Dictionary).get("slot", 0)))
	set_name.text = "문제 세트: %s · %s · %s" % [String(link.info.get("setName", "")), Track.COURSES[link.course()]["name"], Land.THEMES[link.theme()]["name"]]
	count_label.text = "들어온 친구 %d명 (최대 30명)" % uids.size()
	var names := PackedStringArray()
	for u in uids:
		names.append(link.nick_of(u) + (" (나)" if u == link.uid else ""))
	nick_list.text = "   ".join(names)
