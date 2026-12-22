extends SceneTree
## Headless logic checks. Run:
##   godot --headless --path . --script res://tests/test_logic.gd

const NeuralScript = preload("res://scripts/neural.gd")
const SimScript = preload("res://scripts/sim.gd")
const PartsScript = preload("res://scripts/parts.gd")
const TutorialScript = preload("res://scripts/tutorial.gd")

var fails := 0


func _check(cond: bool, label: String) -> void:
	if cond:
		print("PASS  ", label)
	else:
		fails += 1
		print("FAIL  ", label)


func _mod(id: int, type: String, params: Dictionary) -> Dictionary:
	return {"id": id, "type": type, "x": 0.0, "y": 0.0, "num": 1, "params": params}


func _wire(id: int, a: int, ap: String, b: int, bp: String, kind: String) -> Dictionary:
	return {"id": id, "from": [a, ap], "to": [b, bp], "kind": kind}


func _init() -> void:
	var chapters: Array = TutorialScript.chapters()
	_check(chapters.size() == 5, "five tutorial chapters defined")
	var kinds: Array = []
	var step_counts: Array = []
	for c in chapters:
		kinds.append(String(c["kind"]))
		step_counts.append((c["steps"] as Array).size())
	_check(kinds == ["num", "num", "num", "pattern", "pattern"], "chapter kinds num/num/num/pattern/pattern")
	_check(step_counts == [5, 3, 4, 4, 4], "chapter step counts 5/3/4/4/4")
	_check(TutorialScript.title_chips().size() == 5, "title chips built from chapters")

	# ---- parts ----
	var defs: Dictionary = PartsScript.defs()
	_check(defs.size() == 7 and PartsScript.ORDER.size() == 7, "seven parts defined")
	var init_ok := true
	for v in PartsScript.FILTER_INIT:
		if absf(float(v) * 4.0 - roundf(float(v) * 4.0)) > 0.001:
			init_ok = false
	_check(init_ok, "filter initial weights lie on the 0.25 edit grid")
	_check(PartsScript.pin_kind("filter", "P", false) == "pattern" and PartsScript.pin_kind("filter", "learn", false) == "learn", "filter P is pattern, learn is learn")
	_check(PartsScript.pin_kind("trainer", "teach", true) == "learn", "trainer teach is a learn port")

	# ---- chapter 1: input -> neuron -> lamp ----
	var ch1: Dictionary = chapters[0]
	var m1: Array = [
		_mod(1, "input", {}),
		_mod(2, "neuron", {"w": [1.0, 0.0, 0.0], "b": 0.0}),
		_mod(3, "lamp", {"thr": 0.0}),
	]
	var w1: Array = [
		_wire(1, 1, "A", 2, "in1", "num"),
		_wire(2, 2, "z", 3, "x", "num"),
	]
	var ok1 := true
	for c in ch1["cases"]:
		var res: Dictionary = SimScript.evaluate(m1, w1, c)
		if bool(res[3]["lamp"]) != (int(c["target"]) == 1):
			ok1 = false
	_check(ok1, "ch1 solution passes its two cases through Sim.evaluate")
	var m1_zero: Array = [
		_mod(1, "input", {}),
		_mod(2, "neuron", {"w": [0.0, 0.0, 0.0], "b": 0.0}),
		_mod(3, "lamp", {"thr": 0.0}),
	]
	var res_zero: Dictionary = SimScript.evaluate(m1_zero, w1, ch1["cases"][0])
	_check(not bool(res_zero[3]["lamp"]), "ch1 default zero weights fail the +2 case")
	_check(SimScript.upstream_has_type(m1, w1, 3, ["input"]), "lamp upstream reaches an input module")
	_check(SimScript.reaches_type(m1, w1, 1, ["lamp"]), "input reaches the lamp downstream")

	# ---- chapter 2: AND ----
	var ch2: Dictionary = chapters[1]
	var m2: Array = [
		_mod(1, "input", {}),
		_mod(2, "neuron", {"w": [1.0, 1.0, 0.0], "b": -1.0}),
		_mod(3, "lamp", {"thr": 0.0}),
	]
	var w2: Array = [
		_wire(1, 1, "A", 2, "in1", "num"),
		_wire(2, 1, "B", 2, "in2", "num"),
		_wire(3, 2, "z", 3, "x", "num"),
	]
	var ok2 := true
	for c in ch2["cases"]:
		var r: Dictionary = SimScript.evaluate(m2, w2, c)
		if bool(r[3]["lamp"]) != (int(c["target"]) == 1):
			ok2 = false
	_check(ok2, "ch2 AND solution passes all four cases")
	var m2_bad: Array = [
		_mod(1, "input", {}),
		_mod(2, "neuron", {"w": [1.0, 0.0, 0.0], "b": 0.0}),
		_mod(3, "lamp", {"thr": 0.0}),
	]
	var bad2: Dictionary = SimScript.evaluate(m2_bad, w2, ch2["cases"][1])
	_check(bool(bad2[3]["lamp"]), "ch2 without B weight wrongly turns ON for (1,0) case")

	# ---- chapter 3: XOR with two ReLU hidden neurons ----
	var ch3: Dictionary = chapters[2]
	var m3: Array = [
		_mod(1, "input", {}),
		_mod(2, "neuron", {"w": [1.0, -2.0, 0.0], "b": 0.0}),
		_mod(3, "neuron", {"w": [1.0, 1.0, 0.0], "b": 0.0}),
		_mod(4, "neuron", {"w": [1.0, 1.0, 0.0], "b": -1.0}),
		_mod(5, "relu", {"mode": "relu"}),
		_mod(6, "relu", {"mode": "relu"}),
		_mod(7, "lamp", {"thr": 0.0}),
	]
	var w3: Array = [
		_wire(1, 1, "A", 3, "in1", "num"),
		_wire(2, 1, "B", 3, "in2", "num"),
		_wire(3, 1, "A", 4, "in1", "num"),
		_wire(4, 1, "B", 4, "in2", "num"),
		_wire(5, 3, "z", 5, "x", "num"),
		_wire(6, 5, "y", 2, "in1", "num"),
		_wire(7, 4, "z", 6, "x", "num"),
		_wire(8, 6, "y", 2, "in2", "num"),
		_wire(9, 2, "z", 7, "x", "num"),
	]
	var ok3 := true
	for c in ch3["cases"]:
		var r: Dictionary = SimScript.evaluate(m3, w3, c)
		if bool(r[7]["lamp"]) != (int(c["target"]) == 1):
			ok3 = false
	_check(ok3, "ch3 XOR solution passes all four cases")
	var r_hidden: Dictionary = SimScript.evaluate(m3, w3, {"a": 1.0, "b": 1.0})
	_check(absf(float(r_hidden[5]["out"]["y"]) - 2.0) < 0.001, "ReLU keeps positive hidden sum 2.0")
	var r_neg: Dictionary = SimScript.evaluate(m3, w3, {"a": 0.0, "b": 0.0})
	_check(absf(float(r_neg[6]["out"]["y"]) - 0.0) < 0.001, "ReLU clips negative hidden sum to 0.0")

	# ---- chapter 4: filter ----
	var ch4: Dictionary = chapters[3]
	var f_init: Array = PartsScript.FILTER_INIT.duplicate()
	var m4: Array = [
		_mod(10, "pattern", {}),
		_mod(11, "filter", {"w": f_init, "b": 0.0, "sel": 4}),
		_mod(12, "lamp", {"thr": 0.0}),
	]
	var w4: Array = [
		_wire(10, 10, "P", 11, "P", "pattern"),
		_wire(11, 11, "z", 12, "x", "num"),
	]
	var init_fails := false
	for c in ch4["cases"]:
		var r: Dictionary = SimScript.evaluate(m4, w4, c)
		if bool(r[12]["lamp"]) != (int(c["target"]) == 1):
			init_fails = true
	_check(init_fails, "ch4 initial filter weights are not solved yet")
	var hint_w := [0.0, -0.5, -0.25, 0.5, 0.5, 0.25, 0.0, -0.5, -0.25]
	var m4b: Array = [
		_mod(10, "pattern", {}),
		_mod(11, "filter", {"w": hint_w, "b": 0.0, "sel": 4}),
		_mod(12, "lamp", {"thr": 0.0}),
	]
	var ok4 := true
	for c in ch4["cases"]:
		var r: Dictionary = SimScript.evaluate(m4b, w4, c)
		if bool(r[12]["lamp"]) != (int(c["target"]) == 1):
			ok4 = false
	_check(ok4, "ch4 hint weights (two minus clicks each, one click) pass H ON / V OFF")
	_check(SimScript.upstream_has_type(m4b, w4, 12, ["pattern"]), "filter lamp upstream reaches the pattern source")
	_check(not SimScript.upstream_has_type(m4b, w4, 12, ["input"]), "filter lamp upstream does not reach the number input")

	# ---- chapter 5: trainer convergence ----
	var ch5: Dictionary = chapters[4]
	var samples: Array = TutorialScript.train_samples(ch5)
	_check(samples.size() == 7, "ch5 has seven labeled pattern samples")
	_check(TutorialScript.train_samples(ch4).size() == 2, "ch4 trainer would see two labeled samples")
	var conv := {}
	for mode in ["gd", "momentum"]:
		var state: Dictionary = NeuralScript.make_train_state(PartsScript.FILTER_INIT, 0.0)
		var mom := 0.0 if mode == "gd" else 0.9
		var first := -1
		for ep in range(1, 121):
			NeuralScript.train_epoch(samples, state, 0.05, mom)
			var all_ok := true
			for s in samples:
				if not NeuralScript.filter_correct(state["w"], state["b"], s["cells"], int(s["target"])):
					all_ok = false
			if all_ok and first < 0:
				first = ep
		conv[mode] = first
		_check(first > 0, "ch5 %s converges from initial weights (epoch %d)" % [mode, first])
	_check(int(conv["gd"]) <= 70 and int(conv["momentum"]) <= 20, "ch5 converges within 70 GD / 20 Momentum epochs")
	_check(int(conv["momentum"]) < int(conv["gd"]), "ch5 Momentum needs fewer epochs than GD")
	# trained filter passes all 7 cases through the full Sim chain
	var state2: Dictionary = NeuralScript.make_train_state(PartsScript.FILTER_INIT, 0.0)
	for ep in int(conv["gd"]):
		NeuralScript.train_epoch(samples, state2, 0.05, 0.0)
	var m5: Array = [
		_mod(20, "pattern", {}),
		_mod(21, "filter", {"w": state2["w"], "b": float(state2["b"]), "sel": 4}),
		_mod(22, "lamp", {"thr": 0.0}),
	]
	var w5: Array = [
		_wire(20, 20, "P", 21, "P", "pattern"),
		_wire(21, 21, "z", 22, "x", "num"),
	]
	var ok5 := true
	for c in ch5["cases"]:
		var r: Dictionary = SimScript.evaluate(m5, w5, c)
		if bool(r[22]["lamp"]) != (int(c["target"]) == 1):
			ok5 = false
	_check(ok5, "GD-trained filter passes all seven anomaly cases")
	var m5_init: Array = [
		_mod(20, "pattern", {}),
		_mod(21, "filter", {"w": f_init, "b": 0.0, "sel": 4}),
		_mod(22, "lamp", {"thr": 0.0}),
	]
	var init_ok5 := true
	for c in ch5["cases"]:
		var r: Dictionary = SimScript.evaluate(m5_init, w5, c)
		if bool(r[22]["lamp"]) != (int(c["target"]) == 1):
			init_ok5 = false
	_check(not init_ok5, "untrained filter fails the seven-case anomaly set")

	print("RESULT: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
