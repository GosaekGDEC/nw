class_name PartsBar
extends Control
## Bottom parts bar: click a module to place it on the workbench.

signal part_pressed(type: String)

var hover := ""
var hot: Array = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	size = Vector2(928, 74)


func _process(_delta: float) -> void:
	if visible:
		queue_redraw()


func _btn_rect(i: int) -> Rect2:
	return Rect2(12.0 + float(i) * 130.0, 9.0, 124.0, 56.0)


func _hit(pos: Vector2) -> String:
	for i in Parts.ORDER.size():
		if _btn_rect(i).has_point(pos):
			return String(Parts.ORDER[i])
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
		if h != "":
			part_pressed.emit(h)


func _draw() -> void:
	hot.clear()
	Gfx.rrect(self, Rect2(0, 0, 928, 74), Color(0.045, 0.07, 0.125, 0.985), 16.0, Color(1, 1, 1, 0.08), 1)
	for i in Parts.ORDER.size():
		var type := String(Parts.ORDER[i])
		var d: Dictionary = Parts.def(type)
		var accent: Color = d["accent"]
		var r := _btn_rect(i)
		var hov := hover == type
		var bg := Color(accent.r, accent.g, accent.b, 0.10) if hov else Color(1, 1, 1, 0.035)
		var bd := Color(accent.r, accent.g, accent.b, 0.75 if hov else 0.22)
		Gfx.rrect(self, r, bg, 10.0, bd, 2 if hov else 1)
		_draw_icon(type, Rect2(r.position.x + 10.0, r.position.y + 17.0, 24.0, 24.0), accent)
		Gfx.text(self, Vector2(r.position.x + 40.0, r.position.y + 10.0), String(d["name"]), 12.0, Gfx.TEXT, true)
		Gfx.text(self, Vector2(r.position.x + 40.0, r.position.y + 32.0), String(d["role"]), 9.5, Color(accent.r, accent.g, accent.b, 0.85), true)
		hot.append({"id": "part:" + type, "rect": r})


func _draw_icon(type: String, r: Rect2, accent: Color) -> void:
	var cx := r.position.x + r.size.x * 0.5
	var cy := r.position.y + r.size.y * 0.5
	var c := Color(accent.r, accent.g, accent.b, 0.18)
	var b := Color(accent.r, accent.g, accent.b, 0.85)
	match type:
		"input":
			Gfx.rrect(self, r.grow(-3.0), c, 5.0, b, 1.4)
			Gfx.line(self, Vector2(r.position.x + 6.0, cy - 4.0), Vector2(r.end.x - 6.0, cy - 4.0), b, 2.0)
			Gfx.line(self, Vector2(r.position.x + 6.0, cy + 4.0), Vector2(r.end.x - 9.0, cy + 4.0), b, 2.0)
			Gfx.circle(self, Vector2(r.end.x - 7.0, cy + 4.0), 2.2, b)
		"neuron":
			Gfx.circle(self, Vector2(cx, cy), 10.0, c)
			Gfx.ring(self, Vector2(cx, cy), 10.0, b, 1.6)
			Gfx.text_c(self, Rect2(cx - 10.0, cy - 10.0, 20.0, 20.0), "Σ", 12.0, b, true)
		"relu":
			Gfx.rrect(self, r.grow(-3.0), c, 5.0, b, 1.4)
			draw_polyline(PackedVector2Array([Vector2(r.position.x + 5.0, cy + 5.0), Vector2(cx, cy + 5.0), Vector2(r.end.x - 5.0, r.position.y + 5.0)]), b, 2.0, true)
		"lamp":
			Gfx.rrect(self, r.grow(-3.0), c, 5.0, b, 1.4)
			Gfx.circle(self, Vector2(cx, cy), 6.0, Color(accent.r, accent.g, accent.b, 0.55))
			Gfx.ring(self, Vector2(cx, cy), 6.0, b, 1.5)
		"pattern", "filter":
			for i in 9:
				var col := i % 3
				var row := i / 3
				var on := (i == 4) if type == "pattern" else (col == row or i % 2 == 0)
				var cell := Rect2(r.position.x + 2.0 + float(col) * 7.0, r.position.y + 2.0 + float(row) * 7.0, 5.5, 5.5)
				Gfx.rrect(self, cell, Color(accent.r, accent.g, accent.b, 0.85 if on else 0.18), 1.5)
		"trainer":
			Gfx.rrect(self, r.grow(-3.0), c, 5.0, b, 1.4)
			draw_polyline(PackedVector2Array([
				Vector2(r.position.x + 5.0, r.position.y + 8.0), Vector2(cx - 2.0, r.position.y + 12.0),
				Vector2(cx + 1.0, r.position.y + 9.0), Vector2(r.end.x - 5.0, r.end.y - 7.0),
			]), b, 2.0, true)
			Gfx.circle(self, Vector2(r.end.x - 6.0, r.end.y - 8.0), 2.4, Gfx.AMBER)
