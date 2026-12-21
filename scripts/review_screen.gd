class_name ReviewScreen
extends Control
## 레이스 뒤 복기: 문제별 내가 고른 답, 정답, 한 줄 해설, 오답이면 오개념 설명.
## 고른 답은 이 기기 화면에만 있고 서버로 보내지 않는다(1·2단계는 네트워크 없음).

signal again
signal home

var list: VBoxContainer


func setup(problems: Array[Dictionary], result: Dictionary) -> void:
	size = Vector2(640, 360)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.size = size
	add_child(bg)
	var fps: Dictionary = result["fps"]
	var head := "복기  ·  정답 %d / %d  ·  기록 %s" % [int(result["correct"]), int(result["total"]), RaceHud.time_text(float(result["time"]))]
	if int(result["bots"]) > 0:
		head += "  ·  순위 %d / %d" % [int(result["rank"]), int(result["bots"]) + 1]
	var h := Ui.label(head, Pal.GOLD)
	h.position = Vector2(12, 8)
	add_child(h)
	var perf := Ui.label("이 기기 프레임: 평균 %d FPS · 느린 5%% %d FPS" % [int(round(float(fps["avg"]))), int(round(float(fps["low"])))], Pal.TEXT_QUIET)
	perf.position = Vector2(12, 24)
	add_child(perf)

	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, 44)
	scroll.size = Vector2(624, 252)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(8, 0)
	bar.add_theme_stylebox_override("scroll", Ui.box(Pal.PANEL, Pal.PANEL, 0))
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(key, Ui.box(Pal.LINE, Pal.LINE, 0))
	list = VBoxContainer.new()
	list.custom_minimum_size = Vector2(608, 0)
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	var choices: Array = result["choices"]
	for i in problems.size():
		list.add_child(ReviewScreen.row(problems[i], int(choices[i])))

	var again_b := Ui.button("다시 달리기", Pal.GOOD, Pal.BG)
	again_b.position = Vector2(170, 304)
	again_b.size = Vector2(140, 48)
	again_b.pressed.connect(func() -> void: again.emit())
	add_child(again_b)
	var home_b := Ui.button("처음 화면", Pal.PANEL_LIGHT)
	home_b.position = Vector2(330, 304)
	home_b.size = Vector2(140, 48)
	home_b.pressed.connect(func() -> void: home.emit())
	add_child(home_b)


## 문제 한 줄 복기(함께 달리기 복기 화면도 같이 쓴다)
static func row(item: Dictionary, chosen: int, width: int = 608) -> PanelContainer:
	var ans: int = item["answer"]
	var ok := chosen == ans
	var p := Ui.panel(Pal.PANEL, Pal.GOOD if ok else Pal.BAD)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 2)
	p.add_child(vb)
	var opts: Array = item["options"]
	var q := Ui.label("%d. %s" % [int(item["no"]), String(item["question"])])
	var mine := "안 고름" if chosen < 0 else "%s) %s" % [Pal.LANE_LETTERS[chosen], String(opts[chosen])]
	var a := Ui.label("%s 내 답 %s   ·   정답 %s) %s" % ["○" if ok else "×", mine, Pal.LANE_LETTERS[ans], String(opts[ans])], Pal.GOOD if ok else Pal.BAD)
	var e := Ui.label("해설: " + String(item["explain"]), Pal.TEXT)
	for l in [q, a, e]:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width - 16, 0)
		vb.add_child(l)
	if not ok and chosen >= 0 and String(item["miscon"][chosen]) != "":
		var m := Ui.label("생각해 보기: " + String(item["miscon"][chosen]), Pal.TEXT_QUIET)
		m.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		m.custom_minimum_size = Vector2(width - 16, 0)
		vb.add_child(m)
	return p
