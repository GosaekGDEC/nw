class_name Sim
extends RefCounted
## Pure signal evaluation of a module circuit for one test case.
## No scene or UI dependencies.


static func evaluate(modules: Array, wires: Array, case_data: Dictionary) -> Dictionary:
	var by_id := {}
	for m in modules:
		by_id[int(m["id"])] = m
	var in_wire := {}
	for w in wires:
		if String(w["kind"]) == Parts.K_LEARN:
			continue
		in_wire["%d:%s" % [int(w["to"][0]), String(w["to"][1])]] = w

	# topological order of signal wires (learning cables are not signals)
	var indeg := {}
	var adj := {}
	for m in modules:
		indeg[int(m["id"])] = 0
		adj[int(m["id"])] = []
	for w in wires:
		if String(w["kind"]) == Parts.K_LEARN:
			continue
		var a := int(w["from"][0])
		var b := int(w["to"][0])
		if not by_id.has(a) or not by_id.has(b) or a == b:
			continue
		adj[a].append(b)
		indeg[b] += 1
	var queue: Array = []
	for m in modules:
		if int(indeg[int(m["id"])]) == 0:
			queue.append(int(m["id"]))
	var order: Array = []
	while not queue.is_empty():
		var cur: int = queue.pop_front()
		order.append(cur)
		for nb in adj[cur]:
			indeg[nb] -= 1
			if int(indeg[nb]) == 0:
				queue.append(nb)
	for m in modules:
		if not order.has(int(m["id"])):
			order.append(int(m["id"]))

	var res := {}
	for m in modules:
		res[int(m["id"])] = {"out": {}, "lamp": false}
	var zeros: Array = [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0]

	for id in order:
		var m: Dictionary = by_id[id]
		var t := String(m["type"])
		var p: Dictionary = m["params"]
		var outd := {}
		match t:
			"input":
				outd["A"] = float(case_data.get("a", 0.0))
				outd["B"] = float(case_data.get("b", 0.0))
			"pattern":
				var cells: Array = case_data.get("cells", zeros)
				outd["P"] = cells.duplicate()
			"neuron":
				var w: Array = p["w"]
				var s := float(p["b"])
				for i in 3:
					s += float(w[i]) * float(_in_val(id, "in%d" % (i + 1), in_wire, res, 0.0))
				outd["z"] = s
			"relu":
				var x := float(_in_val(id, "x", in_wire, res, 0.0))
				if String(p["mode"]) == "sigmoid":
					outd["y"] = Neural.sigmoid(x)
				else:
					outd["y"] = Neural.relu(x)
			"lamp":
				var x := float(_in_val(id, "x", in_wire, res, 0.0))
				res[id]["lamp"] = x > float(p["thr"])
			"filter":
				var pat: Array = _in_val(id, "P", in_wire, res, zeros)
				var w: Array = p["w"]
				var s := float(p["b"])
				for i in 9:
					s += float(w[i]) * float(pat[i])
				outd["z"] = s
			"trainer":
				pass
		res[id]["out"] = outd
	return res


static func _in_val(id: int, pin: String, in_wire: Dictionary, res: Dictionary, default_val: Variant) -> Variant:
	var key := "%d:%s" % [id, pin]
	if not in_wire.has(key):
		return default_val
	var w: Dictionary = in_wire[key]
	var sid := int(w["from"][0])
	var spin := String(w["from"][1])
	if not res.has(sid):
		return default_val
	var o: Dictionary = res[sid]["out"]
	if not o.has(spin):
		return default_val
	return o[spin]


## True if a signal leaving from_id reaches any module whose type is in target_types.
static func reaches_type(modules: Array, wires: Array, from_id: int, target_types: Array) -> bool:
	var by_id := {}
	for m in modules:
		by_id[int(m["id"])] = m
	var seen := {from_id: true}
	var stack: Array = [from_id]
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
			if nm != null and target_types.has(String(nm["type"])):
				return true
			stack.append(nid)
	return false


## True if any module upstream of from_id (through signal wires) has a type in target_types.
static func upstream_has_type(modules: Array, wires: Array, from_id: int, target_types: Array) -> bool:
	var by_id := {}
	for m in modules:
		by_id[int(m["id"])] = m
	var seen := {from_id: true}
	var stack: Array = [from_id]
	while not stack.is_empty():
		var cur: int = stack.pop_back()
		for w in wires:
			if String(w["kind"]) == Parts.K_LEARN:
				continue
			if int(w["to"][0]) != cur:
				continue
			var sid := int(w["from"][0])
			if seen.has(sid):
				continue
			seen[sid] = true
			var sm = by_id.get(sid, null)
			if sm != null and target_types.has(String(sm["type"])):
				return true
			stack.append(sid)
	return false
