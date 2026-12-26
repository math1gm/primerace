class_name OnlineReviewScreen
extends Control
## 함께 달리기 결승 뒤: 내 기록·순위, 그리고 선생님이 전자칠판에서 넘기는 문제를 내 화면에서도 함께 본다.
## 선생님이 아직 복기를 시작하지 않았으면 내 문제별 복기 목록과 결승한 친구 수를 보여 준다.
## 고른 답은 별명 기준으로만 서버에 있고(이름 없음), 화면에는 내 답만 보인다.

signal changed      # 다음 판(대기실)·방 닫힘
signal home

var link: NetLink
var problems: Array[Dictionary] = []
var my_choices: Array[int] = []
var my_time := 0.0
var my_correct := 0
var my_dnf := false
var round_no := 0
var head: Label
var sub: Label
var body: Control
var _shown_key := ""


## result: RaceScreen.result()(이 기기에서 방금 달렸으면), 비어 있으면 서버에 저장된 내 결과로
func setup(net: NetLink, probs: Array[Dictionary], result: Dictionary) -> void:
	link = net
	problems = probs
	round_no = link.round_no()
	if not result.is_empty():
		for c in result["choices"]:
			my_choices.append(int(c))
		my_time = float(result["time"])
		if Real.on:
			my_time = snappedf(my_time, 0.1)  # 서버에 보낸 기록과 같은 단위(시험판에만 반영)
		my_correct = int(result["correct"])
		my_dnf = bool(result.get("dnf", false))
	else:
		var r: Dictionary = link.results.get(link.uid, {})
		if not r.is_empty() and int(r.get("round", -1)) == round_no:
			for c in String(r.get("choices", "")).split(","):
				my_choices.append(c.to_int() if c.is_valid_int() else -1)
			my_time = float(r.get("time", RaceScreen.DNF_TIME))
			my_correct = int(r.get("correct", 0))
			my_dnf = my_time >= RaceScreen.DNF_TIME
		else:
			my_dnf = true
	while my_choices.size() < problems.size():
		my_choices.append(-1)
	size = Vector2(640, 360)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.size = size
	add_child(bg)
	head = Ui.label("", Pal.GOLD)
	head.position = Vector2(12, 8)
	head.size = Vector2(616, 14)
	add_child(head)
	sub = Ui.label("", Pal.TEXT_QUIET)
	sub.position = Vector2(12, 24)
	sub.size = Vector2(616, 14)
	add_child(sub)
	var out := Ui.button("나가기", Pal.PANEL)
	out.position = Vector2(560, 6)
	out.size = Vector2(72, 32)
	out.custom_minimum_size = Vector2(48, 32)
	out.pressed.connect(func() -> void: home.emit())
	add_child(out)
	_refresh(true)


func _process(_delta: float) -> void:
	var moved := link.poll()
	if link.status == "error" or link.state() == "lobby" or link.round_no() != round_no:
		set_process(false)
		changed.emit()
		return
	if moved:
		_refresh(false)


## 이번 판 순위(결승한 친구 중 나보다 빠른 수 + 1), 결승 못 했으면 0
func my_rank() -> int:
	if my_dnf:
		return 0
	var r := 1
	for uid in link.results:
		if uid == link.uid:
			continue
		var res: Dictionary = link.results[uid]
		if int(res.get("round", -1)) == round_no and float(res.get("time", RaceScreen.DNF_TIME)) < my_time:
			r += 1
	return r


func finished_count() -> int:
	var n := 0
	for uid in link.results:
		var res: Dictionary = link.results[uid]
		if int(res.get("round", -1)) == round_no and float(res.get("time", RaceScreen.DNF_TIME)) < RaceScreen.DNF_TIME:
			n += 1
	return n


## 선생님이 보고 있는 문제 번호(-1: 아직 복기 전이거나 요약)
func teacher_index() -> int:
	if link.state() != "review":
		return -1
	var k := int(link.info.get("review", -1))
	return k if k >= 0 and k < problems.size() else -1


