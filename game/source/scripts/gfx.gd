class_name Gfx
extends RefCounted
## Shared palette, fonts and geometry-only draw helpers.

const BG := Color(0.027, 0.039, 0.071)
const TEXT := Color(0.913, 0.941, 0.98)
const TEXT_SOFT := Color(0.72, 0.775, 0.886)
const MUTED := Color(0.49, 0.55, 0.68)
const PANEL := Color(0.055, 0.08, 0.137)
const CARD := Color(0.043, 0.067, 0.122)
const CARD_2 := Color(0.068, 0.098, 0.165)
const GREEN := Color(0.31, 0.89, 0.7)
const AMBER := Color(1.0, 0.78, 0.34)
const RED := Color(1.0, 0.43, 0.45)
const CYAN := Color(0.34, 0.78, 1.0)
const VIOLET := Color(0.71, 0.55, 1.0)

static var _reg: FontFile
static var _bold: FontFile


static func font(bold: bool = false) -> FontFile:
	if _reg == null:
		_reg = load("res://assets/fonts/NotoSansKR-Regular.otf")
		_bold = load("res://assets/fonts/NotoSansKR-Bold.otf")
	return _bold if bold else _reg


static func tw(s: String, size: float, bold: bool = false) -> float:
	return font(bold).get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, int(round(size))).x


