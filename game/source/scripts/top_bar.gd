class_name TopBar
extends Control
## Top bar: logo, run status chip, run / clear / mute buttons.

signal run_pressed
signal clear_pressed
signal mute_pressed

var status_text := ""
var status_kind := "idle"
var muted := false
var confirm_t := 0.0
var hover := ""
var hot: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(1280, 56)


func set_status(text: String, kind: String) -> void:
	status_text = text
	status_kind = kind
	queue_redraw()


func set_muted(m: bool) -> void:
	muted = m
	queue_redraw()


func _process(delta: float) -> void:
	if confirm_t > 0.0:
		confirm_t = maxf(0.0, confirm_t - delta)
	queue_redraw()


func _run_rect() -> Rect2:
	return Rect2(892, 11, 132, 36)


func _clear_rect() -> Rect2:
	return Rect2(1032, 11, 106, 36)


func _mute_rect() -> Rect2:
	return Rect2(1146, 11, 118, 36)


func _hit(pos: Vector2) -> String:
	if _run_rect().has_point(pos):
		return "run"
	if _clear_rect().has_point(pos):
		return "clear"
	if _mute_rect().has_point(pos):
		return "mute"
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _hit(event.position)
		if h != hover:
			hover = h
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != "" else Control.CURSOR_ARROW
			queue_redraw()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var h := _hit(event.position)
		if h == "run":
			Sfx.play("click", -11)
			run_pressed.emit()
		elif h == "clear":
			if confirm_t > 0.0:
				confirm_t = 0.0
				Sfx.play("click", -12)
				clear_pressed.emit()
			else:
				confirm_t = 2.5
				Sfx.play("click", -12)
			queue_redraw()
		elif h == "mute":
			mute_pressed.emit()


func _draw() -> void:
	hot.clear()
	draw_rect(Rect2(0, 0, 1280, 56), Color("0a1020"), true)
	draw_line(Vector2(0, 55.5), Vector2(1280, 55.5), Color(1, 1, 1, 0.08), 1.0)
	# logo
	var accent := Color("5ee6c8")
	Gfx.rrect(self, Rect2(16, 13, 30, 30), Color(accent.r, accent.g, accent.b, 0.15), 8.0, Color(accent.r, accent.g, accent.b, 0.7), 1.5)
	Gfx.text_c(self, Rect2(16, 13, 30, 30), "Σ", 16.0, accent, true)
	Gfx.text(self, Vector2(56, 9), "NEURAL WORKS", 17.0, Gfx.TEXT, true)
	Gfx.text(self, Vector2(57, 31), "모듈 작업대 · BENCH", 9.5, Gfx.MUTED, true)

	# status chip
	var sr := Rect2(398, 13, 472, 30)
	var bg := Color(1, 1, 1, 0.04)
	var bd := Color(1, 1, 1, 0.08)
	var fg := Gfx.TEXT_SOFT
	var dot := Gfx.MUTED
	match status_kind:
		"run":
			bg = Color(Gfx.CYAN.r, Gfx.CYAN.g, Gfx.CYAN.b, 0.10)
			bd = Color(Gfx.CYAN.r, Gfx.CYAN.g, Gfx.CYAN.b, 0.45)
			fg = Gfx.TEXT
			dot = Gfx.CYAN
		"ok":
			bg = Color(Gfx.GREEN.r, Gfx.GREEN.g, Gfx.GREEN.b, 0.12)
			bd = Color(Gfx.GREEN.r, Gfx.GREEN.g, Gfx.GREEN.b, 0.5)
			fg = Color("b9f7e4")
			dot = Gfx.GREEN
		"fail":
			bg = Color(Gfx.RED.r, Gfx.RED.g, Gfx.RED.b, 0.10)
			bd = Color(Gfx.RED.r, Gfx.RED.g, Gfx.RED.b, 0.45)
			fg = Color("ffd0d2")
			dot = Gfx.RED
	Gfx.rrect(self, sr, bg, 15.0, bd, 1)
	var tw := Gfx.tw(status_text, 11.5, true)
	var tx := sr.position.x + (sr.size.x - tw - 14.0) * 0.5
	Gfx.circle(self, Vector2(tx + 2.0, sr.position.y + 15.0), 3.5, dot)
	Gfx.text(self, Vector2(tx + 14.0, sr.position.y + 7.0), status_text, 11.5, fg, true)

	# run
	var run_r := _run_rect()
	Gfx.button(self, run_r, "▶  실행  R", Gfx.GREEN, "primary", hover == "run", true, 14)
	hot.append({"id": "run", "rect": run_r})
	# clear
	var clear_r := _clear_rect()
	var clear_label := "정말 비우기?" if confirm_t > 0.0 else "작업대 비우기"
	var clear_acc: Color = Gfx.RED if confirm_t > 0.0 else Color(0.72, 0.78, 0.9)
	Gfx.button(self, clear_r, clear_label, clear_acc, "outline", hover == "clear", true, 12)
	hot.append({"id": "clear", "rect": clear_r})
	# mute
	var mute_r := _mute_rect()
	var mute_acc: Color = Gfx.AMBER if muted else Gfx.CYAN
	Gfx.button(self, mute_r, "소리 끔" if muted else "소리 켬", mute_acc, "outline", hover == "mute", true, 12)
	hot.append({"id": "mute", "rect": mute_r})
