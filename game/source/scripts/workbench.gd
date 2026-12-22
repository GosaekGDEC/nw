class_name Workbench
extends Control
## Open workbench: pan/zoom canvas, modules, draggable wires, live simulation,
## trainer modules and the tutorial progress state.

signal status_changed(text: String, kind: String)
signal chapter_completed(idx: int)

const ZOOM_MIN := 0.55
const ZOOM_MAX := 1.7
const CASE_TIME := 0.42
const TRAIN_TICK := 0.085
const LR := 0.05
const MOMENTUM := 0.9

const C_BG := Color("070c16")
const C_CARD := Color("101a2c")
const C_HEADER := Color("18243e")

var chapters: Array = []
var modules: Array = []
var wires: Array = []
var next_mid := 1
var next_wid := 1
var selected_mod := -1
var selected_wire := -1
var zoom := 0.95
var pan := Vector2(464, 280)
var spawn_i := 0
var chapter_index := 0
var completed: Array = [false, false, false, false, false]
var reset_clicked := false
var all_done_announced := false

# drag / hover state
var drag_mode := ""
var drag_mod := -1
var drag_grab := Vector2.ZERO
var drag_start_mouse := Vector2.ZERO
var drag_start_pan := Vector2.ZERO
var drag_moved := false
var wire_from := {}
var wire_cursor := Vector2.ZERO
var hover_pin := {}
var hover_mod := -1
var hover_ctl := {}
var hover_wire := -1
var mouse_local := Vector2(-999, -999)

# run state
var anim_t := 0.0
var running := false
var run_timer := 0.0
var run_i := 0
var run_lamp := -1
var run_eligible := false
var run_done := false
var run_results: Array = []
var sim_vals := {}
var sim_lamps := {}
var has_sim := false


func _ready() -> void:
	chapters = Tutorial.chapters()
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	reset_view()


func _process(delta: float) -> void:
	anim_t += delta
	if running:
		run_timer += delta
		var cases: Array = chapters[chapter_index]["cases"]
		if run_timer >= CASE_TIME:
			run_timer -= CASE_TIME
			run_i += 1
			if run_i >= cases.size():
				_finish_run()
			else:
				_eval_case(run_i)
				Sfx.play("step", -19, 0.95 + 0.04 * float(run_i))
				status_changed.emit("테스트 실행 중… %d / %d" % [run_i + 1, cases.size()], "run")
	_process_trainers(delta)
	_check_completion()
	queue_redraw()


# ---------------------------------------------------------------- public API

func reset_view() -> void:
	zoom = 0.95
	pan = Vector2(size.x * 0.5, size.y * 0.5 - 12.0)


func fit_view() -> void:
	if modules.is_empty():
		reset_view()
		return
	var box := Rect2(Parts.rect_of(modules[0]))
	for i in range(1, modules.size()):
		box = box.merge(Parts.rect_of(modules[i]))
	box = box.grow(70.0)
	zoom = clampf(minf(size.x / box.size.x, size.y / box.size.y), ZOOM_MIN, 1.02)
	pan = size * 0.5 - box.get_center() * zoom
	Sfx.play("click", -12)


func add_module(type: String) -> int:
	var d: Dictionary = Parts.def(type)
	var count := 0
	for m in modules:
		if String(m["type"]) == type:
			count += 1
	var pos := _spawn_position(type)
	var id := next_mid
	next_mid += 1
	var m := {
		"id": id, "type": type, "x": pos.x, "y": pos.y, "num": count + 1,
		"params": Parts.default_params(type),
	}
	modules.append(m)
	selected_mod = id
	selected_wire = -1
	_ensure_visible(Parts.rect_of(m))
	_on_edited()
	Sfx.play("install", -10)
	return id


func delete_selected() -> void:
	if selected_mod >= 0:
		delete_module(selected_mod)
	elif selected_wire >= 0:
		_remove_wire_by_id(selected_wire)


func clear_selection() -> void:
	selected_mod = -1
	selected_wire = -1
	if drag_mode == "wire":
		drag_mode = ""
		wire_from = {}


func delete_module(id: int) -> void:
	var kept_mods: Array = []
	for m in modules:
		if int(m["id"]) != id:
			kept_mods.append(m)
	if kept_mods.size() == modules.size():
		return
	var kept_wires: Array = []
	for w in wires:
		if int(w["from"][0]) == id or int(w["to"][0]) == id:
			continue
		kept_wires.append(w)
	modules = kept_mods
	wires = kept_wires
	if selected_mod == id:
		selected_mod = -1
	selected_wire = -1
	_validate_trainers()
	_on_edited()
	Sfx.play("reset", -14)


func clear_bench() -> void:
	modules.clear()
	wires.clear()
	selected_mod = -1
	selected_wire = -1
	hover_pin = {}
	hover_ctl = {}
	spawn_i = 0
	drag_mode = ""
	wire_from = {}
	_clear_run()
	_emit_status_default()
	Sfx.play("reset", -8)


func set_chapter(idx: int) -> void:
	if idx < 0 or idx >= chapters.size() or idx == chapter_index:
		return
	chapter_index = idx
	reset_clicked = false
	clear_selection()
	_clear_run()
	_reset_all_trainers()
	_emit_status_default()
	queue_redraw()


func get_step_status() -> Array:
	var steps: Array = chapters[chapter_index]["steps"]
	var out: Array = []
	for i in steps.size():
		out.append(bool(completed[chapter_index]) or _step_done(chapter_index, i))
	return out


func run_tests() -> void:
	var ch: Dictionary = chapters[chapter_index]
	var cases: Array = ch["cases"]
	running = false
	_clear_run()
	var lamp_id := _pick_judged_lamp(ch)
	if lamp_id < 0:
		run_done = true
		status_changed.emit("출력 램프가 없습니다 — 부품함에서 [출력 램프]를 놓으세요", "fail")
		Sfx.play("reset", -14)
		return
	var src_types := ["input"] if String(ch["kind"]) == "num" else ["pattern"]
	run_lamp = lamp_id
	run_eligible = Sim.upstream_has_type(modules, wires, lamp_id, src_types)
	running = true
	run_timer = 0.0
	run_i = 0
	run_results = []
	_eval_case(0)
	status_changed.emit("테스트 실행 중… 1 / %d" % cases.size(), "run")
	Sfx.play("click", -11)


# ---------------------------------------------------------------- status / run

func _emit_status_default() -> void:
	if chapter_index < 0 or chapter_index >= chapters.size():
		return
	var ch: Dictionary = chapters[chapter_index]
	status_changed.emit("%d장 · %s — 안내서를 따라 해 보세요" % [int(ch["num"]), String(ch["name"])], "idle")


func _on_edited() -> void:
	_clear_run()
	_emit_status_default()


func _clear_run() -> void:
	running = false
	run_timer = 0.0
	run_i = 0
	run_lamp = -1
	run_eligible = false
	run_done = false
	run_results = []
	sim_vals = {}
	sim_lamps = {}
	has_sim = false


func _pick_judged_lamp(ch: Dictionary) -> int:
	var src_types := ["input"] if String(ch["kind"]) == "num" else ["pattern"]
	var first := -1
	for m in modules:
		if String(m["type"]) != "lamp":
			continue
		if first < 0:
			first = int(m["id"])
		if Sim.upstream_has_type(modules, wires, int(m["id"]), src_types):
			return int(m["id"])
	return first


func _eval_case(i: int) -> void:
	var ch: Dictionary = chapters[chapter_index]
	var c: Dictionary = ch["cases"][i]
	sim_vals = Sim.evaluate(modules, wires, c)
	has_sim = true
	sim_lamps = {}
	for m in modules:
		if String(m["type"]) == "lamp":
			sim_lamps[int(m["id"])] = bool(sim_vals[int(m["id"])]["lamp"])
	var on := bool(sim_lamps.get(run_lamp, false))
	var ok := ((1 if on else 0) == int(c["target"])) and run_eligible
	run_results.append({"on": on, "pass": ok})


func _finish_run() -> void:
	running = false
	run_done = true
	var total := run_results.size()
	var passed := 0
	for r in run_results:
		if bool(r["pass"]):
			passed += 1
	if run_eligible and total > 0 and passed == total:
		status_changed.emit("모든 테스트 통과 · %d / %d" % [passed, total], "ok")
		Sfx.play("solve", -6)
	else:
		var kind := String(chapters[chapter_index]["kind"])
		if not run_eligible:
			var src_name := "신호 입력기" if kind == "num" else "패턴 입력기"
			status_changed.emit("%s에서 출력 램프까지 이어지는 회로가 필요합니다" % src_name, "fail")
		else:
			status_changed.emit("%d / %d 통과 — 안내서의 힌트를 확인하세요" % [passed, total], "fail")
		Sfx.play("reset", -14)


func _run_all_pass() -> bool:
	if not run_done or running or not run_eligible or run_results.is_empty():
		return false
	for r in run_results:
		if not bool(r["pass"]):
			return false
	return true


