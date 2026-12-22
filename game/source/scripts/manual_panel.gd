class_name ManualPanel
extends Control
## Left-hand manual: chapter tabs, concept/hint box, test cases, tutorial steps.

signal chapter_selected(idx: int)
signal next_pressed

var wb: Workbench
var hint_open := false
var hover := ""
var hot: Array = []
var _wrap_cache := {}

const PW := 328.0
const PH := 648.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(PW, PH)


func reset_hint() -> void:
	hint_open = false
	hover = ""


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _tab_rect(i: int) -> Rect2:
	var w := (300.0 - 24.0) / 5.0
	return Rect2(14.0 + float(i) * (w + 6.0), 34.0, w, 30.0)


func _hint_rect() -> Rect2:
	return Rect2(14.0, 606.0, 120.0, 32.0)


func _next_rect() -> Rect2:
	return Rect2(146.0, 606.0, 168.0, 32.0)


func _chapter_unlocked(i: int) -> bool:
	if i == 0 or i == wb.chapter_index:
		return true
	if bool(wb.completed[i]) or (i > 0 and bool(wb.completed[i - 1])):
		return true
	return false


func _can_next() -> bool:
	return wb.chapter_index < 4 and bool(wb.completed[wb.chapter_index])


func _hit(pos: Vector2) -> String:
	if wb == null:
		return ""
	for i in 5:
		if _chapter_unlocked(i) and _tab_rect(i).has_point(pos):
			return "tab:%d" % i
	if _hint_rect().has_point(pos):
		return "hint"
	if _can_next() and _next_rect().has_point(pos):
		return "next"
	return ""


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var h := _hit(event.position)
		if h != hover:
			hover = h
			queue_redraw()
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if h != "" else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var h := _hit(event.position)
		if h == "hint":
			hint_open = not hint_open
			Sfx.play("hint" if hint_open else "click", -12)
			queue_redraw()
		elif h == "next":
			Sfx.play("click", -10)
			next_pressed.emit()
		elif h.begins_with("tab:"):
			var idx := int(h.substr(4))
			if idx != wb.chapter_index:
				hint_open = false
				Sfx.play("click", -10)
				chapter_selected.emit(idx)


func _wrapped_cached(text: String, width: float, size: int, bold: bool = false) -> Array:
	var key := "%d|%d|%d|%s" % [text.hash(), int(width), size, str(bold)]
	if not _wrap_cache.has(key):
		_wrap_cache[key] = Gfx.wrap(text, size, width, bold)
	return _wrap_cache[key]