static func text(ci: CanvasItem, pos: Vector2, s: String, size: float, color: Color, bold: bool = false, width: float = -1.0, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var f := font(bold)
	var isz := int(round(size))
	var asc := f.get_ascent(isz)
	ci.draw_string(f, Vector2(pos.x, pos.y + asc), s, align, width, isz, color)


static func text_c(ci: CanvasItem, r: Rect2, s: String, size: float, color: Color, bold: bool = false, dy: float = 0.0) -> void:
	var f := font(bold)
	var isz := int(round(size))
	var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x
	var asc := f.get_ascent(isz)
	var desc := f.get_descent(isz)
	ci.draw_string(f, Vector2(r.position.x + (r.size.x - w) * 0.5, r.position.y + (r.size.y + asc - desc) * 0.5 + dy), s, HORIZONTAL_ALIGNMENT_LEFT, -1, isz, color)


static func text_r(ci: CanvasItem, right_x: float, top_y: float, s: String, size: float, color: Color, bold: bool = false) -> void:
	var w := tw(s, size, bold)
	text(ci, Vector2(right_x - w, top_y), s, size, color, bold)


static func rrect(ci: CanvasItem, r: Rect2, color: Color, radius: float = 8.0, border_color: Color = Color(0, 0, 0, 0), border_width: int = 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	if border_width > 0:
		sb.border_color = border_color
		sb.set_border_width_all(border_width)
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


## Rounded rect with only the top corners rounded (card headers).
static func rrect_top(ci: CanvasItem, r: Rect2, color: Color, radius: float = 8.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.corner_radius_top_left = int(radius)
	sb.corner_radius_top_right = int(radius)
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


## Signed compact value with up to 2 decimals: "+1", "-0.5", "+0.25", "0".
static func fmt_steps(v: float) -> String:
	if absf(v) < 0.001:
		return "0"
	var s := "+" if v > 0.0 else "-"
	var a := absf(v)
	if absf(a - roundf(a)) < 0.001:
		return s + str(int(roundf(a)))
	if absf(a * 2.0 - roundf(a * 2.0)) < 0.001:
		return s + ("%.1f" % a)
	return s + ("%.2f" % a)


static func circle(ci: CanvasItem, c: Vector2, r: float, color: Color) -> void:
	ci.draw_circle(c, r, color, true, -1.0, true)


static func ring(ci: CanvasItem, c: Vector2, r: float, color: Color, w: float = 2.0) -> void:
	ci.draw_arc(c, r, 0.0, TAU, 48, color, w, true)


static func dashed_ring(ci: CanvasItem, c: Vector2, r: float, color: Color, w: float = 2.0, dashes: int = 12) -> void:
	for i in dashes:
		var a0 := TAU * float(i) / dashes
		var a1 := a0 + TAU / dashes * 0.55
		ci.draw_arc(c, r, a0, a1, 8, color, w, true)


static func line(ci: CanvasItem, a: Vector2, b: Vector2, color: Color, w: float = 2.0) -> void:
	ci.draw_line(a, b, color, w, true)


static func glow(ci: CanvasItem, c: Vector2, r: float, color: Color, strength: float = 0.1, layers: int = 5) -> void:
	for i in layers:
		var k := float(i + 1) / layers
		var col := color
		col.a = strength * (1.0 - k * 0.78)
		ci.draw_circle(c, r * (0.4 + 0.6 * k), col, true, -1.0, true)


static func vgrad(ci: CanvasItem, r: Rect2, top: Color, bottom: Color) -> void:
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	ci.draw_polygon(pts, PackedColorArray([top, top, bottom, bottom]))


static func ellipse(ci: CanvasItem, c: Vector2, rx: float, ry: float, color: Color, n: int = 36) -> void:
	var pts := PackedVector2Array()
	for i in n:
		var a := TAU * float(i) / n
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	ci.draw_colored_polygon(pts, color)


static func check(ci: CanvasItem, c: Vector2, r: float, mode: String = "ok") -> void:
	var col := GREEN
	if mode == "fail":
		col = RED
	elif mode == "dim":
		col = MUTED
	circle(ci, c, r, Color(col.r, col.g, col.b, 0.16))
	ring(ci, c, r, col, 1.7)
	if mode == "dim":
		text_c(ci, Rect2(c.x - r, c.y - r, r * 2.0, r * 2.0), "?", maxi(10, int(r * 1.25)), MUTED, true)
	elif mode == "ok":
		ci.draw_polyline(PackedVector2Array([c + Vector2(-r * 0.42, 0.0), c + Vector2(-r * 0.12, r * 0.32), c + Vector2(r * 0.46, -r * 0.32)]), col, maxf(2.0, r * 0.22), true)
	else:
		var d := r * 0.36
		line(ci, c + Vector2(-d, -d), c + Vector2(d, d), col, maxf(2.0, r * 0.2))
		line(ci, c + Vector2(d, -d), c + Vector2(-d, d), col, maxf(2.0, r * 0.2))


static func button(ci: CanvasItem, r: Rect2, label: String, accent: Color, kind: String, hovered: bool, enabled: bool = true, font_size: float = 14) -> void:
	var bg := Color(1, 1, 1, 0.05)
	var bd := Color(1, 1, 1, 0.12)
	var fg := TEXT
	match kind:
		"primary":
			bg = accent
			bd = accent
			fg = Color(0.03, 0.05, 0.09)
			if hovered:
				bg = accent.lightened(0.14)
				bd = bg
		"outline":
			bg = Color(accent.r, accent.g, accent.b, 0.16 if hovered else 0.06)
			bd = Color(accent.r, accent.g, accent.b, 0.95 if hovered else 0.5)
		"on":
			bg = accent
			bd = accent
			fg = Color(0.03, 0.05, 0.09)
			if hovered:
				bg = accent.lightened(0.1)
				bd = bg
		"off":
			bg = Color(1, 1, 1, 0.1 if hovered else 0.05)
			bd = Color(1, 1, 1, 0.26 if hovered else 0.12)
			fg = TEXT_SOFT
	if not enabled:
		fg = Color(fg.r, fg.g, fg.b, 0.32)
		bg = Color(bg.r, bg.g, bg.b, bg.a * 0.55)
		bd = Color(bd.r, bd.g, bd.b, bd.a * 0.5)
	rrect(ci, r, bg, minf(10.0, r.size.y * 0.32), bd, 1)
	var f := font(true)
	var isz := int(round(font_size))
	var w := tw(label, font_size, true)
	var asc := f.get_ascent(isz)
	var desc := f.get_descent(isz)
	ci.draw_string(f, Vector2(r.position.x + (r.size.x - w) * 0.5, r.position.y + (r.size.y + asc - desc) * 0.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, isz, fg)


static func wrap(s: String, size: float, max_width: float, bold: bool = false) -> Array:
	var f := font(bold)
	var isz := int(round(size))
	var out: Array = []
	for para in s.split("\n"):
		var line := ""
		for ch in para:
			var test := line + ch
			if f.get_string_size(test, HORIZONTAL_ALIGNMENT_LEFT, -1, isz).x > max_width and line != "":
				out.append(line)
				line = "" if ch == " " else ch
			else:
				line = test
		out.append(line)
	return out


## Signed number: "+0.3", "0.0", "-1.2"
static func fmt(v: float, dec: int = 1) -> String:
	var unit := 1.0 / pow(10.0, float(dec))
	var r := snappedf(v, unit)
	if absf(r) < unit * 0.5:
		if dec <= 0:
			return "0"
		return "0." + "0".repeat(dec)
	var s := ("%." + str(dec) + "f") % r
	if r > 0.0:
		s = "+" + s
	return s


## Signed compact number for half steps: "+1", "0", "-1.5"
static func fmt_half(v: float) -> String:
	if absf(v) < 0.001:
		return "0"
	var s := "+" if v > 0.0 else ""
	if absf(v - roundf(v)) < 0.001:
		return s + str(int(roundf(v)))
	return s + ("%.1f" % v)


## Compact number without plus sign: "2", "-1", "0.5"
static func fmt_plain(v: float, dec: int = 1) -> String:
	if absf(v) < 0.00005:
		return "0"
	if absf(v - roundf(v)) < 0.00005:
		return str(int(roundf(v)))
	return ("%." + str(dec) + "f") % v


## Compact number up to 2 decimals, trailing zeros removed.
static func fmt_short(v: float) -> String:
	if absf(v) < 0.00005:
		return "0"
	var s := "%.2f" % v
	if s.ends_with("0"):
		s = s.substr(0, s.length() - 1)
	if s.ends_with(".0"):
		s = s.substr(0, s.length() - 2)
	if s.ends_with("0") and s.contains("."):
		s = s.substr(0, s.length() - 1)
	return s