# ---------------------------------------------------------------- tutorial checks

func _check_completion() -> void:
	if chapter_index < 0 or chapter_index >= chapters.size():
		return
	if bool(completed[chapter_index]):
		return
	var steps: Array = chapters[chapter_index]["steps"]
	for i in steps.size():
		if not _step_done(chapter_index, i):
			return
	completed[chapter_index] = true
	chapter_completed.emit(chapter_index)
	if not _run_all_pass():
		Sfx.play("unlock", -9)
	if not completed.has(false) and not all_done_announced:
		all_done_announced = true
		Sfx.play("ending", -8)
		status_changed.emit("튜토리얼 완료 — 작업대에서 자유롭게 실험해 보세요!", "ok")
	queue_redraw()


func _step_done(ch: int, st: int) -> bool:
	match ch:
		0:
			match st:
				0:
					return _mods_of("input").size() > 0
				1:
					return _mods_of("lamp").size() > 0
				2:
					for n in _mods_of("neuron"):
						if _input_wired_to(int(n["id"]), "in1", "input", "A") and _reaches_lamp(int(n["id"])):
							return true
					return false
				3:
					for n in _mods_of("neuron"):
						if _reaches_lamp(int(n["id"])) and float(n["params"]["w"][0]) > 0.0 and float(n["params"]["b"]) <= 0.0:
							return true
					return false
				4:
					return _run_all_pass()
		1:
			match st:
				0:
					for n in _mods_of("neuron"):
						for pin in ["in1", "in2", "in3"]:
							if _input_wired_to(int(n["id"]), pin, "input", "B") and _reaches_lamp(int(n["id"])):
								return true
					return false
				1:
					for n in _mods_of("neuron"):
						var p: Dictionary = n["params"]
						if _reaches_lamp(int(n["id"])) and float(p["w"][0]) > 0.0 and float(p["w"][1]) > 0.0 and float(p["b"]) < 0.0:
							return true
					return false
				2:
					return _run_all_pass()
		2:
			match st:
				0:
					return _mods_of("neuron").size() >= 3 and _mods_of("relu").size() >= 2
				1:
					return _neurons_with_ab().size() >= 2
				2:
					return _ch3_wired()
				3:
					return _run_all_pass()
		3:
			match st:
				0:
					return _mods_of("pattern").size() > 0 and _mods_of("filter").size() > 0
				1:
					for f in _mods_of("filter"):
						if _filter_wired(f):
							return true
					return false
				2:
					var cases: Array = chapters[3]["cases"]
					for f in _mods_of("filter"):
						if not _filter_wired(f):
							continue
						var lamp := _first_lamp_downstream(int(f["id"]))
						if lamp.is_empty():
							continue
						if _filter_matches(f, cases, float(lamp["params"]["thr"])):
							return true
					return false
				3:
					return _run_all_pass()
		4:
			match st:
				0:
					for t in _mods_of("trainer"):
						if not _trainer_filter(t).is_empty():
							return true
					return false
				1:
					return reset_clicked and _mods_of("filter").size() > 0
				2:
					for t in _mods_of("trainer"):
						if not _trainer_filter(t).is_empty() and int(t["params"]["epochs"]) >= 1:
							return true
					return false
				3:
					return _run_all_pass()
	return false


func _mod_by_id(id: int) -> Dictionary:
	for m in modules:
		if int(m["id"]) == id:
			return m
	return {}


func _mods_of(type: String) -> Array:
	var out: Array = []
	for m in modules:
		if String(m["type"]) == type:
			out.append(m)
	return out


func _input_source(mod_id: int, pin: String) -> Dictionary:
	for w in wires:
		if int(w["to"][0]) == mod_id and String(w["to"][1]) == pin:
			return {"mod": int(w["from"][0]), "pin": String(w["from"][1]), "kind": String(w["kind"])}
	return {}


func _input_wired_to(mod_id: int, pin: String, src_type: String, src_pin: String) -> bool:
	var s := _input_source(mod_id, pin)
	if s.is_empty():
		return false
	var sm := _mod_by_id(int(s["mod"]))
	return not sm.is_empty() and String(sm["type"]) == src_type and String(s["pin"]) == src_pin


func _first_lamp_downstream(mod_id: int) -> Dictionary:
	var by_id := {}
	for m in modules:
		by_id[int(m["id"])] = m
	var seen := {mod_id: true}
	var stack: Array = [mod_id]
	while not stack.is_empty():
		var cur: int = stack.pop_back()
		for w in wires:
			if String(w["kind"]) == Parts.K_LEARN:
				continue
			if int(w["from"][0]) != cur:
				continue
			var nid := int(w["to"][0])
			if seen.has(nid):
				continue
			seen[nid] = true
			var nm = by_id.get(nid, null)
			if nm != null and String(nm["type"]) == "lamp":
				return nm
			stack.append(nid)
	return {}


func _reaches_lamp(mod_id: int) -> bool:
	return not _first_lamp_downstream(mod_id).is_empty()


func _neurons_with_ab() -> Array:
	var out: Array = []
	for n in _mods_of("neuron"):
		var has_a := false
		var has_b := false
		for pin in ["in1", "in2", "in3"]:
			var s := _input_source(int(n["id"]), pin)
			if s.is_empty():
				continue
			var sm := _mod_by_id(int(s["mod"]))
			if sm.is_empty() or String(sm["type"]) != "input":
				continue
			if String(s["pin"]) == "A":
				has_a = true
			if String(s["pin"]) == "B":
				has_b = true
		if has_a and has_b:
			out.append(int(n["id"]))
	return out


func _ch3_wired() -> bool:
	var hidden := _neurons_with_ab()
	if hidden.size() < 2:
		return false
	for n in _mods_of("neuron"):
		if hidden.has(int(n["id"])):
			continue
		if not _reaches_lamp(int(n["id"])):
			continue
		var relu_ids := {}
		var hidden_src := {}
		for pin in ["in1", "in2", "in3"]:
			var s := _input_source(int(n["id"]), pin)
			if s.is_empty():
				continue
			var sm := _mod_by_id(int(s["mod"]))
			if sm.is_empty() or String(sm["type"]) != "relu":
				continue
			var s2 := _input_source(int(sm["id"]), "x")
			if s2.is_empty():
				continue
			var sm2 := _mod_by_id(int(s2["mod"]))
			if sm2.is_empty() or String(sm2["type"]) != "neuron":
				continue
			if not hidden.has(int(sm2["id"])):
				continue
			relu_ids[int(sm["id"])] = true
			hidden_src[int(sm2["id"])] = true
		if relu_ids.size() >= 2 and hidden_src.size() >= 2:
			return true
	return false


func _filter_wired(f: Dictionary) -> bool:
	var s := _input_source(int(f["id"]), "P")
	if s.is_empty():
		return false
	var sm := _mod_by_id(int(s["mod"]))
	if sm.is_empty() or String(sm["type"]) != "pattern":
		return false
	return _reaches_lamp(int(f["id"]))


func _filter_matches(f: Dictionary, cases: Array, thr: float) -> bool:
	for c in cases:
		var cells: Array = c.get("cells", [])
		var score := Neural.filter_score(f["params"]["w"], float(f["params"]["b"]), cells)
		var on := score > thr
		if (1 if on else 0) != int(c["target"]):
			return false
	return true


# ---------------------------------------------------------------- trainers

func _train_samples() -> Array:
	if chapter_index < 0 or chapter_index >= chapters.size():
		return []
	return Tutorial.train_samples(chapters[chapter_index])


func _trainer_filter(t: Dictionary) -> Dictionary:
	for w in wires:
		if String(w["kind"]) != Parts.K_LEARN:
			continue
		if int(w["from"][0]) != int(t["id"]) or String(w["from"][1]) != "teach":
			continue
		var f := _mod_by_id(int(w["to"][0]))
		if not f.is_empty() and String(f["type"]) == "filter":
			return f
	return {}


