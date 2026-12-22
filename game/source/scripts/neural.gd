class_name Neural
extends RefCounted
## Pure math behind the puzzle devices. No scene or UI dependencies.

static func relu(v: float) -> float:
	return maxf(v, 0.0)


## One neuron with a hard step: lamp is ON when wA*A + wB*B + b > 0.
static func neuron(a: float, b: float, w_a: float, w_b: float, bias: float) -> Dictionary:
	var z := a * w_a + b * w_b + bias
	return {"z": z, "on": z > 0.0}


## Two hidden ReLU units (input weights fixed to 1) and one output neuron.
static func xor_eval(a: int, b: int, b1: float, b2: float, w1: float, w2: float, b_out: float) -> Dictionary:
	var h1 := relu(float(a) + float(b) + b1)
	var h2 := relu(float(a) + float(b) + b2)
	var out := h1 * w1 + h2 * w2 + b_out
	return {"h1": h1, "h2": h2, "out": out, "on": out > 0.0}


static func sigmoid(z: float) -> float:
	if z >= 0.0:
		return 1.0 / (1.0 + exp(-z))
	var e := exp(z)
	return e / (1.0 + e)


static func filter_score(weights: Array, bias: float, cells: Array) -> float:
	var s := bias
	for i in 9:
		s += float(weights[i]) * float(cells[i])
	return s


static func filter_loss(weights: Array, bias: float, samples: Array) -> float:
	var total := 0.0
	for s in samples:
		var p := sigmoid(filter_score(weights, bias, s["cells"]))
		p = clampf(p, 0.0000001, 0.9999999)
		var y := float(s["target"])
		total += -(y * log(p) + (1.0 - y) * log(1.0 - p))
	return total / float(samples.size())


static func filter_correct(weights: Array, bias: float, cells: Array, target: int) -> bool:
	var on := filter_score(weights, bias, cells) > 0.0
	return (1 if on else 0) == target


static func make_train_state(weights: Array, bias: float) -> Dictionary:
	var vel: Array = []
	for i in 9:
		vel.append(0.0)
	return {"w": weights.duplicate(), "b": bias, "vw": vel, "vb": 0.0}


## One full-batch logistic-regression epoch. Returns the loss after the step.
## momentum = 0.0 is plain gradient descent; 0.9 enables the momentum buffer.
static func train_epoch(samples: Array, state: Dictionary, lr: float, momentum: float) -> float:
	var gw: Array = []
	for i in 9:
		gw.append(0.0)
	var gb := 0.0
	var n := float(samples.size())
	for s in samples:
		var x: Array = s["cells"]
		var p := sigmoid(filter_score(state["w"], state["b"], x))
		var err := p - float(s["target"])
		for i in 9:
			gw[i] += err * float(x[i]) / n
		gb += err / n
	for i in 9:
		state["vw"][i] = momentum * float(state["vw"][i]) + float(gw[i])
		state["w"][i] = clampf(float(state["w"][i]) - lr * float(state["vw"][i]), -2.0, 2.0)
	state["vb"] = momentum * float(state["vb"]) + gb
	state["b"] = clampf(float(state["b"]) - lr * float(state["vb"]), -2.0, 2.0)
	return filter_loss(state["w"], state["b"], samples)
