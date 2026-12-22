class_name Tutorial
extends RefCounted
## Manual chapters (tutorial lessons) for the open workbench.
## One persistent workspace: later chapters extend the same circuit.

static func _c(name: String, cells: Array, target: int) -> Dictionary:
	return {"name": name, "cells": cells, "target": target}


static func chapters() -> Array:
	return [
		{
			"num": 1, "id": "relay", "name": "첫 회로: 신호 전달", "en": "SIGNAL RELAY",
			"accent": Color("5ee6c8"), "kind": "num",
			"concept": "신호는 모듈을 따라 흐릅니다. 입력기 A의 값이 뉴런에 들어가면 뉴런은 가중합 z = w·x + b를 계산해 z 핀으로 보내고, 출력 램프는 z가 문턱값(기본 0)보다 크면 켜집니다.",
			"hint": "뉴런을 클릭하면 카드에서 w1과 b를 조절할 수 있습니다. w1 = 1.0, b = 0.0으로 두세요. 입력 2는 z = 2가 되어 램프가 켜지고, -1은 z = -1이라 꺼집니다.",
			"cases": [
				{"a": 2.0, "b": 0.0, "target": 1},
				{"a": -1.0, "b": 0.0, "target": 0},
			],
			"steps": [
				"부품함에서 [신호 입력기]를 클릭해 작업대에 놓으세요.",
				"[출력 램프]를 작업대에 놓으세요.",
				"[뉴런]을 놓고, 입력기 A → 뉴런 in1, 뉴런 z → 램프 x 로 핀을 드래그해 연결하세요.",
				"뉴런을 선택해 w1 = 1.0, b = 0.0으로 맞추세요.",
				"[▶ 실행] 또는 R 키로 두 테스트를 모두 통과시키세요.",
			],
		},
		{
			"num": 2, "id": "and", "name": "안전 스위치: AND", "en": "SAFETY SWITCH",
			"accent": Color("ffc857"), "kind": "num",
			"concept": "두 입력을 함께 판단하려면 입력을 두 개 받아야 합니다. 각 입력에는 가중치가 따로 붙고, 편향 b는 기준선을 옮깁니다. 두 센서가 모두 1일 때만 z > 0이 되도록 w1, w2, b를 정하세요.",
			"hint": "w1 = 1.0, w2 = 1.0, b = -1.0을 넣어 보세요. (1,1)이면 z = 1로 켜지고, (1,0)·(0,1)은 z = 0, (0,0)은 z = -1이라 꺼집니다.",
			"cases": [
				{"a": 0.0, "b": 0.0, "target": 0},
				{"a": 1.0, "b": 0.0, "target": 0},
				{"a": 0.0, "b": 1.0, "target": 0},
				{"a": 1.0, "b": 1.0, "target": 1},
			],
			"steps": [
				"입력기 B 핀을 뉴런 in2 핀에 드래그해 연결하세요.",
				"뉴런의 w1 = 1.0, w2 = 1.0, b = -1.0으로 조절하세요.",
				"[▶ 실행]으로 네 경우를 모두 통과시키세요.",
			],
		},
		{
			"num": 3, "id": "xor", "name": "비선형 조합: XOR", "en": "CROSS SIGNAL",
			"accent": Color("ff7a9c"), "kind": "num",
			"concept": "뉴런 하나는 직선 하나로 입력 공간을 가릅니다. XOR은 직선 하나로 나눌 수 없습니다. 숨은 뉴런 2개가 서로 다른 기준으로 신호를 자르고, ReLU로 꺾은 결과를 기존 뉴런이 다시 합치게 하세요.",
			"hint": "숨은 뉴런 1: w1=1, w2=1, b=0 / 숨은 뉴런 2: w1=1, w2=1, b=-1 / 기존 뉴런: w1=1, w2=-2, b=0 (in1 ← ReLU1, in2 ← ReLU2). ReLU 모드로 두세요.",
			"cases": [
				{"a": 0.0, "b": 0.0, "target": 0},
				{"a": 1.0, "b": 0.0, "target": 1},
				{"a": 0.0, "b": 1.0, "target": 1},
				{"a": 1.0, "b": 1.0, "target": 0},
			],
			"steps": [
				"부품함에서 [뉴런] 2개와 [활성화] 2개를 더 놓으세요.",
				"입력기 A·B를 새 뉴런 두 개의 in1·in2에 각각 연결하세요.",
				"새 뉴런 z → 각 ReLU x, ReLU y → 기존 뉴런 in1·in2로 연결하세요. (기존 선은 새 선으로 바뀝니다.)",
				"힌트의 가중치로 조절하고 [▶ 실행]으로 네 경우를 모두 통과시키세요.",
			],
		},
		{
			"num": 4, "id": "filter", "name": "방향 필터", "en": "DIRECTION FILTER",
			"accent": Color("b58cff"), "kind": "pattern",
			"concept": "필터는 3×3 패턴의 각 칸에 가중치를 곱해 모두 더합니다. 수평 무늬는 가운데 행이, 수직 무늬는 가운데 열이 켜집니다. 수평은 양수, 수직은 0 이하가 되도록 가중치를 조절하세요.",
			"hint": "시작 가중치에서 맨 위 가운데 칸과 맨 아래 가운데 칸을 -0.5로 낮추면 수평은 +1.25(ON), 수직은 -0.5(OFF)가 됩니다. 편향 b는 0으로 두세요.",
			"cases": [
				_c("수평 무늬", [0, 0, 0, 1, 1, 1, 0, 0, 0], 1),
				_c("수직 무늬", [0, 1, 0, 0, 1, 0, 0, 1, 0], 0),
			],
			"steps": [
				"[패턴 입력기]와 [필터]를 작업대에 놓으세요. 기존 XOR 회로는 그대로 두어도 됩니다.",
				"패턴 입력기 P → 필터 P, 필터 z → 출력 램프 x로 연결하세요.",
				"필터의 3×3 칸을 클릭해 선택하고 가중치를 조절하세요. (힌트 참고)",
				"[▶ 실행]으로 수평 ON · 수직 OFF를 확인하세요.",
			],
		},
		{
			"num": 5, "id": "trainer", "name": "학습기: GD vs Momentum", "en": "TRAINER",
			"accent": Color("ff7a9c"), "kind": "pattern",
			"concept": "학습기는 필터에 붙어 데이터의 정답과 비교하며 가중치를 조금씩 바꿉니다. GD는 매번 기울기 방향으로, Momentum은 이전 이동을 기억해 더 빠르게 수렴합니다. 같은 학습률에서 걸린 에포크를 비교해 보세요.",
			"hint": "먼저 필터를 초기화하세요. 학습기를 필터에 연결하고 Momentum으로 [자동 학습]을 눌러 보세요. GD는 같은 학습률에서 보통 더 많은 에포크가 걸립니다. 학습이 끝나면 [▶ 실행]으로 확인하세요.",
			"cases": [
				_c("수평 무늬", [0, 0, 0, 1, 1, 1, 0, 0, 0], 0),
				_c("수직 무늬", [0, 1, 0, 0, 1, 0, 0, 1, 0], 0),
				_c("대각선 무늬", [1, 0, 0, 0, 1, 0, 0, 0, 1], 1),
				_c("수평 -중앙", [0, 0, 0, 1, 0, 1, 0, 0, 0], 0),
				_c("수직 -중앙", [0, 1, 0, 0, 0, 0, 0, 1, 0], 0),
				_c("대각선 -중앙", [1, 0, 0, 0, 0, 0, 0, 0, 1], 1),
				_c("대각선 +잡음", [1, 0, 0, 1, 1, 0, 0, 0, 1], 1),
			],
			"steps": [
				"[학습기]를 놓고, 학습기의 teach 핀 → 필터의 learn 핀을 연결하세요.",
				"필터를 선택해 [가중치 초기화]를 누르세요.",
				"학습기에서 [자동 학습]을 누르고 손실 곡선을 관찰하세요.",
				"[▶ 실행]으로 일곱 경우를 모두 통과시키세요.",
			],
		},
	]


## Labeled 3x3 samples of a chapter (empty when the chapter has no pattern cases).
static func train_samples(ch: Dictionary) -> Array:
	var out: Array = []
	for c in ch.get("cases", []):
		if c.has("cells"):
			out.append({"cells": c["cells"], "target": int(c["target"])})
	return out


## Tab label used on the title screen chips.
static func title_chips() -> Array:
	var out: Array = []
	for ch in chapters():
		out.append({"num": int(ch["num"]), "name": String(ch["name"]).split(":")[0], "accent": ch["accent"]})
	return out