func _reset_trainer(t: Dictionary, clear_best: bool) -> void:
	var p: Dictionary = t["params"]
	p["auto"] = false
	p["epochs"] = 0
	p["loss"] = 0.0
	p["hist"] = []
	p["vel_w"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
	p["vel_b"] = 0.0
	p["has_state"] = false
	p["timer"] = 0.0
	p["link"] = -1
	if clear_best:
		p["best"] = {"gd": 0, "momentum": 0}


func _reset_all_trainers() -> void:
	for t in _mods_of("trainer"):
		_reset_trainer(t, true)


func _notify_filter_changed(fid: int) -> void:
	for t in _mods_of("trainer"):
		var f := _trainer_filter(t)
		if not f.is_empty() and int(f["id"]) == fid:
			_reset_trainer(t, false)


func _validate_trainers() -> void:
	for t in _mods_of("trainer"):
		var p: Dictionary = t["params"]
		var f := _trainer_filter(t)
		var cur := int(f.get("id", -1))
		if cur != int(p.get("link", -1)):
			if int(p["epochs"]) > 0 or bool(p["auto"]) or bool(p["has_state"]):
				_reset_trainer(t, false)
			p["link"] = cur


func _trainer_epoch(t: Dictionary) -> void:
	var f := _trainer_filter(t)
	if f.is_empty():
		return
	var samples := _train_samples()
	if samples.is_empty():
		return
	var tp: Dictionary = t["params"]
	var fp: Dictionary = f["params"]
	if not bool(tp["has_state"]):
		tp["vel_w"] = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		tp["vel_b"] = 0.0
		tp["epochs"] = 0
		tp["hist"] = [Neural.filter_loss(fp["w"], float(fp["b"]), samples)]
		tp["has_state"] = true
		tp["link"] = int(f["id"])
	var mom := MOMENTUM if String(tp["mode"]) == "momentum" else 0.0
	var state := {"w": fp["w"], "b": float(fp["b"]), "vw": tp["vel_w"], "vb": float(tp["vel_b"])}
	var loss := Neural.train_epoch(samples, state, LR, mom)
	fp["w"] = state["w"]
	fp["b"] = float(state["b"])
	tp["vel_w"] = state["vw"]
	tp["vel_b"] = float(state["vb"])
	tp["epochs"] = int(tp["epochs"]) + 1
	tp["loss"] = loss
	var hist: Array = tp["hist"]
	hist.append(loss)
	if hist.size() > 400:
		hist.pop_front()
	var all_ok := true
	for s in samples:
		if not Neural.filter_correct(fp["w"], float(fp["b"]), s["cells"], int(s["target"])):
			all_ok = false
			break
	if all_ok:
		var mode := String(tp["mode"])
		if int(tp["best"].get(mode, 0)) == 0:
			tp["best"][mode] = int(tp["epochs"])
		if bool(tp["auto"]):
			tp["auto"] = false
			Sfx.play("unlock", -11)


func _process_trainers(delta: float) -> void:
	var samples := _train_samples()
	if samples.is_empty():
		return
	for t in _mods_of("trainer"):
		var tp: Dictionary = t["params"]
		if not bool(tp["auto"]):
			continue
		var f := _trainer_filter(t)
		if f.is_empty():
			tp["auto"] = false
			continue
		tp["timer"] = float(tp["timer"]) + delta
		var guard := 0
		while bool(tp["auto"]) and float(tp["timer"]) >= TRAIN_TICK and guard < 4:
			tp["timer"] = float(tp["timer"]) - TRAIN_TICK
			guard += 1
			_trainer_epoch(t)
			Sfx.play("train", -20, 1.0 + 0.025 * float(int(tp["epochs"]) % 6))
			_clear_run()
			if int(tp["epochs"]) > 200:
				tp["auto"] = false
		if guard > 0:
			_emit_status_default()


func _any_auto() -> bool:
	for t in _mods_of("trainer"):
		if bool(t["params"]["auto"]):
			return true
	return false


# ---------------------------------------------------------------- geometry helpers

func w2s(p: Vector2) -> Vector2:
	return pan + p * zoom


func s2w(p: Vector2) -> Vector2:
	return (p - pan) / zoom


func _view_center_world() -> Vector2:
	return s2w(size * 0.5)


func _snap(v: Vector2, step: float) -> Vector2:
	return Vector2(snappedf(v.x, step), snappedf(v.y, step))


func _spawn_target(type: String) -> Vector2:
	var c := _view_center_world()
	match type:
		"input":
			return c + Vector2(-260.0, -20.0)
		"pattern":
			return c + Vector2(-280.0, -70.0)
		"lamp":
			return c + Vector2(260.0, -10.0)
		"neuron":
			return c + Vector2(0.0, -20.0)
		"relu":
			return c + Vector2(80.0, 20.0)
		"filter":
			return c + Vector2(60.0, 60.0)
		"trainer":
			return c + Vector2(270.0, -40.0)
	return c


func _spawn_position(type: String) -> Vector2:
	var d: Dictionary = Parts.def(type)
	var dim := Vector2(float(d["w"]), float(d["h"]))
	var target := _spawn_target(type) - dim * 0.5
	var wl := s2w(Vector2(24, 24))
	var wr := s2w(size - Vector2(24, 24))
	# pass 1: free lattice slot inside the visible view, nearest to the part's preferred spot
	var best := _find_free_slot(dim, target, wl, wr, 60.0)
	if best.x != INF:
		spawn_i += 1
		return best
	# pass 2: allow slots slightly outside the visible view (the view pans to show it)
	best = _find_free_slot(dim, target, wl - Vector2(320, 240), wr + Vector2(320, 240), 60.0)
	if best.x != INF:
		spawn_i += 1
		return best
	# last resort: cascaded slot
	spawn_i += 1
	var sx := dim.x + 40.0
	var sy := dim.y + 40.0
	return _snap(target + Vector2(sx * float(spawn_i % 4), sy * float((spawn_i / 4) % 3)), 10.0)


func _find_free_slot(dim: Vector2, target: Vector2, wl: Vector2, wr: Vector2, step: float) -> Vector2:
	var best := Vector2(INF, INF)
	var best_d := INF
	var x := ceilf(wl.x / step) * step
	while x + dim.x <= wr.x + 0.01:
		var y := ceilf(wl.y / step) * step
		while y + dim.y <= wr.y + 0.01:
			var cand := Vector2(x, y)
			if not _overlaps_any(Rect2(cand, dim)):
				var dd := cand.distance_squared_to(target)
				if dd < best_d:
					best_d = dd
					best = cand
			y += step
		x += step
	return best


func _ensure_visible(rect: Rect2) -> void:
	var wl := s2w(Vector2(20, 20))
	var wr := s2w(size - Vector2(20, 20))
	var shift := Vector2.ZERO
	if rect.position.x < wl.x:
		shift.x = rect.position.x - wl.x - 16.0
	elif rect.end.x > wr.x:
		shift.x = rect.end.x - wr.x + 16.0
	if rect.position.y < wl.y:
		shift.y = rect.position.y - wl.y - 16.0
	elif rect.end.y > wr.y:
		shift.y = rect.end.y - wr.y + 16.0
	if shift != Vector2.ZERO:
		pan -= shift * zoom


func _overlaps_any(rect: Rect2) -> bool:
	for m in modules:
		if Parts.rect_of(m).grow(14.0).intersects(rect):
			return true
	return false


func _loc(m: Dictionary, x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(float(m["x"]) + x, float(m["y"]) + y, w, h)


func _stepper_parts(r: Rect2) -> Dictionary:
	return {
		"minus": Rect2(r.position.x, r.position.y, 26.0, r.size.y),
		"val": Rect2(r.position.x + 28.0, r.position.y, r.size.x - 56.0, r.size.y),
		"plus": Rect2(r.end.x - 26.0, r.position.y, 26.0, r.size.y),
	}


func _close_rect(m: Dictionary) -> Rect2:
	return _loc(m, float(Parts.card_size(String(m["type"])).x) - 26.0, 3.0, 22.0, 22.0)


func _neuron_steppers(m: Dictionary) -> Array:
	var out: Array = []
	for i in 3:
		out.append({"key": "w%d" % i, "rect": _loc(m, 46.0, 35.0 + float(i) * 28.0, 116.0, 26.0)})
	out.append({"key": "b", "rect": _loc(m, 46.0, 128.0, 116.0, 26.0)})
	return out


func _relu_buttons(m: Dictionary) -> Array:
	return [
		{"mode": "relu", "rect": _loc(m, 14.0, 36.0, 82.0, 24.0)},
		{"mode": "sigmoid", "rect": _loc(m, 100.0, 36.0, 82.0, 24.0)},
	]


func _lamp_stepper(m: Dictionary) -> Rect2:
	return _loc(m, 78.0, 90.0, 108.0, 26.0)


func _filter_cells(m: Dictionary) -> Array:
	var out: Array = []
	for i in 9:
		var col := i % 3
		var row := i / 3
		out.append(_loc(m, 34.0 + float(col) * 42.0, 40.0 + float(row) * 42.0, 38.0, 38.0))
	return out


func _filter_weight_stepper(m: Dictionary) -> Rect2:
	return _loc(m, 166.0, 52.0, 122.0, 26.0)


func _filter_bias_stepper(m: Dictionary) -> Rect2:
	return _loc(m, 166.0, 104.0, 122.0, 26.0)


func _filter_reset_rect(m: Dictionary) -> Rect2:
	return _loc(m, 166.0, 140.0, 122.0, 30.0)


func _trainer_mode_rect(m: Dictionary, mode: String) -> Rect2:
	if mode == "gd":
		return _loc(m, 14.0, 34.0, 104.0, 26.0)
	return _loc(m, 122.0, 34.0, 120.0, 26.0)


func _trainer_once_rect(m: Dictionary) -> Rect2:
	return _loc(m, 14.0, 66.0, 108.0, 30.0)


func _trainer_auto_rect(m: Dictionary) -> Rect2:
	return _loc(m, 126.0, 66.0, 116.0, 30.0)


func _trainer_chart_rect(m: Dictionary) -> Rect2:
	return _loc(m, 14.0, 124.0, 192.0, 72.0)


func _control_at(m: Dictionary, wp: Vector2) -> Dictionary:
	if _close_rect(m).has_point(wp):
		return {"kind": "close"}
	match String(m["type"]):
		"neuron":
			for s in _neuron_steppers(m):
				var parts := _stepper_parts(s["rect"])
				if (parts["minus"] as Rect2).has_point(wp):
					return {"kind": "stepper", "key": String(s["key"]), "part": "minus"}
				if (parts["plus"] as Rect2).has_point(wp):
					return {"kind": "stepper", "key": String(s["key"]), "part": "plus"}
		"relu":
			for b in _relu_buttons(m):
				if (b["rect"] as Rect2).has_point(wp):
					return {"kind": "relu_mode", "mode": String(b["mode"])}
		"lamp":
			var parts := _stepper_parts(_lamp_stepper(m))
			if (parts["minus"] as Rect2).has_point(wp):
				return {"kind": "stepper", "key": "thr", "part": "minus"}
			if (parts["plus"] as Rect2).has_point(wp):
				return {"kind": "stepper", "key": "thr", "part": "plus"}
		"filter":
			var cells := _filter_cells(m)
			for i in 9:
				if (cells[i] as Rect2).has_point(wp):
					return {"kind": "cell", "idx": i}
			var wp_parts := _stepper_parts(_filter_weight_stepper(m))
			if (wp_parts["minus"] as Rect2).has_point(wp):
				return {"kind": "stepper", "key": "fw", "part": "minus"}
			if (wp_parts["plus"] as Rect2).has_point(wp):
				return {"kind": "stepper", "key": "fw", "part": "plus"}
			var bp := _stepper_parts(_filter_bias_stepper(m))
			if (bp["minus"] as Rect2).has_point(wp):
				return {"kind": "stepper", "key": "fb", "part": "minus"}
			if (bp["plus"] as Rect2).has_point(wp):
				return {"kind": "stepper", "key": "fb", "part": "plus"}
			if _filter_reset_rect(m).has_point(wp):
				return {"kind": "reset"}
		"trainer":
			for mode in ["gd", "momentum"]:
				if _trainer_mode_rect(m, mode).has_point(wp):
					return {"kind": "train_mode", "mode": mode}
			if _trainer_once_rect(m).has_point(wp):
				return {"kind": "train_once"}
			if _trainer_auto_rect(m).has_point(wp):
				return {"kind": "train_auto"}
	return {}


func _all_pins() -> Array:
	var out: Array = []
	for m in modules:
		var d: Dictionary = Parts.def(String(m["type"]))
		for p in d["inputs"]:
			out.append({
				"mod": int(m["id"]), "pin": String(p["name"]), "out": false, "kind": String(p["kind"]),
				"pos": Parts.pin_world(m, String(p["name"]), false),
			})
		for p in d["outputs"]:
			out.append({
				"mod": int(m["id"]), "pin": String(p["name"]), "out": true, "kind": String(p["kind"]),
				"pos": Parts.pin_world(m, String(p["name"]), true),
			})
	return out


func _pin_at(wp: Vector2, radius: float) -> Dictionary:
	var best := {}
	var bd := radius
	for p in _all_pins():
		var d: float = wp.distance_to(p["pos"])
		if d <= bd:
			bd = d
			best = p
	return best


# ---------------------------------------------------------------- input handling

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		mouse_local = event.position
		_on_motion(event.position)
	elif event is InputEventMouseButton:
		mouse_local = event.position
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			if event.pressed:
				_zoom_at(event.position, 1.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if event.pressed:
				_zoom_at(event.position, 1.0 / 1.1)
		elif event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				_on_left_press(event.position)
			else:
				_on_left_release(event.position)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			if event.pressed:
				_on_right_press(event.position)
		elif event.button_index == MOUSE_BUTTON_MIDDLE:
			if event.pressed:
				drag_mode = "pan"
				drag_start_mouse = event.position
				drag_start_pan = pan
				drag_moved = false
			elif drag_mode == "pan":
				drag_mode = ""


func _zoom_at(pos: Vector2, factor: float) -> void:
	var before := s2w(pos)
	zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	pan = pos - before * zoom
	_update_hover(pos)


func _on_left_press(pos: Vector2) -> void:
	var wp := s2w(pos)
	if drag_mode != "":
		drag_mode = ""
		wire_from = {}
	for i in range(modules.size() - 1, -1, -1):
		var m: Dictionary = modules[i]
		if Parts.rect_of(m).has_point(wp):
			var ctl := _control_at(m, wp)
			if not ctl.is_empty():
				selected_mod = int(m["id"])
				selected_wire = -1
				_apply_control(m, ctl)
				_update_hover(pos)
				return
			break
	var pin := _pin_at(wp, 12.0 / zoom)
	if not pin.is_empty():
		selected_mod = int(pin["mod"])
		selected_wire = -1
		drag_mode = "wire"
		wire_from = {"mod": int(pin["mod"]), "pin": String(pin["pin"]), "out": bool(pin["out"]), "kind": String(pin["kind"])}
		wire_cursor = wp
		_update_hover(pos)
		return
	for i in range(modules.size() - 1, -1, -1):
		var m3: Dictionary = modules[i]
		if Parts.rect_of(m3).has_point(wp):
			selected_mod = int(m3["id"])
			selected_wire = -1
			modules.remove_at(i)
			modules.append(m3)
			drag_mode = "mod"
			drag_mod = int(m3["id"])
			drag_grab = wp - Vector2(float(m3["x"]), float(m3["y"]))
			drag_start_mouse = pos
			drag_moved = false
			_update_hover(pos)
			return
	var wid := _wire_at(wp)
	if wid >= 0:
		selected_wire = wid
		selected_mod = -1
		Sfx.play("click", -14)
		_update_hover(pos)
		return
	selected_mod = -1
	selected_wire = -1
	drag_mode = "pan"
	drag_start_mouse = pos
	drag_start_pan = pan
	drag_moved = false
	_update_hover(pos)


func _on_left_release(pos: Vector2) -> void:
	if drag_mode == "wire":
		_finish_wire_at(s2w(pos))
	elif drag_mode == "mod":
		if drag_moved and drag_mod >= 0:
			var m := _mod_by_id(drag_mod)
			if not m.is_empty():
				var sn := _snap(Vector2(float(m["x"]), float(m["y"])), 10.0)
				m["x"] = sn.x
				m["y"] = sn.y
			_on_edited()
	drag_mode = ""
	wire_from = {}
	_update_hover(pos)


func _on_right_press(pos: Vector2) -> void:
	drag_mode = ""
	wire_from = {}
	var wp := s2w(pos)
	var wid := _wire_at(wp)
	if wid >= 0:
		_remove_wire_by_id(wid)
		_update_hover(pos)


func _on_motion(pos: Vector2) -> void:
	if drag_mode == "wire":
		wire_cursor = s2w(pos)
		hover_pin = _pin_at(wire_cursor, 16.0 / zoom)
		hover_ctl = {}
		hover_mod = -1
		_update_cursor()
		return
	if drag_mode == "mod":
		if pos.distance_to(drag_start_mouse) > 2.0:
			drag_moved = true
		if drag_moved:
			var m := _mod_by_id(drag_mod)
			if not m.is_empty():
				var sn := _snap(s2w(pos) - drag_grab, 10.0)
				m["x"] = sn.x
				m["y"] = sn.y
		_update_cursor()
		return
	if drag_mode == "pan":
		if pos.distance_to(drag_start_mouse) > 3.0:
			drag_moved = true
		if drag_moved:
			pan = drag_start_pan + (pos - drag_start_mouse)
		_update_cursor()
		return
	_update_hover(pos)


func _update_hover(pos: Vector2) -> void:
	var wp := s2w(pos)
	hover_pin = {}
	hover_ctl = {}
	hover_mod = -1
	hover_wire = -1
	var pin := _pin_at(wp, 12.0 / zoom)
	if not pin.is_empty():
		hover_pin = pin
		hover_mod = int(pin["mod"])
	else:
		var found_ctl := false
		for i in range(modules.size() - 1, -1, -1):
			var m: Dictionary = modules[i]
			if not Parts.rect_of(m).has_point(wp):
				continue
			hover_mod = int(m["id"])
			var ctl := _control_at(m, wp)
			if not ctl.is_empty():
				ctl["mod"] = int(m["id"])
				hover_ctl = ctl
				found_ctl = true
			break
		if not found_ctl and hover_mod < 0:
			hover_wire = _wire_at(wp)
	_update_cursor()


func _update_cursor() -> void:
	if drag_mode == "wire":
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	elif drag_mode == "mod" or drag_mode == "pan":
		mouse_default_cursor_shape = Control.CURSOR_DRAG
	elif not hover_pin.is_empty() or not hover_ctl.is_empty() or hover_wire >= 0:
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	elif hover_mod >= 0:
		mouse_default_cursor_shape = Control.CURSOR_DRAG
	else:
		mouse_default_cursor_shape = Control.CURSOR_ARROW


# ---------------------------------------------------------------- wires

func _bezier_pts(p0: Vector2, p3: Vector2) -> PackedVector2Array:
	var c := clampf(absf(p3.x - p0.x) * 0.45, 46.0, 200.0)
	var cp1 := p0 + Vector2(c, 0.0)
	var cp2 := p3 - Vector2(c, 0.0)
	var pts := PackedVector2Array()
	for i in 21:
		var t := float(i) / 20.0
		var u := 1.0 - t
		pts.append(p0 * (u * u * u) + cp1 * (3.0 * u * u * t) + cp2 * (3.0 * u * t * t) + p3 * (t * t * t))
	return pts


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	if l2 <= 0.0001:
		return p.distance_to(a)
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _wire_at(wp: Vector2) -> int:
	var ms := wp * zoom
	var thresh := 8.0
	for w in wires:
		var a := _mod_by_id(int(w["from"][0]))
		var b := _mod_by_id(int(w["to"][0]))
		if a.is_empty() or b.is_empty():
			continue
		var p0 := Parts.pin_world(a, String(w["from"][1]), true)
		var p3 := Parts.pin_world(b, String(w["to"][1]), false)
		var pts := _bezier_pts(p0, p3)
		var prev := pts[0] * zoom
		for i in range(1, pts.size()):
			var cur := pts[i] * zoom
			if _seg_dist(ms, prev, cur) <= thresh:
				return int(w["id"])
			prev = cur
	return -1


func _is_compatible(start: Dictionary, p: Dictionary) -> bool:
	if p["out"] == bool(start["out"]):
		return false
	if int(p["mod"]) == int(start["mod"]):
		return false
	if String(p["kind"]) != String(start["kind"]):
		return false
	if String(start["kind"]) == Parts.K_LEARN:
		var out_p: Dictionary = start if bool(start["out"]) else p
		var in_p: Dictionary = p if bool(start["out"]) else start
		var om := _mod_by_id(int(out_p["mod"]))
		var im := _mod_by_id(int(in_p["mod"]))
		if om.is_empty() or im.is_empty():
			return false
		if String(om["type"]) != "trainer" or String(im["type"]) != "filter":
			return false
	return true


func _wire_target_info(wp: Vector2) -> Dictionary:
	var pin := _pin_at(wp, 16.0 / zoom)
	var valid := false
	if not pin.is_empty() and not wire_from.is_empty():
		valid = _is_compatible(wire_from, pin)
	return {"pin": pin, "valid": valid}


func _finish_wire_at(wp: Vector2) -> void:
	if wire_from.is_empty():
		return
	var start := wire_from
	var target_pin := _pin_at(wp, 15.0 / zoom)
	if target_pin.is_empty():
		return
	if not _is_compatible(start, target_pin):
		return
	var out_p: Dictionary = start if bool(start["out"]) else target_pin
	var in_p: Dictionary = target_pin if bool(start["out"]) else start
	var out_id := int(out_p["mod"])
	var out_pin := String(out_p["pin"])
	var in_id := int(in_p["mod"])
	var in_pin := String(in_p["pin"])
	var keep: Array = []
	for w in wires:
		if int(w["to"][0]) == in_id and String(w["to"][1]) == in_pin:
			if int(w["from"][0]) == out_id and String(w["from"][1]) == out_pin:
				return
			continue
		keep.append(w)
	var nw := {
		"id": next_wid, "from": [out_id, out_pin], "to": [in_id, in_pin],
		"kind": String(out_p["kind"]),
	}
	next_wid += 1
	wires = keep
	wires.append(nw)
	_validate_trainers()
	_on_edited()
	Sfx.play("click", -8, 1.25)


func _remove_wire_by_id(wid: int) -> void:
	var keep: Array = []
	var removed := false
	for w in wires:
		if int(w["id"]) == wid:
			removed = true
			continue
		keep.append(w)
	if not removed:
		return
	wires = keep
	if selected_wire == wid:
		selected_wire = -1
	_validate_trainers()
	_on_edited()
	Sfx.play("reset", -16)


# ---------------------------------------------------------------- controls

func _step_val(v: float, dir: float, step: float, lim: float) -> float:
	var nv := clampf(snappedf(v + dir * step, step), -lim, lim)
	if absf(nv) < 0.0001:
		nv = 0.0
	return nv


func _apply_control(m: Dictionary, ctl: Dictionary) -> void:
	var p: Dictionary = m["params"]
	var kind := String(ctl["kind"])
	if kind == "close":
		delete_module(int(m["id"]))
		return
	match kind:
		"stepper":
			var dir := 1.0 if String(ctl["part"]) == "plus" else -1.0
			match String(ctl["key"]):
				"w0", "w1", "w2":
					var i := int(String(ctl["key"]).substr(1))
					p["w"][i] = _step_val(float(p["w"][i]), dir, Parts.NEURON_STEP, Parts.NEURON_RANGE)
					Sfx.play("step", -17)
				"b":
					p["b"] = _step_val(float(p["b"]), dir, Parts.NEURON_STEP, Parts.NEURON_RANGE)
					Sfx.play("step", -17)
				"thr":
					p["thr"] = _step_val(float(p["thr"]), dir, Parts.LAMP_STEP, Parts.LAMP_RANGE)
					Sfx.play("step", -17)
				"fw":
					var sel := int(p["sel"])
					p["w"][sel] = _step_val(float(p["w"][sel]), dir, Parts.FILTER_STEP, Parts.FILTER_RANGE)
					_notify_filter_changed(int(m["id"]))
					Sfx.play("step", -17)
				"fb":
					p["b"] = _step_val(float(p["b"]), dir, Parts.FILTER_STEP, Parts.FILTER_RANGE)
					_notify_filter_changed(int(m["id"]))
					Sfx.play("step", -17)
			_on_edited()
		"relu_mode":
			if String(p["mode"]) != String(ctl["mode"]):
				p["mode"] = String(ctl["mode"])
				Sfx.play("click", -12)
				_on_edited()
		"cell":
			if int(p["sel"]) != int(ctl["idx"]):
				p["sel"] = int(ctl["idx"])
				Sfx.play("cell", -14)
			selected_mod = int(m["id"])
		"reset":
			p["w"] = Parts.FILTER_INIT.duplicate()
			p["b"] = 0.0
			_notify_filter_changed(int(m["id"]))
			if chapter_index == 4:
				reset_clicked = true
			Sfx.play("reset", -12)
			_on_edited()
		"train_mode":
			if String(p["mode"]) != String(ctl["mode"]):
				p["mode"] = String(ctl["mode"])
				_reset_trainer(m, false)
				Sfx.play("click", -12)
				_on_edited()
		"train_once":
			var f := _trainer_filter(m)
			if f.is_empty() or _train_samples().is_empty():
				Sfx.play("reset", -20)
				return
			_trainer_epoch(m)
			_on_edited()
		"train_auto":
			if bool(p["auto"]):
				p["auto"] = false
				Sfx.play("click", -12)
				return
			var f2 := _trainer_filter(m)
			if f2.is_empty() or _train_samples().is_empty():
				Sfx.play("reset", -20)
				return
			p["auto"] = true
			p["timer"] = 0.0
			Sfx.play("click", -10)


func _is_hovered(m: Dictionary, kind: String, key: String = "", part: String = "", mode: String = "", idx: int = -1) -> bool:
	if hover_ctl.is_empty() or int(hover_ctl.get("mod", -1)) != int(m["id"]):
		return false
	if String(hover_ctl.get("kind", "")) != kind:
		return false
	if key != "" and String(hover_ctl.get("key", "")) != key:
		return false
	if part != "" and String(hover_ctl.get("part", "")) != part:
		return false
	if mode != "" and String(hover_ctl.get("mode", "")) != mode:
		return false
	if idx >= 0 and int(hover_ctl.get("idx", -1)) != idx:
		return false
	return true


func _mod_out(m: Dictionary) -> Dictionary:
	if not has_sim:
		return {}
	var v = sim_vals.get(int(m["id"]), null)
	if v == null:
		return {}
	return v["out"]


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), C_BG, true)
	_draw_grid()
	draw_set_transform(pan, 0.0, Vector2(zoom, zoom))
	for w in wires:
		_draw_wire(w)
	for m in modules:
		_draw_module(m, int(m["id"]) == selected_mod)
	_draw_value_chips()
	if drag_mode == "wire":
		_draw_wire_preview()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_draw_overlays()


func _draw_grid() -> void:
	var wl := s2w(Vector2.ZERO)
	var wr := s2w(size)
	var x0 := floorf(wl.x / 20.0) * 20.0
	var y0 := floorf(wl.y / 20.0) * 20.0
	var x := x0
	while x <= wr.x + 0.01:
		var major := absf(fmod(x, 100.0)) < 0.01
		var sx := pan.x + x * zoom
		draw_line(Vector2(sx, 0), Vector2(sx, size.y), Color(1, 1, 1, 0.055 if major else 0.028), 1.0)
		x += 20.0
	var y := y0
	while y <= wr.y + 0.01:
		var major := absf(fmod(y, 100.0)) < 0.01
		var sy := pan.y + y * zoom
		draw_line(Vector2(0, sy), Vector2(size.x, sy), Color(1, 1, 1, 0.055 if major else 0.028), 1.0)
		y += 20.0
	# faint origin cross
	var o := w2s(Vector2.ZERO)
	if o.x > -50.0 and o.x < size.x + 50.0 and o.y > -50.0 and o.y < size.y + 50.0:
		draw_line(Vector2(o.x - 14, o.y), Vector2(o.x + 14, o.y), Color(1, 1, 1, 0.14), 1.0)
		draw_line(Vector2(o.x, o.y - 14), Vector2(o.x, o.y + 14), Color(1, 1, 1, 0.14), 1.0)


func _draw_wire(w: Dictionary) -> void:
	var a := _mod_by_id(int(w["from"][0]))
	var b := _mod_by_id(int(w["to"][0]))
	if a.is_empty() or b.is_empty():
		return
	var p0 := Parts.pin_world(a, String(w["from"][1]), true)
	var p3 := Parts.pin_world(b, String(w["to"][1]), false)
	var pts := _bezier_pts(p0, p3)
	var kind := String(w["kind"])
	var col: Color = Parts.KIND_COLOR.get(kind, Gfx.CYAN)
	var sel := int(w["id"]) == selected_wire
	col.a = 0.95 if sel else 0.62
	var width := 4.6 if kind == Parts.K_PAT else (3.0 if kind == Parts.K_LEARN else 3.4)
	if sel:
		draw_polyline(pts, Color(col.r, col.g, col.b, 0.2), width + 7.0, true)
	draw_polyline(pts, col, width, true)
	if running or _any_auto():
		var t := fmod(anim_t * 0.8 + float(int(w["id"])) * 0.23, 1.0)
		var fi := t * float(pts.size() - 1)
		var i0 := int(floor(fi))
		var i1 := mini(i0 + 1, pts.size() - 1)
		var pp := pts[i0].lerp(pts[i1], fi - float(i0))
		Gfx.glow(self, pp, 7.0, col, 0.5, 2)
		Gfx.circle(self, pp, 3.2, Color(1, 1, 1, 0.9))


func _draw_wire_preview() -> void:
	if wire_from.is_empty():
		return
	var a := _mod_by_id(int(wire_from["mod"]))
	if a.is_empty():
		return
	var p0 := Parts.pin_world(a, String(wire_from["pin"]), bool(wire_from["out"]))
	var target := _wire_target_info(wire_cursor)
	var tp: Dictionary = target["pin"]
	var p3: Vector2 = wire_cursor
	var col: Color = Parts.KIND_COLOR.get(String(wire_from["kind"]), Gfx.CYAN)
	if not tp.is_empty():
		p3 = tp["pos"]
		col = Gfx.GREEN if bool(target["valid"]) else Gfx.RED
	else:
		col.a = 0.72
	var pts := _bezier_pts(p0, p3)
	draw_polyline(pts, col, 3.4, true)
	Gfx.circle(self, p3, 4.6, col)


func _draw_module(m: Dictionary, selected: bool) -> void:
	_draw_card(m, selected)
	match String(m["type"]):
		"input":
			_draw_input(m)
		"pattern":
			_draw_pattern(m)
		"neuron":
			_draw_neuron(m)
		"relu":
			_draw_relu(m)
		"lamp":
			_draw_lamp(m)
		"filter":
			_draw_filter(m)
		"trainer":
			_draw_trainer(m)
	_draw_pins(m)


func _draw_card(m: Dictionary, selected: bool) -> void:
	var d: Dictionary = Parts.def(String(m["type"]))
	var r := Parts.rect_of(m)
	var accent: Color = d["accent"]
	Gfx.rrect(self, Rect2(r.position.x + 4.0, r.position.y + 5.0, r.size.x, r.size.y), Color(0, 0, 0, 0.35), 14.0)
	Gfx.rrect(self, r, C_CARD, 14.0, accent if selected else Color(1, 1, 1, 0.10), 2 if selected else 1)
	Gfx.rrect_top(self, Rect2(r.position.x, r.position.y, r.size.x, 28.0), C_HEADER, 14.0)
	Gfx.line(self, Vector2(r.position.x + 12.0, r.position.y + 28.0), Vector2(r.end.x - 12.0, r.position.y + 28.0), Color(accent.r, accent.g, accent.b, 0.35), 1.2)
	Gfx.circle(self, Vector2(r.position.x + 16.0, r.position.y + 14.0), 4.5, accent)
	var title := Parts.title(m)
	Gfx.text(self, Vector2(r.position.x + 26.0, r.position.y + 6.0), title, 13.5, Gfx.TEXT, true)
	var tx := r.position.x + 26.0 + Gfx.tw(title, 13.5, true) + 8.0
	var en := String(d["en"])
	if tx + Gfx.tw(en, 9.0, true) <= r.end.x - 32.0:
		Gfx.text(self, Vector2(tx, r.position.y + 9.0), en, 9.0, Color(accent.r, accent.g, accent.b, 0.85), true)
	var cr := _close_rect(m)
	var chov := _is_hovered(m, "close")
	if chov:
		Gfx.rrect(self, cr, Color(1, 1, 1, 0.12), 6.0)
	Gfx.text_c(self, cr, "×", 15.0, Gfx.TEXT if chov else Gfx.MUTED, true)


func _draw_stepper(r: Rect2, val_text: String, m: Dictionary, key: String, accent: Color, enabled: bool = true) -> void:
	var parts := _stepper_parts(r)
	Gfx.rrect(self, r, Color(0.03, 0.055, 0.10, 0.92), 7.0, Color(1, 1, 1, 0.09), 1)
	for side in ["minus", "plus"]:
		var br: Rect2 = parts[side]
		var hov := enabled and _is_hovered(m, "stepper", key, side)
		Gfx.rrect(self, br, Color(accent.r, accent.g, accent.b, 0.38) if hov else Color(1, 1, 1, 0.05), 6.0)
		var glyph := "−" if side == "minus" else "+"
		Gfx.text_c(self, br, glyph, 16.0, accent if enabled else Color(accent.r, accent.g, accent.b, 0.3), true)
	Gfx.text_c(self, parts["val"], val_text, 12.0, Gfx.TEXT if enabled else Gfx.MUTED, true)


func _draw_toggle(r: Rect2, label: String, active: bool, hovered: bool, accent: Color, enabled: bool = true, font_size: int = 11) -> void:
	var bg := Color(1, 1, 1, 0.05)
	var bd := Color(accent.r, accent.g, accent.b, 0.28)
	var fg := Gfx.TEXT_SOFT
	if active:
		bg = accent
		bd = accent
		fg = Color(0.03, 0.05, 0.09)
	elif hovered and enabled:
		bg = Color(1, 1, 1, 0.10)
		bd = Color(accent.r, accent.g, accent.b, 0.6)
		fg = Gfx.TEXT
	if not enabled:
		fg = Color(fg.r, fg.g, fg.b, 0.3)
		bg = Color(bg.r, bg.g, bg.b, bg.a * 0.5)
		bd = Color(bd.r, bd.g, bd.b, bd.a * 0.45)
	Gfx.rrect(self, r, bg, 7.0, bd, 1)
	Gfx.text_c(self, r, label, font_size, fg, true)


func _draw_pins(m: Dictionary) -> void:
	var d: Dictionary = Parts.def(String(m["type"]))
	for p in d["inputs"]:
		_draw_one_pin({
			"mod": int(m["id"]), "pin": String(p["name"]), "out": false, "kind": String(p["kind"]),
			"pos": Parts.pin_world(m, String(p["name"]), false),
		})
	for p in d["outputs"]:
		_draw_one_pin({
			"mod": int(m["id"]), "pin": String(p["name"]), "out": true, "kind": String(p["kind"]),
			"pos": Parts.pin_world(m, String(p["name"]), true),
		})


func _draw_one_pin(p: Dictionary) -> void:
	var c: Vector2 = p["pos"]
	var kind := String(p["kind"])
	var col: Color = Parts.KIND_COLOR.get(kind, Gfx.CYAN)
	var hov := not hover_pin.is_empty() and int(hover_pin.get("mod", -1)) == int(p["mod"]) and String(hover_pin.get("pin", "")) == String(p["pin"]) and bool(hover_pin.get("out", false)) == bool(p["out"])
	if drag_mode == "wire":
		if hov:
			var tv := _wire_target_info(wire_cursor)
			Gfx.ring(self, c, 12.5, Gfx.GREEN if bool(tv["valid"]) else Gfx.RED, 2.4)
		elif _is_compatible(wire_from, p):
			var pulse := 0.5 + 0.5 * sin(anim_t * 5.0)
			Gfx.ring(self, c, 10.5 + pulse * 1.5, Color(col.r, col.g, col.b, 0.55 + 0.3 * pulse), 1.8)
	elif hov:
		Gfx.ring(self, c, 11.0, Color(1, 1, 1, 0.75), 1.8)
	if kind == Parts.K_PAT:
		var pts := PackedVector2Array([c + Vector2(0, -8.5), c + Vector2(8.5, 0), c + Vector2(0, 8.5), c + Vector2(-8.5, 0)])
		draw_colored_polygon(pts, Color(0.045, 0.075, 0.13, 1))
		var loop := PackedVector2Array([c + Vector2(0, -8.5), c + Vector2(8.5, 0), c + Vector2(0, 8.5), c + Vector2(-8.5, 0), c + Vector2(0, -8.5)])
		draw_polyline(loop, col, 2.2, true)
	elif kind == Parts.K_LEARN:
		Gfx.rrect(self, Rect2(c.x - 6.0, c.y - 6.0, 12.0, 12.0), Color(0.045, 0.075, 0.13, 1), 2.5, col, 2.0)
	else:
		Gfx.circle(self, c, 6.2, Color(0.045, 0.075, 0.13, 1))
		Gfx.ring(self, c, 6.2, col, 2.0)
		Gfx.circle(self, c, 1.8, col)


func _draw_input(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("input")["accent"]
	Gfx.text(self, Vector2(ox + 12.0, oy + 38.0), "테스트 값을", 10.5, Gfx.MUTED)
	Gfx.text(self, Vector2(ox + 12.0, oy + 53.0), "A · B 핀으로", 10.5, Gfx.MUTED)
	Gfx.text(self, Vector2(ox + 12.0, oy + 68.0), "보냅니다", 10.5, Gfx.MUTED)
	Gfx.text_r(self, ox + r.size.x - 14.0, oy + 42.0, "A", 11.5, accent, true)
	Gfx.text_r(self, ox + r.size.x - 14.0, oy + 70.0, "B", 11.5, accent, true)


func _draw_pattern(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("pattern")["accent"]
	var cells: Array = []
	var o := _mod_out(m)
	if o.has("P"):
		cells = o["P"]
	for i in 9:
		var col := i % 3
		var row := i / 3
		var cr := Rect2(ox + 20.0 + float(col) * 21.0, oy + 46.0 + float(row) * 21.0, 18.0, 18.0)
		var on := cells.size() >= 9 and float(cells[i]) > 0.5
		Gfx.rrect(self, cr, Color(accent.r, accent.g, accent.b, 0.85) if on else Color(0.06, 0.09, 0.15, 1), 4.0, Color(accent.r, accent.g, accent.b, 0.7 if on else 0.18), 1)
	Gfx.text(self, Vector2(ox + 20.0, oy + 112.0), "3×3 패턴", 10.0, Gfx.MUTED)
	Gfx.text_r(self, ox + r.size.x - 14.0, oy + 58.0, "P", 11.0, accent, true)


func _draw_neuron(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("neuron")["accent"]
	var p: Dictionary = m["params"]
	var steppers := _neuron_steppers(m)
	for i in 3:
		Gfx.text(self, Vector2(ox + 12.0, oy + 48.0 + float(i) * 28.0 - 8.0), "in%d" % (i + 1), 10.5, Gfx.TEXT_SOFT, true)
		_draw_stepper(steppers[i]["rect"], Gfx.fmt_steps(float(p["w"][i])), m, "w%d" % i, accent)
	Gfx.text(self, Vector2(ox + 12.0, oy + 135.0), "b", 11.5, Gfx.AMBER, true)
	_draw_stepper(steppers[3]["rect"], Gfx.fmt_steps(float(p["b"])), m, "b", accent)
	var sc := Vector2(ox + 202.0, oy + 76.0)
	Gfx.glow(self, sc, 26.0, accent, 0.22, 3)
	Gfx.circle(self, sc, 20.0, Color(0.06, 0.10, 0.18, 1))
	Gfx.ring(self, sc, 20.0, accent, 2.0)
	Gfx.text_c(self, Rect2(sc.x - 20.0, sc.y - 20.0, 40.0, 40.0), "Σ", 20.0, accent, true)
	var lr := Rect2(ox + 172.0, oy + 104.0, 60.0, 24.0)
	Gfx.rrect(self, lr, Color(0.04, 0.07, 0.12, 0.92), 7.0, Color(accent.r, accent.g, accent.b, 0.35), 1)
	var ztxt := "—"
	var o := _mod_out(m)
	if o.has("z"):
		ztxt = Gfx.fmt_short(float(o["z"]))
	Gfx.text_c(self, lr, ztxt, 11.5, accent if has_sim else Gfx.MUTED, true)


func _draw_relu(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("relu")["accent"]
	var p: Dictionary = m["params"]
	for b in _relu_buttons(m):
		var mode := String(b["mode"])
		var label := "ReLU" if mode == "relu" else "Sigmoid"
		_draw_toggle(b["rect"], label, String(p["mode"]) == mode, _is_hovered(m, "relu_mode", "", "", mode), accent, true, 11)
	Gfx.text(self, Vector2(ox + 12.0, oy + 76.0), "x", 11.0, Gfx.TEXT_SOFT, true)
	Gfx.text_r(self, ox + r.size.x - 12.0, oy + 76.0, "y", 11.0, accent, true)
	var txt := "y = —"
	var col := Gfx.MUTED
	var o := _mod_out(m)
	if o.has("y"):
		txt = "y = %s" % Gfx.fmt_short(float(o["y"]))
		col = accent
	Gfx.text_c(self, Rect2(ox + 24.0, oy + 96.0, r.size.x - 48.0, 22.0), txt, 11.5, col, true)


func _draw_lamp(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("lamp")["accent"]
	var on := has_sim and bool(sim_lamps.get(int(m["id"]), false))
	var lc := Vector2(ox + 158.0, oy + 63.0)
	if on:
		Gfx.glow(self, lc, 44.0, Gfx.AMBER, 0.55, 5)
		Gfx.circle(self, lc, 15.0, Gfx.AMBER.lightened(0.18))
		Gfx.ring(self, lc, 15.0, Color(1, 1, 1, 0.55), 1.8)
		Gfx.circle(self, lc + Vector2(-4.0, -4.0), 4.0, Color(1, 1, 1, 0.55))
	else:
		Gfx.circle(self, lc, 15.0, Color(0.04, 0.065, 0.11, 1))
		Gfx.ring(self, lc, 15.0, Color(1, 1, 1, 0.18), 1.9)
	Gfx.text_c(self, Rect2(ox + 84.0, oy + 51.0, 60.0, 24.0), "ON" if on else "OFF", 14.0, Gfx.AMBER if on else Gfx.MUTED, true)
	Gfx.text(self, Vector2(ox + 12.0, oy + 56.0), "x", 11.0, Gfx.TEXT_SOFT, true)
	Gfx.text(self, Vector2(ox + 12.0, oy + 95.0), "문턱값", 11.0, Gfx.MUTED, true)
	_draw_stepper(_lamp_stepper(m), Gfx.fmt_steps(float(m["params"]["thr"])), m, "thr", accent)


func _draw_filter(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("filter")["accent"]
	var p: Dictionary = m["params"]
	var wts: Array = p["w"]
	var sel := int(p["sel"])
	var cells := _filter_cells(m)
	for i in 9:
		var cr: Rect2 = cells[i]
		var wv := float(wts[i])
		Gfx.rrect(self, cr, Color(0.06, 0.09, 0.15, 1), 6.0, Gfx.AMBER if i == sel else (Color(1, 1, 1, 0.34) if _is_hovered(m, "cell", "", "", "", i) else Color(1, 1, 1, 0.09)), 2 if i == sel else 1)
		if wv > 0.001:
			Gfx.rrect(self, cr.grow(-2.0), Color(Gfx.CYAN.r, Gfx.CYAN.g, Gfx.CYAN.b, clampf(0.14 + absf(wv) * 0.28, 0.0, 0.62)), 5.0)
		elif wv < -0.001:
			Gfx.rrect(self, cr.grow(-2.0), Color(Gfx.RED.r, Gfx.RED.g, Gfx.RED.b, clampf(0.14 + absf(wv) * 0.28, 0.0, 0.62)), 5.0)
		Gfx.text_c(self, cr, Gfx.fmt_steps(wv), 10.5, Gfx.TEXT if absf(wv) > 0.001 else Gfx.MUTED, true)
	Gfx.text(self, Vector2(ox + 10.0, oy + 58.0), "P", 11.0, accent, true)
	Gfx.text(self, Vector2(ox + 10.0, oy + 174.0), "learn", 9.5, Parts.KIND_COLOR["learn"], true)
	Gfx.text_r(self, ox + r.size.x - 14.0, oy + 58.0, "z", 11.0, Gfx.TEXT_SOFT, true)
	Gfx.text(self, Vector2(ox + 166.0, oy + 35.0), "선택한 칸 %d" % (sel + 1), 10.5, Gfx.MUTED, true)
	_draw_stepper(_filter_weight_stepper(m), Gfx.fmt_steps(float(wts[sel])), m, "fw", accent)
	Gfx.text(self, Vector2(ox + 166.0, oy + 88.0), "편향 b", 10.5, Gfx.MUTED, true)
	_draw_stepper(_filter_bias_stepper(m), Gfx.fmt_steps(float(p["b"])), m, "fb", accent)
	var rr := _filter_reset_rect(m)
	Gfx.button(self, rr, "가중치 초기화", accent, "outline", _is_hovered(m, "reset"), true, 11)


func _draw_trainer(m: Dictionary) -> void:
	var r := Parts.rect_of(m)
	var ox := r.position.x
	var oy := r.position.y
	var accent: Color = Parts.def("trainer")["accent"]
	var p: Dictionary = m["params"]
	var f := _trainer_filter(m)
	var linked := not f.is_empty()
	var has_samples := not _train_samples().is_empty()
	var ready := linked and has_samples
	var mode := String(p["mode"])
	_draw_toggle(_trainer_mode_rect(m, "gd"), "GD", mode == "gd", _is_hovered(m, "train_mode", "", "", "gd"), accent, true, 11)
	_draw_toggle(_trainer_mode_rect(m, "momentum"), "Momentum", mode == "momentum", _is_hovered(m, "train_mode", "", "", "momentum"), accent, true, 11)
	var auto_on := bool(p["auto"])
	_draw_toggle(_trainer_once_rect(m), "학습 1회", false, _is_hovered(m, "train_once"), accent, ready, 11)
	_draw_toggle(_trainer_auto_rect(m), "■ 정지" if auto_on else "자동 학습", auto_on, _is_hovered(m, "train_auto"), accent, ready, 11)
	Gfx.text(self, Vector2(ox + 14.0, oy + 102.0), "에포크 %d" % int(p["epochs"]), 11.5, Gfx.TEXT_SOFT, true)
	var losstxt := "손실 —"
	if int(p["epochs"]) > 0:
		losstxt = "손실 %.3f" % float(p["loss"])
	Gfx.text_r(self, ox + r.size.x - 14.0, oy + 102.0, losstxt, 11.5, accent, true)
	_draw_loss_chart(m)
	var stxt := ""
	var scol := Gfx.MUTED
	if not linked:
		stxt = "필터 learn 포트에 연결하세요"
		scol = Gfx.AMBER
	elif not has_samples:
		stxt = "이 장에는 패턴 데이터가 없습니다"
	else:
		var best: Dictionary = p["best"]
		var g := int(best.get("gd", 0))
		var mo := int(best.get("momentum", 0))
		if g > 0 or mo > 0:
			var bits: Array = []
			if g > 0:
				bits.append("GD %dep" % g)
			if mo > 0:
				bits.append("Mom %dep" % mo)
			stxt = "→ 필터 #%d · %s" % [int(f["num"]), " / ".join(bits)]
			scol = accent
		elif auto_on:
			stxt = "→ 필터 #%d · 학습 중…" % int(f["num"])
			scol = accent
		else:
			stxt = "→ 필터 #%d 준비됨" % int(f["num"])
			scol = Gfx.TEXT_SOFT
	Gfx.text(self, Vector2(ox + 14.0, oy + 203.0), stxt, 10.5, scol, true)
	Gfx.text_r(self, ox + r.size.x - 14.0, oy + 152.0, "teach", 9.5, Parts.KIND_COLOR["learn"], true)


func _draw_loss_chart(m: Dictionary) -> void:
	var r := _trainer_chart_rect(m)
	var accent: Color = Parts.def("trainer")["accent"]
	Gfx.rrect(self, r, Color(0.025, 0.045, 0.085, 0.95), 8.0, Color(1, 1, 1, 0.08), 1)
	var hist: Array = m["params"]["hist"]
	if hist.is_empty():
		Gfx.text_c(self, Rect2(r.position.x, r.position.y + 14.0, r.size.x, 18.0), "자동 학습을 누르면", 10.0, Gfx.MUTED)
		Gfx.text_c(self, Rect2(r.position.x, r.position.y + 34.0, r.size.x, 18.0), "손실 곡선이 그려집니다", 10.0, Gfx.MUTED)
		return
	var inner := r.grow(-8.0)
	var maxv := 0.05
	for v in hist:
		maxv = maxf(maxv, float(v))
	maxv *= 1.1
	draw_line(Vector2(inner.position.x, inner.end.y), Vector2(inner.end.x, inner.end.y), Color(1, 1, 1, 0.14), 1.0)
	var pts := PackedVector2Array()
	var n := hist.size()
	for i in n:
		var tx := float(i) / float(maxi(n - 1, 1))
		var ty := clampf(float(hist[i]) / maxv, 0.0, 1.0)
		pts.append(Vector2(inner.position.x + tx * inner.size.x, inner.end.y - ty * inner.size.y))
	if pts.size() >= 2:
		draw_polyline(pts, Color(accent.r, accent.g, accent.b, 0.92), 2.0, true)
	Gfx.circle(self, pts[pts.size() - 1], 3.0, Gfx.AMBER)


func _draw_value_chips() -> void:
	if not has_sim:
		return
	for m in modules:
		var d: Dictionary = Parts.def(String(m["type"]))
		var o := _mod_out(m)
		for p in d["outputs"]:
			if String(p["kind"]) != Parts.K_NUM:
				continue
			var nm := String(p["name"])
			if not o.has(nm):
				continue
			var txt := Gfx.fmt_short(float(o[nm]))
			var cr := Rect2(float(m["x"]) + float(d["w"]) + 8.0, float(m["y"]) + float(p["y"]) - 11.0, 46.0, 22.0)
			Gfx.rrect(self, cr, Color(0.04, 0.065, 0.115, 0.96), 7.0, Color(0.30, 0.78, 1.0, 0.65), 1.2)
			Gfx.text_c(self, cr, txt, 11.0, Gfx.TEXT, true)


func _draw_overlays() -> void:
	if modules.is_empty() and not running:
		Gfx.text_c(self, Rect2(0.0, size.y * 0.5 - 30.0, size.x, 24.0), "부품함에서 모듈을 클릭해 작업대에 놓으세요", 16.0, Color(Gfx.TEXT_SOFT.r, Gfx.TEXT_SOFT.g, Gfx.TEXT_SOFT.b, 0.55), true)
		Gfx.text_c(self, Rect2(0.0, size.y * 0.5, size.x, 20.0), "왼쪽 안내서가 순서를 알려 줍니다  ·  빈 곳을 드래그하면 화면이 움직입니다", 12.0, Color(Gfx.MUTED.r, Gfx.MUTED.g, Gfx.MUTED.b, 0.7))
	if not hover_pin.is_empty():
		var hm := _mod_by_id(int(hover_pin["mod"]))
		if not hm.is_empty():
			var tip := "%s · %s (%s)" % [Parts.title(hm), String(hover_pin["pin"]), String(Parts.KIND_NAME.get(String(hover_pin["kind"]), ""))]
			var tw := Gfx.tw(tip, 11.5, true) + 22.0
			var tx := clampf(mouse_local.x + 14.0, 8.0, size.x - tw - 8.0)
			var ty := clampf(mouse_local.y - 36.0, 8.0, size.y - 34.0)
			Gfx.rrect(self, Rect2(tx, ty, tw, 26.0), Color(0.03, 0.05, 0.09, 0.96), 8.0, Color(1, 1, 1, 0.16), 1)
			Gfx.text_c(self, Rect2(tx, ty, tw, 26.0), tip, 11.5, Gfx.TEXT, true)
	Gfx.text(self, Vector2(14.0, size.y - 25.0), "빈 곳 드래그: 이동  ·  휠: 확대  ·  핀 드래그: 연결  ·  선 우클릭: 삭제  ·  휴지통 키: 선택 삭제  ·  F: 전체 보기", 10.5, Color(Gfx.MUTED.r, Gfx.MUTED.g, Gfx.MUTED.b, 0.85), true)
	Gfx.text_r(self, size.x - 14.0, size.y - 25.0, "%d%%" % int(round(zoom * 100.0)), 10.5, Color(Gfx.MUTED.r, Gfx.MUTED.g, Gfx.MUTED.b, 0.9), true)
