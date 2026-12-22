extends Node
## Dev-only harness: real UI click/drag flow test and screenshot capture.
## Loaded by main.gd only when the project runs with --flowtest / --clicktest / --autoshot.

var main
var fails := 0


func _ok(cond: bool, label: String) -> void:
	if cond:
		print("FLOW PASS  ", label)
	else:
		fails += 1
		print("FLOW FAIL  ", label)


func _key(code: int) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	return ev


func _click(ctrl: Control, pos: Vector2, right: bool = false) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	ctrl._gui_input(mm)
	var btn := MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	var mb := InputEventMouseButton.new()
	mb.button_index = btn
	mb.pressed = true
	mb.position = pos
	ctrl._gui_input(mb)
	var mu := InputEventMouseButton.new()
	mu.button_index = btn
	mu.pressed = false
	mu.position = pos
	ctrl._gui_input(mu)


func _frames(n: int = 1) -> void:
	for i in n:
		await get_tree().process_frame


func _ui_click_hot(ctrl: Control, id: String) -> bool:
	await _frames(3)
	for h in ctrl.hot:
		if String(h["id"]) == id:
			_click(ctrl, (h["rect"] as Rect2).get_center())
			return true
	return false


func _wait_until(cond: Callable, timeout: float) -> bool:
	var elapsed := 0.0
	while elapsed < timeout:
		if bool(cond.call()):
			return true
		await get_tree().create_timer(0.05).timeout
		elapsed += 0.05
	return bool(cond.call())


func _find_mod(wb: Workbench, type: String, num: int) -> Dictionary:
	for m in wb.modules:
		if String(m["type"]) == type and int(m["num"]) == num:
			return m
	return {}


func _wb_drag(wb: Workbench, p0: Vector2, p1: Vector2) -> void:
	var m0 := InputEventMouseMotion.new()
	m0.position = p0
	wb._gui_input(m0)
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_LEFT
	mb.pressed = true
	mb.position = p0
	wb._gui_input(mb)
	for k in [0.5, 1.0]:
		var mm := InputEventMouseMotion.new()
		mm.position = p0.lerp(p1, k)
		wb._gui_input(mm)
	var mu := InputEventMouseButton.new()
	mu.button_index = MOUSE_BUTTON_LEFT
	mu.pressed = false
	mu.position = p1
	wb._gui_input(mu)


func _wb_drag_wire(wb: Workbench, out_mod: Dictionary, out_pin: String, in_mod: Dictionary, in_pin: String) -> void:
	var p0 := wb.w2s(Parts.pin_world(out_mod, out_pin, true))
	var p1 := wb.w2s(Parts.pin_world(in_mod, in_pin, false))
	_wb_drag(wb, p0, p1)


func _wb_wheel(wb: Workbench, pos: Vector2, btn: int) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = pos
	wb._gui_input(mm)
	var mb := InputEventMouseButton.new()
	mb.button_index = btn
	mb.pressed = true
	mb.position = pos
	wb._gui_input(mb)


func _stepper_rect(wb: Workbench, m: Dictionary, key: String) -> Rect2:
	match String(m["type"]):
		"neuron":
			for s in wb._neuron_steppers(m):
				if String(s["key"]) == key:
					return s["rect"]
		"lamp":
			return wb._lamp_stepper(m)
		"filter":
			if key == "fw":
				return wb._filter_weight_stepper(m)
			return wb._filter_bias_stepper(m)
	return Rect2()


func _wb_stepper(wb: Workbench, m: Dictionary, key: String, part: String, times: int = 1) -> void:
	for k in times:
		var rect := _stepper_rect(wb, m, key)
		var parts: Dictionary = wb._stepper_parts(rect)
		var c: Vector2 = (parts[part] as Rect2).get_center()
		_click(wb, wb.w2s(c))


func _wb_cell_click(wb: Workbench, f: Dictionary, idx: int) -> void:
	var cells: Array = wb._filter_cells(f)
	_click(wb, wb.w2s((cells[idx] as Rect2).get_center()))


func _wb_filter_reset(wb: Workbench, f: Dictionary) -> void:
	_click(wb, wb.w2s(wb._filter_reset_rect(f).get_center()))