func _draw() -> void:
	hot.clear()
	if wb == null:
		return
	Gfx.rrect(self, Rect2(0, 0, PW, PH), Color(0.045, 0.07, 0.125, 0.985), 16.0, Color(1, 1, 1, 0.08), 1)
	var ch_idx: int = wb.chapter_index
	var ch: Dictionary = wb.chapters[ch_idx]
	var accent: Color = ch["accent"]

	# header
	Gfx.text(self, Vector2(16, 11), "작업 안내서", 12.0, accent, true)
	var done_n := 0
	for b in wb.completed:
		if b:
			done_n += 1
	Gfx.text_r(self, 312, 11, "완료 %d / %d" % [done_n, 5], 10.5, Gfx.MUTED, true)

	# chapter tabs
	for i in 5:
		var r := _tab_rect(i)
		var c: Dictionary = wb.chapters[i]
		var cur := i == ch_idx
		var comp := bool(wb.completed[i])
		var unlocked := _chapter_unlocked(i)
		var col: Color = c["accent"]
		var bg := Color(0.03, 0.05, 0.09, 0.9)
		var bd := Color(1, 1, 1, 0.08)
		var fg := Color(Gfx.MUTED.r, Gfx.MUTED.g, Gfx.MUTED.b, 0.5)
		if cur:
			bg = Color(col.r, col.g, col.b, 0.18)
			bd = col
			fg = Gfx.TEXT
		elif comp:
			bg = Color(0.05, 0.09, 0.14, 0.95)
			bd = Color(col.r, col.g, col.b, 0.45 if hover == "tab:%d" % i else 0.25)
			fg = Gfx.TEXT_SOFT
		elif unlocked:
			if hover == "tab:%d" % i:
				bg = Color(1, 1, 1, 0.07)
				bd = Color(1, 1, 1, 0.2)
			fg = Gfx.TEXT_SOFT
			bd = Color(col.r, col.g, col.b, 0.22)
		Gfx.rrect(self, r, bg, 8.0, bd, 2 if cur else 1)
		var label := "%02d" % (i + 1)
		var tr := r
		if comp:
			tr = Rect2(r.position.x - 8.0, r.position.y, r.size.x, r.size.y)
		Gfx.text_c(self, tr, label, 11.5, fg, true)
		if comp:
			Gfx.check(self, Vector2(r.end.x - 12.5, r.position.y + 15.0), 6.5, "ok")
		if unlocked:
			hot.append({"id": "tab:%d" % i, "rect": r})

	# title
	Gfx.text(self, Vector2(16, 72), "%02d · %s" % [int(ch["num"]), String(ch["name"])], 18.0, Gfx.TEXT, true)
	Gfx.text(self, Vector2(16, 103), "CHAPTER %02d / 05 · %s" % [int(ch["num"]), String(ch["en"])], 10.0, accent, true)

	# concept / hint box
	var box := Rect2(14, 122, 300, 128)
	var body := String(ch["hint"]) if hint_open else String(ch["concept"])
	var body_col: Color = Color("ffe0a3") if hint_open else Gfx.TEXT_SOFT
	var border := Color(Gfx.AMBER.r, Gfx.AMBER.g, Gfx.AMBER.b, 0.45) if hint_open else Color(accent.r, accent.g, accent.b, 0.22)
	Gfx.rrect(self, box, Color(0.10, 0.08, 0.045, 0.65) if hint_open else Color(0.035, 0.058, 0.105, 0.95), 10.0, border, 1)
	var fs := 12
	var lh := 17.2
	var lines := _wrapped_cached(body, 276.0, fs, false)
	while lines.size() > 6 and fs > 10:
		fs -= 1
		lh = float(fs) * 1.43
		lines = _wrapped_cached(body, 276.0, fs, false)
	var ty := box.position.y + 10.0
	for ln in lines:
		Gfx.text(self, Vector2(box.position.x + 12.0, ty), ln, float(fs), body_col)
		ty += lh

	# cases
	Gfx.text(self, Vector2(16, 260), "테스트 케이스", 11.0, Gfx.MUTED, true)
	var cases: Array = ch["cases"]
	var sum_txt := "실행 전"
	var sum_col: Color = Gfx.MUTED
	if wb.running:
		sum_txt = "실행 중…"
		sum_col = accent
	elif wb.run_done and not wb.run_results.is_empty():
		var pc := 0
		for res in wb.run_results:
			if bool(res["pass"]):
				pc += 1
		sum_txt = "%d / %d 통과" % [pc, wb.run_results.size()]
		sum_col = Gfx.GREEN if (pc == wb.run_results.size() and wb.run_eligible) else Gfx.RED
	Gfx.text_r(self, 312, 260, sum_txt, 10.5, sum_col, true)

	var y := 278.0
	if String(ch["kind"]) == "num":
		Gfx.text(self, Vector2(30, y), "A", 10.0, Gfx.MUTED, true)
		Gfx.text(self, Vector2(106, y), "B", 10.0, Gfx.MUTED, true)
		Gfx.text(self, Vector2(180, y), "목표", 10.0, Gfx.MUTED, true)
		Gfx.text_c(self, Rect2(272, y, 28, 14), "결과", 10.0, Gfx.MUTED, true)
		y = 298.0
		for i in cases.size():
			var c: Dictionary = cases[i]
			if i % 2 == 1:
				Gfx.rrect(self, Rect2(14, y - 2, 300, 24), Color(1, 1, 1, 0.025), 6.0)
			Gfx.text(self, Vector2(30, y + 2), Gfx.fmt_plain(float(c["a"])), 12.0, Gfx.TEXT, true)
			Gfx.text(self, Vector2(106, y + 2), Gfx.fmt_plain(float(c.get("b", 0.0))), 12.0, Gfx.TEXT, true)
			var ontxt := "ON" if int(c["target"]) == 1 else "OFF"
			Gfx.text(self, Vector2(180, y + 2), ontxt, 12.0, Gfx.AMBER if ontxt == "ON" else Gfx.TEXT_SOFT, true)
			_draw_result_mark(i, Vector2(286, y + 11))
			y += 24.0
	else:
		Gfx.text(self, Vector2(18, y), "패턴", 10.0, Gfx.MUTED, true)
		Gfx.text(self, Vector2(202, y), "목표", 10.0, Gfx.MUTED, true)
		Gfx.text_c(self, Rect2(272, y, 28, 14), "결과", 10.0, Gfx.MUTED, true)
		y = 298.0
		for i in cases.size():
			var c: Dictionary = cases[i]
			if i % 2 == 1:
				Gfx.rrect(self, Rect2(14, y - 2, 300, 21), Color(1, 1, 1, 0.025), 6.0)
			_draw_mini_pattern(Rect2(18, y, 21, 21), c["cells"], accent)
			Gfx.text(self, Vector2(48, y + 3), String(c.get("name", "")), 11.5, Gfx.TEXT, true)
			var on2 := "ON" if int(c["target"]) == 1 else "OFF"
			Gfx.text(self, Vector2(202, y + 3), on2, 11.5, Gfx.AMBER if on2 == "ON" else Gfx.TEXT_SOFT, true)
			_draw_result_mark(i, Vector2(286, y + 11))
			y += 21.0

	# steps
	var steps: Array = ch["steps"]
	var status: Array = wb.get_step_status()
	y += 10.0
	Gfx.text(self, Vector2(16, y), "따라 하기", 11.0, Gfx.MUTED, true)
	y += 19.0
	var cur_step := -1
	for i in steps.size():
		if not bool(status[i]):
			cur_step = i
			break
	for i in steps.size():
		var done := bool(status[i])
		var active := i == cur_step
		var cc := Vector2(24.0, y + 9.0)
		if done:
			Gfx.check(self, cc, 8.5, "ok")
		else:
			Gfx.circle(self, cc, 8.5, Color(1, 1, 1, 0.04))
			Gfx.ring(self, cc, 8.5, accent if active else Color(1, 1, 1, 0.2), 1.8)
			Gfx.text_c(self, Rect2(cc.x - 9.0, cc.y - 9.0, 18.0, 18.0), str(i + 1), 10.0, accent if active else Gfx.MUTED, true)
		var tcol: Color = Color(Gfx.TEXT_SOFT.r, Gfx.TEXT_SOFT.g, Gfx.TEXT_SOFT.b, 0.78)
		if done:
			tcol = Gfx.TEXT_SOFT
		elif active:
			tcol = Gfx.TEXT
		var slines := _wrapped_cached(String(steps[i]), 258.0, 12, false)
		var ly := y
		for ln in slines:
			Gfx.text(self, Vector2(40.0, ly), ln, 12.0, tcol)
			ly += 16.0
		y = ly + 4.5

	# bottom buttons
	Gfx.button(self, _hint_rect(), "힌트 숨기기" if hint_open else "힌트 보기", Gfx.AMBER, "outline", hover == "hint", true, 12)
	hot.append({"id": "hint", "rect": _hint_rect()})
	var nr := _next_rect()
	if ch_idx == 4:
		if bool(wb.completed[4]):
			Gfx.button(self, nr, "모든 장 완료!", Gfx.GREEN, "on", false, true, 14)
		else:
			Gfx.button(self, nr, "실행으로 완료하기", accent, "primary", false, false, 13)
	else:
		var can := bool(wb.completed[ch_idx])
		Gfx.button(self, nr, "다음 장 ▶", accent, "primary", hover == "next", can, 14)
		if can:
			hot.append({"id": "next", "rect": nr})


func _draw_result_mark(i: int, c: Vector2) -> void:
	if wb.run_done and not wb.running and i < wb.run_results.size():
		Gfx.check(self, c, 8.0, "ok" if bool(wb.run_results[i]["pass"]) else "fail")
	else:
		Gfx.circle(self, c, 2.5, Color(Gfx.MUTED.r, Gfx.MUTED.g, Gfx.MUTED.b, 0.6))


func _draw_mini_pattern(r: Rect2, cells: Array, accent: Color) -> void:
	var cell := 6.0
	var gap := 2.0
	for i in 9:
		var col := i % 3
		var row := i / 3
		var cr := Rect2(r.position.x + float(col) * (cell + gap), r.position.y + float(row) * (cell + gap), cell, cell)
		var on := cells.size() >= 9 and float(cells[i]) > 0.5
		Gfx.rrect(self, cr, Color(accent.r, accent.g, accent.b, 0.85) if on else Color(0.08, 0.11, 0.18, 1), 1.5, Color(1, 1, 1, 0.08), 1)
