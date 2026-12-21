class_name JoinScreen
extends Control
## 함께 달리기 입장: 전자칠판의 방 번호 4자리를 누른다(QR로 들어오면 미리 채워져 있다).
## 이름·학번은 묻지 않는다. 별명은 들어온 순서로 자동으로 정해진다.

signal join(code: String)
signal back

var code := ""
var code_label: Label
var status_label: Label
var go_btn: Button
var busy := false


func setup(prefill: String) -> void:
	size = Vector2(640, 360)
	var bg := ColorRect.new()
	bg.color = Pal.BG
	bg.size = size
	add_child(bg)
	var title := Ui.label("함께 달리기 · 방 번호 4자리", Pal.GOLD)
	title.position = Vector2(0, 16)
	title.size = Vector2(640, 14)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(title)
	var sub := Ui.label("선생님 화면(전자칠판)에 보이는 번호를 눌러요. 이름은 쓰지 않아요.", Pal.TEXT_QUIET)
	sub.position = Vector2(0, 34)
	sub.size = Vector2(640, 14)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(sub)
	var box := Ui.panel(Pal.PANEL, Pal.GOLD)
	box.position = Vector2(250, 56)
	box.custom_minimum_size = Vector2(140, 30)
	code_label = Ui.label("", Pal.TEXT)
	code_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	code_label.custom_minimum_size = Vector2(124, 18)
	box.add_child(code_label)
	add_child(box)
	# 숫자 판(버튼 64×48, 전자칠판·태블릿에서 누르기 쉽게)
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "지우기", "0", "◀"]
	for i in keys.size():
		var k: String = keys[i]
		var b := Ui.button(k, Pal.PANEL_LIGHT)
		b.position = Vector2(214 + (i % 3) * 72, 96 + (i / 3) * 52)
		b.size = Vector2(64, 48)
		b.pressed.connect(_key.bind(k))
		add_child(b)
	go_btn = Ui.button("들어가기", Pal.GOOD, Pal.BG)
	go_btn.position = Vector2(450, 200)
	go_btn.size = Vector2(150, 48)
	go_btn.pressed.connect(submit)
	add_child(go_btn)
	var back_b := Ui.button("처음 화면", Pal.PANEL)
	back_b.position = Vector2(40, 200)
	back_b.size = Vector2(150, 48)
	back_b.pressed.connect(func() -> void: back.emit())
	add_child(back_b)
	status_label = Ui.label("", Pal.TEXT_QUIET)
	status_label.position = Vector2(0, 310)
	status_label.size = Vector2(640, 14)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(status_label)
	code = prefill.left(4) if prefill.is_valid_int() else ""
	_refresh()


func _key(k: String) -> void:
	if busy:
		return
	if k == "지우기":
		code = ""
	elif k == "◀":
		code = code.left(maxi(code.length() - 1, 0))
	elif code.length() < 4:
		code += k
	set_status("", false)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	var k := (event as InputEventKey).keycode
	if k >= KEY_0 and k <= KEY_9:
		_key(str(k - KEY_0))
	elif k >= KEY_KP_0 and k <= KEY_KP_9:
		_key(str(k - KEY_KP_0))
	elif k == KEY_BACKSPACE:
		_key("◀")
	elif k == KEY_ENTER or k == KEY_KP_ENTER:
		submit()


func _refresh() -> void:
	var shown := ""
	for i in 4:
		shown += (code[i] if i < code.length() else "_") + (" " if i < 3 else "")
	code_label.text = shown
	go_btn.disabled = busy or code.length() != 4


func submit() -> void:
	if busy or code.length() != 4:
		return
	busy = true
	set_status("연결하는 중…", false)
	_refresh()
	join.emit(code)


## 연결 결과(실패하면 다시 누를 수 있게)
func set_status(text: String, is_error: bool) -> void:
	status_label.text = text
	status_label.add_theme_color_override("font_color", Pal.BAD if is_error else Pal.TEXT_QUIET)
	if is_error:
		busy = false
		_refresh()