func _wb_trainer_btn(wb: Workbench, t: Dictionary, kind: String) -> void:
	var rect := Rect2()
	if kind == "gd" or kind == "momentum":
		rect = wb._trainer_mode_rect(t, kind)
	elif kind == "once":
		rect = wb._trainer_once_rect(t)
	else:
		rect = wb._trainer_auto_rect(t)
	_click(wb, wb.w2s(rect.get_center()))


# ================================================================ flow test

func run_flowtest() -> void:
	await _frames(2)
	_ok(main.state == "title" and main.title.visible, "starts on the title screen")
	main._unhandled_input(_key(KEY_ENTER))
	await _frames(3)
	_ok(main.state == "bench" and not main.title.visible, "Enter opens the workbench")
	var wb: Workbench = main.wb
	var pb: PartsBar = main.partsbar
	_ok(Sfx._streams.size() == 13, "all 13 sound clips loaded")
	_ok(wb.modules.is_empty() and wb.chapter_index == 0, "fresh bench is empty at chapter 1")
	main._unhandled_input(_key(KEY_M))
	await _frames(1)
	_ok(Sfx.muted and main.topbar.muted, "M mutes sound and top bar shows it")
	main._unhandled_input(_key(KEY_M))
	await _frames(1)
	_ok(not Sfx.muted and not main.topbar.muted, "M unmutes sound")

	# pan / zoom on the empty canvas
	var z0: float = wb.zoom
	_wb_wheel(wb, Vector2(464, 280), MOUSE_BUTTON_WHEEL_UP)
	_ok(wb.zoom > z0, "wheel zooms the workbench")
	wb.reset_view()
	var p0: Vector2 = wb.pan
	_wb_drag(wb, Vector2(120, 430), Vector2(185, 470))
	_ok(wb.pan.distance_to(p0) > 20.0 and wb.modules.is_empty(), "dragging empty canvas pans without creating modules")
	wb.reset_view()

	# ---------------- chapter 1
	var ok: bool = await _ui_click_hot(pb, "part:input")
	_ok(ok, "click: parts bar input button")
	ok = await _ui_click_hot(pb, "part:lamp")
	_ok(ok, "click: parts bar lamp button")
	ok = await _ui_click_hot(pb, "part:neuron")
	_ok(ok, "click: parts bar neuron button")
	var inp: Dictionary = _find_mod(wb, "input", 1)
	var lamp: Dictionary = _find_mod(wb, "lamp", 1)
	var neu: Dictionary = _find_mod(wb, "neuron", 1)
	_ok(not inp.is_empty() and not lamp.is_empty() and not neu.is_empty(), "click: input, lamp and neuron placed")
	_wb_drag_wire(wb, inp, "A", neu, "in1")
	_wb_drag_wire(wb, neu, "z", lamp, "x")
	await _frames(1)
	_ok(wb.wires.size() == 2, "drag: two wires connected pin to pin")
	var st: Array = wb.get_step_status()
	_ok(st[0] and st[1] and st[2] and not st[3] and not st[4], "ch1 steps 1-3 auto-check from wiring")
	_wb_stepper(wb, neu, "w0", "plus", 1)
	await _frames(1)
	_ok(absf(float(neu["params"]["w"][0]) - 0.5) < 0.001, "click: one w1 plus press sets 0.5")
	_wb_stepper(wb, neu, "w0", "plus", 1)
	await _frames(1)
	_ok(absf(float(neu["params"]["w"][0]) - 1.0) < 0.001, "click: second w1 plus press sets 1.0")
	st = wb.get_step_status()
	_ok(st[3] and not st[4], "ch1 weight step checks")
	ok = await _ui_click_hot(main.topbar, "run")
	_ok(ok, "click: top bar run button")
	await _frames(1)
	_ok(wb.running, "run starts a test animation")
	await _wait_until(func(): return not wb.running and wb.run_done, 5.0)
	_ok(wb._run_all_pass(), "ch1 two cases pass after run")
	_ok(bool(wb.completed[0]), "ch1 completes and latches")
	_ok(main.topbar.status_kind == "ok", "top bar reports ok status")
	ok = await _ui_click_hot(main.manual, "next")
	_ok(ok, "click: manual next button unlocks after completion")
	await _frames(1)
	_ok(wb.chapter_index == 1, "next button opens chapter 2")

	# ---------------- chapter 2 (AND)
	_wb_drag_wire(wb, inp, "B", neu, "in2")
	_wb_stepper(wb, neu, "w1", "plus", 2)
	_wb_stepper(wb, neu, "b", "minus", 2)
	await _frames(1)
	st = wb.get_step_status()
	_ok(st[0] and st[1] and not st[2], "ch2 B wire + w2=1, b=-1 steps check")
	_ok(wb.wires.size() == 3, "ch2 added the B wire")
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 6.0)
	_ok(wb._run_all_pass() and bool(wb.completed[1]), "ch2 AND passes all four cases")
	await _ui_click_hot(main.manual, "next")
	await _frames(1)
	_ok(wb.chapter_index == 2, "opens chapter 3")

	# ---------------- chapter 3 (XOR)
	for t in ["neuron", "neuron", "relu", "relu"]:
		await _ui_click_hot(pb, "part:" + t)
	await _frames(1)
	var n2: Dictionary = _find_mod(wb, "neuron", 2)
	var n3: Dictionary = _find_mod(wb, "neuron", 3)
	var r1: Dictionary = _find_mod(wb, "relu", 1)
	var r2: Dictionary = _find_mod(wb, "relu", 2)
	_ok(not n2.is_empty() and not n3.is_empty() and not r1.is_empty() and not r2.is_empty(), "click: 2 neurons and 2 activation modules added")
	st = wb.get_step_status()
	_ok(st[0] and not st[1], "ch3 step 1 checks")
	_wb_drag_wire(wb, inp, "A", n2, "in1")
	_wb_drag_wire(wb, inp, "B", n2, "in2")
	_wb_drag_wire(wb, inp, "A", n3, "in1")
	_wb_drag_wire(wb, inp, "B", n3, "in2")
	await _frames(1)
	st = wb.get_step_status()
	_ok(st[1] and not st[2], "ch3 step 2 (A/B into two hidden neurons) checks")
	_wb_drag_wire(wb, n2, "z", r1, "x")
	_wb_drag_wire(wb, r1, "y", neu, "in1")
	_wb_drag_wire(wb, n3, "z", r2, "x")
	_wb_drag_wire(wb, r2, "y", neu, "in2")
	await _frames(1)
	st = wb.get_step_status()
	_ok(st[2] and not st[3], "ch3 step 3 (ReLU outputs into output neuron) checks")
	_ok(int(wb._input_source(int(neu["id"]), "in1").get("mod", -1)) == int(r1["id"]), "connecting a new wire replaces the old wire on an input pin")
	_wb_stepper(wb, neu, "w1", "minus", 6)
	_wb_stepper(wb, neu, "b", "plus", 2)
	_wb_stepper(wb, n2, "w0", "plus", 2)
	_wb_stepper(wb, n2, "w1", "plus", 2)
	_wb_stepper(wb, n3, "w0", "plus", 2)
	_wb_stepper(wb, n3, "w1", "plus", 2)
	_wb_stepper(wb, n3, "b", "minus", 2)
	await _frames(1)
	_ok(absf(float(neu["params"]["w"][1]) + 2.0) < 0.001 and absf(float(neu["params"]["b"])) < 0.001, "ch3 output neuron weights reach w2=-2, b=0")
	_ok(absf(float(n3["params"]["b"]) + 1.0) < 0.001, "ch3 hidden neuron bias reaches -1")
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 6.0)
	_ok(wb._run_all_pass() and bool(wb.completed[2]), "ch3 XOR passes all four cases (ReLU nonlinearity works)")
	await _ui_click_hot(main.manual, "next")
	await _frames(1)
	_ok(wb.chapter_index == 3, "opens chapter 4")

	# ---------------- chapter 4 (filter)
	await _ui_click_hot(pb, "part:pattern")
	await _ui_click_hot(pb, "part:filter")
	await _frames(1)
	var pat: Dictionary = _find_mod(wb, "pattern", 1)
	var filt: Dictionary = _find_mod(wb, "filter", 1)
	_ok(not pat.is_empty() and not filt.is_empty(), "click: pattern input and filter placed")
	_wb_drag_wire(wb, pat, "P", filt, "P")
	_wb_drag_wire(wb, filt, "z", lamp, "x")
	await _frames(1)
	st = wb.get_step_status()
	_ok(st[0] and st[1] and not st[2] and not st[3], "ch4 place + wire steps check")
	var wc: int = wb.wires.size()
	_wb_drag_wire(wb, pat, "P", lamp, "x")
	_ok(wb.wires.size() == wc, "incompatible pattern -> number connection is rejected")
	_wb_cell_click(wb, filt, 1)
	_wb_stepper(wb, filt, "fw", "minus", 2)
	_wb_cell_click(wb, filt, 7)
	_wb_stepper(wb, filt, "fw", "minus", 1)
	await _frames(1)
	_ok(absf(float(filt["params"]["w"][1]) + 0.5) < 0.001 and absf(float(filt["params"]["w"][7]) + 0.5) < 0.001, "click: cell select + filter stepper sets top/bottom middle to -0.5")
	st = wb.get_step_status()
	_ok(st[2] and not st[3], "ch4 weight step checks")
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 6.0)
	_ok(wb._run_all_pass() and bool(wb.completed[3]), "ch4 horizontal ON / vertical OFF passes")
	await _ui_click_hot(main.manual, "next")
	await _frames(1)
	_ok(wb.chapter_index == 4, "opens chapter 5")

	# ---------------- chapter 5 (trainer)
	await _ui_click_hot(pb, "part:trainer")
	await _frames(1)
	var tr: Dictionary = _find_mod(wb, "trainer", 1)
	_ok(not tr.is_empty(), "click: trainer placed")
	_wb_drag_wire(wb, tr, "teach", filt, "learn")
	await _frames(1)
	st = wb.get_step_status()
	_ok(st[0] and not st[1], "ch5 trainer link step checks")
	_wb_filter_reset(wb, filt)
	await _frames(1)
	st = wb.get_step_status()
	_ok(st[1] and not st[2], "ch5 filter reset step checks")
	_ok(absf(float(filt["params"]["w"][3]) - 0.5) < 0.001, "filter reset restores the initial weights")
	_wb_trainer_btn(wb, tr, "momentum")
	await _frames(1)
	_ok(String(tr["params"]["mode"]) == "momentum", "click: trainer Momentum toggle")
	_wb_trainer_btn(wb, tr, "auto")
	await _frames(2)
	_ok(bool(tr["params"]["auto"]), "click: trainer auto training button starts")
	var conv: bool = await _wait_until(func(): return not bool(tr["params"]["auto"]) and int(tr["params"]["best"]["momentum"]) > 0, 8.0)
	_ok(conv, "Momentum auto training converges and stops (epochs=%d)" % int(tr["params"]["epochs"]))
	_ok(int(tr["params"]["epochs"]) <= 20, "Momentum converges within 20 epochs")
	st = wb.get_step_status()
	_ok(st[2] and not st[3], "ch5 training step checks")
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 8.0)
	_ok(wb._run_all_pass() and bool(wb.completed[4]), "ch5 seven anomaly cases pass after training")
	_ok(not wb.completed.has(false) and bool(wb.all_done_announced), "all five chapters completed")
	# GD comparison from the same initial weights
	_wb_trainer_btn(wb, tr, "gd")
	await _frames(1)
	_ok(String(tr["params"]["mode"]) == "gd", "click: trainer GD toggle")
	_wb_filter_reset(wb, filt)
	_wb_trainer_btn(wb, tr, "auto")
	var conv_gd: bool = await _wait_until(func(): return not bool(tr["params"]["auto"]) and int(tr["params"]["best"]["gd"]) > 0, 10.0)
	var gd_ep := int(tr["params"]["best"]["gd"])
	var mom_ep := int(tr["params"]["best"]["momentum"])
	_ok(conv_gd and gd_ep > mom_ep and mom_ep > 0, "GD needs more epochs than Momentum from the same start (GD=%d, Mom=%d)" % [gd_ep, mom_ep])

	# ---------------- manual tabs + hint
	var clicked: bool = await _ui_click_hot(main.manual, "tab:0")
	_ok(clicked and wb.chapter_index == 0, "click: manual tab revisits chapter 1")
	clicked = await _ui_click_hot(main.manual, "tab:4")
	_ok(clicked and wb.chapter_index == 4, "click: manual tab returns to chapter 5")
	_ok(wb.completed == [true, true, true, true, true], "chapter completion stays latched across tab switches")
	var hint_before: bool = main.manual.hint_open
	clicked = await _ui_click_hot(main.manual, "hint")
	await _frames(1)
	_ok(clicked and main.manual.hint_open != hint_before, "click: manual hint toggle works")
	await _ui_click_hot(main.manual, "hint")

	# ---------------- free mode: select, delete, wire right-click, clear
	_click(wb, wb.w2s(Vector2(float(tr["x"]) + 100.0, float(tr["y"]) + 14.0)))
	await _frames(1)
	_ok(wb.selected_mod == int(tr["id"]), "click: module header selects the module")
	var mods_before: int = wb.modules.size()
	main._unhandled_input(_key(KEY_DELETE))
	await _frames(1)
	_ok(wb.modules.size() == mods_before - 1 and _find_mod(wb, "trainer", 1).is_empty(), "Delete key removes the selected module")
	var learn_left := 0
	for w in wb.wires:
		if String(w["kind"]) == "learn":
			learn_left += 1
	_ok(learn_left == 0, "deleting the trainer removes its learn wire")

	var target_w = null
	for w in wb.wires:
		if String(w["kind"]) == "pattern":
			target_w = w
			break
	_ok(target_w != null, "pattern wire exists for removal test")
	if target_w != null:
		var wa: Dictionary = wb._mod_by_id(int(target_w["from"][0]))
		var wb_mod: Dictionary = wb._mod_by_id(int(target_w["to"][0]))
		var pts: PackedVector2Array = wb._bezier_pts(Parts.pin_world(wa, String(target_w["from"][1]), true), Parts.pin_world(wb_mod, String(target_w["to"][1]), false))
		var wires_before: int = wb.wires.size()
		# click the point of the wire that is farthest from any other wire
		var best_pt: Vector2 = pts[10]
		var best_clear := -1.0
		for pi in [4, 6, 8, 10, 12, 14, 16]:
			var p: Vector2 = pts[pi]
			var clear := 999.0
			for ow in wb.wires:
				if int(ow["id"]) == int(target_w["id"]):
					continue
				var oa: Dictionary = wb._mod_by_id(int(ow["from"][0]))
				var ob: Dictionary = wb._mod_by_id(int(ow["to"][0]))
				if oa.is_empty() or ob.is_empty():
					continue
				var opts: PackedVector2Array = wb._bezier_pts(Parts.pin_world(oa, String(ow["from"][1]), true), Parts.pin_world(ob, String(ow["to"][1]), false))
				for q in opts:
					clear = minf(clear, p.distance_to(q))
			if clear > best_clear:
				best_clear = clear
				best_pt = p
		_click(wb, wb.w2s(best_pt), true)
		await _frames(1)
		var still := false
		for w in wb.wires:
			if int(w["id"]) == int(target_w["id"]):
				still = true
		_ok(not still and wb.wires.size() == wires_before - 1, "right click removes a wire")

	clicked = await _ui_click_hot(main.topbar, "clear")
	await _frames(1)
	_ok(clicked and main.topbar.confirm_t > 0.0 and wb.modules.size() > 0, "clear needs a second click to confirm")
	clicked = await _ui_click_hot(main.topbar, "clear")
	await _frames(1)
	_ok(clicked and wb.modules.is_empty() and wb.wires.is_empty(), "second clear click empties the bench")

	print("FLOW RESULT: %d failure(s)" % fails)
	get_tree().quit(1 if fails > 0 else 0)