func _refresh(force: bool) -> void:
	var rec := "결승 못 함" if my_dnf else "기록 %s · 순위 %d" % [RaceHud.time_text(my_time), my_rank()]
	head.text = "%s · 정답 %d / %d · %s" % [link.my_nick(), my_correct, problems.size(), rec]
	var st := link.state()
	var k := teacher_index()
	if st == "review" and k >= 0:
		sub.text = "선생님 화면을 함께 봐요 · %d / %d번 문제" % [k + 1, problems.size()]
	elif st == "review":
		sub.text = "선생님 화면을 함께 봐요 · 내 답 모아 보기"
	else:
		sub.text = "결승한 친구 %d / %d명 · 모두 들어오면 선생님과 함께 복기해요" % [finished_count(), link.players.size()]
	var key := "%s:%d" % [st, k]
	if key == _shown_key and not force:
		return
	_shown_key = key
	if body != null:
		body.queue_free()
	body = _one(k) if k >= 0 else _all()
	add_child(body)


## 모든 문제(스크롤)
func _all() -> Control:
	var scroll := ScrollContainer.new()
	scroll.position = Vector2(8, 44)
	scroll.size = Vector2(624, 308)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var bar := scroll.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(8, 0)
	bar.add_theme_stylebox_override("scroll", Ui.box(Pal.PANEL, Pal.PANEL, 0))
	for key in ["grabber", "grabber_highlight", "grabber_pressed"]:
		bar.add_theme_stylebox_override(key, Ui.box(Pal.LINE, Pal.LINE, 0))
	var list := VBoxContainer.new()
	list.custom_minimum_size = Vector2(608, 0)
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for i in problems.size():
		list.add_child(ReviewScreen.row(problems[i], my_choices[i]))
	return scroll


## 선생님이 고른 문제 하나: 보기 4개 중 정답·내 답 표시 + 해설 + 내 오답의 오개념
func _one(k: int) -> Control:
	var item := problems[k]
	var ans: int = item["answer"]
	var mine := my_choices[k]
	var root := Control.new()
	root.position = Vector2(0, 44)
	root.size = Vector2(640, 316)
	var q := Ui.panel(Pal.PANEL, Pal.GOLD)
	q.position = Vector2(20, 0)
	q.custom_minimum_size = Vector2(600, 0)
	var ql := Ui.label("%d. %s" % [k + 1, String(item["question"])])
	ql.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ql.custom_minimum_size = Vector2(584, 0)
	q.add_child(ql)
	root.add_child(q)
	var opts: Array = item["options"]
	for i in 4:
		var right := i == ans
		var picked := i == mine
		var fill: Color = Pal.LANES[i] if right or picked else Pal.PANEL
		var p := Ui.panel(fill, Pal.TEXT if picked else Pal.BG)
		p.position = Vector2(20 + (i % 2) * 304, 52 + (i / 2) * 40)
		p.custom_minimum_size = Vector2(296, 34)
		var tag := ""
		if right:
			tag += "  ○ 정답"
		if picked:
			tag += "  ← 내 답"
		var l := Ui.label("%s) %s%s" % [Pal.LANE_LETTERS[i], String(opts[i]), tag], Ui.text_on(fill) if right or picked else Pal.TEXT_QUIET)
		l.custom_minimum_size = Vector2(280, 22)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.clip_text = true
		p.add_child(l)
		root.add_child(p)
	var ex := Ui.panel(Pal.BG, Pal.GOOD if mine == ans else Pal.BAD)
	ex.position = Vector2(20, 140)
	ex.custom_minimum_size = Vector2(600, 0)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 4)
	ex.add_child(vb)
	var verdict := "○ 맞혔어요!" if mine == ans else ("× 이 문제는 고르지 못했어요" if mine < 0 else "× 내 답은 %s였어요" % Pal.LANE_LETTERS[mine])
	var lines: Array[Label] = [Ui.label(verdict, Pal.GOOD if mine == ans else Pal.BAD), Ui.label("해설: " + String(item["explain"]), Pal.TEXT)]
	if mine >= 0 and mine != ans and String(item["miscon"][mine]) != "":
		lines.append(Ui.label("생각해 보기: " + String(item["miscon"][mine]), Pal.TEXT_QUIET))
	for l in lines:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(584, 0)
		vb.add_child(l)
	root.add_child(ex)
	return root
