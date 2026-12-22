class_name TitleScreen
extends Control
## Title overlay: geometry-only backdrop, title, chapter chips and start button.

signal start_pressed

const ACCENT := Color("5ee6c8")
const ACCENT_2 := Color("b58cff")

var chips: Array = []
var t := 0.0
var hover := ""
var hot: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	position = Vector2.ZERO
	size = Vector2(1280, 720)
	chips = Tutorial.title_chips()


func show_title() -> void:
	hover = ""
	t = 0.0
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _process(delta: float) -> void:
	if visible:
		t += delta
		queue_redraw()


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var nh := ""
		for h in hot:
			if (h["rect"] as Rect2).has_point(event.position):
				nh = h["id"]
				break
		if nh != hover:
			hover = nh
			queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if nh != "" else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		for h in hot:
			if (h["rect"] as Rect2).has_point(event.position):
				if String(h["id"]) == "start":
					start_pressed.emit()
				break


func _draw() -> void:
	hot.clear()
	_draw_backdrop()
	_draw_title()


func _draw_backdrop() -> void:
	Gfx.vgrad(self, Rect2(0, 0, 1280, 720), Color(0.035, 0.055, 0.10), Color(0.02, 0.03, 0.055))
	for x in range(0, 1281, 48):
		draw_line(Vector2(x, 0), Vector2(x, 720), Color(1, 1, 1, 0.022), 1.0)
	for y in range(0, 721, 48):
		draw_line(Vector2(0, y), Vector2(1280, y), Color(1, 1, 1, 0.022), 1.0)
	Gfx.glow(self, Vector2(1080, 110), 350, ACCENT, 0.10, 6)
	Gfx.glow(self, Vector2(170, 640), 360, ACCENT_2, 0.09, 6)
	Gfx.glow(self, Vector2(640, 390), 420, Color("49c7ff"), 0.05, 5)
	var nodes := [
		Vector2(108, 150), Vector2(210, 96), Vector2(84, 268), Vector2(184, 306), Vector2(118, 422),
		Vector2(1152, 150), Vector2(1062, 98), Vector2(1196, 272), Vector2(1092, 362), Vector2(1180, 502),
		Vector2(992, 610), Vector2(1102, 664),
	]
	var edges := [[0, 1], [1, 2], [0, 2], [2, 3], [2, 4], [3, 4], [0, 3], [5, 6], [5, 7], [6, 7], [7, 8], [8, 9], [7, 9], [9, 10], [10, 11], [9, 11]]
	for e in edges:
		Gfx.line(self, nodes[e[0]], nodes[e[1]], Color(ACCENT.r, ACCENT.g, ACCENT.b, 0.10), 1.6)
	for i in nodes.size():
		var p: Vector2 = nodes[i]
		var pulse := 0.5 + 0.5 * sin(t * 1.5 + float(i) * 0.7)
		var col := ACCENT if i % 3 != 1 else ACCENT_2
		Gfx.glow(self, p, 16.0 + 8.0 * pulse, col, 0.22, 3)
		Gfx.circle(self, p, 4.6, Color(0.08, 0.12, 0.19))
		Gfx.ring(self, p, 4.6, col, 1.8)
		Gfx.circle(self, p, 1.8, col)


func _draw_title() -> void:
	Gfx.text_c(self, Rect2(0, 70, 1280, 22), "BUILD  ·  WIRE  ·  TRAIN", 14.0, ACCENT, true)
	Gfx.text(self, Vector2(0, 108), "NEURAL WORKS", 88.0, Color(0, 0, 0, 0.45), true, 1280.0, HORIZONTAL_ALIGNMENT_CENTER)
	Gfx.text(self, Vector2(0, 102), "NEURAL WORKS", 88.0, Gfx.TEXT, true, 1280.0, HORIZONTAL_ALIGNMENT_CENTER)
	Gfx.glow(self, Vector2(640, 212), 120, ACCENT, 0.3, 4)
	Gfx.rrect(self, Rect2(556, 209, 168, 5), ACCENT, 3.0)
	Gfx.text_c(self, Rect2(0, 226, 1280, 34), "모듈을 조립해 신경망을 만드는 작업대", 26.0, ACCENT.lightened(0.22), true)
	Gfx.text(self, Vector2(0, 286), "넓은 작업대에 입력기·뉴런·활성화·필터·학습기를 놓고 선으로 연결하세요.", 15.5, Gfx.TEXT_SOFT, false, 1280.0, HORIZONTAL_ALIGNMENT_CENTER)
	Gfx.text(self, Vector2(0, 314), "왼쪽 안내서를 따라가며 신경망의 원리를 하나씩 직접 만들어 봅니다.", 15.5, Gfx.TEXT_SOFT, false, 1280.0, HORIZONTAL_ALIGNMENT_CENTER)
	# chapter chips
	if chips.size() > 0:
		var gap := 10.0
		var widths: Array = []
		var total := 0.0
		for c in chips:
			var label := "%d  %s" % [int(c["num"]), String(c["name"])]
			var w := Gfx.tw(label, 13.0, true) + 36.0
			widths.append(w)
			total += w
		total += gap * float(chips.size() - 1)
		var x := 640.0 - total * 0.5
		for i in chips.size():
			var c: Dictionary = chips[i]
			var accent: Color = c["accent"]
			var r := Rect2(x, 372, float(widths[i]), 40)
			Gfx.rrect(self, r, Color(0.045, 0.07, 0.125, 0.9), 12.0, Color(accent.r, accent.g, accent.b, 0.35), 1)
			Gfx.circle(self, Vector2(r.position.x + 16, r.position.y + 20), 4.0, accent)
			Gfx.text_c(self, Rect2(r.position.x + 24, r.position.y, r.size.x - 28, r.size.y), "%d  %s" % [int(c["num"]), String(c["name"])], 13.0, Gfx.TEXT, true)
			x += float(widths[i]) + gap
	# start button
	var br := Rect2(528, 462, 224, 60)
	hot.append({"rect": br, "id": "start"})
	var hov := hover == "start"
	var pulse := 0.5 + 0.5 * sin(t * 2.4)
	Gfx.glow(self, Vector2(640, 492), 150 + 10 * pulse, ACCENT, 0.16 + 0.05 * pulse, 5)
	Gfx.button(self, br, "작업대 시작", ACCENT, "primary", hov, true, 21)
	Gfx.text_c(self, Rect2(0, 542, 1280, 20), "Enter 또는 Space로 시작", 13.0, Gfx.MUTED)
	# footer
	Gfx.text_c(self, Rect2(0, 650, 1280, 20), "작업대 이동  빈 곳 드래그    ·    확대  휠    ·    연결  핀 드래그    ·    실행  R    ·    소리  M", 13.0, Gfx.MUTED)
	Gfx.text(self, Vector2(64, 688), "PRJ NEURAL WORKS", 11.0, Color(0.45, 0.52, 0.66, 0.8), true)
	Gfx.text_r(self, 1216, 688, "OPEN BENCH  ·  GEOMETRY ONLY", 11.0, Color(0.45, 0.52, 0.66, 0.8), true)