# ================================================================ screenshots

func run_shots() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.shots"))
	await get_tree().create_timer(0.7).timeout
	await main._shot("01_title.png")
	main._start_game()
	await get_tree().create_timer(0.35).timeout
	await main._shot("02_bench_empty.png")
	var wb: Workbench = main.wb
	var pb: PartsBar = main.partsbar

	# chapter 1
	for t in ["input", "lamp", "neuron"]:
		await _ui_click_hot(pb, "part:" + t)
	var inp: Dictionary = _find_mod(wb, "input", 1)
	var lamp: Dictionary = _find_mod(wb, "lamp", 1)
	var neu: Dictionary = _find_mod(wb, "neuron", 1)
	_wb_drag_wire(wb, inp, "A", neu, "in1")
	_wb_drag_wire(wb, neu, "z", lamp, "x")
	_wb_stepper(wb, neu, "w0", "plus", 2)
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 4.0)
	await get_tree().create_timer(0.15).timeout
	await main._shot("03_ch1_pass.png")
	await _ui_click_hot(main.manual, "hint")
	await get_tree().process_frame
	await main._shot("04_ch1_hint.png")
	await _ui_click_hot(main.manual, "hint")

	# chapter 2
	await _ui_click_hot(main.manual, "next")
	await _frames(2)
	_wb_drag_wire(wb, inp, "B", neu, "in2")
	_wb_stepper(wb, neu, "w1", "plus", 2)
	_wb_stepper(wb, neu, "b", "minus", 2)
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 5.0)

	# chapter 3
	await _ui_click_hot(main.manual, "next")
	await _frames(2)
	for t in ["neuron", "neuron", "relu", "relu"]:
		await _ui_click_hot(pb, "part:" + t)
	var n2: Dictionary = _find_mod(wb, "neuron", 2)
	var n3: Dictionary = _find_mod(wb, "neuron", 3)
	var r1: Dictionary = _find_mod(wb, "relu", 1)
	var r2: Dictionary = _find_mod(wb, "relu", 2)
	_wb_drag_wire(wb, inp, "A", n2, "in1")
	_wb_drag_wire(wb, inp, "B", n2, "in2")
	_wb_drag_wire(wb, inp, "A", n3, "in1")
	_wb_drag_wire(wb, inp, "B", n3, "in2")
	_wb_drag_wire(wb, n2, "z", r1, "x")
	_wb_drag_wire(wb, r1, "y", neu, "in1")
	_wb_drag_wire(wb, n3, "z", r2, "x")
	_wb_drag_wire(wb, r2, "y", neu, "in2")
	_wb_stepper(wb, neu, "w1", "minus", 6)
	_wb_stepper(wb, neu, "b", "plus", 2)
	_wb_stepper(wb, n2, "w0", "plus", 2)
	_wb_stepper(wb, n2, "w1", "plus", 2)
	_wb_stepper(wb, n3, "w0", "plus", 2)
	_wb_stepper(wb, n3, "w1", "plus", 2)
	_wb_stepper(wb, n3, "b", "minus", 2)
	await _ui_click_hot(main.topbar, "run")
	await get_tree().create_timer(1.05).timeout
	await main._shot("05_ch3_xor_running.png")
	await _wait_until(func(): return not wb.running and wb.run_done, 5.0)

	# chapter 4
	await _ui_click_hot(main.manual, "next")
	await _frames(2)
	await _ui_click_hot(pb, "part:pattern")
	await _ui_click_hot(pb, "part:filter")
	var pat: Dictionary = _find_mod(wb, "pattern", 1)
	var filt: Dictionary = _find_mod(wb, "filter", 1)
	_wb_drag_wire(wb, pat, "P", filt, "P")
	_wb_drag_wire(wb, filt, "z", lamp, "x")
	_wb_cell_click(wb, filt, 1)
	_wb_stepper(wb, filt, "fw", "minus", 2)
	_wb_cell_click(wb, filt, 7)
	_wb_stepper(wb, filt, "fw", "minus", 1)
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 5.0)
	await get_tree().create_timer(0.15).timeout
	await main._shot("06_ch4_filter_pass.png")

	# chapter 5
	await _ui_click_hot(main.manual, "next")
	await _frames(2)
	await _ui_click_hot(pb, "part:trainer")
	var tr: Dictionary = _find_mod(wb, "trainer", 1)
	_wb_drag_wire(wb, tr, "teach", filt, "learn")
	_wb_filter_reset(wb, filt)
	_wb_trainer_btn(wb, tr, "momentum")
	_wb_trainer_btn(wb, tr, "auto")
	await get_tree().create_timer(0.42).timeout
	await main._shot("07_ch5_training.png")
	await _wait_until(func(): return not bool(tr["params"]["auto"]) and int(tr["params"]["best"]["momentum"]) > 0, 8.0)
	await _ui_click_hot(main.topbar, "run")
	await _wait_until(func(): return not wb.running and wb.run_done, 8.0)
	await get_tree().create_timer(0.15).timeout
	await main._shot("08_ch5_pass.png")
	print("SHOTS DONE")
	get_tree().quit()
