class_name Parts
extends RefCounted
## Module (part) catalogue for the open workbench.
## Every pin has a kind: number, 3x3 pattern, or learning cable.

const K_NUM := "num"
const K_PAT := "pattern"
const K_LEARN := "learn"

const KIND_COLOR := {
	"num": Color("49c7ff"),
	"pattern": Color("b58cff"),
	"learn": Color("ff7a9c"),
}
const KIND_NAME := {
	"num": "숫자",
	"pattern": "패턴",
	"learn": "학습",
}

## Part order shown in the parts bar.
const ORDER := ["input", "neuron", "relu", "lamp", "pattern", "filter", "trainer"]

const FILTER_STEP := 0.25
const FILTER_RANGE := 2.0
const FILTER_INIT := [0.0, 0.0, -0.25, 0.5, 0.5, 0.25, 0.0, -0.25, -0.25]

const NEURON_STEP := 0.5
const NEURON_RANGE := 5.0
const LAMP_STEP := 0.5
const LAMP_RANGE := 5.0


static func defs() -> Dictionary:
	return {
		"input": {
			"name": "신호 입력기", "en": "INPUT", "role": "A · B", "w": 176.0, "h": 100.0,
			"accent": Color("5ee6c8"),
			"inputs": [],
			"outputs": [
				{"name": "A", "kind": K_NUM, "y": 50.0},
				{"name": "B", "kind": K_NUM, "y": 78.0},
			],
		},
		"pattern": {
			"name": "패턴 입력기", "en": "PATTERN", "role": "3×3", "w": 190.0, "h": 132.0,
			"accent": Color("b58cff"),
			"inputs": [],
			"outputs": [
				{"name": "P", "kind": K_PAT, "y": 66.0},
			],
		},
		"neuron": {
			"name": "뉴런", "en": "NEURON", "role": "가중합 Σ", "w": 244.0, "h": 166.0,
			"accent": Color("49c7ff"),
			"inputs": [
				{"name": "in1", "kind": K_NUM, "y": 48.0},
				{"name": "in2", "kind": K_NUM, "y": 76.0},
				{"name": "in3", "kind": K_NUM, "y": 104.0},
			],
			"outputs": [
				{"name": "z", "kind": K_NUM, "y": 76.0},
			],
		},
		"relu": {
			"name": "활성화", "en": "ACTIVATION", "role": "ReLU / σ", "w": 196.0, "h": 128.0,
			"accent": Color("ffc857"),
			"inputs": [
				{"name": "x", "kind": K_NUM, "y": 84.0},
			],
			"outputs": [
				{"name": "y", "kind": K_NUM, "y": 84.0},
			],
		},
		"lamp": {
			"name": "출력 램프", "en": "OUTPUT", "role": "ON / OFF", "w": 196.0, "h": 126.0,
			"accent": Color("31e3b2"),
			"inputs": [
				{"name": "x", "kind": K_NUM, "y": 64.0},
			],
			"outputs": [],
		},
		"filter": {
			"name": "필터", "en": "FILTER", "role": "3×3 가중치", "w": 300.0, "h": 208.0,
			"accent": Color("b58cff"),
			"inputs": [
				{"name": "P", "kind": K_PAT, "y": 66.0},
				{"name": "learn", "kind": K_LEARN, "y": 184.0},
			],
			"outputs": [
				{"name": "z", "kind": K_NUM, "y": 66.0},
			],
		},
		"trainer": {
			"name": "학습기", "en": "TRAINER", "role": "GD / Momentum", "w": 256.0, "h": 230.0,
			"accent": Color("ff7a9c"),
			"inputs": [],
			"outputs": [
				{"name": "teach", "kind": K_LEARN, "y": 160.0},
			],
		},
	}


static func def(type: String) -> Dictionary:
	return defs()[type]


static func card_size(type: String) -> Vector2:
	var d: Dictionary = def(type)
	return Vector2(float(d["w"]), float(d["h"]))


static func title(m: Dictionary) -> String:
	var d: Dictionary = def(String(m["type"]))
	return "%s #%d" % [String(d["name"]), int(m.get("num", 1))]


static func default_params(type: String) -> Dictionary:
	match type:
		"neuron":
			return {"w": [0.0, 0.0, 0.0], "b": 0.0}
		"relu":
			return {"mode": "relu"}
		"lamp":
			return {"thr": 0.0}
		"filter":
			return {"w": FILTER_INIT.duplicate(), "b": 0.0, "sel": 4}
		"trainer":
			return {
				"mode": "gd", "auto": false, "epochs": 0, "loss": 0.0, "hist": [],
				"vel_w": [0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0], "vel_b": 0.0,
				"has_state": false, "best": {"gd": 0, "momentum": 0}, "timer": 0.0, "link": -1,
			}
	return {}


static func pin_world(m: Dictionary, pin_name: String, is_out: bool) -> Vector2:
	var d: Dictionary = def(String(m["type"]))
	var list: Array = d["outputs"] if is_out else d["inputs"]
	for p in list:
		if String(p["name"]) == pin_name:
			var off := float(d["w"]) if is_out else 0.0
			return Vector2(float(m["x"]) + off, float(m["y"]) + float(p["y"]))
	return Vector2(float(m["x"]), float(m["y"]))


static func pin_kind(type: String, pin_name: String, is_out: bool) -> String:
	var d: Dictionary = def(type)
	var list: Array = d["outputs"] if is_out else d["inputs"]
	for p in list:
		if String(p["name"]) == pin_name:
			return String(p["kind"])
	return ""


static func rect_of(m: Dictionary) -> Rect2:
	var d: Dictionary = def(String(m["type"]))
	return Rect2(float(m["x"]), float(m["y"]), float(d["w"]), float(d["h"]))
